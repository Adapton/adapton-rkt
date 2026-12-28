# adapton-rkt

Named, demand-driven incremental computation for Racket. Release v0.2.0
(package version 0.2) supports Adapton standard v9, including Standing Demand.

Install with `raco pkg install --auto adapton-rkt` or update with
`raco pkg update adapton-rkt`. The collection name is `adapton`.
The legacy catalog package `Adapton` shares this collection name.
Install only one of the two in a given scope.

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

## Install from source

Install the collection and load it with `(require adapton)`.

```sh
raco pkg install --auto --name adapton-rkt 'https://github.com/Adapton/adapton-rkt.git#v0.2.0'
```

## Crossover plots

For 32,768 values and 16 edits, the DCG ran 2.67× as fast as repeated sorting for **full output**
(32.35 vs 86.25 ms). Requesting just the first 256 took 5.24 ms.

Each point includes the initial demand and all subsequent edits and demands.
The dashed orange line sorts the whole input from scratch each time.
Solid blue lines use the demanded computation graph (DCG). Lines connect
measured medians. The vertical scale varies by panel.

| 4,096 values | 8,192 values |
|---|---|
| ![4,096 values](bench/4096.svg) | ![8,192 values](bench/8192.svg) |
| **16,384 values** | **32,768 values** |
| ![16,384 values](bench/16384.svg) | ![32,768 values](bench/32768.svg) |

The first three result columns give the earliest **measured edit count**
at which the median DCG time beats a full sort and stays ahead at every
later sample. Zero includes the initial build. A dash means no sustained
crossover through edit 16. The last four columns are total milliseconds at edit 16.

| Values | First 256 | First 10% | All | Sort ms | 256 ms | 10% ms | All ms |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 4,096 | 1 | 1 | 1 | 7.93 | 1.32 | 1.57 | 3.06 |
| 8,192 | 1 | 1 | 1 | 17.69 | 1.83 | 2.37 | 6.22 |
| 16,384 | 1 | 1 | 1 | 51.14 | 4.67 | 5.57 | 20.84 |
| 32,768 | 0 | 1 | 2 | 86.25 | 5.24 | 15.71 | 32.35 |

This [benchmark](bench/) uses a balanced merge tree with 256-value leaves.
It follows the [Rust crossover plots](https://github.com/Adapton/adapton-rs#crossover-plots)
in presentation. The fixed blocks and point replacements differ from report 94
and the shared consensus experiments. Prefix comparisons combine reduced demand
and reuse. Only the full-output comparison asks both strategies for the same result.

<details>
<summary>Method, raw timings and reproduction</summary>

Each leaf sorts its block. Each internal thunk merges up to the requested
prefix length. Each edit replaces one block with a copy whose first value is
a new minimum. This changes every requested prefix. The baseline uses
Racket sort. Both start with prepared blocks and edits.
Timing includes applying edits and retaining each output, excludes input
generation and verification, and uses history off. Every prefix was checked
element for element against the corresponding fresh sort after timing.

For each size, [the runner](bench/run.py) discards one warm-up round and measures
five seeds (11–15), rotating strategy order and shuffling checkpoints.
Each checkpoint starts a fresh graph. Input values follow the Park–Miller
recurrence (multiplier 48271). Edit i, starting at zero, writes −i−1 to
block (11 + 37i) modulo the block count. The 10% demand rounds down.
[Raw nanoseconds](bench/samples.csv) include runtime and GC noise.

Measured on a shared Linux Xeon Platinum 8573C host with Racket CS 8.16.
Use these results for comparisons within this port. Near ties can change
across runs. From the repository root, with Python 3.12 available, run

```sh
python3 bench/run.py racket bench/main.rkt
python3 bench/plot.py
```

The plot script regenerates the SVGs and prints the replacement table rows.
</details>

## Reproduce the consensus checks

CI uses [`consensus-ref`](consensus-ref) to select the [adapton-consensus](https://github.com/Adapton/adapton-consensus) checkout.
Run the shared experiments with that checkout to reproduce the check. The checker compares
outputs with fresh computations and normalized DCG histories with the standard.
Timing and crossover points are measured separately.

This port is a **Secondary** member. Once the Core implementations agree on a change,
Secondary ports can advance independently by updating their reference and rerunning the checks.
See the [adoption process](https://github.com/Adapton/adapton-consensus/blob/main/WORKFLOW.md) and [member status](https://github.com/Adapton/adapton-consensus/blob/main/members.json).

```sh
git clone https://github.com/Adapton/adapton-consensus.git ../consensus
git -C ../consensus checkout "$(cat consensus-ref)"
raco test tests/engine.rkt
python3 tests/check.py ../consensus
```

The adapter supplies each experiment's inputs to the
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

## Measuring repairs and recording checkpoints

In a fresh `call-with-adapton`, use `(counts-v8)` to read the ten
[standard v8 counters](https://github.com/Adapton/adapton-consensus/blob/v8/standard/counts-v8.md).
Use `(reset-counts!)` between windows. For timing alone pass `#:counts? #f`.
History mode (`#:history? #t`) always counts. The existing timed events keep six fields.

In history mode call `(checkpoint! root)` immediately after `(force root)`.
The optional `checkpoints` array in `(history)` compares all stored values
with the last capture for that root. Keep stored values immutable.
Run `python3 tests/v8.py ../consensus` with the standard checked out at v9.

## Standing Demand (v9)

Within one `call-with-adapton`, use `(make-standing-group)` to create an editor group. `(observe! group root)` forces a thunk and returns a distinct handle. After a batch of edits, `(stabilize! group)` forces live registrations in order. `(observer-value handle)` forces immediately, even before stabilization. `(release! handle)` is idempotent. Reading a released handle raises an exception. Ordinary `force` remains available. Abandon the session after a root fails.

[Replay](tests/standing.rkt) compares every command boundary in both [v9 scripts](https://github.com/Adapton/adapton-consensus/tree/v9/experiments/standing) to ordinary demands.
