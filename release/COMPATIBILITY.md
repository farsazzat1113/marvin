# MARVIN release — runtime compatibility assessment

**Date:** 2026-11-30
**Assessed tree:** `release/src` at commit `2813536` (branch `arena/f7db326c-marvin`),
file counts refreshed after the auth-removal pass (28 files).
**Assessed target:** the normal Roblox Player, as a player inside a third-party
live experience (e.g. *Steal an Egg*) that the user does **not** own.

This document answers one question with evidence: *can the existing release
code run in that target?* Short answer: **no — in three independent layers,
by design.** Details and exact failure modes below.

## 1. Entry points and dependency graph (inspected, not assumed)

28 source files, **two** entry points in **two different security contexts**:

| Entry point | Class | Container (per `default.project.json`) | Requires |
|---|---|---|---|
| `src/server/init.server.luau` | server `Script` | `ServerScriptService/MarvinServer` | `SharedService`, `ServerBridge`, `FieldSource`, `OwnerConfig`, `MemoryStoreDirectory`, `TeleportAdapter` |
| `src/client/init.client.luau` | client `LocalScript` | `StarterPlayer/StarterPlayerScripts/MarvinClient` | `Finder`, `ClientSession`, `FieldSource`, `ClientPrefs`, `FinderPanel` |

Module tree under `ReplicatedStorage/Marvin`: 13 `core/` (pure), 1 `net/`
(retired deny-stub; no key module exists), 6 `product/`, 5 `adapters/`, 1 `ui/`.

All 51 `require` calls were enumerated with `grep`. Every one resolves inside
the tree — there are **no missing or external module references**. Modules use
dual requires (`if script then <Instance path> else "<CLI path>"`) so the same
files run under Roblox (instance path) and under the CLI test runner (string
path).

## 2. What the code needs vs. what the target provides

Verified by grepping the tree for each engine surface:

| Requirement | Where | Available to a player-side script in someone else's live game? |
|---|---|---|
| `MemoryStoreService:GetHashMap/SetAsync/GetAsync/ListItemsAsync/RemoveAsync` | `adapters/Roblox/MemoryStoreDirectory.luau` | **No — server-only.** Client-side calls error. |
| `TeleportService:TeleportAsync` (with `TeleportOptions.ServerInstanceId`) | `adapters/Roblox/TeleportAdapter.luau` | **No — server-authoritative.** Live-engine teleports must be initiated by the server. |
| `RemoteEvent.OnServerEvent` / `FireClient` | `server/init.server.luau:47,51` | **No — server side of a remote the server half creates.** A client-created RemoteEvent never becomes server-authoritative. |
| `Players.MaxPlayers`, `Players.PlayerRemoving`, `game:BindToClose` (server), public-server gate via `PrivateServerId/PrivateServerOwnerId` | `server/init.server.luau:18,30,60,73` | Server-only lifecycle; meaningless on a client. |
| `ReplicatedStorage.Marvin` module tree | both entry points | **Absent** in any game whose owner did not install this package. |
| `MarvinRemote` RemoteEvent | created by server half (`init.server.luau:42`), awaited by client (`init.client.luau:18`) | **Absent** without the server half. |
| Owner-tagged scan data: CollectionService tag `MarvinObservable` + `MarvinId/Name/DisplayedRate/...` attributes | `adapters/FieldSource.luau:9,17-23` | **Absent.** `GetTagged` is callable client-side but returns nothing in a game whose owner never tagged instances. Reading real egg data would require reverse-engineering that specific game — deliberately out of scope (that is what the legacy script did). |
| `Players.LocalPlayer`, `PlayerGui`, `FireServer`, `OnClientEvent` | `client/init.client.luau`, `ui/FinderPanel.luau` | Available — but with nothing server-side to talk to and no data source. |

The release contains **no** `loadstring`, `HttpGet`/`HttpPost`,
`HttpService`, or any external-network primitive (the single `GetAsync` in the
tree is `MemoryStoreHashMap:GetAsync`, not HTTP). That is intentional
hardening, and it also means the code has no mechanism to fetch the rest of
itself at runtime.

## 3. Verdict

**The release is not compatible with the normal Roblox Player inside a
third-party game, and cannot be made compatible without becoming a different
product.** Three independent layers each block it on their own:

1. **Installation surface.** The Roblox Player exposes no user-scripting
   surface for experiences you don't own. There is no supported way to place
   a LocalScript, a server Script, ModuleScripts, or a RemoteEvent into
   another developer's live game.
2. **Server authority.** The directory (MemoryStore), the consent gate, and
   the teleport (TeleportAsync) only exist server-side. A player-side copy of
   the code has no server half to talk to and no authority to create one.
3. **Data source.** The scanner reads only owner-tagged, owner-described
   instances. In a game whose owner didn't tag anything, there is nothing to
   scan.

### What would happen if the code were injected anyway (failure-mode analysis)

For completeness — these paths are unauthorized, out of scope for this
project, and were not executed; this is a static reading of the code:

- `loadstring(game:HttpGet(...))()` cannot even start in a normal Player:
  `game:HttpGet` is restricted to Roblox core scripts and `loadstring` does
  not exist on the client. Both exist only in executor environments.
- In an executor, `script` is nil inside a `loadstring` chunk, so the dual
  requires take their CLI string fallbacks (`"./util"`, `"../core/parse"`),
  which resolve to nothing in that environment — module loading fails
  immediately.
- If the server entry were forced to run: it passes the public-server gate
  (`JobId`/`PrivateServerId` are readable on clients), then blocks forever at
  `ReplicatedStorage:WaitForChild("Marvin")` (`init.server.luau:9`, no
  timeout). Inert.
- If the client entry were forced: `WaitForChild("Marvin", 10)` returns nil
  and the script returns silently (`init.client.luau:9-10`). Inert. Even if a
  tree existed, `MarvinRemote` would not, every send would fail, and the
  session would sit at `server_unavailable` with an empty scan.

So even under abuse, this tree degrades to a silent no-op rather than to a
working player-side tool.

## 4. Why there is no legitimate player-side distribution package

- The only mechanism that runs custom code in the normal Player inside a
  third-party game is an **executor/injector**. That is unauthorized, against
  the Roblox Terms of Use, and explicitly out of scope for this project
  (no executors, no downloaded code, no unauthorized network). The legacy
  `UNKNOWN.lua` was exactly that kind of artifact; this release exists to
  replace it, not to repackage it.
- A single-file `loadstring` build is additionally impossible *technically*,
  not just contractually: one chunk runs in one context, but this product is
  two contexts plus an instance tree and a remote. A "bundled" file that
  faked `require` and skipped the server half would not perform the
  advertised function — it would be a fake loader.
- Therefore the honest distribution answer for the stated target is: **none
  exists, and none was produced.** Per instruction, no Studio command-bar
  installer was built either.

## 5. The legitimate distribution (unchanged, already published)

The only legitimate distribution channel for this code is **installation by
the owner of an experience into their own experience**:

- `release/default.project.json` + `release/src/` — Rojo project mapping the
  module tree, server Script, and client LocalScript (committed at
  `2813536`, verified by analyzer/compiler/boundary checks and 60 release
  tests; the engine-facing adapters are still pending an in-engine
  verification pass, as documented in `release/README.md`).
- If you own an experience: sync with Rojo, tag the instances you want
  scanned (`MarvinObservable` + attributes), set `OwnerConfig.luau`
  (`allowPublish` is off by default), publish.
- If you do not own *Steal an Egg*: the only legitimate route is that game's
  owner choosing to install it. There is no player-side package to hand out.

## 6. Verification status at time of writing

- `release/tools/check.sh`: analyzer clean (31 files), compile clean,
  boundary clean for `core/`+`net/`, **62/62 release tests**,
  **118/118** unchanged reference-foundation fixture tests, distribution
  artifact verified — ALL CHECKS PASSED (rerun on 2026-11-30 alongside this
  assessment; counts updated after the legacy-parity port).
- The 46 pre-mission workspace files remain hash-identical to the recorded
  baseline; the `Marvin` (primary) branch remains at
  `ae38e72a410cc158b0e35bed5cfa99217872ed38`.
