# Legacy Finder subsystem — verbatim extraction for compatibility review

**Extracted:** 2026-11-30 · **Source:** `UNKNOWN.lua` (4,356 lines, sha256
`d0a546c0215535a89b411892ff18f61157cbfbcf999ddcb2884ddb6994f39790`, primary
branch `ae38e72a`, unchanged by this work).
**Extract:** `finder-extract.luau` — 2,952 lines across three blocks, each
byte-identical to the cited source range (round-trip verified; per-block
SHA-256 below). Separator comment lines are the only added content.
The original file was not modified.

## Extracted blocks (exact line ranges)

| Block | Lines | SHA-256 of block | Contents |
|---|---|---|---|
| A | 66–334 | `5110b2e1a321411d21d5a29eed9098f66a4415d34a7eeddc427a09afef0d2b29` | **[2] FINDER CORE** — services (`Players`, `ReplicatedStorage`), player/PlayerGui resolution, boot `ScreenGui` + startup notice, `alive` flags, UI factories (`make`, `label`), and Finder helpers: `module`, `numberField`, `modelFor`, `displayedRate`, `money`, `valid`, `computedRate`, `compare`, `canonical`, `isHalloweenEgg`, `resolveSpec`, `eventTraits`, `meshSignature`, `uniqueMatch`, `readTraitNames` |
| B | 1267–3844 | `a8ce36509d188b3e704eeadb2acdb7b4cc369b4ad4aefcb044ae77446e6cc0cf` | **[3-5] `createFinder(D)`** — the complete Finder UI + network + renderer: settings/threshold state, dynamic config, `network`, `headers`, feed `refresh` (server discovery, ≤30 pages with cursor dedupe), Smart Join, renderer + egg cards, join handlers, status/broadcast/render loops |
| C | 3847–3951 | `b7d9cbaa7869940ddb8489b675fcce75f684e50fada2e245dcadb6657a17d836` | **[6] SCAN LOOP** — `run()` reads field eggs from game modules once per second and feeds the UI/broadcast workers; startup retry wrapper. (The trailing `end` at line 3952 closes the outer `startUnknown()` wrapper, not the Finder.) |

The whole subsystem ran inside `startUnknown()` (defined line 21, ends 3952).

## How the Finder works (short)

1. **Boot** (block A): resolves the local player and `PlayerGui`, builds the
   overlay `ScreenGui` and a startup notice, defines helper functions.
2. **Scan** (block C, `run()`): once per second reads the game's own egg state
   via `Client.EggState.ReadFieldEggs()`, maps records through
   `Data.Assets.Directory` (name/rarity/icon), prefers the **displayed income
   scraped from the 3D model's text labels**, falls back to a computed
   estimate (`computedRate`), and publishes the result through
   `entries()`/`ready()` callbacks — entries are exposed only while the last
   scan is under 10 seconds old.
3. **Discovery** (block B, `refresh()`): pages a remote "Finder API"
   (`config.endpoint .. '/v1/eggs'`, cursor `nextOffset`, max 30 pages,
   duplicate-page protection), merging server-reported egg sightings into the
   local list after `publicEntryAllowed` filtering.
4. **Display** (block B, `renderOnce`/card renderer): merges local and feed
   entries, filters by search/rarity/thresholds, sorts by value (key
   tiebreak), renders cards with JOIN buttons; **F** toggles the panel.
5. **Smart Join** (block B): when enabled, picks a qualifying remote server
   above the local best and teleports via `TeleportService`, with cooldown
   and status reporting.

## Dependencies

### Executor-only (identified — NOT reproduced, must be replaced or removed)
- `readfile`/`writefile`/`isfile` — settings (`tenshi_beta_ui.json`) and
  public-sighting persistence (`tenshi_public_sighting_lifecycle_v1.json`,
  block B `:1300`).
- `request` / `http_request` / `syn.request` — `requestFn` (`:1352`), used by
  config load, feed `refresh`, broadcast `report()`, feature sync.
- `getgenv` — shared runtime stop handle (block A `:133`) and `_G.__MARVIN_ULTIMATE` export (`:1357`).
- `syn.open_url` — Discord button (`:1542`).
- (`queue_on_teleport` family and `gethui`/`syn.write_clipboard` appear only
  in the excluded bootstrap and key-gate regions.)

### Private game access (identified — works only inside the target game)
- `module()` requires of game ModuleScripts: `Client.EggState`
  (`ReadFieldEggs`), `Data.Assets` (`Directory`), `Shared.Types.AreaEggs`
  (`.States`), `Shared.Modules.Mutations` (`EarningsFor`),
  `Shared.Util.EggRecords` (`WeightKg`), `Shared.Util.AreaEggCycle`.
- `workspace.AreaEggSlotsClient` model lookup (`modelFor`) and 3D-model
  `TextLabel` scraping (`displayedRate`).

### External network (identified — third-party service)
- Remote config (`loadConfig`, `:2329`) supplying `config.endpoint` /
  `roomKey`; Finder API `GET /v1/eggs` (`:2417`); broadcast `report()`
  (:2358, “Tenshi broadcast”); `optionalFeatureSync` (`:2296`); join
  notifications (`:2598–2617`, `:3556–3569`). Header `X-NYX-Room` carries the
  room key (`:2345`). **No endpoint URL or credential literal exists in the
  file** — the endpoint arrives via remote config; a credential-pattern scan
  of the extract found only false positives (rarity name “Secret”, color
  palettes, one embedded PNG button asset).

### Referenced but not included
- `MARVIN_Group1..5` / `MARVIN_Ultimate` (lines 339–1266): constructed once
  inside `createFinder` (`:1355`), exported to `_G`, **no methods called**
  within the Finder. Excluded as non-Finder code with documented defects.
- `settings` table fields (`autoJoin`, thresholds) — loaded from executor
  file storage; see executor-FS dependency above.

### Legitimate Roblox APIs (portable)
- `TeleportService` (incl. `GetTeleportSetting` persistence), `HttpService`
  (JSON/UrlEncode), `TextService`, `UserInputService`, `Players`,
  `ReplicatedStorage`, `workspace`, `Instance` UI.

## Excluded regions (not Finder, by design)

| Lines | Region | Reason |
|---|---|---|
| 21–64 | [1] bootstrap auto-execute (`queue_on_teleport` + remote `loadstring`) | Remote code execution; identified, not reproduced |
| 339–1266 | MARVIN Group 1–5 + Ultimate controller | Non-Finder helper library; inert within the Finder; documented defects |
| 3953–4356 | [7] key gate (Linkvertise ad-key, `keys.json`, clipboard, hover) | Credential/monetization gate; excluded |
| 1–20, 3952 | script wrapper/`startUnknown` shell | Structural only |

## Missing or external dependencies (for any reuse attempt)

1. The **remote Finder API service** (config host + `/v1/eggs` + broadcast
   sink) — third-party, not in this repository, not reproducible.
2. The **target game's internal modules and workspace layout** — private to
   that experience; reading them from an injected script is unauthorized
   access (the first-party release replaces this with owner-tagged
   attributes).
3. **Executor runtime** (`request`, `readfile`/`writefile`, `getgenv`,
   `syn.*`) — unauthorized; identified above, not reproduced.
4. `keys.json` / Linkvertise key gate — excluded entirely.
