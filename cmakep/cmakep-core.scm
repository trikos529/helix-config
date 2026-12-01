;; cmakep-core.scm
;;
;; Pure Steel implementation of the CMake project scaffolding used by the
;; cmakep Helix plugin. This module deliberately does not depend on any Helix
;; APIs, so it can be exercised with the `steel` CLI as well.

(require-builtin steel/filesystem)

(provide cmakep-valid-name?
         cmakep-normalize-type
         cmakep-cmake-lists
         cmakep-create-project!)

;;; ---------------------------------------------------------------------------
;;; Validation / normalization
;;; ---------------------------------------------------------------------------

;; Characters that are safe in a CMake target name and in a directory name.
(define (cmakep-name-char? c)
  (let ([n (char->integer c)])
    (or (and (>= n 65) (<= n 90))   ; A-Z
        (and (>= n 97) (<= n 122))  ; a-z
        (and (>= n 48) (<= n 57))   ; 0-9
        (= n 95)                    ; _
        (= n 45)                    ; -
        (= n 46))))                 ; .

(define (cmakep-all-name-chars? chars)
  (cond
    [(null? chars) #t]
    [(cmakep-name-char? (car chars)) (cmakep-all-name-chars? (cdr chars))]
    [else #f]))

(define (cmakep-valid-name? name)
  (and (string? name)
       (> (string-length name) 0)
       (not (starts-with? name "."))
       (not (starts-with? name "-"))
       (cmakep-all-name-chars? (string->list name))))

;; Returns 'executable, 'library, or #f.
(define (cmakep-normalize-type type)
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
(define (cmakep-c-identifier name)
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

(define (cmakep-cmake-lists name kind)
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

(define (cmakep-main-source name)
  (string-append
   "#include <iostream>\n"
   "\n"
   "int main() {\n"
   "    std::cout << \"Hello from " name "!\\n\";\n"
   "    return 0;\n"
   "}\n"))

(define (cmakep-library-header name)
  (string-append
   "#pragma once\n"
   "\n"
   "namespace " (cmakep-c-identifier name) " {\n"
   "\n"
   "int answer();\n"
   "\n"
   "} // namespace " (cmakep-c-identifier name) "\n"))

(define (cmakep-library-source name)
  (string-append
   "#include \"" name ".hpp\"\n"
   "\n"
   "namespace " (cmakep-c-identifier name) " {\n"
   "\n"
   "int answer() { return 42; }\n"
   "\n"
   "} // namespace " (cmakep-c-identifier name) "\n"))

;;; ---------------------------------------------------------------------------
;;; Filesystem helpers
;;; ---------------------------------------------------------------------------

(define (cmakep-join base child)
  (let ([trimmed (trim-end-matches base "/")])
    (if (equal? trimmed "")
        (string-append "/" child)
        (string-append trimmed "/" child))))

(define (cmakep-write-file! path contents)
  (define port (open-output-file path #:exists 'truncate))
  (write-string contents port)
  (close-output-port port))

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
(define (cmakep-create-project! base-dir name type)
  (define kind (cmakep-normalize-type type))
  (cond
    [(not (cmakep-valid-name? name))
     (error! (string-append "invalid project name: " (to-string name)))]
    [(not kind)
     (error! (string-append "unknown project type: " (to-string type)
                            " (expected executable or library)"))]
    [else
     (define project-dir (cmakep-join base-dir name))
     (define cmake-file (cmakep-join project-dir "CMakeLists.txt"))
     (when (path-exists? cmake-file)
       (error! (string-append "CMakeLists.txt already exists in " project-dir)))

     (create-directory! project-dir)
     (create-directory! (cmakep-join project-dir "src"))
     (create-directory! (cmakep-join project-dir "dep"))
     (create-directory! (cmakep-join project-dir "assets"))
     (create-directory! (cmakep-join project-dir "build"))

     (cmakep-write-file! cmake-file (cmakep-cmake-lists name kind))

     (if (equal? kind 'executable)
         (cmakep-write-file! (cmakep-join project-dir "src/main.cpp")
                             (cmakep-main-source name))
         (begin
           (cmakep-write-file! (cmakep-join project-dir (string-append "src/" name ".hpp"))
                               (cmakep-library-header name))
           (cmakep-write-file! (cmakep-join project-dir (string-append "src/" name ".cpp"))
                               (cmakep-library-source name))))

     project-dir]))
