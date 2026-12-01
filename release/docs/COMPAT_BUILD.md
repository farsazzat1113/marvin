# MARVIN — compatibility build & verification report

**Date:** 2026-11-30 · **Branch:** `arena/f7db326c-marvin`
**Scope:** inspect the shipped package, verify Luau syntax and Roblox API
compatibility, identify environment-gating dependencies, and produce a
separate insertable compatibility build — **without modifying any packaged
source**. The original artifact is preserved byte-for-byte.

## 1. Package inspection (`package/MarvinFinderRelease.rbxlx`)

> Update (auth-removal pass): the tree now ships **28** scripts — the
> retired `net/keys` deny-stub was removed entirely. The current build is
> `MarvinFinderRelease-v2.rbxlx`; the v1 file below is preserved frozen.
> See `AUTH_REMOVAL.md`.

XML place file, `<roblox version="4">`, parsed with `xml.etree.ElementTree`:
**40 Items, 29 script-bearing** (7 Folders + 4 service containers + 29
scripts). All class names are standard Studio-serializable classes
(`Folder`, `ModuleScript`, `Script`, `LocalScript`, service containers);
every script body is a `ProtectedString` property, XML-escaped by the build
tool (verified: no CR, no control characters, LF-only UTF-8).

| Layer | Scripts | Entry points |
|---|---|---|
| `ReplicatedStorage/Marvin/core` | 13 ModuleScripts (pure: config, feedpages, lifecycle, log, parse, present, ratelimit, ringbuffer, scoring, smartjoin, stats, util, validate) | — |
| `ReplicatedStorage/Marvin/net` | 2 ModuleScripts (disabled http/keys deny-stubs) | — |
| `ReplicatedStorage/Marvin/product` | 6 ModuleScripts (ClientSession, Finder, Scanner, Selection, ServerBridge, SharedService) | — |
| `ReplicatedStorage/Marvin/adapters` | 5 ModuleScripts (FieldSource, Roblox/ClientPrefs, Roblox/MemoryStoreDirectory, Roblox/OwnerConfig, Roblox/TeleportAdapter) | — |
| `ReplicatedStorage/Marvin/ui` | 1 ModuleScript (FinderPanel) | — |
| `ServerScriptService/MarvinServer` | 1 **Script** | server entry |
| `StarterPlayer/StarterPlayerScripts/MarvinClient` | 1 **LocalScript** | client entry |

Embedded source total: 148,567 bytes. An independent extractor compared
every embedded script against `release/src`: **29/29 byte-identical**
(sha256 per file). Finder functionality is fully preserved — nothing was
rewritten for this task.

## 2. Luau compatibility report (actual tool results, Luau 0.748)

| Check | Tool | Result |
|---|---|---|
| Syntax/bytecode compile, all 40 source+test files | `luau-compile --null` | **clean** |
| Syntax compile of the 29 scripts **as embedded in the .rbxlx** (extracted, then compiled) | `luau-compile --null` | **clean, 29/29** |
| Syntax compile of the 29 scripts as embedded in the .rbxmx compat model | `luau-compile --null` | **clean, 29/29** |
| Lint/type analysis, source tree | `luau-analyze` | **clean, 40 files, 0 findings** |
| Engine-purity boundary (core/net must not touch Roblox APIs) | `tools/boundary.py` | **clean** |
| Unit tests | `luau tests/run.luau` | **116/116 passed** |
| Reference foundation regression | `luau reference/.../run.luau` | **118/118 passed** |

Language features used, all supported by Roblox's current Luau:
`--!nonstrict` (all 29 files), type annotations (25 files), if-then-else
expressions, compound assignment, string interpolation (8 files), UTF-8
literals (`× — ↑ ↓`, valid in script source). No deprecated constructs; no
`loadstring`, no `HttpGet/HttpPost`, no `HttpService`, no executor
filesystem/environment functions anywhere (grep-verified; the only matches
are *comments* referencing the legacy script's `readfile` restore).

## 3. Roblox API compatibility audit (static, grep-enumerated)

| API surface | Context required | Where used | Verdict |
|---|---|---|---|
| `MemoryStoreService:GetHashMap/SetAsync/GetAsync/RemoveAsync/ListItemsAsync` | **server, live experience** | `MemoryStoreDirectory` | Correct: server-only, owner-installed. Studio play-tests are unreliable for `ListItemsAsync` — verify the feed on a live server. |
| `TeleportService:TeleportAsync` + `TeleportOptions.ServerInstanceId` | **server** | `TeleportAdapter` | Correct: server-authoritative teleports, same place only. |
| `RemoteEvent` + `OnServerEvent`/`FireClient`/`FireServer` | server-created, both sides | `MarvinServer`, `MarvinClient`, `ServerBridge` | Correct. |
| `CollectionService:GetTagged`, `Instance:GetAttribute` | both sides | `FieldSource` | Correct; reads only owner-tagged instances. |
| `TeleportService:Get/SetTeleportSetting` | client (same-place persistence) | `ClientPrefs` | Correct; every call pcall-guarded, failure degrades to in-memory. |
| `Instance.new` UI classes + `Enum.*`, `UserInputService`, `Players.LocalPlayer`, `game.JobId` | client | `FinderPanel`, `MarvinClient` | Correct. |
| `Players.MaxPlayers/GetPlayers/PlayerRemoving`, `game:BindToClose`, `game.PrivateServerId/PrivateServerOwnerId` | server | `MarvinServer` | Correct; private/reserved/Studio gates disable the remote. |
| `os.clock/os.time`, `task.spawn/wait/delay` | both | core injection points, entry scripts | Correct. |

Every `require` (51) resolves inside the tree — no external module
references, no runtime code download of any kind.

## 4. Dependencies that gate execution, by environment

| Environment | Runs? | Gating dependencies |
|---|---|---|
| **Owner's published live server (intended)** | **Yes** | Owner must tag egg instances (`MarvinObservable` + `MarvinId/Name/DisplayedRate/…` attributes) or the scan is honestly empty; MemoryStore and teleports require a *live published* server; a non-empty public feed requires other consenting players; joins target public servers of the same place only. |
| Studio edit/play-test | Partial (by design) | No remote is created on Studio/private/reserved servers → local-scan-only mode; MemoryStore ListItemsAsync unreliable in Studio; teleports unavailable. The panel, scanning, filters and Smart Join *logic* still run against local data. |
| Someone else's game (non-owner) | **No — and intentionally unfixable** | The Roblox Player exposes no install surface for experiences you do not own (see `release/COMPATIBILITY.md`). |

No dependency *bug* blocks the intended environment; the gates above are
platform rules the code already handles with documented degradation.

## 5. Compatibility build (new artifact, original preserved)

| Artifact | Format | Bytes | sha256 |
|---|---|---|---|
| `package/MarvinFinderRelease.rbxlx` (original v1, **frozen — never regenerated**) | XML place | 156,724 | `38535a59a7d0863242f31be192262f5b7c8781a4153d88b498692f72f9ce7508` |
| `package/MarvinFinderRelease-v2.rbxlx` (**current**: no key module, 28 scripts) | XML place | 156,123 | `b04dd98a6724db11c87b3fa44aa249683388c84cfd72fe92d23e6a987c980428` |
| `package/MarvinFinderCompat.rbxmx` (insertable model, rebuilt from current src) | XML model | 156,285 | `a041a197ac0897d9252e6fe8fed7145e84f4fd382096fdd32422eafa2267f402` |

The `.rbxmx` embeds **byte-identical sources** (round-trip verified against
`release/src`; 28 scripts after the auth-removal pass) in an insertable
container:

```
MarvinFinder (Folder)
  ├─ ReplicatedStorage    (Folder) → Marvin (Folder: core/net/product/adapters/ui)
  ├─ ServerScriptService  (Folder) → MarvinServer (Script)
  └─ StarterPlayerScripts (Folder) → MarvinClient (LocalScript)
```

Built by `release/tools/build_compat.py` (reuses `build_place.py` mappings —
single source of truth). Regenerate/verify:
`python3 tools/build_compat.py [--verify] [--extract DIR]`.
`tools/check.sh` verifies it on every run (currently stage 8).

### Installation (compat model — into an existing place)

1. Open your experience's place in Roblox Studio.
2. In the Explorer, right-click **Workspace** → **Insert from File** →
   select `MarvinFinderCompat.rbxmx`. A `MarvinFinder` Folder appears.
3. Drag its contents to their services:
   - `MarvinFinder/ReplicatedStorage/Marvin` → **ReplicatedStorage**
   - `MarvinFinder/ServerScriptService/MarvinServer` → **ServerScriptService**
   - `MarvinFinder/StarterPlayerScripts/MarvinClient` →
     **StarterPlayer/StarterPlayerScripts**
4. Delete the now-empty `MarvinFinder` Folder.
5. Tag your egg instances: CollectionService tag `MarvinObservable` with
   attributes `MarvinId`, `MarvinName`, `MarvinDisplayedRate` (optional:
   `MarvinBaseRate`, `MarvinMultiplier`, `MarvinMutation`, `MarvinRarity`).
6. Optional owner toggles: attributes on `MarvinServer` —
   `MarvinAllowRead` (default true), `MarvinAllowPublish` (default false),
   `MarvinAllowJoin` (default true), `MarvinPublishInterval` (default 15 s).
7. **Publish to Roblox**, then verify on a live server (MemoryStore and
   teleports do not fully function in Studio). Players see the panel and
   opt in; consent is off by default.

The `.rbxlx` path (open-as-place) remains available in `INSTALL.md`.

## 6. Exact files changed by this task

| File | Change |
|---|---|
| `release/package/MarvinFinderCompat.rbxmx` | **New** compatibility build (insertable model). |
| `release/tools/build_compat.py` | **New** deterministic builder/verifier for the model. |
| `release/tools/check.sh` | Added stage 7 (rebuild + verify + compile the model); stage labels renumbered /6 → /7. |
| `release/INSTALL.md` | Added the model-insert installation path. |
| `release/docs/COMPAT_BUILD.md` | **New** — this report. |

No packaged source file was modified; `package/MarvinFinderRelease.rbxlx`
remains byte-identical (`38535a59…` before and after).

## 7. Honest limits

No Roblox runtime exists in this environment: all results above are static
analysis, real compilation, and pure-logic unit tests. Runtime claims
(install, publish, live feed, teleports) require the owner's Studio and a
live server, and are not claimed here.
