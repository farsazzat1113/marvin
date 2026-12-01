#!/usr/bin/env python3
"""Decode a MARVIN/UNKNOWN "self-writing" stub into the script it loads.

The deployed stub (e.g. `FINDER@SCRIPT/UNKNOWN.lua`, 13 MB) is a single line that
decodes six strings with

    byte[i] = (raw[i] - offset - (i+1) * step) % 256

then does `writefile(<name>, <payload>)` and `loadstring(<payload>)()`.

This tool performs only the arithmetic -- it never executes the decoded code.
It prints the decoded table (index, size, offset, step, first bytes) and can
write the payload to a file.

    python3 dev/tools/unpack_stub.py path/to/stub.lua --out /tmp/payload.lua
"""

from __future__ import annotations

import argparse
import hashlib
import re
import sys
from pathlib import Path

ENTRY = re.compile(r'\{"((?:\\\d{3})+)"\s*,\s*(\d+)\s*,\s*(\d+)\}')


def unescape(text: str) -> bytes:
    """Lua decimal escapes ('\\110\\157...') -> bytes."""
    return bytes(int(text[i + 1:i + 4]) for i in range(0, len(text), 4))


def decode(escaped: str, offset: int, step: int) -> bytes:
    raw = unescape(escaped)
    return bytes((b - offset - (i + 1) * step) % 256 for i, b in enumerate(raw))


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("stub", help="the packed .lua file")
    ap.add_argument("--out", help="write decoded string #1 (the payload) here")
    ap.add_argument("--index", type=int, default=1, help="which decoded string to write (default 1)")
    args = ap.parse_args()

    source = Path(args.stub).read_text(encoding="utf-8", errors="replace")
    entries = [(m.group(1), int(m.group(2)), int(m.group(3))) for m in ENTRY.finditer(source)]
    if not entries:
        print("no embedded byte tables found -- is this the right file?", file=sys.stderr)
        return 2

    decoded: list[bytes] = []
    for index, (escaped, offset, step) in enumerate(entries, 1):
        data = decode(escaped, offset, step)
        decoded.append(data)
        preview = data[:60]
        try:
            shown = preview.decode("utf-8")
        except UnicodeDecodeError:
            shown = repr(preview)
        print(f"[{index}] {len(data):>9} bytes  offset={offset:<4} step={step:<4} sha256={hashlib.sha256(data).hexdigest()[:16]}")
        print(f"     head: {shown!r}")

    payload = decoded[args.index - 1]
    print(f"\npayload: {len(payload)} bytes  sha256={hashlib.sha256(payload).hexdigest()}")
    if args.out:
        Path(args.out).write_bytes(payload)
        print(f"written to {args.out}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
