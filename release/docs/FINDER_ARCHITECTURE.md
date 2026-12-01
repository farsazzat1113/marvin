# MARVIN Finder subsystem — architecture and dependency map

**Date:** 2026-11-30 · **Branch:** `arena/f7db326c-marvin`
**Scope:** the complete Finder subsystem reconstructed from the decoded legacy
script (`analysis/legacy-finder/finder-extract.luau`, blocks A/B/C
byte-verified against `UNKNOWN.lua`) onto first-party, owner-authorized data
sources. `UNKNOWN.lua` is unchanged (sha256 `d0a546c0…`).

This document is the map the mission asked for: every module, what it owns,
what it depends on, and where each legacy behavior lives now.

## 1. Layers and data flow

```
Roblox world                         First-party services
─────────────                        ─────────────────────
CollectionService tags ─┐            MemoryStoreService ◄── SharedService
  (MarvinObservable)    │              (MarvinPublicDirectory_v1, TTL 45s)
workspace attributes ───┤                    ▲   ▲
                        ▼                    │   │ publish (5–60s clamp)
PlayerGui ◄── FinderPanel ──► Finder ◄── ClientSession ◄── ServerBridge (8s deadline)
   F hotkey        (render)     │            │ RemoteEvent        │
                                │            │ (consent/feed/join)│
                     Selection ─┘            ▼                    ▼
                     (choose)         ClientPrefs ◄──── TeleportService
                                      (TeleportSettings)   TeleportAdapter
                                                              (TeleportOptions.
                                                               ServerInstanceId)
```

Two data planes, both owner-authorized:

1. **Local scan** — `FieldSource` reads instances the *owner tagged* in their
   own place (`MarvinObservable`, ≤500). Never invented data: missing rates
   stay unresolved and are labelled by provenance.
2. **Public feed** — opt-in per player (consent, 30s lease, renewable).
   Servers publish their own tagged eggs to the owner's MemoryStore hash map;
   clients read validated rows. Server-side revalidation happens immediately
   before any teleport.

## 2. Module inventory and dependency map

Pure `core/` modules (no Roblox API, injected clock/scheduler — enforced by
`tools/boundary.py`):

| Module | Owns | Depends on |
|---|---|---|
| `core/util` | finite/tonumber/clamp/deep helpers | — |
| `core/config` | preferences schema, validate/encode, 1B–50B thresholds | util |
| `core/log` | level-filtered event log into a ring | — |
| `core/ringbuffer` | bounded FIFO | — |
| `core/parse` | rate text parsing (`2.5B/s`), compact formatting | util |
| `core/stats` | summary, trend over history | util |
| `core/validate` | entry normalisation, dedupe by signature, wire-field validation | util |
| `core/scoring` | 5-factor 0–100 score, deterministic rank, advise codes | util |
| `core/feedpages` | **cursor pager: page cap, cross-page dedupe, loop guards, localStates merge, serverTime capture** | util |
| `core/smartjoin` | **candidate gates (threshold/own-server/failed/full/taken/expired), ordering, failure tracker (180s/240s TTLs)** | util |
| `core/lifecycle` | **sighting deadlines + retirement tombstones, rank-one 5s quarantine, save throttle, validated restore** | util |
| `core/present` | **mutation display names, weight bands, JOIN-button states, rate text, rarity menu** | util |
| `core/ratelimit` | token buckets (server-side abuse limits) | util |

Product modules (engine-agnostic; clock and I/O injected):

| Module | Owns | Depends on |
|---|---|---|
| `product/Scanner` | local scan → validated entries, quality report | core validate/stats |
| `product/Selection` | the join/stay/wait decision (strictly-better rule, 10s local / 45s shared freshness windows) | core util/scoring/**smartjoin** |
| `product/Finder` | session state, consent, filters, feed bookkeeping, `view()` (lifecycle-gated, ranked rows + feed status), `choose()` | core (config/parse/stats/scoring/validate/**lifecycle**/**smartjoin**/ringbuffer/log), Scanner, Selection |
| `product/ClientSession` | client protocol state machine: consent handshake/renewal, feed poll, join request, timeouts, target stamping | core util |
| `product/SharedService` | server-side directory: leases, per-player rate limits, sequence fencing, publish/feed/join validation | core util/validate/ratelimit |
| `product/ServerBridge` | RemoteEvent envelope, per-op dispatch, 8s deadlines, late-reply suppression | — |

Adapters and entry points (the only Roblox-API code):

| Module | Owns | Depends on |
|---|---|---|
| `adapters/FieldSource` | tagged-instance collection (owner's place) | core validate (shape) |
| `adapters/Roblox/OwnerConfig` | owner attribute toggles (allowRead/allowPublish/allowJoin, publish interval) | — |
| `adapters/Roblox/MemoryStoreDirectory` | hash-map store; **paging walks through `core/feedpages`** | MemoryStoreService, core feedpages |
| `adapters/Roblox/TeleportAdapter` | `TeleportOptions.ServerInstanceId` teleports | TeleportService |
| `adapters/Roblox/ClientPrefs` | **Smart Join persistence + hop-safe redirect detection over documented TeleportService settings** (pcall-guarded; consent is never persisted) | TeleportService |
| `ui/FinderPanel` | plain-Instance panel: status/feed/quality lines, consent + Smart Join + scope + rarity controls, filters, row rendering with mutation names/weight bands/join states, empty/loading/error states, F hotkey | core parse/**present** |
| `client/init.client` | wires Finder+ClientSession+panel; restores Smart Join prefs; **consumes redirect marks**; 4s refresh / 2s tick loops | all of the above |
| `server/init.server` | wires SharedService+bridge+adapters; publish loop; no remote on Studio/private/reserved | product, adapters |
| `net/http` | disabled stub (empty allowlist, deny) — no third-party egress exists; no key/auth module exists | — |

## 3. Legacy behavior → release location (parity map)

| Legacy (`UNKNOWN.lua`) | Release |
|---|---|
| `refresh()` cursor loop, maxPages 30, dedupe by key/`placeId:jobId:uid`, page-signature loop guard, `serverTime`→clock offset, `localStates` merge (`:2400–2484`) | `core/feedpages` (injected fetch; first-party source is `MemoryStoreDirectory.list`, maxPages 4) |
| `isJobFailed` 180s skip, `UNKNOWNLastTargetJobId` 240s redirect pre-mark (`:1406–1417`) | `core/smartjoin` `Tracker` + `noteRedirected`; persisted/restored via `ClientPrefs` across hops |
| Smart Join candidate gates: other server, not failed, `expiresAt>now`, `rate>=min`, uid/key present, not full/unavailable/taken (`:1553–1567`) | `core/smartjoin.isCandidate` / `filterCandidates` / `order` (rate desc, target tiebreak) |
| Local-best guard "top egg is already in this server" (`:1531–1537`), standby "listening for top egg" (`:1584–1589`) | `Selection.choose` stay/none + panel flash messages |
| Teleport failure → mark failed, next candidate; 10s Smart Join timeout → mark failed + next; manual-join timeout → clear only (`:1646–1671`, `:2598–2608`) | `ClientSession.handle` (join_result) / `tick` (timeout, mode-aware) + `Finder:noteJoinFailed` |
| `publicEntryAllowed` earliest-deadline tracking, retirement, tombstones (`:1314–1332`) | `core/lifecycle` `State:allowed`, applied in `Finder:view()` and `Finder:choose()` |
| `publicPriorityVisible` rank-one 5s quarantine (`:1290–1296`) | `core/lifecycle` `State:visible`, shared rows only |
| Save throttle 2s, dirty-only, validated readfile restore (version/key/value, 60k cap) (`:1296–1340`) | `core/lifecycle` `shouldSave`/`noteSaved`/`export`/`restore` (session-scoped; no client filesystem by design) |
| `mutationNames` canonical order golden/silver/rainbow (`:3022–3044`) | `core/present.mutationNames` |
| `weightPresentation` kg/x formatting + low/mid/high bands (`:2998–3020`) | `core/present.weightBand` (band names; colors live in the UI) |
| `joinPresentation` TAKEN/FULL/HERE/JOINING/JOIN + colors (`:3250–3260`, `:2542–2544`) | `core/present.joinState` + `FinderPanel` row rendering |
| `money()` rate text (`:3083–3086`), rarity menu (`:1626`) | `core/present.rateText`, `RARITY_ORDER/NAMES` |
| Feed connection status (`queryStatus`/`reportStatus` lines) | `Finder:view().feed` {off/connecting/ok/error, age, count, error} + panel feed line + empty states |
| F hotkey toggle, draggable panel (`:1441`, `:2894–2902`) | `FinderPanel:bindHotkey`, title-bar close |
| Smart Join/min-value persistence via TeleportSettings (`:1301–1304`, `:1641–1643`) | `ClientPrefs.load/saveSmartJoin` (bounds-validated; consent never persisted) |
| `TeleportToPlaceInstance` toward a listed server (`:1648`, `:2594`) | `TeleportAdapter` (`TeleportOptions.ServerInstanceId`); issued-not-arrived semantics |
| Join-time revalidation (`:2560–2568`) | Client re-checks via lifecycle/Selection; **server revalidates** in `SharedService` before issuing |

Replaced unavailable/unauthorized dependencies (identified, not reproduced):
the third-party `/v1/eggs` feed, `/v1/join` claims, telemetry/feature
endpoints, key gate, remote config and auto-execute queue are gone by design;
authorized substitutes are the owner's MemoryStore directory, tagged-instance
scanning, and documented TeleportService APIs. No endpoints, credentials or
game data were invented.

## 4. Test report (actual results)

Command: `PATH=.tools:$PATH bash release/tools/check.sh` (Luau 0.748).

| Stage | Result |
|---|---|
| 1. Static analysis (`luau-analyze`, release tree) | **clean, 40 files** |
| 2. Compilation (`luau-compile`, every release module) | **clean** |
| 3. Boundary rule (`tools/boundary.py`: core/net stay engine-free) | **clean** |
| 4. Release unit tests | **116 passed, 0 failed** (9 suites) |
| 5. Reference-foundation regression (unchanged fixture) | **118 passed, 0 failed** |
| 6. Distribution artifact regeneration + byte verification | **verified** (`package/MarvinFinderRelease.rbxlx`, 29 scripts) |

Coverage added this phase (54 new cases: 62 → 116):

- `tests/feedpages.spec.luau` — pagination, cross-page duplicate handling,
  empty/repeated/non-advancing page guards, page cap, first-page vs
  mid-stream failure, malformed pages, identity-less items, maxPages clamp.
- `tests/smartjoin.spec.luau` — every candidate gate, ordering + tiebreak,
  tracker TTL expiry with lazy cleanup, redirect pre-marking, Selection
  integration (own server, failed targets, expiry, backward-compatible
  4-argument calls).
- `tests/lifecycle.spec.luau` — earliest-deadline tracking, retirement
  tombstones, rank-one quarantine, save throttle, export/restore validation,
  malformed snapshots, restore cap.
- `tests/present.spec.luau` — mutation name canonicalisation, weight bands,
  join states, rate text, rarity menu.
- `tests/finder.spec.luau` (extended) — feed connection status transitions,
  own-server exclusion, failure-TTL skip and recovery via fresh sightings,
  deadline retirement at integration level, quarantine ordering,
  full-server visibility with disabled join.
- `tests/protocol.spec.luau` (extended) — smart vs manual join-timeout
  failure marking, rejected-join marking, feed-error surfacing, target
  stamping hook.

Sorting/filtering/dedup were already covered (`finder.spec`, `core.spec`,
`shared.spec`); malformed responses are covered at pager, validate and
protocol layers.

## 5. Unfinished features and blockers

| Feature | Status | Blocker |
|---|---|---|
| In-engine verification (Studio play-test / live server) | **Not done — no Roblox runtime is available in this environment.** All Roblox-API code is adapter-thin and behind injected interfaces, but Player compatibility is **not claimed** until the owner runs the place file. | Needs Roblox Studio or a published test slot; MemoryStore `ListItemsAsync` is known-unreliable in Studio, so the feed path must be verified on a live server. |
| Persistent sighting tombstones across sessions | `lifecycle.export/restore` implemented and tested; nothing calls it | Legacy used an executor filesystem, which does not exist for normal players; TeleportService settings are the only hop-safe store and are reserved for Smart Join prefs. A future DataStore-backed server side could host this. |
| Mutation chip strip with per-word gradients | Plain text (`Golden, Rainbow`) | Cosmetic; the legacy gradient/width-measure UI was executor sugar. Data and canonical names are present. |
| Panel position persistence | In-memory only | Same persistence constraint; `config.encode` export/import exists for owner-side tooling. |
| Server-issued full/taken signals on feed rows | Client/UI support complete (`full`/`unavailable`/`takenConfirmed` validated, displayed, excluded from candidates) | The first-party publisher currently omits full servers instead of listing them; wiring live fullness into `SharedService` rows is a server-side enhancement, not a blocker. |

## 6. Reproduce

```
cd release
PATH=../.tools:$PATH bash tools/check.sh        # stages 1–6 above
python3 tools/build_place.py --verify           # artifact byte-check
```

Install/config: `release/INSTALL.md` (owner installs the `.rbxlx`, sets
optional attributes under `OwnerConfig`, publishes; players opt in via the
panel). Legacy extraction provenance: `analysis/legacy-finder/README.md`.
