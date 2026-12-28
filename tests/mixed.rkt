#lang racket/base
(require "../main.rkt" "../private/typecheck.rkt" racket/match json rackunit)

(define (run ex commands auto?)
  (call-with-adapton
   (lambda ()
     (type-experiment
      ex void
      (lambda (root diagnostics apply-edit)
        (define panel (thunk "problems" (lambda () (force root) (diagnostics))))
        (define group (make-standing-group))
        (define live #f)
        (define edits (hash-ref ex 'edits))
        (define answers '())
        (define (answer! row) (set! answers (cons row answers)))
        (define rows
          (for/list ([cmd commands])
            (match cmd
              ["observe"
               (set! live (if auto? (observe! group root) (begin (force root) #t)))
               (checkpoint! root)]
              ["release" (when auto? (release! live)) (set! live #f)]
              ["batch"
               (define before (counts-v8))
               (if auto? (stabilize! group) (when live (force root)))
               (if live (checkpoint! root) (check-equal? before (counts-v8)))]
              ["panel" (answer! (force panel)) (checkpoint! panel)]
              ["inspect" (answer! (diagnostics))]
              [(regexp #rx"^edit ") (apply-edit (car edits)) (set! edits (cdr edits))])
            (counts-v8)))
        (list (reverse answers) rows (history)))))
   #:history? #t))

(module+ replay
  (for ([plan (read-json)])
    (match-define (list ex policy commands expected) plan)
    (define actual (run ex commands #t))
    (check-equal? (car actual) expected policy)
    (check-equal? actual (run ex commands #f) policy)))
