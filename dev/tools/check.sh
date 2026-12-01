#!/usr/bin/env bash
# dev/tools/check.sh -- static checks + unit tests for the dev tree.
#
#   PATH=/tmp/luau:$PATH dev/tools/check.sh
#
# Requires luau, luau-analyze and luau-compile on PATH (or set LUAU,
# LUAU_ANALYZE, LUAU_COMPILE). Exits non-zero on the first failure.
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT" || exit 1

LUAU="${LUAU:-luau}"
LUAU_ANALYZE="${LUAU_ANALYZE:-luau-analyze}"
LUAU_COMPILE="${LUAU_COMPILE:-luau-compile}"

files=$(find dev -name '*.luau' | sort)
# deploy fragments run inside the payload with modules inlined, so they are
# syntax-checked only (their globals are the executor's, not ours)
fragments=$(find dev/deploy -name '*.lua' 2>/dev/null | sort)
status=0

echo "== 1/5 analyzer =="
out=$("$LUAU_ANALYZE" $files 2>&1)
if [ -n "$out" ]; then
    echo "$out"
    echo "analyzer findings: $(echo "$out" | wc -l)"
    status=1
else
    echo "clean ($(echo "$files" | wc -l) files)"
fi

echo
echo "== 2/5 compile =="
for f in $files $fragments; do
    if ! "$LUAU_COMPILE" --null "$f" >/dev/null 2>/tmp/luau-compile.err; then
        echo "compile failure: $f"
        cat /tmp/luau-compile.err
        status=1
    fi
done
[ "$status" -eq 0 ] && echo "clean"

echo
echo "== 3/5 boundary rule =="
# core/ and net/ are engine-agnostic: no Roblox/executor globals, no wall clock,
# no scheduler. Comments and strings are ignored by the checker.
if ! python3 dev/tools/boundary.py dev/src/marvin/core/*.luau dev/src/marvin/net/*.luau; then
    echo "boundary violation: core/net must stay pure"
    status=1
else
    echo "clean"
fi

echo
echo "== 4/5 secrets scan =="
# A Codium build key is 32hex-8alnum-64hex; a long __zo assignment is the same thing.
leaks=$(git grep -nIE '[0-9a-f]{32}-[0-9a-zA-Z]{6,10}-[0-9a-f]{64}|__zo\s*=\s*"[0-9a-f]{20,}' -- . 2>/dev/null || true)
if [ -n "$leaks" ]; then
    echo "$leaks"
    echo "licence-shaped literal in the tree -- redact it before committing"
    status=1
else
    echo "clean"
fi

echo
echo "== 5/5 unit tests =="
if ! "$LUAU" dev/tests/run.luau; then
    status=1
fi

echo
if [ "$status" -eq 0 ]; then
    echo "ALL CHECKS PASSED"
else
    echo "CHECKS FAILED"
fi
exit "$status"
