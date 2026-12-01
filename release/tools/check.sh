#!/usr/bin/env bash
# release/tools/check.sh -- static checks + unit tests for the release tree.
# Requires luau, luau-analyze and luau-compile on PATH (or set LUAU,
# LUAU_ANALYZE, LUAU_COMPILE). Exits non-zero on the first failure.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT" || exit 1

LUAU="${LUAU:-luau}"
LUAU_ANALYZE="${LUAU_ANALYZE:-luau-analyze}"
LUAU_COMPILE="${LUAU_COMPILE:-luau-compile}"

files=$(find src tests -name '*.luau' -not -path '*/reference/*' | sort)
status=0

echo "== 1/7 analyzer (release) =="
out=$("$LUAU_ANALYZE" $files 2>&1)
if [ -n "$out" ]; then
    echo "$out"
    echo "analyzer findings: $(echo "$out" | wc -l)"
    status=1
else
    echo "clean ($(echo "$files" | wc -l) files)"
fi

echo
echo "== 2/7 compile (release) =="
for f in $files; do
    if ! "$LUAU_COMPILE" --null "$f" >/dev/null 2>/tmp/marvin-release-compile.err; then
        echo "compile failure: $f"
        cat /tmp/marvin-release-compile.err
        status=1
    fi
done
[ "$status" -eq 0 ] && echo "clean"

echo
echo "== 3/7 boundary rule (release core/net) =="
# core/ and net/ stay engine-agnostic: no Roblox/executor globals, no wall
# clock, no scheduler. The checker is the unchanged foundation fixture tool.
if ! python3 reference/foundation/dev/tools/boundary.py src/Marvin/core/*.luau src/Marvin/net/*.luau; then
    echo "boundary violation: core/net must stay pure"
    status=1
else
    echo "clean"
fi

echo
echo "== 4/7 release unit tests =="
if ! "$LUAU" tests/run.luau; then
    status=1
fi

echo
echo "== 5/7 reference foundation regression (unchanged fixture) =="
if ! "$LUAU" reference/foundation/dev/tests/run.luau; then
    status=1
fi

echo
echo "== 6/7 distribution artifact matches src =="
# Regenerate first: deterministic output, and `dist`-style directories may be
# evicted from sandbox snapshots while the package/ copy stays tracked in git.
if ! python3 tools/build_place.py; then
    status=1
elif ! python3 tools/build_place.py --verify; then
    status=1
fi

echo
echo "== 7/7 compatibility model artifact matches src =="
# The insertable .rbxmx model embeds the same unmodified sources; regenerate
# deterministically, byte-compare, and compile every embedded script.
if ! python3 tools/build_compat.py; then
    status=1
elif ! python3 tools/build_compat.py --verify; then
    status=1
elif ! python3 tools/build_compat.py --extract /tmp/marvin-compat-extract >/dev/null; then
    status=1
else
    for f in /tmp/marvin-compat-extract/*.luau; do
        if ! "$LUAU_COMPILE" --null "$f" >/dev/null 2>/tmp/marvin-compat-compile.err; then
            echo "compat compile failure: $f"
            cat /tmp/marvin-compat-compile.err
            status=1
        fi
    done
    [ "$status" -eq 0 ] && echo "clean"
fi

echo
if [ "$status" -eq 0 ]; then
    echo "ALL CHECKS PASSED"
else
    echo "CHECKS FAILED"
fi
exit "$status"
