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
;;   :cmade-build [project-dir]
;;   :cmade-build-android [project-dir] [--abi ABI[,ABI...]] [--api LEVEL]
;;                        [--release] [--stl STL]
;;   :cmade-execute [args...]
;;   :cmade-link <name> <include-path> <lib-name>
;;   :cmade-link <pkg-config-package>
;;
;; The project is created in a new folder named <name> inside Helix's current
;; working directory. A fourth argument can override the base directory.

(require-builtin steel/filesystem)
(require "helix/editor.scm")
(require "helix/misc.scm")
(require (prefix-in helix. "helix/commands.scm"))
(require (prefix-in helix.static. "helix/static.scm"))
(require "cmade-core.scm")

(provide cmade
         cmade-build
         cmade-build-android
         cmade-execute
         cmade-run
         cmade-link)

(define (cmade-current-dir)
  (helix.static.get-helix-cwd))

(define (cmade-current-file)
  (define path (helix.static.cx->current-file))
  (if (string? path) path #f))

(define (cmade-home)
  (define result (maybe-get-env-var "HOME"))
  (if (Ok? result) (Ok->value result) ""))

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

;;; ---------------------------------------------------------------------------
;;; Build / execute
;;; ---------------------------------------------------------------------------

(define (cmade-resolve-project)
  ;; Prefer the project containing the focused file, then fall back to Helix's
  ;; current working directory.
  (define current-file (cmade-current-file))
  (or (and current-file (cmade-find-project-root current-file))
      (cmade-find-project-root (cmade-current-dir))
      (error! "no CMakeLists.txt found above the current file or Helix's working directory")))

(define (cmade-resolve-project-arg arg)
  (let* ([expanded (cmade-expand-home arg (cmade-home))]
         [absolute (cmade-absolute-path (cmade-current-dir) expanded)])
    (unless (path-exists? absolute)
      (error! (string-append "path does not exist: " absolute)))
    (or (cmade-find-project-root absolute)
        (error! (string-append "no CMakeLists.txt found for " arg)))))

(define (cmade-resolve-build-project args)
  (if (null? args)
      (cmade-resolve-project)
      (if (null? (cdr args))
          (cmade-resolve-project-arg (trim (car args)))
          (error! "usage: :cmade-build [project-dir]"))))

(define (cmade-resolve-android-project project-dir)
  (if project-dir
      (cmade-resolve-project-arg project-dir)
      (cmade-resolve-project)))

;;@doc
;; Configure and build a CMake project. Build output is shown in the shell
;; popup, including compiler errors when the build fails.
;;
;;   :cmade-build                project containing the current file / cwd
;;   :cmade-build <project-dir>  explicit project directory
;;
;; CMake is run with -S <project> -B <project>/build, followed by
;; `cmake --build <project>/build --parallel`.
(define (cmade-build . args)
  (with-handler
   (lambda (err)
     (set-error! (string-append "cmade-build: " (to-string err))))
   (define root (cmade-resolve-build-project args))
   (define command (cmade-build-command root))
   (set-status! (string-append "cmade: building " (file-name root) "..."))
   (helix.run-shell-command command)))

;;@doc
;; Cross-compile the current CMake project for Android with the NDK toolchain.
;;
;;   :cmade-build-android [project-dir] [--abi ABI[,ABI...]] [--api LEVEL]
;;                        [--release] [--stl STL]
;;
;; Defaults to arm64-v8a, android-24 and a Debug build. Each selected ABI is
;; configured and built in <project>/build-android/<abi>. The NDK is found
;; from ANDROID_NDK_HOME, ANDROID_NDK_ROOT, ANDROID_HOME / ANDROID_SDK_ROOT,
;; or common SDK locations under the home directory and /opt, /usr/local.
(define (cmade-build-android . args)
  (with-handler
   (lambda (err)
     (set-error! (string-append "cmade-build-android: " (to-string err))))
   (define parsed (cmade-parse-android-build-args args))
   (define project-dir (list-ref parsed 0))
   (define abis (list-ref parsed 1))
   (define api (list-ref parsed 2))
   (define build-type (list-ref parsed 3))
   (define stl (list-ref parsed 4))
   (define root (cmade-resolve-android-project project-dir))
   (define toolchain
     (or (cmade-find-android-ndk-toolchain (cmade-home))
         (error! (string-append
                  "no Android NDK toolchain found (set ANDROID_NDK_HOME to an "
                  "installed NDK, or install an NDK under ANDROID_HOME/ndk)"))))
   (define command
     (cmade-android-build-command root toolchain abis api build-type stl))
   (set-status! (string-append "cmade: building " (file-name root)
                               " for Android (" (string-join abis ", ") ")..."))
   (helix.run-shell-command command)))

(define (cmade-run-action args)
  (with-handler
   (lambda (err)
     (set-error! (string-append "cmade-execute: " (to-string err))))
   (define root (cmade-resolve-project))
   (define command (cmade-execute-command root args))
   (set-status! (string-append "cmade: running " (file-name root) "..."))
   (helix.run-shell-command command)))

;;@doc
;; Run the executable of the current CMake project from its project root.
;; Extra arguments are passed to the program.
;;
;;   :cmade-execute [args...]
;;
;; The project must already have been built (for example with :cmade-build).
(define (cmade-execute . args)
  (cmade-run-action args))

;; Alias for :cmade-execute.
(define (cmade-run . args)
  (cmade-run-action args))

;;; ---------------------------------------------------------------------------
;;; Dependency links
;;; ---------------------------------------------------------------------------

(define (cmade-document-for-file path)
  (define canonical (canonicalize-path path))
  (let loop ([doc-ids (editor-all-documents)])
    (cond
      [(null? doc-ids) #f]
      [else
       (define doc-id (car doc-ids))
       (define doc-path (editor-document->path doc-id))
       (if (and (string? doc-path)
                (equal? (canonicalize-path doc-path) canonical))
           doc-id
           (loop (cdr doc-ids)))])))

(define (cmade-write-link! cmake-file root name block)
  (define doc-id (cmade-document-for-file cmake-file))
  (when (and doc-id (editor-document-dirty? doc-id))
    (error! "CMakeLists.txt has unsaved changes; save it before :cmade-link"))
  (cmade-apply-link! cmake-file name block)
  (when doc-id
    (editor-document-reload doc-id))
  (set-status! (string-append "cmade: linked " name " in "
                              (file-name root) "/CMakeLists.txt")))

(define cmade-link-usage
  "usage: :cmade-link <name> <include-path> <lib-name>, or :cmade-link <pkg-config-package>")

;;@doc
;; Append or replace a dependency-link block in the project's CMakeLists.txt.
;;
;;   :cmade-link <name> <include-path> <lib-name>
;;   :cmade-link <pkg-config-package>
;;
;; The first form writes target_include_directories() and
;; target_link_libraries() for ${PROJECT_NAME}. The second form checks
;; `pkg-config --exists <name>` and writes find_package(PkgConfig) /
;; pkg_check_modules() linking PkgConfig::<name>. Re-running with the same
;; <name> replaces its existing cmade-link block.
(define (cmade-link . args)
  (with-handler
   (lambda (err)
     (set-error! (string-append "cmade-link: " (to-string err))))
   (define arg-count (length args))
   (define root (cmade-resolve-project))
   (define cmake-file (cmade-join root "CMakeLists.txt"))
   (cond
     [(= arg-count 1)
      (define name (trim (car args)))
      (unless (cmade-valid-link-name? name)
        (error! (string-append
                 "invalid link name: " name
                 " (expected letters, digits, _, -, . or +, not starting with punctuation)")))
      (unless (cmade-pkg-config-exists? name)
        (error! (string-append
                 "no pkg-config package named '" name
                 "' (pass <name> <include-path> <lib-name> to link manually)")))
      (cmade-write-link! cmake-file root name
                         (cmade-pkgconfig-link-block name))]
     [(= arg-count 3)
      (define name (trim (car args)))
      (define include-path (trim (car (cdr args))))
      (define lib-name (trim (car (cddr args))))
      (cmade-write-link! cmake-file root name
                         (cmade-manual-link-block name include-path lib-name))]
     [else
      (error! cmade-link-usage)])))
