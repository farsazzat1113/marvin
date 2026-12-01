# MARVIN — source audit and feature inventory

**Subject:** `UNKNOWN.lua` (branch `arena/ebf542c5-marvin`, commit `93bf1b6` base) — 4,356 lines,
296,666 bytes, one file, banner `Public v0.4.3 / UI20 "Glass Premium + Auto Steal"`.
**Method:** static reading plus scripted extraction (function index, comment index, literal index,
call-site counts). Every claim below is tied to a line number so it can be re-checked.
**Out of scope:** runtime behaviour inside Roblox (not executed — see §9).

---

## 1. Architecture as built

`UNKNOWN.lua` is a single chunk. Its whole body is:

```
line  1-19   banner + section index
line  21      local function startUnknown()          <- everything lives inside this
line  24-64   [1] Bootstrap (auto-execute queue)
line  66-334  [2] Finder core (services, D.* helpers, GUI factory, formatting)
line  337-585 [G1] Intelligence module  (OOP table, 12 methods)      <- never called
line  589-785 [G2] Scanner module       (OOP table, 10 methods)      <- never called
line  787-945 [G3] Control centre       (OOP table, 12 methods)      <- never called
line  947-1085[G4] Design/UX            (OOP table, 11 methods)      <- never called
line  1087-1248[G5] Reliability         (OOP table, 11 methods)      <- never called
line  1250-1264 MARVIN_Ultimate controller (wraps G1..G5)            <- instantiated once
line  1267-3954 createFinder(D) — the real product (~2,700 lines, ~200 closures)
line  3956-4340 [7] Key gate (net + UI)
line  4342-4356 launch: pcall(startUnknown) with a per-JobId guard
```

`createFinder` is a single function containing the UI, the network stack, the renderer, the
auto-join sniper, the scan loop and the settings system. There is no module boundary inside it:
every helper is a closure that captures ~40 locals declared at the top (lines 1345-1372).

### Dependency injections that do exist

| Name | Where | What |
|---|---|---|
| `D` | `createFinder(D)` | shared runtime table: `D.make`, `D.label`, `D.module`, `D.savePublicGuiSize`, `D.entries()`, `D.gui` |
| `ultimateEngine` | line 1355 | `MARVIN_Ultimate.new({http, teleports, player})` — stored, exported as `_G.__MARVIN_ULTIMATE`, **never invoked** |
| `requestFn` | line 1352 | first available of `request` / `http_request` / `syn.request` / `HttpService.HttpRequest` |

---

## 2. Live features (what the product actually does)

Status key: **LIVE** = executed on the normal path, **PARTIAL** = exists but with a gap,
**DEAD** = defined but never called.

### A. Boot & lifecycle

| # | Feature | Location | Status | Notes |
|---|---|---|---|---|
| A1 | Single-run guard per JobId | 3979-3993 | LIVE | writes `getgenv().__MARVIN_RUNNING_JOB`; cleared only on failure |
| A2 | Auto-execute on teleport | 27-64 | LIVE, **opt-out** | registers a `loadstring(game:HttpGet(URL))()` payload via `queue_on_teleport` / `queueonteleport` / `syn.*` / `fluxus.*` (3 attempts each); **on by default** (`autoExecuteEnabled = true`, line 28) and the payload itself **fails open**: `if not ok or type(s)~='table' or s.autoExecute~=false then` execute (line 51) |
| A3 | Startup retry loop | 3938-3953 | LIVE | `while alive do pcall(run)` with backoff `min(8, 1+attempt)` |
| A4 | "Waiting for Roblox" notice | 3851-3854 | LIVE | `game.Loaded:Wait()` |

### B. Data ingestion

| # | Feature | Location | Status | Notes |
|---|---|---|---|---|
| B1 | Field-egg scan | 3856-3900 | LIVE | `module('Client.EggState').ReadFieldEggs()`, `1.0 s` cadence (`task.wait(1)`, line 3931) |
| B2 | Game schema guards | 3860-3862 | LIVE | `assert` on `ReadFieldEggs`, `Assets.Directory`, `States.Slot` |
| B3 | Cycle/reset info | 1271-1287 | PARTIAL | `Shared.Util.AreaEggCycle` is optional; `pcall` + nil-tolerant |
| B4 | Halloween world eggs | 1311-1330, 3210-3211 | LIVE | separately replicated, excluded from `stateByKey` merge |
| B5 | Mutations & records | 3858-3859 | LIVE | `Shared.Modules.Mutations`, `Shared.Util.EggRecords` via `pcall` |

### C. Networking

| # | Feature | Location | Status | Notes |
|---|---|---|---|---|
| C1 | Host config load | 2329-2344 | LIVE | `raw.githubusercontent.com/syss1211/Tenshi-script/main/...` — **third-party** host |
| C2 | Report broadcast | 2345-2400 | LIVE | POST to `config.endpoint`, headers `X-NYX-Room` |
| C3 | Feed pagination | 2407-2482 | LIVE | cursor `nextOffset`, 30-page cap, duplicate-page guard |
| C4 | Feature telemetry | 2295-2328 | LIVE (silent) | POST to `/v1/report` every 8 s, config polled every 60 s from the **experimental** third-party config |
| C5 | Public sightings file | 1300-1310, 3173-3185 | LIVE | `tenshi_public_sighting_lifecycle_v1.json` |
| C6 | HTTP transport | 2173-2204 | PARTIAL | single global lock + 12 s polling loop (see ISSUES N1-N4) |

### D. User interface

| # | Feature | Location | Status |
|---|---|---|---|
| D1 | Glass panel + launcher + drag/dock | 1612-1700, 1919-1930 | LIVE |
| D2 | Animated background (starfield, nebulae, crown) | 1860-1918 | LIVE |
| D3 | Settings overlay | 1524-1610 | LIVE |
| D4 | Rarity filter / MY SERVER / ALL SERVERS tabs | 2800-3400 | LIVE |
| D5 | Egg cards + glyph/font rendering | 2700-3170 | LIVE |
| D6 | Auto-join controls + threshold inputs | 2210-2300 | LIVE |
| D7 | Status line / report counters | 2206-2212, 2480-2482 | LIVE |
| D8 | Discord link + clipboard/notification fallback | 1540-1560 | LIVE |

### E. Smart Auto Join (the headline feature)

| # | Step | Location | Status |
|---|---|---|---|
| E1 | Local-first check (don't leave a better server) | 2512-2520 | LIVE |
| E2 | Candidate collection from feed + cutoffs | 2521-2565 | LIVE |
| E3 | Descending sort, threshold filter, expiry skip | 2554-2595 | LIVE |
| E4 | Teleport with fallback to next candidate | 2595-2660 | LIVE |
| E5 | Background claim (non-blocking) | 2598-2645 | LIVE |
| E6 | Standby sniper when nothing qualifies | 2566-2580 | LIVE |
| E7 | Auto Steal | removed | comment at 1397/2666 |

### F. Key gate

| # | Feature | Location | Status |
|---|---|---|---|
| F1 | Remote key list (`keys.json`) | 4009-4035 | LIVE |
| F2 | Local 24 h auth (`AUTH_SAVE_FILE`) | 4040-4056 | LIVE |
| F3 | Verify UI + rotating crown | 4079-4266 | LIVE |
| F4 | "GET KEY (ADS)" → clipboard | 4291-4303 | LIVE |
| F5 | Periodic re-validation ("every 60 s") | banner line 7-8 | **not implemented** — one fetch at start/verify, no timer |

### G. Persistence

| Key | Path | Written by |
|---|---|---|
| settings | `tenshi_beta_ui.json` | `saveSettings` (1516-1523) |
| auth | `AUTH_SAVE_FILE` | key gate (4325-4340) |
| sightings | `tenshi_public_sighting_lifecycle_v1.json` | 3173-3185 |
| joined egg | `TeleportService:SetTeleportSetting('UNKNOWNJoinedEggV1')` | 1373-1390 |

---

## 3. The advertised "50 features"

All 50 live in five OOP modules (`MARVIN_Group1_Intelligence` … `MARVIN_Group5_Reliability`,
lines 337-1264). Each module is a plain table with `__index = self` and 10-12 methods.

**Verified status: DEAD.** Evidence:

* `MARVIN_Ultimate.new` (line 1255) is the only construction site, called once at line 1355.
* The result is stored (`D.ultimate`, `_G.__MARVIN_ULTIMATE`) and then **no method is ever
  called**: `intelligence`, `scanner`, `controlCenter`, `design`, `reliability` each match
  exactly one reference in the whole file — the assignment in `new`.
* No UI element, network path, scan path or auto-join path reads from the modules.

| # | Feature (as advertised) | Method + line | Status | Live equivalent in `createFinder` |
|---|---|---|---|---|
| 1 | Smart Decision Engine | `evaluateEgg` 353 | DEAD | ad-hoc ranking in E2-E3 |
| 2 | Opportunity Detector | `detectOpportunities` 381 | DEAD | none |
| 3 | Advanced Value Prediction | `predictTrend` 426 | DEAD | none |
| 4 | Smart Ranking Engine | `rankEggs` 441 | DEAD | `table.sort` at 2554 |
| 5 | Pattern Recognition | `recordSlotEvent`/`getHotspots` 452/463 | DEAD | none |
| 6 | Intelligent Item Comparison | `compareEggs` 474 | DEAD | none |
| 7 | Rare Item Intelligence | `analyzeRarity` 491 | DEAD | static rarity table at 2986 |
| 8 | Smart Recommendations | `recommendAction` 516 | DEAD | none |
| 9 | Dynamic Value Insights | `computeInsights` 533 | DEAD | none |
| 10 | Priority Detection | `detectPriorities` 567 | DEAD | expiry checks at 2588 |
| 11 | Multi-Layer Scanner | `executeMultiLayerScan` 610 | DEAD | single read at B1 |
| 12 | Deep Item Inspector | `deepInspect` 646 | DEAD | card renderer |
| 13 | Live Workspace Scanner | `scanWorkspaceVisuals` 666 | DEAD | none |
| 14 | Attribute Intelligence | `extractAttributes` 689 | DEAD | none |
| 15 | Missing Data Detector | `sanitizeMissing` 701 | DEAD | scattered `or 0` fallbacks |
| 16 | Invalid Data Detector | `validateNumeric` 722 | DEAD | `valid()` at 195 |
| 17 | Duplicate Intelligence | `deduplicateEntries` 731 | DEAD | `localStates` keyed merge |
| 18 | Scanner Profiles | `setProfile` 749 | DEAD | fixed 1 s cadence |
| 19 | Incremental Scanning | `isIncrementalChange` 758 | DEAD | `cardSignature` 3076 |
| 20 | Scan Accuracy Report | `generateAccuracyReport` 771 | DEAD | none |
| 21 | Ultimate Dashboard | `getDashboardSummary` 810 | DEAD | tab counters |
| 22 | Live Activity Feed | `pushActivity`/`getActivityFeed` 824/835 | DEAD | network feed (`feed`) only |
| 23 | Smart Event Timeline | `logTimelineEvent` 840 | DEAD | none |
| 24 | Custom Alerts Engine | `addAlertRule`/`checkAlerts` 853/857 | DEAD | none |
| 25 | Advanced Search Console | `filterEntries` 873 | DEAD | rarity filter only |
| 26 | Multi-Panel Workspace | `setActivePanel` 897 | DEAD | tabs D4 |
| 27 | Custom Dashboard Layout | `setLayoutMode` 903 | DEAD | none |
| 28 | Quick Actions Center | `dispatchQuickAction` 911 | DEAD | buttons call closures directly |
| 29 | Live Data Comparison | `computeTickerDelta` 924 | DEAD | none |
| 30 | Global Status Monitor | `updateStatus` 938 | DEAD | status label D7 |
| 31 | Cinematic UI Transitions | `getTransitionInfo` 994 | DEAD | TweenService (18 sites) |
| 32 | Interactive Animated Cards | `getCardStyle` 1005 | DEAD | `attachButtonMotion` 3638 |
| 33 | Dynamic Background Engine | `computeAmbientPulse` 1015 | DEAD | starfield 1860 |
| 34 | Advanced Theme Manager | `setTheme`/`getActiveTheme` 1022/1030 | DEAD | one hard-coded theme |
| 35 | Custom UI Scaling | `setScale` 1035 | DEAD | `sizeFactor` used live |
| 36 | Smooth Drag & Dock | `clampPosition` 1042 | DEAD | `keepVisible` 1498 |
| 37 | Notification Sound Profiles | `getSoundId` 1052 | DEAD | none (`Sound` appears twice, unused) |
| 38 | Customizable HUD | `getHUDState` 1063 | DEAD | none |
| 39 | Responsive Layout Engine | `getLayoutDimensions` 1071 | DEAD | `fitFinder` 1488 |
| 40 | Accessibility Controls | `toggleHighContrast` 1080 | DEAD | none |
| 41 | Adaptive Performance Engine | `evaluatePerformance` 1104 | DEAD | none (no FPS sampling) |
| 42 | Memory Usage Monitor | `getMemoryStats` 1118 | DEAD | none |
| 43 | Smart Update Scheduler | `scheduleChunked` 1128 | DEAD | `task.defer` used ad hoc |
| 44 | Background Task Manager | `registerConnection`/`cleanupAll` 1148/1153 | DEAD | no connection registry |
| 45 | Automatic Error Diagnostics | `captureError` 1167 | DEAD | `warn` in A3 only |
| 46 | Safe Recovery Engine | `wrapProtected` 1180 | DEAD | `pcall` scattered |
| 47 | Configuration Backup System | `backupSettings` 1193 | DEAD | single file, no backup |
| 48 | Compatibility Diagnostics | `diagnoseExecutor` 1203 | DEAD | inline `type(fn)=='function'` probes |
| 49 | Feature Dependency Checker | `checkModuleDependencies` 1224 | DEAD | asserts at B2 |
| 50 | System Health Center | `getSystemHealth` 1236 | DEAD | none |

**Consequence:** the README's "50 operational features" is currently a 928-line block of
unreachable code (lines 337-1264 ≈ 21 % of the file). The *behaviour* of roughly a third of them
is re-implemented, differently, inside `createFinder` — that duplication is the single largest
maintainability problem in the project.

---

## 4. Duplicated logic (exact list)

| Concern | Copies | Lines |
|---|---|---|
| Number parsing from text | 4 | `parseValue` 3869, `parseServersMinValue` 2217, `parseAutoJoinMinValue` 2245, `money` 188 |
| Number formatting | 3 | `money` 188, `displayedRate` 176, `fitFinanceText` 3090 |
| "is this a usable number" | 3 | `valid` 195, `computedRate` 198, inline `tonumber(...) or 0` (~40 sites) |
| Rarity/mutation tables | 4 | 2676 `weightPresentation`, 2697 `mutationNames`, 2911 `mutationSequence`, 2921 `mutationStyle` |
| Button styling | 3 | `styleGlassControl` 1934, `styleRaisedButton` 2787, `tint` 2795 |
| Scale/animation | 3 | `animateScale` 2029, `attachButtonMotion` 3638, `addButtonFeedback` 2019 |
| Full-tree restyling | 4 | `panel:GetDescendants()` at 1925, 2009, 2054, 3708 |
| HTTP capability probing | 2 | 1352 `requestFn`, 4268+ executor probes |
| Settings key lists | 2 | write 1521, read 1397-1470 |

---

## 5. External surface (everything the file talks to)

**Hosts**

| Host | Path | Purpose |
|---|---|---|
| `raw.githubusercontent.com/syss1211/Tenshi-script` | `/main/NYX-Finder-Config.json` | primary config (broadcast endpoint + room key) |
| `raw.githubusercontent.com/syss1211/Tenshi-script` | `/experimental/NYX-Finder-Experimental-Config.json` | telemetry/feature config |
| `raw.githubusercontent.com/farsazzat1113/marvin` | `/Marvin/keys.json` | key list |
| `raw.githubusercontent.com/farsazzat1113/marvin` | `/Marvin/UNKNOWN.lua` | self-update payload |
| `direct-link.net` | `/3852708/7hzx0OtX0UJe` | ad key gate |
| `discord.com` | `/users/1078459357185970268` | profile link |
| `dafont.com` | `/minecraft.font` | font attribution |
| `i.scdn.co` | image | UI asset |

**Executor APIs used:** `request` / `http_request` / `syn.request`, `writefile`, `readfile`,
`isfile`, `setclipboard` / `to_clipboard` / `Clipboard.set` / `syn.write_clipboard`,
`queue_on_teleport` (4 spellings), `loadstring`, `getgenv`, `getcustomasset`/`getsynasset` (live at 1594 and 2758; one remote-image
download is disabled behind `if false` at 2334-2340), `openurl`/`open_url`/`syn.open_url`.

**Globals written:** `getgenv().__MARVIN_RUNNING_JOB`, `_G.__MARVIN_ULTIMATE`.

---

## 6. Configuration surface

`tenshi_beta_ui.json` — **unversioned**, 9 keys written at line 1521:

```
myServer (bool) · minRank (0..6) · rarityMenu ('mythic-up-v1') · serversMinValue (1e9..5e10)
autoJoinMinValue (1e9..5e10) · autoJoin (bool) · autoExecute (bool) · sizeFactor (0.75..1.25)
sizePercent (int) · panel[4] · icon[4]
```

Read back at 1397-1470 with 9 independent `if type(...)` checks; a single corrupt key silently
falls back to its default while the others survive.

---

## 7. UI inventory (live)

ScreenGui → panel (`402 px` glass card) → header (title + Discord strip) → body tabs
(`ALL SERVERS` / `MY SERVER`) → scroll list of egg cards → footer (settings, auto-join, threshold
inputs) → overlay (settings) ; plus a separate launcher icon with its own drag state.
Per card: name, mutation glyph, rarity label, rate, slot, join button, timer.

---

## 8. What the audit did **not** find

* No credential harvesting: no reads of Discord tokens, cookies, `LocalAppData`, browser stores,
  `HttpService:GetSecret`, or `.ROBLOSECURITY`.
* No hidden endpoints: every URL is a literal in the file (§5); the only dynamic host comes from
  the third-party config, whose format is validated (`^https://[%w%.%-]+$`) but **not allowlisted**.
* No `loadstring` of anything except the project's own raw GitHub URL (self-update / auto-exec).

These negatives matter for the roadmap: the risk here is *supply chain and self-replication*, not
data theft.

---

## 9. Limits of this audit

* No part of the script was executed in Roblox or an executor (project constraint).
* Timing/perf claims are static analysis of the code shape, not measurements.
* Game-specific module contracts (`Client.EggState`, `Data.Assets`, …) are external and unknown;
  the audit treats them as opaque.
* `UNKNOWN.obfuscated.lua` is not audited separately: it decodes byte-for-byte to `UNKNOWN.lua`
  apart from the Smart-Join declaration move (see `CODIUM_VS_UNKNOWN_COMPARISON.md` §4).
