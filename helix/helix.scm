(require "helix/editor.scm")
(require "helix/misc.scm")
(require "cmakep.scm")


;;@doc
;; A simple test command to verify Steel integration
(define (hello-steel)
  (set-status! "Steel engine is active!"))

(provide hello-steel
         cmakep)
