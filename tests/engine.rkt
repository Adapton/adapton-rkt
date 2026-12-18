#lang racket/base
(require rackunit adapton)
(module+ test
  (for ([log? '(#f #t)])
    (call-with-adapton
     (lambda ()
       (define x (cell 'x '(2 . a)))
       (define checks 0)
       (define renders 0)
       (define odd
         (thunk 'odd (lambda ()
                       (set! checks (add1 checks))
                       (odd? (get-at x car "first")))))
       (define view
         (thunk 'view (lambda ()
                        (set! renders (add1 renders))
                        (if (force odd) 'odd 'even))))
       (check-equal? (force view) 'even)
       (put! x '(2 . b))
       (check-equal? (force view) 'even)
       (check-equal? checks 1)
       (put! x '(4 . b))
       (check-false (force odd))
       (check-equal? (force view) 'even)
       (check-equal? checks 2)
       (check-equal? renders 1)
       (put! x '(5 . b))
       (check-equal? (force view) 'odd)
       (check-equal? renders 2)
       (check-equal? (pair? (hash-ref (history) 'events)) log?)
       (define y (within-space 'nested (cell 'x 7)))
       (check-equal? (get y) 7)
       (check-equal? (get x) '(5 . b)))
     #:history? log?))
  (check-exn #rx"cyclic demand"
             (lambda ()
               (call-with-adapton
                (lambda ()
                  (define t (thunk 'cycle (lambda () (force t))))
                  (force t))))))

(module+ test
  (for ([log? '(#f #t)])
    (call-with-adapton
     (lambda ()
       (define c (cell 'x 10))
       (check-exn #rx"switch between cell and thunk" (lambda () (thunk 'x values 10)))
       (check-equal? (get c) 10)
       (define t (thunk 't values 42))
       (check-exn #rx"switch between cell and thunk" (lambda () (put! (cell-at 't) 11)))
       (check-equal? (force t) 42))
     #:history? log?)
    (check-exn #rx"replace active thunk"
               (lambda ()
                 (call-with-adapton
                  (lambda ()
                    (force (thunk 'self (lambda () (thunk 'self values 1)))))
                  #:history? log?)))))

(module+ test
  (require (submod adapton diagnostics))
  (test-case "a quiet sibling retains only its current reader"
    (call-with-adapton
     (lambda ()
       (define x (cell 'x 0))
       (define y (cell 'y 0))
       (define total (thunk 'sum (lambda () (+ (get x) (get y)))))
       (define root (thunk 'root (lambda () (force total))))
       (check-equal? (force root) 0)
       (for ([i (in-range 1 101)])
         (put! x (modulo i 2))
         (check-equal? (force root) (modulo i 2))
         (check-equal? (reader-count) 3))
       (put! y 7)
       (check-equal? (force root) 7)))))
