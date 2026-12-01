#!/usr/bin/env python3
"""
decode_unknown_obf.py -- statically unwrap UNKNOWN.obfuscated.lua (the "distribution build").

That build is *not* a VM: it is a thin obfuscation wrapper.

    --[[ banner ]]
    return (function(...)
        local _0xlllI, _0x111I, _0xI11I = 205, 133, 52     -- keystream parameters
        local _0x11lI = { "<4945 base64 chunks>" }
        ... standard base64 decode ...
        local _k = (_0xlllI + (i * _0x111I) + ((i % 251) * _0xI11I)) % 256
        _0x1I11[#_0x1I11 + 1] = _char((_byte_value - _k) % 256)
        ...
        return (_0xI111(_payload, "=MARVIN"))(...)          -- loadstring(payload)()
    end)(...)

so the payload is the full Lua source, XOR-ed with a position-dependent keystream and base64-ed.
Everything here is pure static analysis: nothing is executed, no network, no Roblox.

Usage:
    python3 decode_unknown_obf.py UNKNOWN.obfuscated.lua [--out decoded.lua]
    python3 decode_unknown_obf.py UNKNOWN.obfuscated.lua --compare UNKNOWN.lua
"""

import base64
import hashlib
import re
import sys

KEY_A, KEY_B, KEY_C = 205, 133, 52          # _0xlllI, _0x111I, _0xI11I


def extract_b64(src: str) -> str:
    lines = src.split("\n")
    start = next(i for i, l in enumerate(lines) if l.strip().startswith("local _0x11lI = {"))
    end = next(i for i, l in enumerate(lines[start:], start) if l.strip() == "}")
    chunks = []
    for line in lines[start + 1:end]:
        s = line.strip().rstrip(",")
        if s.startswith('"') and s.endswith('"'):
            chunks.append(s[1:-1])
    return "".join(chunks)


def decode(src: str) -> bytes:
    b64 = extract_b64(src)
    raw = base64.b64decode(b64 + "=" * ((4 - len(b64) % 4) % 4))
    out = bytearray(len(raw))
    for i, ch in enumerate(raw):
        k = (KEY_A + i * KEY_B + (i % 251) * KEY_C) % 256
        out[i] = (ch - k) % 256
    return bytes(out)


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    path = sys.argv[1]
    src = open(path, encoding="utf-8", errors="surrogateescape").read()
    data = decode(src)

    print(f"wrapper      : {path} ({len(src)} bytes)")
    print(f"base64 chars : {len(extract_b64(src))}")
    print(f"decoded      : {len(data)} bytes, sha256 {hashlib.sha256(data).hexdigest()}")

    if "--out" in sys.argv:
        out = sys.argv[sys.argv.index("--out") + 1]
        open(out, "wb").write(data)
        print(f"written      : {out}")

    if "--compare" in sys.argv:
        ref_path = sys.argv[sys.argv.index("--compare") + 1]
        ref = open(ref_path, "rb").read()
        print(f"reference    : {ref_path} ({len(ref)} bytes), identical={ref == data}")
        if ref != data:
            a, b = ref.decode("utf-8", "replace"), data.decode("utf-8", "replace")
            # the only known delta is a relocated 3-line declaration block
            block = (
                "    local autoJoinCandidates={}\n"
                "    local autoJoinCandidateIndex=1\n"
                "    local autoJoinRetryRequested=false\n"
            )
            a2, b2 = a.replace(block, "", 1), b.replace(block, "", 1)
            print(f"identical after removing the relocated Smart-Join block: {a2 == b2}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
