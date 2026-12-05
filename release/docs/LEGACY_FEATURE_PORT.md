# Legacy → first-party feature port

**Date:** 2026-11-30 · **Branch:** `arena/f7db326c-marvin`
**Sources inspected:** the decoded legacy script (`UNKNOWN.lua`, 4,356 lines)
and the full first-party release tree (`release/src`, 28 files). Restore point
before this work: commit `3cf4fa5`.

This document records which legacy features were ported into the release,
which already existed, and which were deliberately excluded — with locations.

## Ported in the Finder-completion phase (2026-11-30, Phase F)

The full subsystem map lives in `release/docs/FINDER_ARCHITECTURE.md`.

| Legacy feature (location) | Release integration |
|---|---|
| Feed pagination loop: 30-page cap, dedupe by key/`placeId:jobId:uid`, page-signature loop guard, `serverTime` clock offset, `localStates` merge (`UNKNOWN.lua:2400–2484`) | New pure module `core/feedpages` (injected fetch); `MemoryStoreDirectory.list` walks MemoryStore pages through it (cap 4). 11 new tests. |
| Failed-target skip 180 s, redirect pre-mark 240 s (`UNKNOWNLastTargetJobId`) (`:1406–1417`) | New pure module `core/smartjoin` `Tracker`; `Finder:noteJoinFailed`; hop-safe persistence via new `adapters/Roblox/ClientPrefs` (documented TeleportService settings, pcall-guarded). |
| Smart Join candidate gates + rate-desc/jobId ordering (`:1553–1581`) | `core/smartjoin.isCandidate/filterCandidates/order`; `Selection.choose` accepts `{currentTarget, isFailed}` and keeps the stricter strictly-better-than-local rule. |
| Smart Join timeout marks target failed and advances; manual timeout only clears (`:1664–1671`, `:2603`) | `ClientSession:tick` (mode-aware) + `handle(join_result)`; regression tests both ways. |
| Sighting deadlines, retirement tombstones, 60k cap (`:1314–1332`); rank-one 5 s quarantine (`:1290–1296`); 2 s dirty-only save throttle + validated restore (`:1296–1340`) | New pure module `core/lifecycle`; applied to shared rows in `Finder:view()` (display + quarantine) and `Finder:choose()` (candidate gate). Session-scoped (no client filesystem by design). |
| `mutationNames` (`:3022–3044`), `weightPresentation` bands (`:2998–3020`), `joinPresentation` states + colors (`:3250–3260`, `:2542–2544`), `money()` (`:3083–3086`), rarity menu (`:1626`) | New pure module `core/present`; `FinderPanel` renders names, band colors and JOIN/TAKEN/FULL/HERE/JOINING states from it. |
| Connection/status line (`queryStatus`/`reportStatus`) | `Finder:view().feed` {off/connecting/ok/error, age, count, error} + panel feed line; loading/error/empty states on the list. |
| Smart Join/min-value persistence via TeleportSettings (`:1301–1304`, `:1641–1643`) | `ClientPrefs.load/saveSmartJoin` (bounds-validated; consent is never persisted); wired in `client/init.client.luau` with change detection. |
| Feed wire fields `expiresAt/resetEstimated/full/unavailable/takenConfirmed` | `validate.normaliseEntry` now validates and passes them through on shared rows so the lifecycle and candidate gates function on feed data. |
| "top egg already in this server" / "listening for top egg" flashes (`:1533`, `:1589`) | `FinderPanel:_maybeSmartJoin` renders both standby states. |

## Ported in this change

| Legacy feature (location) | Release integration |
|---|---|
| Scan-freshness exposure rule — entries shown only while `os.clock()-lastScan < 10` (`UNKNOWN.lua:3878`) | `Selection.LOCAL_MAX_AGE = 10`: the local join baseline ignores local scans older than 10 s, so a stale local egg can no longer suppress a join. Shared listings keep the 45 s MemoryStore TTL window. Regression test added. |
| Deterministic ordering by value, then key (`UNKNOWN.lua:3342`, `3380`) | `scoring.rank` now breaks score+rate ties by entry key/name instead of unstable arrival order. Regression test added. |
| Display formatting with trailing-zero trim (`UNKNOWN.lua:3083–3086`) | Panel rendering now uses `core.parse.formatCompact` ("2.50B/s" → "2.5B/s"). |
| **F** hotkey toggles the panel, ignored while typing (`UNKNOWN.lua:1441`, `2894–2902`) | `FinderPanel:bindHotkey(UserInputService, Enum.KeyCode.F)`, wired in `client/init.client.luau`; disconnects on GUI destroy. |
| Close control on the panel | Title-bar **X** button hides the panel (reopen with **F**). |
| Rarity tier names (Any/Mythic/Cosmic/Secret/Eternal/Divine) | Already used for the filter button; now also shown on each row. |
| History/trend tracking (legacy: signature/hotspot tracking `:420`, `:765`) | Release already kept a bounded history ring + `stats.trend`; the trend (↑/↓/→) is now rendered in the status line. |

## Already present (parity confirmed during inspection, no change needed)

- Rate text parsing with `$`, commas, whitespace and k/m/b/t/qa/qi suffixes
  (legacy `:181`, `:3870`) → canonical `core/parse` (also handles exponents,
  NBSP, rejects embedded digit gaps).
- Displayed rate preferred over explicit estimates (`:176–213`) → `Scanner`.
- Independent server-list and Smart Join thresholds, 1B–50B incl. fractions
  (`:2205–2290`) → `config` v2 + `Finder:setThreshold`.
- Rarity menu Any 0 / Mythic 6 / Cosmic 7 / Secret 8 / Eternal 9 / Divine 10.
- Smart Join local-not-worse guard (`:2484–2664`) → revalidated server-side
  immediately before any teleport.
- Scope filter, search, refresh, cards with manual join.

## Deliberately NOT ported (unsafe or unauthorized)

| Legacy code (location) | Why excluded / replacement |
|---|---|
| Bootstrap auto-execution + remote code queue (`:28–64`) | Remote code download/execution. Gone by design. |
| Key gate, key storage, periodic revalidation (`:3995–4055`, `:4304–4355`) | Credential handling. Never ported; the `net/keys` deny-stub was later removed entirely — no key-related code exists in the tree (see `AUTH_REMOVAL.md`). |
| Background telemetry: server/reporter/egg reporting (`:2291–2399`, `:3786–3824`) | Unauthorized data egress. No HTTP at all in the release. |
| External server-list feed, 30-page cap (`:2400–2482`) | Third-party endpoints. Replaced by the first-party MemoryStore directory. |
| Join notifications transmitting identifiers (`:2598–2617`, `:3556–3569`) | Identifier egress. Not ported. |
| Dynamic config over HTTPS prefix (`:2313–2333`) | Remote config execution. Not ported. |
| `MARVIN_Ultimate` helper groups (`:1255–1357`) | Defective (presence-only verification, invented defaults, unreachable memory threshold, backup via missing global). Release modules replace them. |
| Hidden sharing notice, no reporter opt-in (`:1442–1443`, `:3838`) | Replaced by the explicit, independent, leased consent model. |
| Mutation color-palette animation (`:2905+`) | Cosmetic executor-UI sugar; not needed. |

## Dead code and duplicates resolved (release tree)

- Removed `parse.formatMoney` / `formatPercent` / `formatDelta` — no callers
  and no tests anywhere in the release.
- Removed the panel's private `formatRate`/`formatThreshold` duplicates in
  favor of `core.parse.formatCompact`.
- Duplicate-name audit across all release modules: every local helper name is
  unique; `Scanner.displayed` correctly stays a thin adapter that strips the
  `/s` label and delegates to `core.parse`.
- No instance of copied legacy code: all integrations above are clean-room
  reimplementations against the documented behavior, citing only line
  references.

## Verification

- `release/tools/check.sh` — all six stages pass: analyzer clean (31 files),
  compile clean, boundary clean for `core/`+`net/`, **62/62** release tests
  (two new parity regressions), **118/118** unchanged foundation fixture
  tests, distribution artifact verified byte-identical to `src/`.
- Rebuilt `release/package/MarvinFinderRelease.rbxlx` (114,925 bytes, sha256
  `58c6a9370e2b781aab22a287c784f5789614bbba13b5c638c361215e4a0af887`).

## Known limitations

- The hotkey focus guard, close button, row rendering and trend arrow are
  compile/analyze-clean but not yet rendered in a live engine session — the
  in-engine verification pass on a live server is still outstanding.
- Legacy parity is behavioral, not visual: the release panel is a deliberate
  minimal UI, not a pixel copy of the legacy overlay.
