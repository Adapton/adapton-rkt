#lang racket/base
(require "../main.rkt" racket/string racket/file json)
;; Evaluate straight-line bodies using this graph's native handles.
(define (trial dir)
  (define bodies (make-hash))
  (define chunks (make-hash))
  (define (execute id)
    (define words (hash-ref bodies id))
    (define regs (make-vector (length words)))
    (define rest (cdr words))
    (define (word) (begin0 (car rest) (set! rest (cdr rest))))
    (define (read-reg) (vector-ref regs (string->number (word))))
    (let loop ([i 0])
      (if (null? rest)
          (vector-ref regs (string->number (car words)))
          (let ([v (case (string->symbol (word))
                     [(N) (string->number (word))]
                     [(P) (cons (read-reg) (read-reg))]
                     [(F) (car (read-reg))]
                     [(S) (cdr (read-reg))]
                     [(A) (+ (read-reg) (read-reg))]
                     [(C) (define same (equal? (read-reg) (read-reg)))
                          (define x (read-reg)) (define y (read-reg)) (if same x y)]
                     [(W) (cell (word) (read-reg))]
                     [(R) (cell-at (word))]
                     [(G) (get (read-reg))]
                     [(Q) (force (hash-ref chunks (word)))]
                     [(M) (memo (word) execute (word))]
                     [else (error 'program "invalid instruction")])])
            (vector-set! regs i v)
            (loop (add1 i))))))
  (define (row id)
    (let loop ([x (execute id)])
      (if (equal? x 0) null (cons (car x) (loop (cdr x))))))
  (call-with-output-file (build-path dir "racket.out")
    (lambda (out)
      (for ([line (file->lines (build-path dir "program"))])
        (define w (string-split line))
        (case (string->symbol (car w))
          [(B) (hash-set! bodies (cadr w) (cddr w))]
          [(T) (hash-set! chunks (cadr w) (thunk (cadr w) execute (caddr w)))]
          [(I) (execute (cadr w))]
          [(D) (display "OUT " out) (write-json (apply append (map row (cdr w))) out) (newline out)]
          [else (error 'program "invalid command")]))))
  (call-with-output-file (build-path dir "racket.json") write-history))
(for ([dir (current-command-line-arguments)])
  (call-with-adapton (lambda () (trial dir)) #:history? #t))
