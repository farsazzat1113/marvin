#!/usr/bin/env python3
"""Audit the shipped trees (release/src and release/diagnostics) for any
authentication / access-gate / external-egress surface. The release must
contain: no key system, no email/password/license handling, no activation
flow, no external endpoints, no executor primitives. Roblox platform
permissions (consent lease, owner capability flags, server-side rate limits
and validation) are intentionally NOT matched here.

Comments are stripped before matching (prose may mention the removed legacy
behavior); string contents ARE matched (an endpoint or key URL inside a
string is a real finding).

Exit 0 = clean; exit 1 = findings printed as file:line: pattern.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # release/
TREES = (os.path.join(ROOT, "src"), os.path.join(ROOT, "diagnostics"))

PATTERNS = (
    # authentication / access gates
    ("key-gate/key-system", re.compile(r"key[-_ ]?(gate|system|card)", re.I)),
    ("license/activation", re.compile(r"\blicen[cs]e\b|\bactivat(e|ion|or)\b", re.I)),
    ("email", re.compile(r"\be[-]?mail\b", re.I)),
    ("password", re.compile(r"\bpass(word|wd|phrase)\b", re.I)),
    ("login/signup/registration", re.compile(r"\blog[-_ ]?in\b|\bsign[-_ ]?(in|up)\b|\bregistr", re.I)),
    ("hardware id / user token", re.compile(r"\bhwid\b|\bauth(enticate|entication|orization|orize)\b", re.I)),
    ("key monetization", re.compile(r"linkvertise|keys\.json|\bget[-_ ]?key\b|x[-_]key", re.I)),
    # external egress (no endpoints may exist anywhere)
    ("http url", re.compile(r"https?://", re.I)),
    ("Roblox HTTP API", re.compile(r"\bHttpService\b|Http(Get|Post)(Async)?\b|:RequestAsync", 0)),
    # executor primitives
    ("executor/filesystem", re.compile(r"\bloadstring\b|\bgetgenv\b|\bgetrenv\b|\bgetfenv\b|\bsetfenv\b"
                                       r"|\breadfile\b|\bwritefile\b|\bqueue_on_teleport\b|\bsyn\b", re.I)),
)

COMMENT_LINE = re.compile(r"--\[\[.*?\]\]", re.S)   # block comments (no nesting in this tree)
LINE_COMMENT = re.compile(r"--[^\n]*")


def strip_comments(text):
    text = COMMENT_LINE.sub("", text)
    return LINE_COMMENT.sub("", text)


def scan_file(path, findings):
    with open(path, "r", encoding="utf-8") as fh:
        stripped = strip_comments(fh.read())
    for lineno, line in enumerate(stripped.split("\n"), start=1):
        for label, pattern in PATTERNS:
            if pattern.search(line):
                findings.append("%s:%d: %s: %s"
                                % (os.path.relpath(path, ROOT), lineno,
                                   label, line.strip()[:120]))


def main():
    findings = []
    for tree in TREES:
        for dirpath, _, files in os.walk(tree):
            for name in sorted(files):
                if not name.endswith(".luau"):
                    continue
                scan_file(os.path.join(dirpath, name), findings)
    # Extra explicit paths (e.g. the built bundle) regardless of extension.
    for extra in sys.argv[1:]:
        scan_file(extra, findings)
    for finding in findings:
        print(finding)
    if findings:
        print("no-auth audit: %d finding(s)" % len(findings))
        return 1
    print("clean")
    return 0


if __name__ == "__main__":
    sys.exit(main())
