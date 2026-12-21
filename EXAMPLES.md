# Follow a type error through three edits

Run this small example from the repository root. It uses the same checker as the standard’s `typecheck` experiment with the first three edits. Eight pairs give sixteen definitions. Each `b` uses its corresponding `a` and the preceding `b`, starting with zero.

```sh
racket tests/driver.rkt '{"name":"typecheck","kind":"typecheck","shape":"small","n":8,"k":0,"edits":[[0,"same"],[0,"new"],[0,"orig"]]}' history.json
```

Read the first two entries of each answer. The checker encodes each definition as `100 × type code + error count`. Int has code 0 and Float has code 1.

| Demand | Definition of `a0` | `a0`, `b0` | What changed |
|---|---|---|---|
| Initial | `0` | `0, 0` | Both are integers. |
| Same type | `0 + 1000` | `0, 0` | The expression changed, but its type stayed Int. |
| New type | `1.5` | `100, 1` | Integer addition flags the Float operand. Its result is still Int. |
| Restore | `0` | `0, 0` | The error disappears. |

The driver writes the graph history to `history.json`.

## Read the implementation

Follow `insert` and `find`. Insertion copies one path. Lookup uses `get-at` to observe a branch and then one key in a bucket.

- [Type checker and hash trie](private/typecheck.rkt)
- [Driver](tests/driver.rkt)
- [List trees and merge sort](private/list-tree.rkt)
- [Chunking and trie grid](tests/portable.rkt)
- [QuickHull and mergeSort checkpoint driver](tests/settled.rkt)
- [Agreement runner](tests/check.py)
- [Trees](private/trees.rkt) · [Counter probe](tests/counts.rkt)

The checkpoint driver executes bounded plans. QuickHull removes point 6 and restores it. The sort changes one key and restores it. Check [the settled frames](https://github.com/Adapton/adapton-consensus/blob/v8/standard/settled-v8.md) to see why a new version can still contain an equal value.

The [shared manifest](https://github.com/Adapton/adapton-consensus/blob/v8/experiments.json) also covers two rename workloads and scope changes. The [trie grid](https://github.com/Adapton/adapton-consensus/blob/v8/standard/general-chunking.md) varies the chunk boundaries and the branching layout. [Watch type checking after an edit](https://adapton.github.io/adapton-reports/026/#movie).
