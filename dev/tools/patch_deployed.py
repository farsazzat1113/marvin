#!/usr/bin/env python3
"""Patch the deployed UNKNOWN build's key gate, and optionally repack the stub.

Pipeline (nothing is executed at any point):

    stub (13 MB)  --unpack-->  payload (3.2 MB)  --patch-->  payload'  --repack-->  stub'

The gate block being replaced is the last `do ... end` of the payload, the one
that starts with `local Players = game:GetService('Players')` and POSTs to
unknown-keys.unknownsystem.workers.dev. It is replaced by
dev/deploy/keygate.fragment.lua, with dev/src/marvin/product/keygate.luau
inlined at its `--- @inline` marker so the policy has a single implementation.

Usage:
    # patch a payload directly
    python3 dev/tools/patch_deployed.py --payload /tmp/payload.lua --out /tmp/patched.lua

    # unpack a stub, patch it and repack a drop-in replacement
    python3 dev/tools/patch_deployed.py --stub UNKNOWN_FINDER.lua \
        --out /tmp/patched.lua --repack /tmp/UNKNOWN_patched.lua

Exit code is non-zero if the result does not compile (when luau-compile is on
PATH) or if the repacked stub does not decode back to the patched payload.
"""

from __future__ import annotations

import argparse
import hashlib
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FRAGMENT = ROOT / "dev/deploy/keygate.fragment.lua"
MODULE = ROOT / "dev/src/marvin/product/keygate.luau"
INLINE_MARKER = re.compile(r"^---\s*@inline\s+(\S+)\s*$", re.MULTILINE)
ENTRY = re.compile(r'\{"((?:\\\d{3})+)"\s*,\s*(\d+)\s*,\s*(\d+)\}')
GATE_START = re.compile(r"\ndo\r?\n    local Players = game:GetService\('Players'\)")
GATE_API = "unknown-keys.unknownsystem.workers.dev"


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def inline_module(fragment: str) -> str:
    """Substitute every `--- @inline <path>` marker with that file's body."""

    def replace(match: re.Match) -> str:
        path = ROOT / match.group(1)
        if not path.exists():
            raise SystemExit(f"inline target missing: {path}")
        body = path.read_text(encoding="utf-8")
        lines = [l for l in body.splitlines() if not l.strip().startswith("--!")]
        source = "\n".join(lines)
        source = re.sub(r"^return\s+\w+\s*$", "", source.strip(), flags=re.MULTILINE)
        return source.strip()

    return INLINE_MARKER.sub(replace, fragment)


def read_stub_entries(stub: str):
    return [(m.group(1), int(m.group(2)), int(m.group(3))) for m in ENTRY.finditer(stub)]


def decode_entry(escaped: str, offset: int, step: int) -> bytes:
    raw = bytes(int(escaped[i + 1:i + 4]) for i in range(0, len(escaped), 4))
    return bytes((b - offset - (i + 1) * step) % 256 for i, b in enumerate(raw))


def encode_entry(data: bytes, offset: int, step: int) -> str:
    return "".join("\\%03d" % ((b + offset + (i + 1) * step) % 256) for i, b in enumerate(data))


def replace_gate(payload: str, fragment: str) -> tuple[str, int]:
    matches = list(GATE_START.finditer(payload))
    if not matches:
        raise SystemExit("gate block not found (is this the deployed payload?)")
    start = matches[-1].start() + 1  # keep the newline before `do`
    tail = payload[start:]
    if GATE_API not in tail:
        raise SystemExit("last `do` block does not contain the key API -- refusing to patch")
    if not payload.rstrip().endswith("end"):
        raise SystemExit("payload does not end with the gate block -- refusing to patch")
    trailing = payload[len(payload.rstrip()):]
    patched = payload[:start] + fragment.rstrip() + "\n" + trailing
    return patched, len(matches)


def compile_ok(path: Path) -> bool | None:
    exe = shutil.which("luau-compile")
    if not exe:
        return None
    result = subprocess.run([exe, "--null", str(path)], capture_output=True, text=True)
    if result.returncode != 0:
        print(result.stdout)
        print(result.stderr)
    return result.returncode == 0


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--payload", help="decoded payload (3.2 MB lua)")
    ap.add_argument("--stub", help="packed stub (13 MB lua); unpacked with the same decoder")
    ap.add_argument("--out", help="write the patched payload here")
    ap.add_argument("--repack", help="write a drop-in stub containing the patched payload")
    args = ap.parse_args()

    if bool(args.payload) == bool(args.stub):
        ap.error("pass exactly one of --payload / --stub")

    stub_text = None
    if args.stub:
        stub_text = Path(args.stub).read_text(encoding="utf-8", errors="replace")
        entries = read_stub_entries(stub_text)
        if not entries:
            raise SystemExit("no embedded tables in the stub")
        payload_bytes = decode_entry(*entries[0])
        print(f"unpacked payload: {len(payload_bytes)} bytes sha256={sha(payload_bytes)}")
    else:
        payload_bytes = Path(args.payload).read_bytes()

    payload = payload_bytes.decode("utf-8", errors="surrogateescape")

    fragment = inline_module(FRAGMENT.read_text(encoding="utf-8"))
    if "keygate.new" not in fragment:
        raise SystemExit("fragment did not inline keygate.luau -- check the marker")

    patched, blocks = replace_gate(payload, fragment)
    patched_bytes = patched.encode("utf-8", errors="surrogateescape")
    print(f"gate blocks found: {blocks}")
    print(f"patched payload:   {len(patched_bytes)} bytes sha256={sha(patched_bytes)} "
          f"({len(patched_bytes) - len(payload_bytes):+d} bytes)")

    if args.out:
        Path(args.out).write_bytes(patched_bytes)
        print(f"written: {args.out}")
        status = compile_ok(Path(args.out))
        if status is True:
            print("luau-compile: OK")
        elif status is False:
            print("luau-compile: FAILED")
            return 1
        else:
            print("luau-compile: not on PATH, skipped")

    if args.repack:
        if stub_text is None:
            ap.error("--repack needs --stub (the offsets/steps live in the stub)")
        entries = read_stub_entries(stub_text)
        first = ENTRY.search(stub_text)
        assert first is not None
        new_literal = encode_entry(patched_bytes, int(entries[0][1]), int(entries[0][2]))
        repacked = stub_text[:first.start(1)] + new_literal + stub_text[first.end(1):]
        Path(args.repack).write_text(repacked, encoding="utf-8")
        print(f"repacked stub:     {len(repacked.encode())} bytes -> {args.repack}")

        # round trip: the repacked stub must decode back to the patched payload
        check = decode_entry(*read_stub_entries(repacked)[0])
        ok = sha(check) == sha(patched_bytes)
        print(f"round trip: {'OK' if ok else 'MISMATCH'} sha256={sha(check)}")
        if not ok:
            return 1
        status = compile_ok(Path(args.repack))
        if status is False:
            print("luau-compile on repacked stub: FAILED")
            return 1

    return 0


if __name__ == "__main__":
    sys.exit(main())
