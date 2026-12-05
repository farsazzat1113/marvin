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

files=$(find src tests diagnostics -name '*.luau' -not -path '*/reference/*' | sort)
status=0

echo "== 1/11 analyzer (release) =="
out=$("$LUAU_ANALYZE" $files 2>&1)
if [ -n "$out" ]; then
    echo "$out"
    echo "analyzer findings: $(echo "$out" | wc -l)"
    status=1
else
    echo "clean ($(echo "$files" | wc -l) files)"
fi

echo
echo "== 2/11 compile (release) =="
for f in $files; do
    if ! "$LUAU_COMPILE" --null "$f" >/dev/null 2>/tmp/marvin-release-compile.err; then
        echo "compile failure: $f"
        cat /tmp/marvin-release-compile.err
        status=1
    fi
done
[ "$status" -eq 0 ] && echo "clean"

echo
echo "== 3/11 boundary rule (release core/net) =="
# core/ and net/ stay engine-agnostic: no Roblox/executor globals, no wall
# clock, no scheduler. The checker is the unchanged foundation fixture tool.
if ! python3 reference/foundation/dev/tools/boundary.py src/Marvin/core/*.luau src/Marvin/net/*.luau; then
    echo "boundary violation: core/net must stay pure"
    status=1
else
    echo "clean"
fi

echo
echo "== 4/11 no-auth audit (release src + diagnostics) =="
# The shipped trees must contain no key system, email/password/license
# handling, activation flow, external endpoints, or executor primitives.
if ! python3 tools/audit_noauth.py; then
    echo "no-auth audit failed"
    status=1
fi

echo
echo "== 5/11 release unit tests =="
if ! "$LUAU" tests/run.luau; then
    status=1
fi

echo
echo "== 6/11 reference foundation regression (unchanged fixture) =="
if ! "$LUAU" reference/foundation/dev/tests/run.luau; then
    status=1
fi

echo
echo "== 7/11 original package preserved; updated build matches src =="
# package/MarvinFinderRelease.rbxlx is the frozen v1 artifact: verify its
# recorded hash and never regenerate it. Current sources build to v2.
ORIGINAL_V1_SHA256="38535a59a7d0863242f31be192262f5b7c8781a4153d88b498692f72f9ce7508"
actual="$(sha256sum package/MarvinFinderRelease.rbxlx | awk '{print $1}')"
if [ "$actual" != "$ORIGINAL_V1_SHA256" ]; then
    echo "FAIL: original package/MarvinFinderRelease.rbxlx was modified"
    echo "  expected $ORIGINAL_V1_SHA256"
    echo "  actual   $actual"
    status=1
fi
if ! python3 tools/build_place.py --out MarvinFinderRelease-v2.rbxlx; then
    status=1
elif ! python3 tools/build_place.py --out MarvinFinderRelease-v2.rbxlx --verify; then
    status=1
fi

echo
echo "== 8/11 compatibility model artifact matches src =="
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
echo "== 9/11 diagnostics artifact matches diagnostics src =="
# The opt-in runtime diagnostics overlay: rebuild deterministically,
# byte-compare, and compile every embedded script.
if ! python3 tools/build_diagnostics.py; then
    status=1
elif ! python3 tools/build_diagnostics.py --verify; then
    status=1
elif ! python3 tools/build_diagnostics.py --extract /tmp/marvin-diag-extract >/dev/null; then
    status=1
else
    for f in /tmp/marvin-diag-extract/*.luau; do
        if ! "$LUAU_COMPILE" --null "$f" >/dev/null 2>/tmp/marvin-diag-compile.err; then
            echo "diagnostics compile failure: $f"
            cat /tmp/marvin-diag-compile.err
            status=1
        fi
    done
    [ "$status" -eq 0 ] && echo "clean"
fi

echo
echo "== 10/11 runtime layout verification (packaged trees) =="
# Verify the ACTUAL packaged instance trees: require graph (instance paths +
# CLI fallbacks + entry requires), RemoteEvent lifecycle, startup gates and
# cleanup, and owner/config/permission defaults.
if ! python3 tools/verify_runtime_layout.py package/MarvinFinderRelease-v2.rbxlx \
        package/MarvinFinderCompat.rbxmx package/MarvinDiagnostics.rbxmx; then
    status=1
fi

echo
echo "== 11/11 standalone bundle: build, compile, audit, equivalence =="
# Build the single-file client bundle from release/src, compile it, scan the
# built file with the no-auth audit, and prove the bundled modules behave
# identically to the source modules under the plain Luau CLI.
if ! python3 tools/build_bundle.py; then
    status=1
else
    if ! "$LUAU_COMPILE" --null package/MarvinFinder.lua >/dev/null 2>/tmp/marvin-bundle-compile.err; then
        echo "bundle compile FAILED"
        cat /tmp/marvin-bundle-compile.err
        status=1
    else
        echo "bundle compile clean"
    fi
    if ! python3 tools/audit_noauth.py package/MarvinFinder.lua; then
        status=1
    fi
    if ! "$LUAU" tests/run_bundle.luau; then
        status=1
    fi
fi

echo
if [ "$status" -eq 0 ]; then
    echo "ALL CHECKS PASSED"
else
    echo "CHECKS FAILED"
fi
exit "$status"
