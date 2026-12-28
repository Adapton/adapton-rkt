#lang racket/base
(require "../main.rkt" racket/match rackunit json)
(module+ replay
  (define scripts
    (hash-ref (call-with-input-file (getenv "STANDING_PLAN") read-json)
              'scripts))

  (define (run steps auto? mode)
    (call-with-adapton
     (lambda ()
       (define branch (cell "branch" #t))
       (define x (cell "left-input" 2))
       (define y (cell "right-input" 2))
       (define pick (thunk "pick-input" (lambda () (get (if (get branch) x y)))))
       (define left (thunk "left-root" (lambda () (+ (force pick) 1))))
       (define right (thunk "right-root" (lambda () (* (force pick) 2))))
       (define roots (hash "left-root" left "right-root" right))
       (define groups (hash "g" (make-standing-group) "h" (make-standing-group)))
       (define handles (make-hash))
       (for/list ([step (in-list steps)])
         (define demands (hash-ref step 'demands))
         (define command (hash-ref step 'command))
         (define (deliver)
           (match command
             [(list "put" name v) (put! (cell-at name) v)]
             [_ #:when (not auto?)
                (for ([d (in-list demands)])
                  (check-equal? (force (hash-ref roots (car d))) (cadr d)))]
             [(list "observe" g h r)
              (hash-set! handles h (observe! (hash-ref groups g) (hash-ref roots r)))]
             [(list "stabilize" g) (stabilize! (hash-ref groups g))]
             [(list "release" h) (release! (hash-ref handles h))]
             [(list "value" h)
              (define (read) (observer-value (hash-ref handles h)))
              (if (equal? "released" (hash-ref step 'error))
                  (check-exn #rx"released observer" read)
                  (check-equal? (read) (cadar demands)))]
             [(list "force" r) (check-equal? (force (hash-ref roots r)) (cadar demands))]))
         (if (and (eq? mode 'span) (equal? (car command) "stabilize"))
             (timed (cadr command) deliver)
             (deliver))
         (when (and (eq? mode 'capture) (pair? demands))
           (checkpoint! (hash-ref roots (car (car (reverse demands))))))
         (list (counts-v8) (history))))
     #:history? #t))

  (for* ([script (in-list scripts)] [mode '(plain capture span)])
    (define steps (hash-ref script 'steps))
    (check-equal? (length steps) 36)
    (for ([actual (in-list (run steps #t mode))]
          [expected (in-list (run steps #f mode))]
          [i (in-naturals)])
      (check-equal? actual expected (format "~a boundary ~a" mode i))))

  ;; A failed batch stops before the next root. Leave that session immediately.
  (for ([op '(observe read stabilize)])
    (define later 0)
    (check-exn
     #rx"first failure"
     (lambda ()
       (call-with-adapton
        (lambda ()
          (define group (make-standing-group))
          (define bad (cell "bad" (eq? op 'observe)))
          (define a (thunk "a" (lambda () (when (get bad) (error "first failure")) 1)))
          (define b (thunk "b" (lambda () (when (get bad) (set! later 1)) 2)))
          (define handle (observe! group a))
          (observe! group b)
          (put! bad #t)
          (if (eq? op 'read) (observer-value handle) (stabilize! group))))))
    (check-equal? later 0)
    (call-with-adapton
     (lambda ()
       (define g (make-standing-group))
       (check-equal? (observer-value (observe! g (thunk "a" (lambda () 7)))) 7)))))
