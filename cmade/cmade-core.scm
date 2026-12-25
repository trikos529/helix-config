;; cmade-core.scm
;;
;; Pure Steel implementation of the CMake project scaffolding used by the
;; cmade Helix plugin. This module deliberately does not depend on any Helix
;; APIs, so it can be exercised with the `steel` CLI as well.

(require-builtin steel/filesystem)
(require-builtin steel/ports)
(require-builtin steel/process)

(provide cmade-valid-name?
         cmade-normalize-type
         cmade-cmake-lists
         cmade-create-project!
         cmade-shell-quote
         cmade-join
         cmade-expand-home
         cmade-absolute-path
         cmade-find-project-root
         cmade-cmake-project-name
         cmade-cmake-executable-targets
         cmade-select-executable-target
         cmade-build-command
         cmade-executable-candidates
         cmade-find-executable
         cmade-execute-command
         cmade-valid-android-abi?
         cmade-android-abis
         cmade-normalize-android-api
         cmade-parse-android-build-args
         cmade-resolve-ndk-toolchain
         cmade-find-android-ndk-toolchain
         cmade-android-build-command
         cmade-valid-link-name?
         cmade-valid-link-value?
         cmade-cmake-quote
         cmade-link-start-marker
         cmade-link-end-marker
         cmade-manual-link-block
         cmade-pkgconfig-link-block
         cmade-upsert-link-block
         cmade-apply-link!
         cmade-pkg-config-exists?)

;;; ---------------------------------------------------------------------------
;;; Validation / normalization
;;; ---------------------------------------------------------------------------

;; Characters that are safe in a CMake target name and in a directory name.
(define (cmade-name-char? c)
  (let ([n (char->integer c)])
    (or (and (>= n 65) (<= n 90))   ; A-Z
        (and (>= n 97) (<= n 122))  ; a-z
        (and (>= n 48) (<= n 57))   ; 0-9
        (= n 95)                    ; _
        (= n 45)                    ; -
        (= n 46))))                 ; .

(define (cmade-all-name-chars? chars)
  (cond
    [(null? chars) #t]
    [(cmade-name-char? (car chars)) (cmade-all-name-chars? (cdr chars))]
    [else #f]))

(define (cmade-valid-name? name)
  (and (string? name)
       (> (string-length name) 0)
       (not (starts-with? name "."))
       (not (starts-with? name "-"))
       (cmade-all-name-chars? (string->list name))))

;; Returns 'executable, 'library, or #f.
(define (cmade-normalize-type type)
  (define value (string-downcase (trim type)))
  (cond
    [(or (equal? value "executable")
         (equal? value "exe")
         (equal? value "app")
         (equal? value "application"))
     'executable]
    [(or (equal? value "library")
         (equal? value "lib")
         (equal? value "static")
         (equal? value "shared"))
     'library]
    [else #f]))

;; Turn a project name into something that is valid as a C++ identifier.
(define (cmade-c-identifier name)
  (define ident
    (list->string
     (map (lambda (c)
            (let ([n (char->integer c)])
              (if (or (and (>= n 65) (<= n 90))
                      (and (>= n 97) (<= n 122))
                      (and (>= n 48) (<= n 57))
                      (= n 95))
                  c
                  #\_)))
          (string->list name))))
  (if (char-digit? (car (string->list ident)))
      (string-append "_" ident)
      ident))

;;; ---------------------------------------------------------------------------
;;; Generated file contents
;;; ---------------------------------------------------------------------------

(define (cmade-cmake-lists name kind)
  (if (equal? kind 'executable)
      (string-append
       "cmake_minimum_required(VERSION 3.20)\n"
       "project(" name " VERSION 0.1.0 LANGUAGES CXX)\n"
       "\n"
       "set(CMAKE_CXX_STANDARD 17)\n"
       "set(CMAKE_CXX_STANDARD_REQUIRED ON)\n"
       "set(CMAKE_EXPORT_COMPILE_COMMANDS ON)\n"
       "\n"
       "add_executable(" name " src/main.cpp)\n"
       "\n"
       "target_include_directories(" name " PRIVATE\n"
       "    ${CMAKE_CURRENT_SOURCE_DIR}/src\n"
       "    ${CMAKE_CURRENT_SOURCE_DIR}/dep)\n")
      (string-append
       "cmake_minimum_required(VERSION 3.20)\n"
       "project(" name " VERSION 0.1.0 LANGUAGES CXX)\n"
       "\n"
       "set(CMAKE_CXX_STANDARD 17)\n"
       "set(CMAKE_CXX_STANDARD_REQUIRED ON)\n"
       "set(CMAKE_EXPORT_COMPILE_COMMANDS ON)\n"
       "\n"
       "add_library(" name " src/" name ".cpp)\n"
       "\n"
       "target_include_directories(" name " PUBLIC\n"
       "    ${CMAKE_CURRENT_SOURCE_DIR}/src\n"
       "    ${CMAKE_CURRENT_SOURCE_DIR}/dep)\n")))

(define (cmade-main-source name)
  (string-append
   "#include <iostream>\n"
   "\n"
   "int main() {\n"
   "    std::cout << \"Hello from " name "!\\n\";\n"
   "    return 0;\n"
   "}\n"))

(define (cmade-library-header name)
  (string-append
   "#pragma once\n"
   "\n"
   "namespace " (cmade-c-identifier name) " {\n"
   "\n"
   "int answer();\n"
   "\n"
   "} // namespace " (cmade-c-identifier name) "\n"))

(define (cmade-library-source name)
  (string-append
   "#include \"" name ".hpp\"\n"
   "\n"
   "namespace " (cmade-c-identifier name) " {\n"
   "\n"
   "int answer() { return 42; }\n"
   "\n"
   "} // namespace " (cmade-c-identifier name) "\n"))

;;; ---------------------------------------------------------------------------
;;; Filesystem helpers
;;; ---------------------------------------------------------------------------

(define (cmade-join base child)
  (let ([trimmed (trim-end-matches base "/")])
    (if (equal? trimmed "")
        (string-append "/" child)
        (string-append trimmed "/" child))))

(define (cmade-write-file! path contents)
  (define port (open-output-file path #:exists 'truncate))
  (write-string contents port)
  (close-output-port port))

(define (cmade-read-file path)
  (define port (open-input-file path))
  (define contents (read-port-to-string port))
  (close-input-port port)
  contents)

;;; ---------------------------------------------------------------------------
;;; Paths, shell quoting, and project discovery
;;; ---------------------------------------------------------------------------

;; Quote one argument for a POSIX shell.
(define (cmade-shell-quote value)
  (string-append "'" (string-replace value "'" "'\\''") "'"))

(define (cmade-expand-home path home)
  (cond
    [(and (not (equal? home "")) (equal? path "~")) home]
    [(and (not (equal? home "")) (starts-with? path "~/"))
     (cmade-join home (substring path 2 (string-length path)))]
    [else path]))

(define (cmade-absolute-path cwd path)
  (if (starts-with? path "/")
      path
      (cmade-join cwd path)))

;; Walk up from START (a file or directory) looking for a CMakeLists.txt.
;; Returns the canonical project root, or #f if none is found.
(define (cmade-find-project-root start)
  (define start* (if (path-exists? start) (canonicalize-path start) start))
  (define start-dir
    (if (is-dir? start*) start* (parent-name start*)))
  (let loop ([dir start-dir])
    (cond
      [(or (not (string? dir)) (equal? dir "")) #f]
      [(is-file? (cmade-join dir "CMakeLists.txt")) (canonicalize-path dir)]
      [else
       (define parent (parent-name dir))
       (if (or (equal? parent "") (equal? parent dir))
           #f
           (loop parent))])))

;;; ---------------------------------------------------------------------------
;;; Minimal CMakeLists.txt reader
;;;
;;; This is not a full CMake parser. It understands comments and quoted
;;; arguments, and reads project(), add_executable(), and the project/target
;;; names needed to find the built executable.
;;; ---------------------------------------------------------------------------

(define (cmade-cmake-ws? c)
  (or (char=? c #\space)
      (char=? c #\tab)
      (char=? c #\newline)
      (char=? c #\return)))

(define (cmade-cmake-ident-start? c)
  (let ([n (char->integer c)])
    (or (and (>= n 65) (<= n 90))
        (and (>= n 97) (<= n 122))
        (= n 95))))

(define (cmade-cmake-ident-char? c)
  (or (cmade-cmake-ident-start? c)
      (let ([n (char->integer c)])
        (and (>= n 48) (<= n 57)))))

(define (cmade-cmake-skip-line text i)
  (let ([len (string-length text)])
    (let loop ([i i])
      (cond
        [(>= i len) i]
        [(char=? (string-ref text i) #\newline) (+ i 1)]
        [else (loop (+ i 1))]))))

(define (cmade-cmake-skip-ws text i)
  (let ([len (string-length text)])
    (let loop ([i i])
      (if (and (< i len) (cmade-cmake-ws? (string-ref text i)))
          (loop (+ i 1))
          i))))

;; I is the index just after the opening quote.
(define (cmade-cmake-skip-quoted text i)
  (let ([len (string-length text)])
    (cond
      [(>= i len) i]
      [(char=? (string-ref text i) #\\) (cmade-cmake-skip-quoted text (+ i 2))]
      [(char=? (string-ref text i) #\") (+ i 1)]
      [else (cmade-cmake-skip-quoted text (+ i 1))])))

(define (cmade-cmake-find-close text open-index)
  (let ([len (string-length text)])
    (let loop ([i (+ open-index 1)] [depth 1])
      (cond
        [(>= i len) #f]
        [else
         (define c (string-ref text i))
         (cond
           [(char=? c #\") (loop (cmade-cmake-skip-quoted text (+ i 1)) depth)]
           [(char=? c #\#) (loop (cmade-cmake-skip-line text (+ i 1)) depth)]
           [(char=? c #\() (loop (+ i 1) (+ depth 1))]
           [(char=? c #\)) (if (= depth 1)
                                i
                                (loop (+ i 1) (- depth 1)))]
           [else (loop (+ i 1) depth)])]))))

;; Returns an ordered list of (command-name . raw-argument-text) pairs.
(define (cmade-cmake-commands text)
  (define len (string-length text))
  (let loop ([i 0] [acc '()])
    (cond
      [(>= i len) (reverse acc)]
      [else
       (define c (string-ref text i))
       (cond
         [(char=? c #\#) (loop (cmade-cmake-skip-line text (+ i 1)) acc)]
         [(char=? c #\") (loop (cmade-cmake-skip-quoted text (+ i 1)) acc)]
         [(cmade-cmake-ident-start? c)
          (let* ([end (let find-end ([j (+ i 1)])
                        (if (and (< j len)
                                 (cmade-cmake-ident-char? (string-ref text j)))
                            (find-end (+ j 1))
                            j))]
                 [after-ws (cmade-cmake-skip-ws text end)])
            (if (and (< after-ws len)
                     (char=? (string-ref text after-ws) #\())
                (let ([close (cmade-cmake-find-close text after-ws)])
                  (if close
                      (let ([name (string-downcase (substring text i end))]
                            [body (substring text (+ after-ws 1) close)])
                        (loop (+ close 1) (cons (cons name body) acc)))
                      (loop len acc)))
                (loop end acc)))]
         [else (loop (+ i 1) acc)])])))

;; I is the index just after the opening quote. Returns (cons next-index value).
(define (cmade-cmake-read-quoted-arg text i)
  (define len (string-length text))
  (let loop ([j i] [chars '()])
    (cond
      [(>= j len) (cons j (list->string (reverse chars)))]
      [(char=? (string-ref text j) #\\)
       (if (< (+ j 1) len)
           (loop (+ j 2) (cons (string-ref text (+ j 1)) chars))
           (loop (+ j 1) chars))]
      [(char=? (string-ref text j) #\")
       (cons (+ j 1) (list->string (reverse chars)))]
      [else (loop (+ j 1) (cons (string-ref text j) chars))])))

(define (cmade-cmake-args body)
  (define len (string-length body))
  (let loop ([i 0] [acc '()])
    (define j (cmade-cmake-skip-ws body i))
    (cond
      [(>= j len) (reverse acc)]
      [(char=? (string-ref body j) #\")
       (define quoted (cmade-cmake-read-quoted-arg body (+ j 1)))
       (loop (car quoted) (cons (cdr quoted) acc))]
      [else
       (let find-end ([k j])
         (if (or (>= k len) (cmade-cmake-ws? (string-ref body k)))
             (loop k (cons (substring body j k) acc))
             (find-end (+ k 1))))])))

(define (cmade-cmake-project-name text)
  (let loop ([commands (cmade-cmake-commands text)])
    (cond
      [(null? commands) #f]
      [(equal? (car (car commands)) "project")
       (define args (cmade-cmake-args (cdr (car commands))))
       (if (and (pair? args)
                (> (string-length (car args)) 0)
                (not (string-contains? (car args) "$")))
           (car args)
           #f)]
      [else (loop (cdr commands))])))

(define (cmade-member-ci item items)
  (cond
    [(null? items) #f]
    [(string-ci=? item (car items)) #t]
    [else (cmade-member-ci item (cdr items))]))

(define (cmade-expand-cmake-vars value project-name)
  (if (equal? project-name "")
      value
      (string-replace
       (string-replace value "${PROJECT_NAME}" project-name)
       "${CMAKE_PROJECT_NAME}"
       project-name)))

(define (cmade-cmake-executable-targets text)
  (define project-name (or (cmade-cmake-project-name text) ""))
  (let loop ([commands (cmade-cmake-commands text)] [acc '()])
    (cond
      [(null? commands) (reverse acc)]
      [(equal? (car (car commands)) "add_executable")
       (define args (cmade-cmake-args (cdr (car commands))))
       (if (or (null? args)
               (cmade-member-ci "ALIAS" args)
               (cmade-member-ci "IMPORTED" args))
           (loop (cdr commands) acc)
           (let ([target (cmade-expand-cmake-vars (car args) project-name)])
             (if (or (equal? target "") (string-contains? target "$"))
                 (loop (cdr commands) acc)
                 (loop (cdr commands) (cons target acc)))))]
      [else (loop (cdr commands) acc)])))

;; Prefer the target matching the project name; otherwise use the first
;; add_executable() in the file.
(define (cmade-select-executable-target text)
  (define targets (cmade-cmake-executable-targets text))
  (define project-name (cmade-cmake-project-name text))
  (cond
    [(null? targets) #f]
    [(and project-name (member project-name targets)) project-name]
    [else (car targets)]))

;;; ---------------------------------------------------------------------------
;;; Build / execute commands
;;; ---------------------------------------------------------------------------

(define (cmade-build-dir root)
  (cmade-join root "build"))

(define (cmade-executable-candidates root target)
  (define build-dir (cmade-build-dir root))
  (map (lambda (relative) (cmade-join build-dir relative))
       (list target
             (cmade-join "Debug" target)
             (cmade-join "Release" target)
             (cmade-join "RelWithDebInfo" target)
             (cmade-join "MinSizeRel" target)
             (cmade-join "bin" target))))

(define (cmade-search-dir-for-file dir target)
  (if (not (is-dir? dir))
      #f
      (let loop ([entries (read-dir dir)])
        (cond
          [(null? entries) #f]
          [else
           (define entry (car entries))
           (define name (file-name entry))
           (cond
             [(and (equal? name target) (is-file? entry)) entry]
             [(and (is-dir? entry)
                   (not (equal? name "CMakeFiles"))
                   (not (equal? name ".git")))
              (or (cmade-search-dir-for-file entry target)
                  (loop (cdr entries)))]
             [else (loop (cdr entries))])]))))

(define (cmade-find-executable root target)
  (let loop ([candidates (cmade-executable-candidates root target)])
    (cond
      [(null? candidates)
       (cmade-search-dir-for-file (cmade-build-dir root) target)]
      [(is-file? (car candidates)) (car candidates)]
      [else (loop (cdr candidates))])))

(define (cmade-executable-target-at root)
  (define cmake-file (cmade-join root "CMakeLists.txt"))
  (unless (is-file? cmake-file)
    (error! (string-append "no CMakeLists.txt found in " root)))
  (define target (cmade-select-executable-target (cmade-read-file cmake-file)))
  (unless target
    (error! (string-append "no executable target found in " cmake-file
                           " (is this a library project?)")))
  target)

;; Configure and build ROOT into ROOT/build. The output is sent to stdout so
;; Helix's :sh popup can display compiler errors as well as normal output, and
;; a failing build still produces a popup with a clear failure marker.
(define (cmade-build-command root)
  (unless (is-file? (cmade-join root "CMakeLists.txt"))
    (error! (string-append "no CMakeLists.txt found in " root)))
  (define build-dir (cmade-build-dir root))
  (string-append
   "{ cmake -S " (cmade-shell-quote root)
   " -B " (cmade-shell-quote build-dir)
   " && cmake --build " (cmade-shell-quote build-dir) " --parallel; } 2>&1"
   " || { code=$?; printf '\\n[cmade] build failed (exit %s)\\n' \"$code\"; }"))

;; Run the built executable from the project root, passing ARGS through.
(define (cmade-execute-command root args)
  (define target (cmade-executable-target-at root))
  (define executable (cmade-find-executable root target))
  (unless executable
    (error! (string-append "built executable for target '" target
                           "' not found under " (cmade-build-dir root)
                           " (run :cmade-build first)")))
  (define quoted-args
    (if (null? args)
        ""
        (string-append " " (string-join (map cmade-shell-quote args) " "))))
  (string-append
   "cd " (cmade-shell-quote root)
   " && " (cmade-shell-quote executable) quoted-args " 2>&1"
   " || { code=$?; printf '\\n[cmade] program exited with status %s\\n' \"$code\"; }"))

;;; ---------------------------------------------------------------------------
;;; Android NDK builds (cmade-build-android)
;;; ---------------------------------------------------------------------------

(define cmade-android-abis
  '("arm64-v8a" "armeabi-v7a" "x86" "x86_64" "riscv64"))

(define (cmade-valid-android-abi? abi)
  (and (string? abi)
       (if (member abi cmade-android-abis) #t #f)))

(define (cmade-all-digits? value)
  (and (string? value)
       (> (string-length value) 0)
       (let loop ([chars (string->list value)])
         (cond
           [(null? chars) #t]
           [(char-digit? (car chars)) (loop (cdr chars))]
           [else #f]))))

;; Accept either "24" or "android-24" and return the canonical form.
(define (cmade-normalize-android-api value)
  (unless (string? value)
    (error! "Android API level must be a number such as 24 or android-24"))
  (define trimmed (trim value))
  (define digits
    (if (starts-with? trimmed "android-")
        (substring trimmed 8 (string-length trimmed))
        trimmed))
  (if (and (cmade-all-digits? digits)
           (> (string->int digits) 0))
      (string-append "android-" digits)
      (error! (string-append "invalid Android API level: " (to-string value)
                             " (expected e.g. 24 or android-24)"))))

;; STL token values like c++_shared / c++_static.
(define (cmade-valid-android-stl? value)
  (and (string? value)
       (> (string-length value) 0)
       (let loop ([chars (string->list value)])
         (cond
           [(null? chars) #t]
           [(or (cmade-cmake-ident-char? (car chars))
                (char=? (car chars) #\+)
                (char=? (car chars) #\-)
                (char=? (car chars) #\.))
            (loop (cdr chars))]
           [else #f]))))

(define (cmade-parse-android-abi-list spec current)
  (define trimmed (trim spec))
  (when (equal? trimmed "")
    (error! "Android ABI list cannot be empty"))
  (let loop ([items (split-many trimmed ",")] [acc current])
    (cond
      [(null? items) acc]
      [else
       (define abi (trim (car items)))
       (unless (cmade-valid-android-abi? abi)
         (error! (string-append
                  "unknown Android ABI: " abi
                  " (supported: " (string-join cmade-android-abis ", ") ")")))
       (loop (cdr items)
             (if (member abi acc) acc (append acc (list abi))))])))

(define (cmade-parse-android-api-option value)
  (cmade-normalize-android-api value))

(define (cmade-parse-android-stl-option value)
  (define stl (trim value))
  (unless (cmade-valid-android-stl? stl)
    (error! (string-append "invalid Android STL: " (to-string value)
                           " (expected e.g. c++_shared or c++_static)")))
  stl)

;; Parse arguments for :cmade-build-android:
;;   [project-dir] [--abi ABI[,ABI...]] [--api LEVEL] [--release] [--stl STL]
;; Returns (project-dir-or-#f abis api build-type stl-or-#f).
(define (cmade-parse-android-build-args args)
  (let loop ([rest args]
             [project-dir #f]
             [abis '()]
             [api "android-24"]
             [build-type "Debug"]
             [stl #f])
    (cond
      [(null? rest)
       (list project-dir
             (if (null? abis) (list "arm64-v8a") abis)
             api
             build-type
             stl)]
      [else
       (define arg (trim (car rest)))
       (cond
         [(equal? arg "--release")
          (loop (cdr rest) project-dir abis api "Release" stl)]
         [(equal? arg "--debug")
          (loop (cdr rest) project-dir abis api "Debug" stl)]
         [(or (equal? arg "--abi") (equal? arg "--api") (equal? arg "--stl"))
          (if (null? (cdr rest))
              (error! (string-append arg " requires a value"))
              (let ([value (car (cdr rest))]
                    [next (cdr (cdr rest))])
                (cond
                  [(equal? arg "--abi")
                   (loop next project-dir
                         (cmade-parse-android-abi-list value abis)
                         api build-type stl)]
                  [(equal? arg "--api")
                   (loop next project-dir abis
                         (cmade-parse-android-api-option value)
                         build-type stl)]
                  [else
                   (loop next project-dir abis api build-type
                         (cmade-parse-android-stl-option value))])))]
         [(starts-with? arg "--abi=")
          (loop (cdr rest) project-dir
                (cmade-parse-android-abi-list
                 (substring arg 6 (string-length arg)) abis)
                api build-type stl)]
         [(starts-with? arg "--api=")
          (loop (cdr rest) project-dir abis
                (cmade-parse-android-api-option
                 (substring arg 6 (string-length arg)))
                build-type stl)]
         [(starts-with? arg "--stl=")
          (loop (cdr rest) project-dir abis api build-type
                (cmade-parse-android-stl-option
                 (substring arg 6 (string-length arg))))]
         [(starts-with? arg "-")
          (error! (string-append "unknown option: " arg))]
         [else
          (if project-dir
              (error! (string-append "unexpected extra argument: " arg))
              (if (equal? arg "")
                  (error! "project directory cannot be empty")
                  (loop (cdr rest) arg abis api build-type stl)))])])))

;;; NDK discovery

(define (cmade-env-value name)
  (define result (maybe-get-env-var name))
  (if (Ok? result) (trim (Ok->value result)) ""))

(define (cmade-ndk-toolchain-in-dir dir)
  (define toolchain (cmade-join dir "build/cmake/android.toolchain.cmake"))
  (if (is-file? toolchain) (canonicalize-path toolchain) #f))

;; CANDIDATE may be an NDK root directory or the toolchain file itself.
(define (cmade-resolve-ndk-toolchain candidate)
  (cond
    [(or (not (string? candidate)) (equal? (trim candidate) "")) #f]
    [else
     (define path (trim candidate))
     (cond
       [(is-file? path)
        (if (equal? (file-name path) "android.toolchain.cmake")
            (canonicalize-path path)
            #f)]
       [(is-dir? path) (cmade-ndk-toolchain-in-dir path)]
       [else #f])]))

(define (cmade-compare-version-segment a b)
  (if (and (cmade-all-digits? a) (cmade-all-digits? b))
      (- (string->int a) (string->int b))
      (cond
        [(string<? a b) -1]
        [(string=? a b) 0]
        [else 1])))

(define (cmade-version-compare a b)
  (let loop ([as (split-many a ".")] [bs (split-many b ".")])
    (cond
      [(and (null? as) (null? bs)) 0]
      [(null? as) -1]
      [(null? bs) 1]
      [else
       (define diff (cmade-compare-version-segment (car as) (car bs)))
       (if (= diff 0) (loop (cdr as) (cdr bs)) diff)])))

(define (cmade-version>? a b)
  (> (cmade-version-compare a b) 0))

(define (cmade-sort-version-dirs dirs)
  (define (insert dir sorted)
    (cond
      [(null? sorted) (list dir)]
      [(cmade-version>? (file-name dir) (file-name (car sorted)))
       (cons dir sorted)]
      [else (cons (car sorted) (insert dir (cdr sorted)))]))
  (let loop ([remaining dirs] [sorted '()])
    (if (null? remaining)
        sorted
        (loop (cdr remaining) (insert (car remaining) sorted)))))

(define (cmade-latest-ndk-toolchain-in-sdk sdk-dir)
  (define ndk-dir (cmade-join sdk-dir "ndk"))
  (define version-dirs
    (if (not (is-dir? ndk-dir))
        '()
        (let loop ([entries (read-dir ndk-dir)] [acc '()])
          (cond
            [(null? entries) acc]
            [(and (is-dir? (car entries))
                  (cmade-ndk-toolchain-in-dir (car entries)))
             (loop (cdr entries) (cons (car entries) acc))]
            [else (loop (cdr entries) acc)]))))
  (if (pair? version-dirs)
      (cmade-ndk-toolchain-in-dir (car (cmade-sort-version-dirs version-dirs)))
      (let ([bundle (cmade-resolve-ndk-toolchain (cmade-join sdk-dir "ndk-bundle"))])
        (if bundle bundle (cmade-resolve-ndk-toolchain sdk-dir)))))

(define (cmade-android-sdk-roots home)
  (define (env-root name)
    (define value (cmade-env-value name))
    (if (equal? value "")
        #f
        (cmade-expand-home value home)))
  (define env-roots
    (let loop ([candidates (list (env-root "ANDROID_HOME")
                                 (env-root "ANDROID_SDK_ROOT"))]
               [acc '()])
      (cond
        [(null? candidates) (reverse acc)]
        [(or (not (car candidates)) (member (car candidates) acc))
         (loop (cdr candidates) acc)]
        [else (loop (cdr candidates) (cons (car candidates) acc))])))
  (define home-roots
    (if (equal? home "")
        '()
        (list (cmade-join home "Android/Sdk")
              (cmade-join home "Android/sdk")
              (cmade-join home "Library/Android/sdk")
              (cmade-join home ".local/share/android-sdk"))))
  (append env-roots home-roots
          (list "/opt/android-sdk" "/usr/local/android-sdk"
                "/usr/lib/android-sdk")))

;; Returns the absolute path of android.toolchain.cmake, or #f.
(define (cmade-find-android-ndk-toolchain home)
  (define (from-env name)
    (define value (cmade-env-value name))
    (if (equal? value "")
        #f
        (cmade-resolve-ndk-toolchain (cmade-expand-home value home))))
  (or (from-env "ANDROID_NDK_HOME")
      (from-env "ANDROID_NDK_ROOT")
      (from-env "ANDROID_NDK")
      (let loop ([roots (cmade-android-sdk-roots home)])
        (cond
          [(null? roots) #f]
          [else
           (define found (cmade-latest-ndk-toolchain-in-sdk (car roots)))
           (if found found (loop (cdr roots)))]))))

;;; Android build command construction

(define (cmade-android-abi-build-step root toolchain abi api build-type stl)
  (define build-dir (cmade-join root (string-append "build-android/" abi)))
  (string-append
   "echo " (cmade-shell-quote
            (string-append "[cmade] Android build: " abi
                           " (" api ", " build-type
                           (if stl (string-append ", STL " stl) "") ")"))
   " && cmake -S " (cmade-shell-quote root)
   " -B " (cmade-shell-quote build-dir)
   " " (cmade-shell-quote (string-append "-DCMAKE_TOOLCHAIN_FILE=" toolchain))
   " " (cmade-shell-quote (string-append "-DANDROID_ABI=" abi))
   " " (cmade-shell-quote (string-append "-DANDROID_PLATFORM=" api))
   " " (cmade-shell-quote (string-append "-DCMAKE_BUILD_TYPE=" build-type))
   (if stl
       (string-append " " (cmade-shell-quote (string-append "-DANDROID_STL=" stl)))
       "")
   " && cmake --build " (cmade-shell-quote build-dir) " --parallel"))

(define (cmade-android-build-command root toolchain abis api build-type stl)
  (unless (is-file? (cmade-join root "CMakeLists.txt"))
    (error! (string-append "no CMakeLists.txt found in " root)))
  (unless (is-file? toolchain)
    (error! (string-append "Android NDK toolchain not found: " (to-string toolchain))))
  (unless (pair? abis)
    (error! "no Android ABI selected"))
  (string-append
   "{ "
   (string-join
    (map (lambda (abi)
           (unless (cmade-valid-android-abi? abi)
             (error! (string-append "unknown Android ABI: " (to-string abi))))
           (cmade-android-abi-build-step root toolchain abi api build-type stl))
         abis)
    " && ")
   "; } 2>&1 || { code=$?; printf '\\n[cmade] android build failed (exit %s)\\n' \"$code\"; }"))

;;; ---------------------------------------------------------------------------
;;; Dependency links (cmade-link)
;;; ---------------------------------------------------------------------------

;; Names are used as CMake/pkg-config variable prefixes and in marker lines.
;; Keep letters, digits, _, -, . and + so real pkg-config package names like
;; tracker-sparql-3.0 or gtk+-3.0 work.
(define (cmade-link-name-char? c)
  (or (cmade-cmake-ident-char? c)
      (char=? c #\-)
      (char=? c #\.)
      (char=? c #\+)))

(define (cmade-valid-link-name? name)
  (and (string? name)
       (> (string-length name) 0)
       (cmade-cmake-ident-char? (string-ref name 0))
       (let loop ([i 1])
         (cond
           [(>= i (string-length name)) #t]
           [(cmade-link-name-char? (string-ref name i)) (loop (+ i 1))]
           [else #f]))))

(define (cmade-has-newline? value)
  (let loop ([chars (string->list value)])
    (cond
      [(null? chars) #f]
      [(or (char=? (car chars) #\newline)
           (char=? (car chars) #\return))
       #t]
      [else (loop (cdr chars))])))

;; Include paths and library names must not be empty or inject new lines into
;; the delimited block.
(define (cmade-valid-link-value? value)
  (and (string? value)
       (> (string-length value) 0)
       (not (cmade-has-newline? value))))

(define (cmade-cmake-token-char? c)
  (not (or (cmade-cmake-ws? c)
           (char=? c #\")
           (char=? c #\\)
           (char=? c #\#)
           (char=? c #\()
           (char=? c #\))
           (char=? c #\;))))

(define (cmade-cmake-safe-token? value)
  (let loop ([chars (string->list value)])
    (cond
      [(null? chars) #t]
      [(cmade-cmake-token-char? (car chars)) (loop (cdr chars))]
      [else #f])))

;; Quote an argument only when CMake needs it, so simple values stay readable.
(define (cmade-cmake-quote value)
  (if (cmade-cmake-safe-token? value)
      value
      (string-append
       "\""
       (string-replace
        (string-replace value "\\" "\\\\")
        "\""
        "\\\"")
       "\"")))

(define (cmade-link-start-marker name)
  (string-append "# --- cmade-link: " name " ---"))

(define (cmade-link-end-marker name)
  (string-append "# --- end cmade-link: " name " ---"))

(define (cmade-manual-link-block name include-path lib-name)
  (unless (cmade-valid-link-name? name)
    (error! (string-append "invalid cmade-link name: " (to-string name)
                           " (expected letters, digits, _, -, . or +, not starting with punctuation)")))
  (unless (cmade-valid-link-value? include-path)
    (error! "cmade-link include path must be non-empty and single-line"))
  (unless (cmade-valid-link-value? lib-name)
    (error! "cmade-link library name must be non-empty and single-line"))
  (string-append
   (cmade-link-start-marker name) "\n"
   "target_include_directories(${PROJECT_NAME} PRIVATE "
   (cmade-cmake-quote include-path) ")\n"
   "target_link_libraries(${PROJECT_NAME} PRIVATE "
   (cmade-cmake-quote lib-name) ")\n"
   (cmade-link-end-marker name) "\n"))

(define (cmade-pkgconfig-link-block name)
  (unless (cmade-valid-link-name? name)
    (error! (string-append "invalid cmade-link name: " (to-string name)
                           " (expected letters, digits, _, -, . or +, not starting with punctuation)")))
  (string-append
   (cmade-link-start-marker name) "\n"
   "find_package(PkgConfig REQUIRED)\n"
   "pkg_check_modules(" name " REQUIRED IMPORTED_TARGET " name ")\n"
   "target_link_libraries(${PROJECT_NAME} PRIVATE PkgConfig::" name ")\n"
   (cmade-link-end-marker name) "\n"))

;; Split text into lines without the sentinel empty line that follows a final
;; newline; cmade-join-lines rejoins them and optionally adds a final newline.
(define (cmade-text-lines text)
  (define raw (split-many text "\n"))
  (define reversed (reverse raw))
  (if (and (pair? reversed) (equal? (car reversed) ""))
      (reverse (cdr reversed))
      raw))

(define (cmade-join-lines lines trailing-newline?)
  (define body (string-join lines "\n"))
  (if trailing-newline? (string-append body "\n") body))

(define (cmade-skip-existing-block lines end-marker)
  (cond
    [(null? lines)
     (error! (string-append "found unterminated cmade-link block (missing '"
                            end-marker "')"))]
    [(equal? (trim (car lines)) end-marker) (cdr lines)]
    [else (cmade-skip-existing-block (cdr lines) end-marker)]))

;; Replace every existing block for NAME with BLOCK (inserting BLOCK at the
;; first old block's position), or append it at the end when none exists.
(define (cmade-upsert-link-block text name block)
  (define start-marker (cmade-link-start-marker name))
  (define end-marker (cmade-link-end-marker name))
  (define block-lines (cmade-text-lines block))
  (define input-lines (cmade-text-lines text))
  (define output-lines
    (let loop ([lines input-lines] [acc '()] [inserted? #f])
      (cond
        [(null? lines)
         (if inserted?
             (reverse acc)
             (let ([base (reverse acc)])
               (append
                (if (and (pair? base)
                         (not (equal? (trim (car (reverse base))) "")))
                    (append base (list ""))
                    base)
                block-lines)))]
        [(equal? (trim (car lines)) start-marker)
         (let ([rest (cmade-skip-existing-block (cdr lines) end-marker)])
           (if inserted?
               ;; Dropping a duplicate: also fold away the blank separator
               ;; that immediately preceded it so just one copy remains cleanly.
               (loop rest
                     (if (and (pair? acc) (equal? (trim (car acc)) ""))
                         (cdr acc)
                         acc)
                     #t)
               (loop rest (append (reverse block-lines) acc) #t)))]
        [else
         (loop (cdr lines) (cons (car lines) acc) inserted?)])))
  ;; Blocks end in a newline, so files written by cmade-link always do too.
  (cmade-join-lines output-lines #t))

(define (cmade-apply-link! cmake-file name block)
  (define text (cmade-read-file cmake-file))
  (define updated (cmade-upsert-link-block text name block))
  (cmade-write-file! cmake-file updated)
  updated)

(define (cmade-pkg-config-exists? name)
  (define spawned
    (spawn-process (command "pkg-config" (list "--exists" name))))
  (and (Ok? spawned)
       (let ([status (wait (Ok->value spawned))])
         (and (Ok? status)
              (= (Ok->value status) 0)))))

;;; ---------------------------------------------------------------------------
;;; Entry point
;;; ---------------------------------------------------------------------------

;; Creates <base-dir>/<name> with:
;;   CMakeLists.txt
;;   build/ src/ dep/ assets/
;; and a minimal starter source file.
;;
;; Returns the project directory. Raises an error on invalid input or if the
;; project already contains a CMakeLists.txt.
(define (cmade-create-project! base-dir name type)
  (define kind (cmade-normalize-type type))
  (cond
    [(not (cmade-valid-name? name))
     (error! (string-append "invalid project name: " (to-string name)))]
    [(not kind)
     (error! (string-append "unknown project type: " (to-string type)
                            " (expected executable or library)"))]
    [else
     (define project-dir (cmade-join base-dir name))
     (define cmake-file (cmade-join project-dir "CMakeLists.txt"))
     (when (path-exists? cmake-file)
       (error! (string-append "CMakeLists.txt already exists in " project-dir)))

     (create-directory! project-dir)
     (create-directory! (cmade-join project-dir "src"))
     (create-directory! (cmade-join project-dir "dep"))
     (create-directory! (cmade-join project-dir "assets"))
     (create-directory! (cmade-join project-dir "build"))

     (cmade-write-file! cmake-file (cmade-cmake-lists name kind))

     (if (equal? kind 'executable)
         (cmade-write-file! (cmade-join project-dir "src/main.cpp")
                             (cmade-main-source name))
         (begin
           (cmade-write-file! (cmade-join project-dir (string-append "src/" name ".hpp"))
                               (cmade-library-header name))
           (cmade-write-file! (cmade-join project-dir (string-append "src/" name ".cpp"))
                               (cmade-library-source name))))

     project-dir]))
