#!/usr/bin/env python3
"""Compile VersionedRegistry.sol and export one JSON artifact per contract."""

import argparse
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SOURCE = "VersionedRegistry.sol"


def resolve_solc(explicit):
    binary = explicit or "solc"
    found = shutil.which(binary)
    if found is None:
        raise SystemExit(f"solc not found: {binary}")
    return found


def run_solc(binary, source):
    cmd = [binary, "--combined-json", "abi,bin", str(source)]
    result = subprocess.run(cmd, cwd=ROOT, capture_output=True, text=True)
    if result.returncode != 0:
        sys.stderr.write(result.stderr)
        raise SystemExit(1)
    return json.loads(result.stdout)


def split_contracts(payload):
    artifacts = {}
    for qualified, body in payload.get("contracts", {}).items():
        contract = qualified.split(":")[-1]
        artifacts[contract] = {
            "contractName": contract,
            "abi": json.loads(body["abi"]),
            "bytecode": "0x" + body["bin"],
        }
    return artifacts


def write_artifacts(artifacts, outdir, check, quiet):
    outdir.mkdir(parents=True, exist_ok=True)
    drift = []
    for contract, artifact in sorted(artifacts.items()):
        target = outdir / f"{contract}.json"
        text = json.dumps(artifact, indent=2, sort_keys=True) + "\n"
        if check:
            if not target.exists() or target.read_text(encoding="utf-8") != text:
                drift.append(target.name)
            continue
        target.write_text(text, encoding="utf-8")
        if not quiet:
            print(f"compiled {contract} -> {target}")
            print(f"abi entries: {len(artifact['abi'])}")
    if drift:
        for name in drift:
            sys.stderr.write(f"artifact drift: {name}\n")
        raise SystemExit(2)


def main(argv=None):
    parser = argparse.ArgumentParser(
        description="Compile the registry contract and export ABI artifacts"
    )
    parser.add_argument("--solc", default="solc", help="compiler binary or path")
    parser.add_argument("--source", default=DEFAULT_SOURCE, help="source file to compile")
    parser.add_argument("--out", default="artifacts", help="artifact output directory")
    parser.add_argument("--check", action="store_true", help="fail when artifacts are stale")
    parser.add_argument("--quiet", action="store_true", help="suppress per-contract logging")
    args = parser.parse_args(argv)

    binary = resolve_solc(args.solc)
    artifacts = split_contracts(run_solc(binary, args.source))
    if not artifacts:
        raise SystemExit("no contracts found in compiler output")
    if not args.quiet and not args.check:
        print(f"solc: {binary}")
    write_artifacts(artifacts, ROOT / args.out, args.check, args.quiet)
    return 0


if __name__ == "__main__":
    sys.exit(main())
