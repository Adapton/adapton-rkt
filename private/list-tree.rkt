#lang racket/base
(require racket/match "../main.rkt" "trees.rkt" "symbol.rkt")
(provide list-experiment)

(define (chunk k x)
  (define s (link-s x))
  (let loop ([rev (list (cons s (link-v x)))] [c (link-next x)])
    (define y (get c))
    (if (and y (not (boundary? k (link-s y))))
        (loop (cons (cons (link-s y) (link-v y)) rev) (link-next y))
        (values (cell (string-append s "-leaf") (leaf s (reverse rev))) c))))
(define (from-list k c left parent nil)
  (define x (get c))
  (cond [(not x) (cons left nil)]
        [(> (level (link-s x)) parent) (cons left c)]
        [else
         (define s (link-s x))
         (define-values (l rest) (chunk k x))
         (define r (memo (string-append s "-rec1") from-list k rest l (level s) nil))
         (define f (cell (string-append s "-binary") (fork s left (car r))))
         (memo (string-append s "-rec2") from-list k (cdr r) f parent nil)]))
(define (input-tree k h)
  (within-space "inputTree"
    (define x (get h))
    (and x (let ([nil (cell "(nilList)" #f)])
             (define-values (l rest) (chunk k x))
             (car (from-list k rest l +inf.0 nil))))))
(define (append-rest x y) (append-stream (force (more-next x)) y))
(define (append-stream x y)
  (if x (more (more-s x) (more-chunk x) (thunk (more-s x) append-rest x y)) y))
(define (reduce t nil sort-k)
  (match t
    [#f #f]
    [(leaf s xs) (if sort-k (memo (call-name "chunkSort" s) sort-leaf s xs nil)
                     (more s xs nil))]
    [(fork s _ _) (memo s reduce-gap t nil sort-k)]))
(define (reduce-gap t nil sort-k)
  (define a (reduce (get (fork-left t)) nil sort-k))
  (define b (reduce (get (fork-right t)) nil sort-k))
  (if sort-k
      (within-space (call-name "cmerge" (fork-s t)) (merge-streams a 0 b 0 sort-k nil))
      (within-space (call-name "append" (fork-s t)) (append-stream a b))))
(define (out-tree tree root nil sort-k)
  (within-space "outputTree"
    (define t (if root (get root) (force tree)))
    (output (and t (reduce (get t) nil sort-k)))))

;; Joining keeps the higher separator, moving the suffix of the deleted
;; chunk to the final leaf on the left.
(define (join l r suffix)
  (define a (get l))
  (define b (get r))
  (cond [(and (leaf? a) (leaf? b))
         (put! l (leaf (leaf-s a) (append (leaf-chunk a) suffix))) l]
        [(and (fork? a) (or (leaf? b) (>= (level (fork-s a)) (level (fork-s b)))))
         (put! l (struct-copy fork a [right (join (fork-right a) r suffix)])) l]
        [else (put! r (struct-copy fork b [left (join l (fork-left b) suffix)])) r]))
(define (first-chunk t)
  (match (get t) [(leaf _ xs) xs] [(fork _ l _) (first-chunk l)]))
(define (edit-tree! root p v)
  (define target (number->string (add1 p)))
  (define remove? (equal? v "remove"))
  (define (replace path sub)
    (match path
      ['() (put! root sub)]
      [(cons (list t (fork s l r) left?) _)
       (put! t (if left? (fork s sub r) (fork s l sub)))]))
  (let loop ([t (get root)] [path null])
    (match (get t)
      [(and node (fork s l r))
       (cond [(and remove? (equal? s target))
              (replace path (join l r (cdr (first-chunk r))))]
             [else (define left? (< (add1 p) (string->number s)))
                   (loop (if left? l r) (cons (list t node left?) path))])]
      [(leaf s xs)
       (cond [(not remove?)
              (put! t (leaf s (for/list ([e xs]) (if (equal? (car e) target) (cons target v) e))))]
             [(not (equal? target s))
              (put! t (leaf s (filter (lambda (e) (not (equal? (car e) target))) xs)))]
             [(pair? (cdr xs))
              (define y (caadr xs))
              (replace path (within-space "inputTree" (cell (string-append y "-leaf") (leaf y (cdr xs)))))]
             [(null? path) (put! root #f)]
             [else (replace (cdr path) (fork-right (cadar path)))])])))
(define (list-experiment ex out)
  (define n (hash-ref ex 'n))
  (define mode (hash-ref ex 'mode))
  (define sort-k (and (member mode '("sort-tree" "sort-list")) (hash-ref ex 'k)))
  (define h (build (random-input n (hash-ref ex 'seed))))
  (define nil (thunk "(nilChunks)" empty-stream))
  (define tree (thunk "InTree" input-tree (hash-ref ex 'k) h))
  (define root
    (timed "inputTree" (lambda ()
                         (define t (force tree))
                         (and (member mode '("tree" "sort-tree")) (cell "treeRoot" t)))))
  (define result (thunk "OutTree" out-tree tree root nil sort-k))
  (define (observe span) (out (read-tree (timed span (lambda () (force result))) peek)))
  (observe "outputTree")
  (define prev (build-vector n sub1))
  (define next (build-vector n add1))
  (define (cursor i) (if (< i 0) h (cell-at (call-name "inputList" (add1 i)))))
  (for ([edit (hash-ref ex 'edits)])
    (match-define (list p v) edit)
    (define a (vector-ref prev p))
    (define b (vector-ref next p))
    (timed "edit"
           (lambda ()
             (cond [root (edit-tree! root p v)]
                   [(equal? v "remove") (put! (cursor a) (get (cursor p)))]
                   [else (put! (cursor a) (link (number->string (add1 p)) v (cursor p)))])))
    (observe "repair")
    (when (equal? v "remove")
      (when (>= a 0) (vector-set! next a b))
      (when (< b n) (vector-set! prev b a)))))
