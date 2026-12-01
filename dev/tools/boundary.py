#!/usr/bin/env python3
"""Enforce the dependency rule: dev/src/marvin/{core,net} must be engine-agnostic.

Comments and string literals are stripped before matching, so prose about the
production code (which necessarily mentions `request`, `game`, ...) is allowed.
"""
import re
import sys
from pathlib import Path

DENY = [
    (r"\bgame\s*[.:]", "Roblox `game`"),
    (r"\bworkspace\s*[.:]", "Roblox `workspace`"),
    (r"\bInstance\.new\b", "Instance.new"),
    (r"\b(UDim2|Vector3|Color3|CFrame|Enum|TweenInfo)\.", "Roblox datatype"),
    (r"\bTweenService\b", "TweenService"),
    (r"\bHttpService\b", "HttpService"),
    (r"\bgetgenv\s*\(", "getgenv"),
    (r"\b(getrenv|getfenv|setfenv)\s*\(", "sandbox escape"),
    (r"\b(writefile|readfile|isfile|delfile|listfiles|makefolder)\s*\(", "executor filesystem"),
    (r"\b(loadstring|queue_on_teleport|setclipboard)\b", "executor/loader API"),
    (r"\btask\.(wait|spawn|defer)\s*\(", "scheduler (inject a clock instead)"),
    (r"\bos\.(time|clock)\s*\(", "wall clock (inject `now` instead)"),
]


def strip(code: str) -> str:
    """Remove -- comments and '..' / ".." literals, keeping line numbers."""
    out, i, n = [], 0, len(code)
    while i < n:
        c = code[i]
        if c == "-" and code[i:i + 2] == "--":
            j = i
            if code[i:i + 4] == "--[[":
                end = code.find("]]", i + 4)
                j = n if end < 0 else end + 2
            else:
                end = code.find("\n", i)
                j = n if end < 0 else end
            out.append("\n" * code.count("\n", i, j))
            i = j
        elif c in "\"'":
            quote, j = c, i + 1
            while j < n and code[j] != quote:
                j += 2 if code[j] == "\\" else 1
            out.append('""')
            i = j + 1
        else:
            out.append(c)
            i += 1
    return "".join(out)


def main(paths):
    failures = 0
    for path in paths:
        source = Path(path).read_text(encoding="utf-8")
        clean = strip(source)
        for pattern, label in DENY:
            for match in re.finditer(pattern, clean):
                line = clean.count("\n", 0, match.start()) + 1
                print(f"{path}:{line}: {label} -> {match.group(0).strip()!r}")
                failures += 1
    return failures


if __name__ == "__main__":
    sys.exit(1 if main(sys.argv[1:]) else 0)
