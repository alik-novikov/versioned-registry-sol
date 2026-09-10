# versioned-registry-sol

An append-only registry contract that keeps every version of every record. Each
`put` bumps a per-key counter, so callers read history with `get(key, version)`
instead of trusting a single mutable slot.

## Quick start

```sh
git clone https://github.com/alik-novikov/versioned-registry-sol
cd versioned-registry-sol
solc --bin --abi VersionedRegistry.sol
python3 tools/compile.py --out artifacts
```

## Command reference

`tools/compile.py` wraps `solc` and writes one JSON artifact per contract.

| Flag | Default | Meaning |
| --- | --- | --- |
| `--solc` | `solc` | Compiler binary name or absolute path |
| `--source` | `VersionedRegistry.sol` | Source file to compile |
| `--out` | `artifacts` | Directory receiving ABI and bytecode |
| `--check` | off | Fail when an existing artifact would change |
| `--quiet` | off | Suppress per-contract progress lines |

Exit codes: `0` success, `1` compiler failure, `2` artifact drift reported by `--check`.

## Sample run

```sh
$ python3 tools/compile.py --out artifacts
solc: /usr/local/bin/solc
compiled VersionedRegistry -> artifacts/VersionedRegistry.json
abi entries: 11
compiled IVersionedRegistry -> artifacts/IVersionedRegistry.json
abi entries: 4
```

Each artifact has the shape below; `bytecode` is empty for interfaces.

```json
{
  "contractName": "VersionedRegistry",
  "abi": [{"type": "function", "name": "put", "stateMutability": "nonpayable"}],
  "bytecode": "0x6080..."
}
```

## Contract API

| Function | Kind | Notes |
| --- | --- | --- |
| `put(bytes32,string)` | write | returns the new version, starting at 1 |
| `putMany(bytes32[],string[])` | write | all-or-nothing batch |
| `get(bytes32,uint256)` | view | reverts on version 0 or past the history |
| `latest(bytes32)` | view | newest value |
| `latestVersion(bytes32)` | view | zero for unknown keys |
| `versionMeta(bytes32,uint256)` | view | author and timestamp |
| `freeze()` / `unfreeze()` | admin | reads stay open while frozen |

## Tests

```sh
python3 tools/compile.py --check
solc --bin --abi VersionedRegistry.sol
```

There is no JS toolchain in this repository. The compile script is the only
verification step, and it exits non-zero as soon as the ABI drifts.
