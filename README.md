# adapton-rkt

Named, demand-driven incremental computation for Racket. Install this
checkout with `raco pkg install --auto --name adapton --link "$PWD"`.

```racket
#lang racket/base
(require adapton)
(call-with-adapton
 (lambda ()
   (define x (cell 'input 20))
   (define twice (thunk 'double (lambda (c) (* 2 (get c))) x))
   (displayln (force twice)) ; 40
   (put! x 21)
   (displayln (force twice))) ; 42
 #:history? #t)
```

Each call owns a fresh graph. Use `get` for tracked reads, `get-at` for a
pure projection (for example `(get-at c car "first")`), and `peek` only
for untracked inspection. A projected dependency compares just the part
observed. Forcing a dirty thunk first repairs its trace in order. If a
child produces an equal result, repair can reuse the parent's cache.

`(thunk name f arg ...)` compares the procedure and arguments with
`equal?`. Reuse a stable procedure and pass varying inputs explicitly.
`memo` allocates and forces in one operation. Keep stored values immutable,
use distinct names for different bindings, and reserve parentheses for
names composed by `within-space`. Handles belong to the current graph.
Use single-valued, deterministic bodies. Avoid threads and continuation
re-entry. Discard the graph if an evaluation raises an exception.

With history enabled, `(history)` returns a JSON expression and
`(write-history port)` emits events, node versions and edge snapshots.
`timed` records span boundaries and six operation counts. The engine does
not currently provide graph collection, projected force or wall-clock
profiling. History retains all records until the end of the run.

## Reproduce the consensus checks

```sh
git clone https://github.com/Adapton/adapton-consensus.git ../consensus
git -C ../consensus checkout db1d6eec3a7b597cdb40956d34e5b89cebe279af
raco test tests/engine.rkt
python3 tests/check.py ../consensus
```

Tested with Racket 8.16 and standard v4 at
`db1d6eec3a7b597cdb40956d34e5b89cebe279af`. CI tracks the branch in
`consensus-ref`. The adapter supplies each experiment's inputs to the
Racket driver and selects Racket in the upstream comparison module in
memory. The upstream checker verifies the outputs against fresh computation
and compares the normalized histories, including span counts. The driver
does not read the standard. Append experiment names to select a subset.

The experimental modules cover balanced chunk merge sort, the small
type-checking language with projected hash-trie lookups, and list-tree
conversion with edits to either representation, with and without sorting. Algorithms adapted to
Racket from [adapton-ml](https://github.com/Adapton/adapton-ml),
[adapton-hs](https://github.com/Adapton/adapton-hs) and the
[consensus drivers](https://github.com/Adapton/adapton-consensus).
Apache-2.0, see LICENSE.

## Consensus v4

Version 4 checks five experiments. The two tree-based sorts replace the
original linear-scan merge sort, which remains available for v3. In
`mergesort-tree` and `mergesort-list`, the reduction sorts each leaf
chunk and lazily merges the two streams at each separator. Both modes
apply the same 24 edits. One edits the input tree directly and the other
edits the list that feeds it. The checker compares all 25 outputs per
mode, the full normalized history, span placement and operation counts.

CI follows `consensus-ref`. While that checkout is v3, a second step
checks all five experiments at the pinned v4 revision above.
