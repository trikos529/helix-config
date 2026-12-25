(require "helix/editor.scm")
(require "helix/misc.scm")
(require "cmade.scm")


;;@doc
;; A simple test command to verify Steel integration
(define (hello-steel)
  (set-status! "Steel engine is active!"))

(provide hello-steel
         cmade
         cmade-build
         cmade-build-android
         cmade-execute
         cmade-run
         cmade-link)
