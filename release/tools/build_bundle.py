#!/usr/bin/env python3
"""Bundle the MARVIN first-party client into one standalone Lua file.

Why this exists: the packaged release (MarvinFinderRelease-v2.rbxlx) is a
Roblox Studio place file with a module tree under ReplicatedStorage. That is
the right install for the place owner, but it cannot be run as a plain Lua
script. This tool compiles the SAME, unmodified `release/src` client sources
into a single self-contained Lua file with an internal module registry, so
the client can also be executed directly (e.g. via loadstring in Studio's
command bar) with zero external dependencies and zero network egress of its
own.

Guarantees preserved from the source tree:
  * built ONLY from release/src -- UNKNOWN.lua and the deobfuscation archives
    are never read by this tool;
  * no HTTP, no key system, no external loader inside the bundle;
  * server-only modules (ServerBridge, SharedService, MemoryStoreDirectory,
    OwnerConfig, TeleportAdapter, server entry) are EXCLUDED -- a standalone
    script cannot run server code, and the build fails loudly if the client
    closure ever reaches one;
  * the client degrades exactly as designed: with no first-party server
    install in the place it runs local-only (no feed, no joins, consent off).

Outputs:
  package/MarvinFinder.lua         -- the standalone script (entry runs on load)
  package/MarvinFinder.modules.luau -- registry-only variant returning the
                                       require() function, used by
                                       tests/bundle.spec.luau to prove the
                                       bundled modules behave identically to
                                       the source modules.

Usage: python3 tools/build_bundle.py
"""
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # release/
SRC = os.path.join(ROOT, "src")
ENTRY = os.path.join(SRC, "client", "init.client.luau")
OUT = os.path.join(ROOT, "package", "MarvinFinder.lua")
MODULES_OUT = os.path.join(ROOT, "package", "MarvinFinder.modules.luau")

DUAL = re.compile(
    r'require\(\s*if\s+[\w.]+\s+then\s+[\w.]+\s+else\s+"([^"]+)"\s*\)')
NAMED = re.compile(r'require\(\s*(Marvin\.[\w.]+)\s*\)')
ANY_REQUIRE = re.compile(r'(?<![\w_])require\(')

# Server-side modules must never be reachable from the client bundle.
SERVER_ONLY = {
    "Marvin.product.ServerBridge",
    "Marvin.product.SharedService",
    "Marvin.adapters.Roblox.MemoryStoreDirectory",
    "Marvin.adapters.Roblox.OwnerConfig",
    "Marvin.adapters.Roblox.TeleportAdapter",
    "server.init.server",
}

# Entry-script adaptations for standalone execution (exact source text; the
# build fails rather than guessing if these drift).
ENTRY_MARVIN_LOOKUP = (
    'local Marvin = ReplicatedStorage:WaitForChild("Marvin", 10)\n'
    "if not Marvin then return end"
)
ENTRY_MARVIN_STANDALONE = (
    "-- Standalone bundle: modules are embedded below, so there is nothing to\n"
    "-- wait for in ReplicatedStorage. If this place ALSO has the first-party\n"
    '-- install, its server feed is used; otherwise the finder runs local-only.\n'
    'local installed = ReplicatedStorage:FindFirstChild("Marvin")'
)
ENTRY_REMOTE_LOOKUP = 'local remote = Marvin:WaitForChild("MarvinRemote", 15)'
ENTRY_REMOTE_STANDALONE = (
    "-- Absent on private/reserved servers, Studio play-tests, and places\n"
    "-- without the owner install: stay local-only (no feed, no joins).\n"
    'local remote = installed and installed:WaitForChild("MarvinRemote", 15) or nil'
)


def module_id(path):
    rel = os.path.relpath(path, SRC)
    rel = re.sub(r"\.luau$", "", rel)
    return rel.replace(os.sep, ".")


def source_path_for_named(name):
    return os.path.join(SRC, *name.split(".")) + ".luau"


def resolve_cli(base, rel):
    path = os.path.normpath(os.path.join(os.path.dirname(base), rel)) + ".luau"
    if not os.path.isfile(path):
        raise SystemExit("FAIL: unresolved CLI require %r in %s"
                         % (rel, os.path.relpath(base, SRC)))
    return path


def rewrite(path, is_entry):
    """Return (rewritten_source, [dependency_paths_in_appearance_order])."""
    with open(path, "r", encoding="utf-8") as fh:
        src = fh.read()
    deps = []

    def dual_sub(match):
        dep = resolve_cli(path, match.group(1))
        deps.append(dep)
        return '__require("%s")' % module_id(dep)

    def named_sub(match):
        dep = source_path_for_named(match.group(1))
        if not os.path.isfile(dep):
            raise SystemExit("FAIL: unresolved require %r in %s"
                             % (match.group(1), os.path.relpath(path, SRC)))
        deps.append(dep)
        return '__require("%s")' % match.group(1)

    src = DUAL.sub(dual_sub, src)
    src = NAMED.sub(named_sub, src)
    for lineno, line in enumerate(src.split("\n"), start=1):
        if ANY_REQUIRE.search(line):
            raise SystemExit("FAIL: %s:%d has a require this tool cannot map: %s"
                             % (os.path.relpath(path, SRC), lineno, line.strip()))
    if is_entry:
        if ENTRY_MARVIN_LOOKUP not in src:
            raise SystemExit("FAIL: entry ReplicatedStorage lookup drifted; update the adapter")
        src = src.replace(ENTRY_MARVIN_LOOKUP, ENTRY_MARVIN_STANDALONE, 1)
        if ENTRY_REMOTE_LOOKUP not in src:
            raise SystemExit("FAIL: entry remote lookup drifted; update the adapter")
        src = src.replace(ENTRY_REMOTE_LOOKUP, ENTRY_REMOTE_STANDALONE, 1)
    return src, deps


def version_stamp():
    try:
        out = subprocess.run(["git", "rev-parse", "--short", "HEAD"],
                             capture_output=True, text=True, cwd=ROOT, check=True)
        return out.stdout.strip()
    except Exception:
        return "unknown"


HEADER = """--!nocheck
--!nolint
-- NOTE: this file is a GENERATED artifact (built from release/src by
-- tools/build_bundle.py). Type checking and linting are disabled here on
-- purpose: the sources are fully analyzed per-file by check.sh stage 1, and
-- this bundle is verified by compilation, the no-auth audit, and behavioral
-- equivalence tests instead (check.sh stage 11).
-- =====================================================================
-- MARVIN Finder -- standalone client bundle (single file, no dependencies)
--
-- Built by release/tools/build_bundle.py exclusively from the first-party
-- sources in release/src @ {version}. The legacy deobfuscated script
-- (UNKNOWN.lua) and the analysis archives are NOT part of this build.
--
-- What this script does:
--   * Scans instances the EXPERIENCE OWNER tagged "MarvinObservable" (with
--     Marvin* attributes) and shows them in a local panel (F to toggle).
--   * If the place also has the first-party MARVIN server install, it uses
--     its RemoteEvent feed and server-mediated Smart Join.
--   * Without that install it runs fully local-only: no feed, no joins.
--   * In a place whose owner never tagged anything it shows an empty panel.
--     It cannot read other games' data -- nothing is tagged there.
--
-- What this script never does:
--   * No HTTP requests, no loadstring, no external code, no key system,
--     no credentials, no telemetry. Consent defaults off and is never
--     persisted. (Verified by tools/audit_noauth.py and tests/bundle.spec.)
-- =====================================================================
"""

REGISTRY = '''local __M = {}
local __C = {}
local function __require(id)
    local cached = __C[id]
    if cached ~= nil then return cached end
    local factory = __M[id]
    assert(factory, "MarvinFinder bundle: missing module " .. tostring(id))
    local result = factory()
    assert(result ~= nil, "MarvinFinder bundle: module returned no value: " .. tostring(id))
    __C[id] = result
    return result
end

'''


def main():
    # Breadth-first dependency closure from the client entry, in first-
    # appearance order: deterministic output for identical sources.
    rewritten = {}
    order = []
    queue = [ENTRY]
    entry_src = None
    while queue:
        path = queue.pop(0)
        if path in rewritten:
            continue
        is_entry = path == ENTRY
        src, deps = rewrite(path, is_entry)
        rewritten[path] = src
        if is_entry:
            entry_src = src
        else:
            mid = module_id(path)
            if mid in SERVER_ONLY:
                raise SystemExit("FAIL: client closure reached server-only module %s" % mid)
            order.append(path)
        for dep in deps:
            if dep not in rewritten:
                queue.append(dep)

    header = HEADER.replace("{version}", version_stamp())
    registry = [REGISTRY]
    for path in order:
        registry.append('__M["%s"] = function()\n%s\nend\n' % (module_id(path), rewritten[path]))
    registry_src = "".join(registry)

    bundle = header + registry_src + "\n-- ============================ client entry ============================\n" + entry_src
    # The modules variant exposes the sorted module-id list so tests can
    # verify the exact registry contents without loading Roblox-bound modules.
    modules = (header + registry_src + "\n"
               + "local __ids = {}\n"
               + "for id in pairs(__M) do table.insert(__ids, id) end\n"
               + "table.sort(__ids)\n"
               + "return setmetatable({ ids = __ids }, { __call = function(_, id) return __require(id) end })\n")

    with open(OUT, "w", encoding="utf-8") as fh:
        fh.write(bundle)
    with open(MODULES_OUT, "w", encoding="utf-8") as fh:
        fh.write(modules)

    # Build-time assertions: every registry reference resolves; nothing
    # server-only slipped in; counts are reported for the build log.
    declared = set(re.findall(r'__M\["([^"]+)"\]', registry_src))
    referenced = set(re.findall(r'__require\("([^"]+)"\)', bundle))
    missing = referenced - declared
    if missing:
        raise SystemExit("FAIL: bundle references unregistered modules: %s" % sorted(missing))
    leaked = declared & SERVER_ONLY
    if leaked:
        raise SystemExit("FAIL: server-only modules in bundle: %s" % sorted(leaked))
    body = registry_src + entry_src
    for banned in ("HttpGet", "HttpPost", "loadstring", "Linkvertise", "keys.json"):
        if banned in body:
            raise SystemExit("FAIL: banned token %r present in bundled code" % banned)

    import hashlib
    digest = hashlib.sha256(bundle.encode("utf-8")).hexdigest()
    print("wrote %s" % os.path.relpath(OUT, ROOT))
    print("modules bundled: %d (+ client entry)" % len(order))
    print("bytes: %d" % len(bundle.encode("utf-8")))
    print("sha256: %s" % digest)
    return 0


if __name__ == "__main__":
    sys.exit(main())
