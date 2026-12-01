;; cmakep.scm
;;
;; Helix command wrapper for the cmakep core.
;;
;; Usage from the editor:
;;
;;   :cmakep <name> <executable|library>
;;   :cmakep <name>              ; prompts for the type
;;   :cmakep                     ; prompts for name and type
;;
;; The project is created in a new folder named <name> inside Helix's current
;; working directory. A fourth argument can override the base directory.

(require "helix/editor.scm")
(require "helix/misc.scm")
(require (prefix-in helix.static. "helix/static.scm"))
(require "cmakep-core.scm")

(provide cmakep)

(define (cmakep-current-dir)
  (helix.static.get-helix-cwd))

(define (cmakep-create! base-dir name type)
  (with-handler
   (lambda (err)
     (set-error! (string-append "cmakep: " (to-string err))))
   (define dir (cmakep-create-project! base-dir name type))
   (set-status! (string-append "cmakep: created " dir))))

(define (cmakep-ask-type base-dir name)
  ;; The prompt callback runs while the prompt component is being popped, so
  ;; schedule the next prompt for after the current one has finished.
  (enqueue-thread-local-callback
   (lambda ()
     (push-component!
      (prompt "Project type (executable/library): "
              (lambda (answer)
                (define type (trim answer))
                (if (equal? type "")
                    (set-error! "cmakep: project type is required")
                    (cmakep-create! base-dir name type))))))))

(define (cmakep-ask-name base-dir)
  (push-component!
   (prompt "Project name: "
           (lambda (answer)
             (define name (trim answer))
             (if (equal? name "")
                 (set-error! "cmakep: project name is required")
                 (cmakep-ask-type base-dir name))))))

;;@doc
;; Initialize a CMake project. Creates a folder named <name> containing
;; CMakeLists.txt plus build/, src/, dep/ and assets/ directories.
;;
;;   :cmakep <name> <executable|library>
;;   :cmakep <name>
;;   :cmakep
(define cmakep
  (case-lambda
    [() (cmakep-ask-name (cmakep-current-dir))]
    [(name) (cmakep-ask-type (cmakep-current-dir) (trim name))]
    [(name type) (cmakep-create! (cmakep-current-dir) (trim name) (trim type))]
    [(name type base-dir) (cmakep-create! base-dir (trim name) (trim type))]))
