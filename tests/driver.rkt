#lang racket/base
(require json racket/match "../main.rkt" "../private/trees.rkt"
         "../private/list-tree.rkt" "../private/typecheck.rkt")
(module+ main
  (define args (current-command-line-arguments))
  (define ex (string->jsexpr (vector-ref args 0)))
  (define (out row) (display "OUT ") (write-json row) (newline))
  (define experiment
    (match (hash-ref ex 'name)
      ["mergesort" sort-experiment]
      ["typecheck" type-experiment]
      [(or "listtree-tree" "listtree-list" "mergesort-tree" "mergesort-list") list-experiment]))
  (call-with-adapton
   (lambda ()
     (experiment ex out)
     (call-with-output-file (vector-ref args 1) write-history #:exists 'replace))
   #:history? #t))
