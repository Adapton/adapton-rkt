#lang info
(define collection "adapton")
(define deps '("base"))
(define build-deps '("rackunit-lib"))
(define version "0.1.0")
(define license 'Apache-2.0)
(define pkg-desc "Named incremental computation with explicit demand and execution histories")
(define compile-omit-paths '("bench"))
(define test-omit-paths '("bench"))
