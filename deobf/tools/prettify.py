#!/usr/bin/env python3
"""
prettify.py -- turn a Codium-flattened Lua/Luau blob into a statement-per-line file.

Codium (discord.gg/getcodium) emits the whole VM as ONE line separated by ';' and
with a control-flow-flattened state machine.  Splitting on ';' (outside strings and
comments) is semantically neutral because ';' is an explicit statement terminator in
Lua, and doing it gives real line numbers in stack traces -- that is how the
crashes inside a 450 KB single-line file become locatable.

Usage:
    python3 prettify.py INPUT.luau OUTPUT.luau
"""

import sys


def split_statements(src: str) -> str:
    out = []
    i = 0
    n = len(src)
    quote = None
    while i < n:
        c = src[i]

        if quote:
            out.append(c)
            if c == "\\" and i + 1 < n:
                out.append(src[i + 1])
                i += 2
                continue
            if c == quote:
                quote = None
            i += 1
            continue

        if c in "\"'":
            quote = c
            out.append(c)
            i += 1
            continue

        if src.startswith("--", i):            # line comment
            j = src.find("\n", i)
            if j == -1:
                j = n
            out.append(src[i:j])
            i = j
            continue

        if src.startswith("[[", i):            # long string / long comment
            j = src.find("]]", i)
            j = n if j == -1 else j + 2
            out.append(src[i:j])
            i = j
            continue

        if c == ";":
            out.append(";\n")
            i += 1
            continue

        # keep 'end' on its own line: block boundaries are where the flattening hurts most
        if src.startswith("end", i) and (i + 3 >= n or not (src[i + 3].isalnum() or src[i + 3] == "_")):
            out.append("end\n")
            i += 3
            continue

        out.append(c)
        i += 1

    return "".join(out)


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2
    src = open(sys.argv[1], "r", encoding="utf-8", errors="surrogateescape").read()
    open(sys.argv[2], "w", encoding="utf-8", errors="surrogateescape").write(split_statements(src))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
