# MARVIN — release candidate report (Roblox Studio readiness)

**Date:** 2026-11-30 · **Branch:** `arena/f7db326c-marvin` · **PR:** #11 (open, base `Marvin`, not merged)
**Scope:** final preparation of MARVIN for execution in its intended Roblox
Studio environment, per the release-engineering checklist. All results below
are from tools actually run in this environment; no live Roblox execution is
claimed anywhere.

## 1. Repository & PR audit

- Working tree clean; branch head `dd9ff2b` + this pass (see final commit).
- PR **#11** `arena/f7db326c-marvin` → `Marvin`: **OPEN**, mergeable, 14
  commits. Not merged (no approval given).
- Historical archives (`UNKNOWN.lua` `d0a546c0…`, `analysis/`,
  `chillihub-deobf-export/`) untouched.

## 2. Module & dependency verification

- All **39 requires in the packaged trees resolve** — instance paths
  (`script.Parent…`), entry-point `require(Marvin.…)`, and CLI fallback
  paths — verified against the packaged XML tree itself by the new
  `tools/verify_runtime_layout.py`. No external or missing modules.
- One real latent bug found and fixed: `MemoryStoreDirectory`'s CLI fallback
  require was `../core/feedpages` (resolves to a nonexistent path);
  corrected to `../../core/feedpages`. The Roblox instance path was always
  correct, so packaged behavior is unchanged.
- `luau-analyze` clean (41 files), `luau-compile` clean on sources and on
  every script embedded in all three packages.

## 3. Initialization, RemoteEvent, startup/shutdown (statically verified in the packaged tree)

- **Server init**: full module require chain; creates exactly one
  `RemoteEvent` named `MarvinRemote` under `ReplicatedStorage/Marvin`;
  early-returns (no remote, no store traffic) on Studio/private/reserved
  servers; `OnServerEvent` wired through the bridge with cancel-on-error;
  `Players.PlayerRemoving` cleanup; publish loop; `BindToClose` stops the
  bridge and removes the listing.
- **Client init**: `WaitForChild("MarvinRemote", 15)` (timeout → local-only,
  no infinite yield); restores Smart Join prefs via `ClientPrefs`; consumes
  redirect marks; 4 s refresh / 2 s tick loops; F hotkey bound.
- **Finder/Smart Join/feed/UI initialization**: covered by 118 unit tests
  (consent gates, feed status transitions, candidate pipeline, quarantine,
  join states) plus the diagnostics overlay that exercises real in-engine
  construction on a live server.

## 4. Configuration & permissions

Verified in the packaged sources: `OwnerConfig` defaults (read on, publish
off, join on, 15 s interval clamped 5–60), `SharedService` TTL 45 / lease 30
/ caps, `Finder` consent off by default. Player consent is independent per
capability and never persisted. No authentication surfaces (stage-4 audit).

## 5. Final package & hashes

| Artifact | Path | Bytes | sha256 |
|---|---|---|---|
| **Final Studio package (current RC)** | `release/package/MarvinFinderRelease-v2.rbxlx` | 156,126 | `5e0475b32f06505fa80825554570fb414c0209d07f87e68dc0ec10ef90bd427b` |
| Frozen v1 (preserved, hash-verified) | `release/package/MarvinFinderRelease.rbxlx` | 156,724 | `38535a59a7d0863242f31be192262f5b7c8781a4153d88b498692f72f9ce7508` |
| Insertable model | `release/package/MarvinFinderCompat.rbxmx` | 156,288 | `6aeeea0488a8cf2e8e41684b9ef62139aec33e243a38c5d4fcd74bca6ceee140` |
| Diagnostics overlay | `release/package/MarvinDiagnostics.rbxmx` | 14,360 | `8a86707ec4a8bbc2b37b8035389475c2504fd9d9587b46e1989cb53de444c1bf` |

## 6. Complete test results (actual)

`PATH=.tools:$PATH bash release/tools/check.sh` → **ALL CHECKS PASSED (10/10)**:

1. luau-analyze — clean, 41 files
2. luau-compile — clean (sources)
3. boundary rule — clean (core/net engine-free)
4. no-auth audit — clean
5. release unit tests — **118/118**
6. reference regression — **118/118**
7. v1 frozen-hash verified; v2 rebuilt + byte-verified
8. compat model rebuilt + byte-verified + embedded compile clean
9. diagnostics rebuilt + byte-verified + embedded compile clean
10. runtime layout verification — 39/39 requires resolve; RemoteEvent,
    startup gates, cleanup, config defaults verified in all packages

## 7. Modified files (this pass)

`release/src/Marvin/adapters/Roblox/MemoryStoreDirectory.luau` (CLI fallback
path fix), `release/tools/verify_runtime_layout.py` (new), `release/tools/check.sh`
(stage 10), `release/package/MarvinFinderRelease-v2.rbxlx` and
`release/package/MarvinFinderCompat.rbxmx` (rebuilt), doc hash updates in
`release/INSTALL.md`, `release/docs/COMPAT_BUILD.md`,
`release/docs/RUNTIME_VERIFICATION.md`, `release/docs/AUTH_REMOVAL.md`, and
this new `release/docs/RELEASE_CANDIDATE.md`.

## 8. Installation & execution

Full guide: `release/INSTALL.md`. Short form:

1. Studio → **File → Open from File** → `MarvinFinderRelease-v2.rbxlx`
   (or insert `MarvinFinderCompat.rbxmx` into an existing place and drag the
   three service containers into place).
2. Tag egg instances (`MarvinObservable` + attributes per INSTALL.md).
3. Optional owner attributes on `MarvinServer`:
   `MarvinAllowRead` (true), `MarvinAllowPublish` (**false** — opt in to
   broadcast), `MarvinAllowJoin` (true), `MarvinPublishInterval` (15 s).
4. **Publish**, then verify on a live server — optionally with
   `MarvinDiagnostics.rbxmx` inserted and the checklist in
   `docs/RUNTIME_VERIFICATION.md` §5.

## 9. Remaining blockers

- **No Roblox runtime exists in this environment.** Everything above is
  static analysis, real compilation, packaged-tree verification, and
  pure-logic tests. Live behaviors (MemoryStore traffic, teleports, panel
  rendering, cross-server feed) require the owner's published test place —
  tooling and checklist are ready.
- MemoryStore `ListItemsAsync` is unreliable in Studio: verify the feed on a
  live server, not a play-test.

## 10. Readiness statement

**MARVIN is ready to be run in Roblox Studio** in the precise sense: the
packages are complete, self-contained, compile- and layout-verified, with
all runtime prerequisites documented and all degradable paths handled. It is
**not yet runtime-proven** — first live confirmation should follow
`docs/RUNTIME_VERIFICATION.md` on a published test place.
