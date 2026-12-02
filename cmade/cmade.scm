;; cmade.scm
;;
;; Helix command wrapper for the cmade core.
;;
;; Usage from the editor:
;;
;;   :cmade <name> <executable|library>
;;   :cmade <name>              ; prompts for the type
;;   :cmade                     ; prompts for name and type
;;
;; The project is created in a new folder named <name> inside Helix's current
;; working directory. A fourth argument can override the base directory.

(require "helix/editor.scm")
(require "helix/misc.scm")
(require (prefix-in helix.static. "helix/static.scm"))
(require "cmade-core.scm")

(provide cmade)

(define (cmade-current-dir)
  (helix.static.get-helix-cwd))

(define (cmade-create! base-dir name type)
  (with-handler
   (lambda (err)
     (set-error! (string-append "cmade: " (to-string err))))
   (define dir (cmade-create-project! base-dir name type))
   (set-status! (string-append "cmade: created " dir))))

(define (cmade-ask-type base-dir name)
  ;; The prompt callback runs while the prompt component is being popped, so
  ;; schedule the next prompt for after the current one has finished.
  (enqueue-thread-local-callback
   (lambda ()
     (push-component!
      (prompt "Project type (executable/library): "
              (lambda (answer)
                (define type (trim answer))
                (if (equal? type "")
                    (set-error! "cmade: project type is required")
                    (cmade-create! base-dir name type))))))))

(define (cmade-ask-name base-dir)
  (push-component!
   (prompt "Project name: "
           (lambda (answer)
             (define name (trim answer))
             (if (equal? name "")
                 (set-error! "cmade: project name is required")
                 (cmade-ask-type base-dir name))))))

;;@doc
;; Initialize a CMake project. Creates a folder named <name> containing
;; CMakeLists.txt plus build/, src/, dep/ and assets/ directories.
;;
;;   :cmade <name> <executable|library>
;;   :cmade <name>
;;   :cmade
(define cmade
  (case-lambda
    [() (cmade-ask-name (cmade-current-dir))]
    [(name) (cmade-ask-type (cmade-current-dir) (trim name))]
    [(name type) (cmade-create! (cmade-current-dir) (trim name) (trim type))]
    [(name type base-dir) (cmade-create! base-dir (trim name) (trim type))]))
