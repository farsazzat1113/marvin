# StealAnEggg.txt — Deobfuscated

> **Public-export redaction:** Identified MCP credentials, an embedded encryption key, and a signed CDN URL parameter have been replaced in the decoded source, hex logs, and re-packed original payload. Authentication and the signed asset link will not work with those values. See `../PROJECT_HANDOFF.md` for details and limitations.

Original input before public-export redaction: `StealAnEggg.txt` (701,602 bytes, 3 lines)

```
-- This file was protected using Luraph Obfuscator v15.2 [https://lura.ph/]
return setmetatable({[94]=buffer.writeu32, u=[==[LPH!...]==], ... },{}):V()(...);
```

## What was in the repo before

This repo (`marvin`) already contained a *different* script:

- `UNKNOWN.lua` — clean source, “Shared Egg Finder + Cloudflare Key Gate”, Public v0.4.3 / UI20
- `UNKNOWN.obfuscated.lua` — same script, base64-VM obfuscated, v0.6.0 / UI31

`StealAnEggg.txt` is **not** that script. It is **Chilli Hub** (a.k.a. ChilliFinder / SAE — Steal An Egg), Luraph-protected. The deobfuscated output below is that script, not a re-obfuscation of `UNKNOWN.lua`.

## How it was deobfuscated

### Stage 1 — Luraph decompressor (in the file itself, in plain Lua)

The outer file is a single `setmetatable({...},{}):V()()` call. The table contains:

- `u` — 320 KB blob starting `LPH!`
- `S` — a second blob starting `LPH-`
- `V` / `K` — the decompressor. `K` is an arithmetic/range coder
  (`buffer.readu8`, `buffer.readu32`, `buffer.writeu8`, …),
  `V` is a small state machine that calls `K` repeatedly,
  builds a buffer of exactly **935,249 bytes**, then does
  `loadstring(buffer.tostring(buf), "Luraph")`.

That decompressor was run under a stock **Luau 0.748** interpreter
(built from `luau-lang/luau` source, since release binaries are not
reachable from this sandbox) with `loadstring` hooked to dump its
argument. Result: stage-2, 935,249 bytes of Lua source.

### Stage 2 — second Luraph VM

Stage-2 is again `return setmetatable({...},{}):xl(...)`, with
**249 table entries**:

- ~190 VM opcode handlers (`bl`, `Sl`, `fl`, `tE`, `t`, `p`, `a`, `Hl`,
  `YE`, `Il`, `ul`, `ol`, `Vl`, `Yl`, `ql`, `Dl`, `ml`, `xl`, `Ql`,
  `dl`, …) — a register VM that reads bytes with `buffer.readu8`
  (`q[54]`) and dispatches on a state number `t`/`H`.
- buffer / string / table / bit32 function slots
  (`[54]=buffer.readu8`, `[86]=buffer.writeu32`, `[71]=bit32.bxor`, …)
- a few crypto / anti-tamper closures (`[38]`, `[77]`, `[82]`, `[9]`,
  `[35]`, `[72]`, … — the `%268435456` LCG loops)
- **three entries that are the original, non-virtualized code**

The stage-2 table was parsed with the **Luau AST parser**
(`Luau::Parser::parse`, `AstExprTable::items`) to get exact
byte offsets for every entry, then the innermost function of each
original entry was extracted by AST location:

| Stage-2 key | Minified size | Innermost body | What it is |
|---|---|---|---|
| `[27]` | 2,434 B | 2,369 B | Loading screen (`ChilliHubLoading`, `ChilliCanvasHold`, `getgenv().ChilliHubLoadStep`) |
| `[62]` | 89,380 B | 89,307 B | UI library — returns table `w` (`Window`, `Notify`, `errs`, `q`, `N`, `tw`, `dec`, `enc`, `rd`, `wr`, `s2v`, …) |
| `[5]`  | 709,201 B | 709,115 B | Main script — `local W = {}` service/state table, all features |

All other entries are VM handlers / crypto and were discarded.

### Stage 3 — beautify

Each innermost body was beautified with `luamin.Beautify`
(`lua-format` npm package, `RenameVariables=false`,
`SolveMath=false`, 4-space indent). All three outputs parse
cleanly with `luau-compile --only-parse`.

Variable names are still the obfuscator's short names
(`W`, `I`, `p`, `J`, `x`, `V`, `Z`, `Y`, `r`, `t`, `M`, `L`, …).
Renaming them semantically would require manual analysis of
~47k lines; the structure, strings, URLs and logic are intact.

## Files in this folder

| File | Lines | Contents |
|---|---|---|
| `01_loading.lua` | 118 | Loading screen. Sets `getgenv().ChilliCanvasHold`, builds the “Chilli Hub / Loading part N / 10” bar in `CoreGui`, reads/writes `ChilliLibrary/SAE_LoadProgress.txt`, defines `getgenv().ChilliHubLoadStep`. |
| `02_ui_library.lua` | 6,082 | UI library. `local w = {}; do … end; return w;` — window/tab/section/row system, toggles, sliders, dropdowns, canvas, notifications, config export/import. |
| `03_main.lua` | 41,035 | Main script. `local W = {};` — services, module loader (`W[34]`, `W[39]` Networking), remote wrappers (`W[9]`, `W[22]`), character helpers (`W[8]`, `W[15]`), and 61 feature registrations (see below). |
| `../StealAnEggg.deobf.lua` | 47,285 | All three parts combined in one file (Part 1 in `do…end`, Part 2 as `local UI = (function() … end)()`, Part 3 in `do…end`), with headers. Parses cleanly under Luau. |

## What the main script does (from the deobfuscated code)

Feature registrations in `03_main.lua` (`Z("…", function() … end)`):

```
00_core#1, 00_core#2, 02_admin#1, 05_swap#1,
10_steal#1, 10_steal#2, 12_hud#1, 14_pred#1, 15_hop#1,
20_farm#1 … 20_farm#8, 21_eggs#1, 22_prio#1,
31_bloom#1, 31_bloom#2, 34_star#1, 35_stage#1, 36_admin#1,
37_banjo#1, 38_world#1, 39_sky#1, 40_esp#1, 40_esp#2,
41_move#1, 41_move#2, 42_combat#1, 43_alien#1, 44_tundra#1,
47_farmhud#1, 49_lang#1, 50_system#1 … 50_system#4   (61 total)
```

Notable strings / endpoints found in the deobfuscated code:

- `https://chillihub.pro/…` — hub site, `/roblox-mcp/egg`, `/shrine`, `/hubpromo.js`, `/lang/`
- `https://raw.githubusercontent.com/tienkhanh1/spicy/main/Chilli.lua`
- `https://raw.githubusercontent.com/tienkhanh1/Venyx/main/VenyxHub`
- `https://raw.githubusercontent.com/tienkhanh1/spicy/refs/heads/main/DiscordLink`
- `https://api.luarmor.net/files/v4/loaders/130307ddb90b87125e0a381843ee1563.lua`
- `https://discord.gg/CJK4bs2mgT`, Discord webhook regex
  `https://[%w%.]*discord[%w]*%.com/api/webhooks/%d+/[%w%-_]+/…`
- `https://thumbnails.roblox.com/v1/assets?…`, `…/users/avatar-headshot?…`
- `https://games.roblox.com/v1/games/%d/servers/Public?…` (server hop)
- Local state: `ChilliLibrary/SAE_*.txt|json`
  (`SAE_LoadPart.txt`, `SAE_LoadProgress.txt`, `SAE_LoadErrors.txt`,
  `SAE_AutoHop.json`, `SAE_Priority.json`, `SAE_tzTundra.txt`, …)
- `getgenv().ChilliHubSaeCleanup`, `ChilliHubLoadStep`,
  `ChilliCanvasHold`, `ChilliHubLoading`
- Game modules loaded via `W[34]`: `Client.EggState`, `Data.Assets`,
  `Shared.Modules.Mutations`, `Shared.Save`, `Shared.Util.AreaEggCycle`,
  `Client.AreaEggResetWall`, `Client.PlotState`, `Shared.Util.EggRecords`,
  `Shared.Util.FuseKernel`, `Data.Bases`, `Data.Treadmills`, `Data.Trails`,
  `Data.Gears`, `Data.Areas`, `Data.WispQuests`,
  `Shared.Modules.ButterflyCatalog`, `Packages.FormatNumber.Simple`
- Steal messages: `"Egg went back to its nest"`,
  `"The carrier got away with the egg"`, `"No bat to take it back"`,
  `"Pet bag is full"`, `"Stole "`, `"Dropped … at the safe zone"`,
  `"Sent … home"`, `"High ping: egg went back to nest"`,
  `"Low FPS: egg went back to nest"`, `"Island Wars: moving to the centre"`, …

## Reproducing

1. Build Luau from source (release assets are not reachable from
   some sandboxes):
   ```sh
   curl -L https://codeload.github.com/luau-lang/luau/tar.gz/refs/tags/0.748 | tar xz
   cd luau-0.748 && make config=release luau luau-compile -j4
   ```
2. Hook `loadstring`, run `StealAnEggg.txt`, dump the 935,249-byte
   argument → stage-2.
3. Parse stage-2 with `Luau::Parser`, walk
   `return setmetatable(table):xl()` → `AstExprTable::items`,
   extract entries `[27]`, `[62]`, `[5]`, then their innermost
   `AstExprFunction` bodies by AST location.
4. Beautify each body (`luamin.Beautify`, `RenameVariables=false`).

The C++ AST extractor and the `loadstring`-hook harness used for
this deobfuscation are not committed — they were throwaway tools
in `/tmp` — but the steps above are sufficient to reproduce it.
