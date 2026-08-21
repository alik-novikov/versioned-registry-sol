# Storage layout and gas notes

Each key owns a dynamic array of `Version` structs. Appending is cheap because the
array only grows; nothing is ever deleted or overwritten.

## Slot layout

- `admin` — immutable, baked into bytecode, no storage slot.
- `frozen` — slot 0, a single byte that the compiler packs with nothing else.
- `_keyCount` — slot 1, incremented only on the first write for a key.
- `_history` — slot 2, mapping root; each entry points at a separate array.

A `Version` occupies three slots per entry: the string header and payload plus the
packed `author`/`storedAt` pair. Values shorter than 32 bytes keep the payload in
the header slot.

## Cost sketch

| Operation | Rough gas | Notes |
| --- | --- | --- |
| `put` first version | 90k | array creation plus key counter |
| `put` later version | 45k | append into an existing array |
| `putMany` (5 entries) | 4.3x single | shared transaction overhead |
| `get` | free off-chain | view call, no state change |
| `freeze` | 21k | single boolean flip |

## Design constraints

- No deletion path, so historical reads never change meaning.
- Version numbers are 1-based and contiguous; gaps are impossible by construction.
- The freeze flag is an operational stop, not a security boundary: an admin can
  always unfreeze, so treat it as a coordination tool between deployments.
- Strings are stored verbatim; hashing large payloads is left to the caller.
