#lang racket/base
(require racket/list racket/match "../main.rkt" "symbol.rkt")
(provide type-experiment)

;; A persistent hash trie. Copy the insertion path into a fresh namespace.
(struct branch (l r) #:transparent)
(define (empty depth [path "/"])
  (cell (call-name "ctx" path)
        (if (zero? depth) (hash)
            (let* ([r (empty (sub1 depth) (string-append path "1"))]
                   [l (empty (sub1 depth) (string-append path "0"))])
              (branch l r)))))
(define (insert root x ty)
  (define h (siphash x))
  (let loop ([c root] [i 0] [path "/"])
    (define n (get c))
    (cell (call-name (string-append "ctx-" x) path)
          (cond [(hash? n) (hash-set n x ty)]
                [(bitwise-bit-set? h i)
                 (branch (branch-l n) (loop (branch-r n) (add1 i) (string-append path "1")))]
                [else (branch (loop (branch-l n) (add1 i) (string-append path "0")) (branch-r n))]))))
(define (find root x depth)
  (define h (siphash x))
  (define bucket
    (for/fold ([c root]) ([i (in-range depth)])
      (if (bitwise-bit-set? h i) (get-at c branch-r "right") (get-at c branch-l "left"))))
  (get-at bucket (lambda (m) (hash-ref m x 3)) (string-append "key " x)))

;; Expression fragment used by the small typecheck experiment.
(define (check root expr depth)
  (define (infer e)
    (match e
      [(? exact-integer?) (cons 0 0)]
      [(? flonum?) (cons 1 0)]
      [(? string?) (define t (find root e depth)) (cons t (if (= t 3) 1 0))]
      [(list '+ a b)
       (define (errors t) (+ (cdr t) (if (member (car t) '(1 2)) 1 0)))
       (cons 0 (+ (errors (infer a)) (errors (infer b))))]))
  (infer expr))
(define (dest x) (cell-at (call-name "defs" (format "def-~a-value" x))))
(define (errors x) (cell-at (call-name "errors" x)))
(define (run-chunk steps depth)
  (for ([step steps])
    (match-define (list x e before) step)
    (define prev (get before))
    (define r (memo (string-append "check-" x) check prev e depth))
    (put! (errors x) (cdr r))
    (put! (dest x) (insert prev x (car r)))))
(define (run-node l t r) (when l (force l)) (force t) (when r (force r)))
(define (tree items)
  (and (pair? items)
       (let* ([pivot (argmax (lambda (p) (level (car p))) items)]
              [left (takef items (lambda (p) (not (eq? pivot p))))]
              [right (cdr (memq pivot items))]
              [l (tree left)] [r (tree right)])
         (thunk (call-name "defs" (string-append (car pivot) "-node")) run-node l (cdr pivot) r))))
(define (type-experiment ex out)
  (define n (hash-ref ex 'n))
  (define k (hash-ref ex 'k))
  (define depth (integer-length (sub1 n)))
  (define init (cell "defs(init)" (empty depth)))
  (define steps
    (for/vector ([j (in-range (* 2 n))])
      (define i (quotient j 2))
      (define a (format "a~a" i))
      (define b (format "b~a" (sub1 i)))
      (if (even? j)
          (list a i (if (zero? i) init (dest b)))
          (list (format "b~a" i) (list '+ a (if (zero? i) 0 b)) (dest a)))))
  (define (sym i) (string-append "def-" (car (vector-ref steps i))))
  (define starts (for/list ([i (in-range (* 2 n))] #:when (or (zero? i) (boundary? k (sym i)))) i))
  (define (make-chunk lo hi)
    (cons (sym lo)
          (thunk (call-name "defs" (string-append (sym lo) "-step"))
                 run-chunk (for/list ([i (in-range lo hi)]) (vector-ref steps i)) depth)))
  (define stops (append (cdr starts) (list (* 2 n))))
  (define root (tree (map make-chunk starts stops)))
  (define final (dest (car (vector-ref steps (sub1 (* 2 n))))))
  (define (observe)
    (force root)
    (get final) ; loop result
    (define ctx (get final)) ; observer
    (out (for/list ([step (in-vector steps)])
           (define x (car step))
           (+ (* 100 (find ctx x depth)) (get (errors x))))))
  (observe)
  (for ([edit (hash-ref ex 'edits)])
    (match-define (list i kind) edit)
    (define j (* 2 i))
    (match-define (list x _ before) (vector-ref steps j))
    (define e (match kind ["new" 1.5] ["same" (list '+ i 1000)] ["orig" i]))
    (vector-set! steps j (list x e before))
    (for ([a starts] [b stops] #:when (and (<= a j) (< j b))) (make-chunk a b))
    (observe)))
