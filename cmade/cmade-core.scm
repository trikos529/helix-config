;; cmade-core.scm
;;
;; Pure Steel implementation of the CMake project scaffolding used by the
;; cmade Helix plugin. This module deliberately does not depend on any Helix
;; APIs, so it can be exercised with the `steel` CLI as well.

(require-builtin steel/filesystem)

(provide cmade-valid-name?
         cmade-normalize-type
         cmade-cmake-lists
         cmade-create-project!)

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
