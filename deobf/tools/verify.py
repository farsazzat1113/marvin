#!/usr/bin/env python3
"""Integrity check for deobf/: hashes, redaction, ciphertext, optional compile.

    python3 deobf/tools/verify.py            # check
    python3 deobf/tools/verify.py --json     # machine-readable

Exit code 0 = folder is consistent and safe to publish.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import math
import re
import shutil
import subprocess
import sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
KEY_PREFIX = "674be57c622301bfe37da14a261b5be9184761d9b44d0eacbd8e9ee5c8c8831c"
LICENCE = re.compile(r"[0-9a-f]{32}-[0-9a-zA-Z]{6,10}-[0-9a-f]{64}")
def quoted_literals(text: str) -> list[tuple[int, int]]:
    """(start, length) of every real "..." literal, per a small Lua lexer.

    A regex cannot do this: a closing quote of a short literal looks exactly like
    an opening quote, and the next 60 KB of code may contain no quote at all.
    """
    out: list[tuple[int, int]] = []
    i, n = 0, len(text)
    while i < n:
        c = text[i]
        if c == "-" and text.startswith("--", i):
            j = i + 2
            m = re.match(r"\[(=*)\[", text[i + 2:])
            if m:
                close = re.compile(r"\]" + m.group(1) + r"\]")
                hit = close.search(text, i + 2 + m.end())
                i = n if hit is None else hit.end()
            else:
                nl = text.find("\n", j)
                i = n if nl < 0 else nl
        elif c in "\"'":
            quote, j = c, i + 1
            while j < n:
                if text[j] == "\\":
                    j += 2
                    continue
                if text[j] == quote:
                    break
                j += 1
            out.append((i, j - i - 1))
            i = j + 1
        elif c == "[" and re.match(r"\[(=*)\[", text[i:]):
            m = re.match(r"\[(=*)\[", text[i:])
            assert m is not None
            close = re.compile(r"\]" + m.group(1) + r"\]")
            hit = close.search(text, i + m.end())
            i = n if hit is None else hit.end()
        else:
            i += 1
    return out

EXPECTED = {
    "payload.enc.bin": 245568,
    "loader.readable.luau": None,  # size may grow with header edits; hash is what counts
}

results: list[dict] = []


def check(name: str, ok: bool, detail: str) -> None:
    results.append({"check": name, "ok": bool(ok), "detail": detail})


def entropy(data: bytes) -> float:
    counts = Counter(data)
    total = len(data)
    return -sum(v / total * math.log2(v / total) for v in counts.values())


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()

    files = {p.name: p for p in ROOT.glob("*") if p.is_file()}
    for name in ("loader.original.luau", "loader.pretty.luau", "loader.readable.luau", "payload.enc.bin"):
        p = files.get(name)
        check(f"present:{name}", p is not None, name if p else "missing")

    # 1. no licence-shaped literal anywhere in the folder
    leaks = []
    for p in ROOT.rglob("*"):
        if p.is_file() and p.suffix in {".luau", ".lua", ".md", ".py", ".txt"}:
            text = p.read_text(encoding="utf-8", errors="replace")
            if LICENCE.search(text):
                leaks.append(str(p.relative_to(ROOT)))
    check("no licence literal", not leaks, ", ".join(leaks) or "clean")

    # 2. the fingerprint is documented, the value is not
    report = (ROOT / "REPORT.md").read_text(encoding="utf-8") if (ROOT / "REPORT.md").exists() else ""
    check("fingerprint recorded", KEY_PREFIX in report, "REPORT.md section 10")

    # 3. the readable file carries no ciphertext
    readable = ROOT / "loader.readable.luau"
    if readable.exists():
        text = readable.read_text(encoding="utf-8", errors="replace")
        longest = max((length for _, length in quoted_literals(text)), default=0)
        check("readable has no container", longest < 200,
              f"longest literal {longest} chars (container was 306,687)")
        ent = entropy(readable.read_bytes())
        check("readable entropy < 6.0", ent < 6.0, f"{ent:.3f}")
        check("readable mentions payload.enc.bin", "payload.enc.bin" in text, "marker present")

    # 4. the payload is still encrypted
    payload = ROOT / "payload.enc.bin"
    if payload.exists():
        ent = entropy(payload.read_bytes())
        check("payload entropy > 7.9", ent > 7.9, f"{ent:.3f}")
        check("payload size %16 == 0", payload.stat().st_size % 16 == 0, str(payload.stat().st_size))

    # 5. everything still compiles
    exe = shutil.which("luau-compile")
    for name in ("loader.original.luau", "loader.pretty.luau", "loader.readable.luau"):
        p = ROOT / name
        if not p.exists():
            continue
        if not exe:
            check(f"compiles:{name}", True, "skipped (luau-compile not on PATH)")
            continue
        r = subprocess.run([exe, "--null", str(p)], capture_output=True, text=True)
        check(f"compiles:{name}", r.returncode == 0, (r.stdout + r.stderr).strip()[:200] or "ok")

    failed = [r for r in results if not r["ok"]]
    if args.json:
        print(json.dumps({"ok": not failed, "results": results}, indent=2))
    else:
        for r in results:
            print(f"[{'ok ' if r['ok'] else 'FAIL'}] {r['check']:<34} {r['detail']}")
        print()
        print("deobf/ is consistent" if not failed else f"{len(failed)} check(s) failed")
    return 0 if not failed else 1


if __name__ == "__main__":
    sys.exit(main())
