#lang racket/base
(require "../main.rkt" racket/list racket/string racket/match racket/file json)
(define args (current-command-line-arguments))
(define tasks (make-hash))
(define (demand x) (force (hash-ref tasks x)))
(define (read-cell x) (get (cell-at x)))
(define (join a b) (append (demand a) (demand b)))
(define (compute op)
  (match op
    [(list "leaf" x) (read-cell x)]
    [(list "merge" a b) (sort (join a b) <)]
    [(list "range" x lo hi)
     (filter (lambda (n) (and (<= (string->number lo) n) (< n (string->number hi)))) (demand x))]
    [(list "join" a b) (join a b)]
    [(list "end" x) (list (string->number x))]
    [(list "gate" x a b) (if (equal? (read-cell "present") '(1)) (join a b) (list (string->number x)))]
    [(list "publish" x) (define xs (demand x)) (void (cell "published" xs)) xs]
    [(list "first") (list (car (read-cell "published")))]
    [(list "wrap" x) (demand x)]
    [(list "observe" x y) (begin0 (demand x) (demand y))]))
(module+ main
  (call-with-adapton
   (lambda ()
     (for ([line (in-list (file->lines (vector-ref args 0)))])
       (match (string-split line)
         [(list "cell" x vs ...) (cell x (map string->number vs))]
         [(list "task" x op ...) (hash-set! tasks x (thunk x compute op))]
         [(list "demand" x)
          (define xs (demand x))
          (when (equal? (vector-ref args 2) "on") (checkpoint! (hash-ref tasks x)))
          (printf "OUT ~a\nCOUNTS ~a\n" (jsexpr->string xs) (jsexpr->string (counts-v8)))]))
     (call-with-output-file (vector-ref args 1) write-history))
   #:history? #t))
