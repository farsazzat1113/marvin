# PROJECT HANDOFF — MARVIN / Chilli Hub Deobfuscation Export

**Original local archive:** `MARVIN_CHILLIHUB_COMPLETE_EXPORT.zip` (not published; contains unredacted data)
**Date:** 2026-11-30 (UTC, user timezone)
**Prepared for:** handoff to another AI assistant for complete review. This document is a master report. The public copy preserves the files listed in §3 except for the explicitly documented credential redactions below.

---

## Public export: security redactions and important limitations

This is the **redacted public copy**, not a byte-for-byte copy of the user's original upload or the original local ZIP. The original ZIP is intentionally not included in this branch because it contains credentials.

- A hardcoded MCP access token, MCP signing secret, and shrine-service message-encryption key were replaced wherever they appeared in decoded source, documentation, and the hexadecimal dump. In source they are replaced by same-length underscores; this preserves source lengths and AST offsets but makes the corresponding integrations nonfunctional.
- A signed Discord CDN asset URL's `hm` signature was replaced by same-length zeroes. Its previously signed asset URL may no longer work.
- The Luraph `u` payload in `original/StealAnEggg.txt` was decoded, the same values were redacted in its stage-2 source, and it was recompressed and encoded. Thus this file is **not** a verbatim original, even though the decoded non-secret bytes are preserved. The `tools/dump1.lua` and `tools/probe.lua` embedded copies were updated to match. The second `S` payload was retained unchanged.
- These redactions also apply to the combined and split deobfuscated source, `intermediate/stage2.lua`, `intermediate/inner5.lua`, `intermediate/dump1_out.txt`, `tools/dump2.lua`, and this report. The unchanged secondary VM payload is opaque; automated scanning cannot guarantee that it contains no other unidentified encoded credentials.
- The original ZIP manifest contained **28 regular files and four directory entries** (32 entries, not 32 regular files). All 28 files are included in this public export. Git represents the four directories through their contents, not as separate files.
- Pre-redaction sizes, historical tests, and offsets are labelled as such below. Current primary-file hashes reflect this redacted copy. The original MARVIN project files were not modified. The deobfuscated source is for analysis, not a verified drop-in runnable program.

---

## 1. Project overview

The repository is `farsazzat1113/marvin` — “MARVIN Ultimate”, a single-file Roblox UI script (Shared Egg Finder + key system), containing:

- `UNKNOWN.lua` (296,666 B) — clean source, “Shared Egg Finder + Cloudflare Key Gate”, Public v0.4.3 / UI20
- `UNKNOWN.obfuscated.lua` (437,924 B) — same script, base64-VM obfuscated, v0.6.0 / UI31
- `README.md`, `keys.json`, `assets/marvin_photo_background.jpg`, `design/marvin-dashboard-preview.html`

The task in this session was **not** to modify that script. The user uploaded a separate file, `StealAnEggg.txt` (701,602 B, 3 lines), protected with **Luraph Obfuscator v15.2**, and asked for deobfuscation (`.deobf`).

`StealAnEggg.txt` is a different script: **Chilli Hub / ChilliFinder / SAE — Steal An Egg**. The deobfuscated output is that script, recovered from the Luraph VM. No original repository files were overwritten, modified, or deleted in this task; all deobfuscation output is new files (`StealAnEggg.deobf.lua`, `deobf/*`, this `PROJECT_HANDOFF.md`, and the export ZIP).

---

## 2. What was completed

1. **Identified the protection.** File header: `-- This file was protected using Luraph Obfuscator v15.2 [https://lura.ph/]`, followed by `return setmetatable({[94]=buffer.writeu32, u=[==[LPH!…]==], …},{}):V()(...);`
2. **Built a Luau interpreter from source.** Release binaries (`release-assets.githubusercontent.com`) are not reachable from the sandbox, so Luau 0.748 was built from `https://codeload.github.com/luau-lang/luau/tar.gz/refs/tags/0.748` with `make config=release luau luau-compile -j4` (gcc 12.2). This gave a native `buffer` library, `loadstring`, and a Luau parser/compiler for verification.
3. **Stage-1 decompression (dynamic).** Hooked `loadstring` in Luau, ran `StealAnEggg.txt`. The in-file decompressor (`V`/`K`, arithmetic range coder, `buffer.readu8/readu32/writeu8`, `table.pack/move`, `string.gsub/sub`) decompressed a **935,249-byte** Lua chunk and called `loadstring(buf, "Luraph")`. The hooked argument was dumped as hex and decoded → `stage2.lua` (935,249 B, single line).
4. **Stage-2 VM analysis (static).** Stage-2 is again `return setmetatable({...},{}):xl(...)` with **249 table entries**: ~190 VM opcode handlers (`bl`, `Sl`, `fl`, `tE`, `t`, `p`, `a`, `Hl`, `YE`, `Il`, `ul`, `ol`, `Vl`, `Yl`, `ql`, `Dl`, `ml`, `xl`, `Ql`, `dl`, …), buffer/string/table/bit32 slots (`[54]=buffer.readu8`, `[86]=buffer.writeu32`, `[71]=bit32.bxor`, …), crypto/anti-tamper closures (`[38]`, `[77]`, `[82]`, `[9]`, `[35]`, `[72]`, … `%268435456` LCG loops), and **three entries containing original, non-virtualized code**.
5. **AST extraction.** Wrote C++ programs against the Luau AST API (`Luau::Parser::parse`, `AstExprTable::items`, `AstExprFunction`) to get exact byte offsets for every stage-2 entry and for the innermost function of each original entry. Extracted:
   - `[27]` — loading screen, 2,369 B innermost
   - `[62]` — UI library, 89,307 B innermost
   - `[5]` — main script, 709,115 B innermost
6. **Beautification.** Beautified each innermost body with `luamin.Beautify` (`lua-format` npm, `RenameVariables=false`, `SolveMath=false`, 4-space indent). All outputs parse cleanly with `luau-compile --only-parse`.
7. **Documentation.** Wrote `deobf/README.md` (deobfuscation process, file map, endpoints) and this `PROJECT_HANDOFF.md`.
8. **Export packaging (this task).** Collected all created files plus the throwaway tools/intermediates from `/tmp`, assembled them into `MARVIN_CHILLIHUB_COMPLETE_EXPORT.zip` preserving directory structure, verified the ZIP (see §9).

---

## 3. Exact list of extracted files

### 3.1 Primary deliverables (in public export root / `deobf/`; redacted hashes)

| # | Path in ZIP | Size (bytes) | Lines | SHA-256 |
|---|---|---|---|---|
| 1 | `StealAnEggg.deobf.lua` | 1,504,762 | 47,285 | `b0aceab67deed6f9f924011491a892ba3bc4c572be3989a389f2366326100799` |
| 2 | `deobf/01_loading.lua` | 3,552 | 123 | `f4db8648c2ff80e0c77afe5dbb8476c0227e0e425d349ce28f955cd7021ccedf` |
| 3 | `deobf/02_ui_library.lua` | 184,866 | 6,089 | `f08c9c6f2b4ea56b4af6762a1940fa0aaed781518b96e721ff059ac1caee1b93` |
| 4 | `deobf/03_main.lua` | 1,315,217 | 41,043 | `9d765dd8723b4e460d44ec7fba79a0f9333aae2f5106fbf9c684103522800be2` |
| 5 | `deobf/README.md` | 7,932 | 149 | `fcf6cd45cce97b6de67bb4f2377666f2cf9ac7b8532a2ba236cf091a017aea06` |
| 6 | `PROJECT_HANDOFF.md` | — (this file) | — | — |

`StealAnEggg.deobf.lua` is the combined file: Part 1 (loading) in `do…end`, Part 2 (UI) as `local UI = (function() … end)()`, Part 3 (main) in `do…end`, with headers. It parses cleanly under Luau. The three `deobf/0*.lua` files are the same parts individually, each with a header comment.

### 3.2 Original / intermediate inputs (in ZIP under `original/` and `intermediate/`)

| Path in ZIP | Size | Description |
|---|---|---|
| `original/StealAnEggg.txt` | 701,361 B | Redacted and re-packed copy of the user-uploaded Luraph v15.2 file; not byte-for-byte original (original input: 701,602 B) |
| `intermediate/stage2.lua` | 935,249 B | Stage-1 decompressor output (stage-2 VM source), dumped via `loadstring` hook |
| `intermediate/stage2_items.txt` | 6.7 KB | AST dump: all 249 stage-2 table entries with key, type, begin/end columns |
| `intermediate/stage2_inner.txt` | 9.8 KB | AST dump: innermost-body begin/end columns per entry |
| `intermediate/inner27.lua`, `inner62.lua`, `inner5.lua` | 2.4 KB / 88 KB / 693 KB | Minified innermost bodies, pre-beautify |
| `intermediate/V.lua`, `K.lua` | 2.0 KB / 2.7 KB | Stage-1 decompressor functions `V` and `K` extracted textually |
| `intermediate/dump1_out.txt`, `probe_out.txt`, `dump2_out.txt` | 1.8 MB / 722 B / 91 B | Luau run logs (hex dump, probe, stage-2 failure without Roblox mocks) |

### 3.3 Tools / parsers / supporting scripts (in ZIP under `tools/`)

| Path in ZIP | Description |
|---|---|
| `tools/extract_ast.cpp` | C++ program using `Luau::Parser` + `AstExprTable` to dump all 249 stage-2 entries with byte offsets |
| `tools/extract_inner.cpp` | C++ program to find the innermost `AstExprFunction` of each entry and dump its body offsets |
| `tools/format.cpp` | C++ program using `Luau::prettyPrint` (tested; preserves original formatting, not a formatter — superseded by luamin) |
| `tools/extract.py` | First Python tokenizer attempt (superseded by the C++ AST extractors; kept for completeness — fails on Luau if-expressions, see §8) |
| `tools/dump1.lua`, `probe.lua`, `dump2.lua` | Luau harnesses that hook `loadstring`, dump the decompressed chunk as hex, and return a dummy function |
| `tools/test.lua` | Luau globals probe (`io`, `buffer`, `loadstring`, `game`, …) |
| `tools/beautify.js` | Node script using `lua-format`/`luamin.Beautify` (`RenameVariables=false`) to beautify the three chunks |
| `tools/t.cpp` | Minimal Luau AST `as<T>()` compile test |

Build commands for the tools are in §5.3.

### 3.4 Repository files NOT included / NOT modified

`UNKNOWN.lua`, `UNKNOWN.obfuscated.lua`, `README.md`, `keys.json`, `assets/`, `design/` — pre-existing repo files, untouched by this task, **not** duplicated in the ZIP (they are not part of the deobfuscation work product). The ZIP is a work-product export, not a full repo clone.

---

## 4. The identified features

### 4.1 Count clarification: 53 true registrations, 61 raw `Z("…")` matches

A raw regex `Z\("([^"]+)"` over `03_main.lua` returns **61** matches. Eight of those are **false positives** — `Z` is also a local helper used for UI construction (`Z("TextBox",…)`, `Z("Password",…)`, `Z("YOURS",…)`, `Z("CHAT",…)`, `Z("SENT",…)`, `Z("OPEN",…)`, `Z("MATCHED",…)`, `Z("REQUEST",…)` in the shrine/trade UI). The remaining **53** are true feature registrations of the form `Z("name", function() … end)`. The table below lists all 53, in source order, with descriptions inferred from the code (tab names `Jy["…"]`, UI labels `:Toggle/:Button/:Text/:Dropdown("…")`, key strings, and remote names). Descriptions marked “inferred” are based on code context, not on comments in the original (the original has no comments).

### 4.2 Feature table (53 registrations)

| # | Registration | Description (inferred from code) |
|---|---|---|
| 1 | `00_core#1` | Core: rarity-gradient cache (`Assets/UI/RarityGradients`, `UIGradient`/`RarityGradient`), asset/icon tables. |
| 2 | `00_core#2` | Core: rarity directory (`Assets.Directory`, `RarityNumber`/`Rank`, names like Forest/Desert/Snow), rarity ordering helpers. |
| 3 | `02_admin#1` | Admin UI theme: fonts (`GothamSSm`, `rbxassetid://12187365977`), LIVE badge colors, admin tab/section scaffolding. |
| 4 | `05_swap#1` | Character swap / rig sync: `Humanoid.Died`, `RE/RigSync/Refresh`, Teleport/Shield handling, god-mode health restore (`W[25].god`). |
| 5 | `10_steal#1` | Steal core: `RE/EggWorld/FieldEggRedeemVerdict` listener, stolen counter (`W[46].stolen`), “Auto Steal” tab wiring. |
| 6 | `10_steal#2` | Steal UI: “Anti Guard” toggle (`Anti Guard Enabled`, `W[25].antiGuard`), “Drop Eggs At Safe Zone” (`dropSafe`), steal timing (`W[20].stealSec`). |
| 7 | `12_hud#1` | HUD: TweenService/CoreGui overlay showing Best Rarity, Biggest Weight, etc.; rarity colors (Spectral, Alien, Musical, DarkMatter). |
| 8 | `14_pred#1` | Prediction: egg state/records/fuse/mutation module proxies (`EggState`, `EggRecords`, `Assets`, `FuseKernel`, `Mutations`), value prediction tables. |
| 9 | `15_hop#1` | Auto server hop: `ChilliLibrary/SAE_AutoHop.json`, visited-server expiry (1800 s), `games.roblox.com/v1/games/%d/servers/Public` query, “Egg Finder” tab. |
| 10 | `20_farm#1` | Farm — Auto Place Egg: `qy({name="Place", mover=true…})`, “Pen Status”, “Place Egg Rule/Order”, “Place Rarities”, “Place Specific Eggs”. |
| 11 | `20_farm#2` | Farm — Auto Hatch & Equip: “Hatch Min Rarity”, “Min/Max Hatch Value”, “Hatch Specific Eggs”, `RF/Haul/FetchWearBestStatus`, `RF/Haul/WearBest`. |
| 12 | `20_farm#3` | Farm — Keep Eggs: “Keep Eggs Info” (“Kept eggs are never placed, hatched or sold”), “Keep Rarities”, “Keep Min Value”, `W[20].RANY`. |
| 13 | `20_farm#4` | Farm — Auto Mutation: mutation list (Fractured, Scrambled, Enchanted, Nitro, Spectral, Alien/Abducted, Dark Matter, Thunderous, Blacklisted, Copper, GreatBloom/Spirit Bloom), “Mutate Status/Min Rarity/Min Value/Target Eggs”. |
| 14 | `20_farm#5` | Farm — Auto Treadmill + Admin Treadmill: `qy({name="Treadmill"…})`, “Auto Treadmill”, “Use Admin Treadmill”. |
| 15 | `20_farm#6` | Farm — Auto Sell: `qy({name="Sell"…})`, sell rules (“Rarity Only”, “Value Only”, “Rarity And/Or Value”), “Sell …”. |
| 16 | `20_farm#7` | Farm — Auto Favorite: “Favorite Preview”, “Favorite Pets Now”, “Favorite Rule/Min Rarity/Mutations”, `favTx`. |
| 17 | `20_farm#8` | Farm — Auto Fuse Machine: “Fuse Preview”, “Fuse Priority Mode”, “Pets To Use”, “Max Rarity to Fuse”, “Specific Species to Fuse”, `fuseTx`. |
| 18 | `21_eggs#1` | Eggs: `GoTo` helper, egg value/rarity tables, egg navigation. |
| 19 | `22_prio#1` | Priority / Steal Filter: “StealFilter”, “Steal Filter Eggs”, priority egg list UI. |
| 20 | `31_bloom#1` | Butterfly Bloom: “Catch Butterflies”, colors Golden/Purple/Blue/Green, “Butterfly Bloom” tab. |
| 21 | `31_bloom#2` | Butterfly Bloom — Wisp: “Wisp Status”, Wisp quests (`Data.WispQuests`). |
| 22 | `34_star#1` | Shooting Star: “Shooting Star Status”, Star tab. |
| 23 | `35_stage#1` | Stage: field/stage tables, stage progression helpers. |
| 24 | `36_admin#1` | Capture The Egg (admin event): “Capture The Egg” tab, Model handling. |
| 25 | `37_banjo#1` | Banjo: `CollectionService`, `RE/BanjoCricket/Effect`, banjo event handling. |
| 26 | `38_world#1` | World: Dawn, `Steal:filter`, BasePart/Instance scanning, world state. |
| 27 | `39_sky#1` | Skyfall / Storm: “Black Market” tab, `RE/StormheartCave/Rockfall`, `RE/StormheartCave/Rush`, Skyfall/Storm. |
| 28 | `40_esp#1` | ESP — Inventory Values: CoreGui ESP, fonts, inventory value overlay. |
| 29 | `40_esp#2` | ESP — second overlay: ScreenGui/CoreGui Frame ESP. |
| 30 | `41_move#1` | Movement — Speed Boost: “Speed Boost”, `boostOn`, “Boost Speed”. |
| 31 | `41_move#2` | Movement — Invisibility: `invisPin`, `InvisApplied` attribute, Tool handling, `RF/Treadmill/AskDoff`. |
| 32 | `42_combat#1` | Combat: Humanoid/HumanoidRootPart, `IsTrapped`, `InBossArena`, boss arena helpers. |
| 33 | `43_alien#1` | Alien Biome: “Alien Biome”, “Priority Rotation”, “Alien Status”, “Save Spot Here”, “Rotation Status”, `Shared.Util.Fishing`, `AlienRods`, `AlienLagoon`. |
| 34 | `44_tundra#1` | Frozen Crossing / Tundra: “Frozen Crossing Status”, `FrozenCrossing/Map/State/Phase`, `ChilliLibrary/SAE_tzTundra.txt`. |
| 35 | `47_farmhud#1` | Farm HUD: UserInputService, Stats, logo, CoreGui farm HUD. |
| 36 | `49_lang#1` | Language: `https://chillihub.pro/lang/`, English / Tiếng Việt / Bahasa Indonesia / …, `langUI()`. |
| 37 | `50_system#1` | System — Teleport/Server: “Server Hop”, “Join Job ID”, “Copy Current Job ID”, “Rejoin Server”, `__ChilliAutoLoadScriptEnabled`, `queue_on_teleport`. |
| 38 | `50_system#2` | System — Discord Webhook: “Discord Webhook”, “Notify On”, “Webhook Min Rarity/Value/Eggs”, “Fished Egg Min Value”, `https://discord.com/api/webhooks/...`, `ChilliLibrary/SAE_Webhook.txt`. |
| 39 | `50_system#3` | System — FPS Cap: “FPS Cap”, `fpsCap`, “ FPS”, Enabled. |
| 40 | `50_system#4` | System — Target Areas: “Target Areas”, “Target Specific Eggs”, “Place Rarities”, “Place Specific Eggs”. |
| 41 | `quickbar` | Quickbar: thin wrapper (no strings in its body — delegates to UI quickbar). |
| 42 | `finderhud` | Finder HUD: “Interface”, “Chilli Finder HUD”, `finderHud`, “Show the Chilli Finder button on the game HUD”. |
| 43 | `lang` | Language UI entry: `W[20].langUI()`. |
| 44 | `configtab` | Config tab entry: `i:ConfigTab()`. |
| 45 | `float` | Floating UI entry: `i:Float()`. |
| 46 | `50_system#5` | System — MCP egg endpoint: `https://chillihub.pro/roblox-mcp/egg` with `Token="[REDACTED]"`, `Secret="[REDACTED]"` (credential values redacted for public export), Players/HttpService/ReplicatedStorage, `request`/`http_request`/`syn.request`, bit32 xor/band/lshift signing. |
| 47 | `52_finder#1` | Chilli Finder (embedded): `M.ChilliFinderEmbedded=true`, ReplicatedStorage/RunService/TeleportService/HttpService proxies via `q:al`/`q:cl`/`q[92]`, finder panel. |
| 48 | `53_promo#1` | Promo — Discord: `https://discord.gg/CJK4bs2mgT`, “New Scripts & Updates”, “Giveaways”, “Copy Discord Link”. |
| 49 | `53_promo#2` | Promo — Venyx Hub: `https://raw.githubusercontent.com/tienkhanh1/Venyx/main/VenyxHub`, `loadstring(game:HttpGet("…VenyxHub"))()`, “Smoother & faster”. |
| 50 | `56_shrine#1` | Shrine Finder: CoreGui `ShrineFinder` cleanup, TweenService, shrine trade/match UI (YOURS/CHAT/SENT/OPEN/MATCHED/REQUEST/DONE/IN ROOM — the false-positive `Z("…")` calls above), `M.ShrineFinder`. |
| 51 | `57_fake#1` | Fake/Finder text: Text/Finder handling, `W[20].tr`, `W[20].fake`, `fbL`. |
| 52 | `58_promo#1` | Promo — Hub promo: `https://chillihub.pro/hubpromo.js`, `https://chillihub.pro/api/hubpromo/ev`, `ChilliLibrary/SAE_Promo.json`, `M.ChilliPromoShow()`, TweenService promo popup. |
| 53 | `90_run#1` | Run/enable table: `{Mutate=true, Bloom=true, Combat=true, Machine=true, Banjo=true, Skyfall=true, Storm=true, Crossing=true, Tundra=true, TundraForge=true, TundraThaw=true, Lab=true}`, iterates `K` and sets `U.v`. |

The eight false-positive `Z("…")` calls (not features): `TextBox`, `Password`, `YOURS`, `CHAT`, `SENT`, `OPEN`, `MATCHED`, `REQUEST`.

---

## 5. Technical details of the deobfuscation process

### 5.1 Stage-1 (outer file, 701,602 B before redaction)

Structure (single line after the header comment):

```
return setmetatable({
  [94]=buffer.writeu32, u=[==[LPH!…]==],          -- approximately 320 KB blob before public redaction
  [23]=pcall, [24]=buffer.tostring, [10]=loadstring, [21]=table.move,
  J={…small string fragments…}, [51]=string.gsub,
  V=function(P) … end,                              -- decompressor state machine
  [37]=tostring, [118]=string.sub, [97]=assert, [15]=buffer.create,
  K=function(P,C,D) … end,                          -- arithmetic range coder
  [36]=buffer.copy, m="[u-~]", [59]=buffer.readu32, [112]=buffer.readu8,
  S=[==[LPH-…]==],                                  -- second blob
  [14]=table.pack, [25]=buffer.writeu8, [93]=buffer.fromstring,
  o=function(P,C,D,…) … end, [76]=type, [34]=table.create,
  p={[0]=1,2,4,8,…4294967296}
},{}):V()(...);
```

`V` locals: `C,D,k,X,a,x,v,B,o,O,A,Y,r,E,n,V,l,h,f,j,Q,e,T,t,W,b,I,s,g,L = P.S, P[51], P[118], P.m, P.J, P[93], P.K, P[24], P[23], P[10], P[97], P.u, P[76], P[59], P[112], P[94], P[37], 4`. It calls `K(P, e, 935249)` and `K(P, T, 298487)`, converts with `buffer.tostring`, then `loadstring(…, "Luraph", nil)`, calls the loaded function with `Q`, and returns its result, which the outer `(... )` then calls. `K` implements a range coder with `buffer.readu8` (`P[112]`), `buffer.create` (`P[15]`), `table.create` (`P[34]`), `buffer.writeu8/copy` (`P[25]/P[36]`), and the powers-of-two table `P.p`.

Dynamic run: Luau 0.748, `loadstring` replaced by a hook that hex-dumps its argument and returns `function() return function() end end`. Result: one call, `LEN 935249`, head `return setmetatable({[6]=buffer.writei16,[101]=string.byte,bl=function(q,U,w,u,W,I,p)…`. Exit code 0. (Without the “return a function” wrapper, the outer call fails with `attempt to call a buffer value`, because `V` calls the loaded function and then calls its return value.)

### 5.2 Stage-2 (935,249 B)

`return setmetatable({…249 entries…},{}):xl(...);`

- `[6]=buffer.writei16`, `[101]=string.byte`, `[54]=buffer.readu8`, `[86]=buffer.writeu32`, `[95]=buffer.readu32`, `[71]=bit32.bxor`, `[92]=table.pack`, `[124]=Vector3.new`, `[73]=Color3.new`, `[81]=Vector2.new`, `[121]=UDim.new`, `[2]=UDim2.new`, `[20]=Rect.new`, etc. — Roblox constructors are evaluated at table-construction time, so running stage-2 standalone in Luau fails with `attempt to index nil with 'new'` unless those are mocked. This is expected and was not needed: stage-2 was analysed statically.
- VM loops: `xl` (dispatch `t<=17/26/31/33` → `Il/ul/ol/fl/Vl/Yl/ql/Dl/ml/Wl`) and `Ql` (dispatch `H<=80/121/141/151…` → `r/b/p/S/f/t/Z/d/I/u/o/W/m/V/Y/q/D/a/G/c/Q/P/H/w/J/z/F/B/l/R/T/x/U/e/n…`), plus `dl` (`return true,0,nil,…`), `Bl`, `Tl`, `jE`, etc.
- `Rl=buffer.create(16)`, `zl={}`, `Fl={}` — scratch buffer / crypto tables used by handlers (`q[86](q.Rl, … q[71](… q.zl[…], …))`, `q.Fl[…]`).
- Original chunks: `[62]` (4064–93444), `[5]` (112313–821514), `[27]` (889977–892411), by AST column (0-based, single-line file, so column = byte offset). Innermost bodies: `[62]` 4126–93433, `[5]` 112388–821503, `[27]` 890031–892400.
- Other large entries are VM loops, not original code: `[58]` 58,591 B, `[7]` 15,164 B, `Bl` 3,650 B, `Ql` 2,431 B, `[32]` 2,459 B.

### 5.3 Tools and build commands

```sh
# Luau 0.748 from source (release assets unreachable)
curl -L https://codeload.github.com/luau-lang/luau/tar.gz/refs/tags/0.748 | tar xz
cd luau-0.748 && make config=release luau luau-compile -j4
# → build/release/luau, build/release/luau-compile

# AST extractor (tools/extract_ast.cpp, tools/extract_inner.cpp)
g++ -std=c++17 -I/tmp/luau-0.748/Ast/include -I/tmp/luau-0.748/Common/include \
  extract_ast.cpp build/release/libluauast.a build/release/libluaucommon.a -o extract_ast
./extract_ast stage2.lua > stage2_items.txt
./extract_inner stage2.lua > stage2_inner.txt

# Beautify (tools/beautify.js, npm lua-format)
npm install lua-format
node beautify.js   # luamin.Beautify(src, {RenameVariables:false, SolveMath:false, Indentation:'    '})

# Verify
luau-compile --only-parse deobf/01_loading.lua deobf/02_ui_library.lua deobf/03_main.lua StealAnEggg.deobf.lua
```

The Luau `PrettyPrinter` (`tools/format.cpp`) was tested and rejected: it preserves original source positions (it is a transpiler, not a formatter), so minified input stays minified.

### 5.4 Beautification notes

`luamin` preserves Luau syntax (`+=`, `//`, if-expressions `local x = if c then a else b`, `continue`-style code) and produces readable indentation. Minor artifacts: spaces in `# V + 1`, `if not (t)`, `- 24`, etc. No code was renamed, reordered, or semantically changed by the beautifier (`RenameVariables=false`, `SolveMath=false`).

---

## 6. Dependencies and external endpoints discovered

### 6.1 Roblox / executor APIs used (from deobfuscated code)

`game:GetService` (`TweenService`, `UserInputService`, `RunService`, `HttpService`, `GuiService`, `Players`, `ReplicatedStorage`, `TeleportService`, `CoreGui`, `AdService`, `UserInputService`, …), `workspace`, `Instance.new`, `Color3.fromRGB/new`, `UDim2.new/fromScale/fromOffset`, `UDim.new`, `Vector2/3.new`, `CFrame.new`, `Enum.*`, `Font.new/fromEnum`, `ColorSequence/NumberSequence`, `TweenInfo`, `RaycastParams`, `task.*` (`spawn`, `defer`, `delay`, `wait`, `cancel`), `coroutine.*`, `buffer.*`, `bit32.*`, `getgenv`, `gethui`, `gethui`, `makefolder`, `writefile`, `readfile`, `isfolder`, `isfile`, `queue_on_teleport`/`queueonteleport`/`syn.queue_on_teleport`/`fluxus.queue_on_teleport`, `request`/`http_request`/`syn.request`, `loadstring`, `HttpGet`.

### 6.2 Game modules / remotes (via `W[34]` loader and `W[39]` Networking)

`Client.EggState`, `Data.Assets`, `Shared.Modules.Mutations`, `Shared.Save`, `Shared.Util.AreaEggCycle`, `Client.AreaEggResetWall`, `Client.PlotState`, `Shared.Util.EggRecords`, `Shared.Util.FuseKernel`, `Data.Bases`, `Data.Treadmills`, `Data.Trails`, `Data.Gears`, `Data.Areas`, `Data.WispQuests`, `Shared.Modules.ButterflyCatalog`, `Packages.FormatNumber.Simple`, `Shared.Util.Fishing`, `Shared.Util.AlienRods`, `Shared.Util.AlienLagoon`, `Controllers.Game.AdminAbuseClientController.Events.CursedIslandWars.Input`.

Remotes seen: `RE/EggWorld/FieldEggRedeemVerdict`, `RE/RigSync/Refresh`, `RF/Haul/FetchWearBestStatus`, `RF/Haul/WearBest`, `RF/Treadmill/AskDoff`, `RE/BanjoCricket/Effect`, `RE/StormheartCave/Rockfall`, `RE/StormheartCave/Rush`, `RF/LiveEvents/FetchRunning`, `RF/Treadmill/…`.

### 6.3 External URLs (sensitive values redacted in public copy)

```
https://chillihub.pro/roblox-mcp/egg          (Token [REDACTED], Secret [REDACTED])
https://chillihub.pro/roblox-mcp/
https://chillihub.pro
https://chillihub.pro/lang/
https://chillihub.pro/shrine
https://chillihub.pro/hubpromo.js
https://chillihub.pro/api/hubpromo/ev
https://raw.githubusercontent.com/tienkhanh1/spicy/main/Chilli.lua
https://raw.githubusercontent.com/tienkhanh1/spicy/refs/heads/main/DiscordLink
https://raw.githubusercontent.com/tienkhanh1/Venyx/main/VenyxHub
https://api.luarmor.net/files/v4/loaders/130307ddb90b87125e0a381843ee1563.lua
https://discord.gg/CJK4bs2mgT
https://discord.com/api/webhooks/...          (placeholder in code; real URL from user config, ChilliLibrary/SAE_Webhook.txt)
https://[%w%.]*discord[%w]*%.com/api/webhooks/%d+/[%w%-_]+/?%??[%w=&_%-]*$   (webhook validator regex)
https://thumbnails.roblox.com/v1/assets?assetIds=…&returnPolicy=PlaceHolder&size=420x420&format=Png&isCircular=false
https://thumbnails.roblox.com/v1/users/avatar-headshot?userIds=…&size=150x150&format=Png&isCircular=false
https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&excludeFullGames=true&limit=100%s
https://media.discordapp.net/attachments/1181785068637790221/1551685385665380432/chilli.png?…
```

### 6.4 Local files written by the script

`ChilliLibrary/SAE_LoadPart.txt`, `SAE_LoadProgress.txt`, `SAE_LoadErrors.txt`, `SAE_AutoHop.json`, `SAE_Priority.json`, `SAE_Webhook.txt`, `SAE_tzTundra.txt`, `SAE_alien.txt`, `SAE_darkmatter.txt`, `SAE_storm.txt`, `SAE_Promo.json`, `SAE_*.txt/json` (settings, webhook, promo, finder).

### 6.5 npm / pip dependencies used for deobfuscation (not runtime)

- `lua-format` 1.6.1b (npm, `luamin.js` beautifier) — beautification only
- Luau 0.748 source (github `luau-lang/luau`) — interpreter, parser, compiler, AST
- Python 3.11, Node 22, gcc 12.2 — glue / build

No runtime dependencies are introduced by the deobfuscated files; they are plain Luau for a Roblox executor, same as the original.

---

## 7. Known limitations and unfinished work

1. **Variable names are not semantically renamed.** They remain the obfuscator's short names (`W`, `I`, `p`, `J`, `x`, `V`, `Z`, `Y`, `r`, `t`, `M`, `L`, `n`, `B`, `s`, `e`, `G`, `F`, …). Renaming ~47k lines by hand was out of scope. `luamin` with `RenameVariables=true` was tested and rejected (produces `L_1_`, `L_2_`, … — worse).
2. **VM wrapper wiring removed.** Each chunk originally was `function(q,…) return function(…) return function() BODY end end end`. The `q/U/w/…` parameters (VM state passed between chunks, e.g. `[5]` middle function `local u = w[1]`) were stripped; only `BODY` is kept. The combined file wraps parts in `do…end` / `(function()…end)()` for reading, but the exact VM calling convention (which chunk runs first, what arguments are passed) was not fully reconstructed. The deobfuscated files are therefore **readable source, not a drop-in runnable replacement** without re-wiring.
3. **Virtualized functions not lifted.** Stage-2 entries `[58]`, `[7]`, `Bl`, `Ql`, `[32]`, `[127]`, and the crypto closures (`[38]`, `[77]`, `[82]`, `[9]`, `[35]`, `[72]`, …) are VM loops / LCG crypto. They were identified and discarded, not lifted to Lua. If any original logic lives only in those virtualized functions, it is not in the deobfuscated output. Evidence suggests the main logic is in `[5]`/`[62]`/`[27]` (all readable strings, URLs, and UI labels are in those three), but this was not formally proven.
4. **Stage-2 was not executed dynamically.** Running it requires mocking the full Roblox environment (`Vector3.new`, `Color3`, `UDim2`, `Enum`, `game:GetService`, `Instance`, `TweenInfo`, …). It fails in stock Luau with `attempt to index nil with 'new'`. Dynamic tracing of the stage-2 VM was not done.
5. **First Python tokenizer attempt failed** (`tools/extract.py`) because Luau if-expressions (`local x = if c then a else b`) have no `end`, breaking block-depth counting. Superseded by the C++ AST extractors; kept in the ZIP for completeness.
6. **Beautifier artifacts.** `luamin` output has minor spacing quirks (`# V + 1`, `if not (t)`, `- 24`). No semantic changes were made, and all files parse under Luau, but a human review pass could clean these up.
7. **No behavioural testing in Roblox.** The deobfuscated code was only parse-tested (`luau-compile --only-parse`). It was not run in a Roblox executor, and no attempt was made to verify steal/farm/etc. behaviour.
8. **Credential redactions.** The MCP token, MCP secret, shrine-service encryption key, and signed CDN URL signature were deliberately replaced for this public copy. MCP authentication, shrine-service message encryption, and the signed asset link will not work as originally configured; the remaining opaque VM payload has not been exhaustively decoded.
9. **Feature descriptions in §4 are inferred** from tab names, UI labels, and strings. The original has no comments or documentation, so descriptions are best-effort, not authoritative.

---

## 8. Exact repository branch and commit used

```
Repository : farsazzat1113/marvin
Branch     : arena/f7db326c-marvin
HEAD commit: 93bf1b68f048444bba4dc1c79ec099032d10d150
             "Fix Smart Join: declare candidate state before the min-value callback"
Base commit: 93bf1b68f048444bba4dc1c79ec099032d10d150 (branched from devin/1794783000-smart-join-decl-order)
Status     : active (per Arena branch note)
```

All deobfuscation work was done on this branch. At the time of the deobfuscation task no commits had been made; the new files are untracked (`?? StealAnEggg.deobf.lua`, `?? deobf/`) plus this `PROJECT_HANDOFF.md` and the export ZIP. Original repo files were not modified.

---

## 9. Verification / parsing tests performed

| Test | Command / method | Result |
|---|---|---|
| Luau build | `make config=release luau luau-compile -j4` (Luau 0.748, gcc 12.2) | Success, `build/release/luau` (34 MB), `luau-compile` (27 MB) |
| Globals probe | `luau /tmp/test.lua` | `io=nil`, `buffer` present, `loadstring` present, `game=nil`, `load=nil` — confirmed Luau CLI capabilities |
| Stage-1 probe | Hook `loadstring`, run `StealAnEggg.txt` | 1 call, `LEN 935249`, head `return setmetatable({[6]=buffer.writei16,…`, real `loadstring` succeeds, dummy called |
| Stage-1 dump | Hook `loadstring`, hex-dump argument, decode in Python | 935,249 bytes, `stage2.lua`, exit 0 |
| Stage-2 standalone run | Run `stage2.lua` in Luau with hook | Fails: `attempt to index nil with 'new'` (Roblox constructors not mocked) — expected, documented in §7.4 |
| AST extraction | `extract_ast stage2.lua`, `extract_inner stage2.lua` | 249 entries dumped; `[62]` 4064–93444, `[5]` 112313–821514, `[27]` 889977–892411; innermost bodies extracted |
| Beautify | `luamin.Beautify` on each innermost body | `01_loading` 3,144 B, `02_ui_library` 184,319 B, `03_main` 1,314,594 B (pre-header) |
| Parse check (each part) | `luau-compile --only-parse deobf/01_loading.lua` etc. | **OK** (exit 0) for all three |
| Parse check (combined) | `luau-compile --only-parse StealAnEggg.deobf.lua` | **OK** (exit 0) |
| Original ZIP verification (before redaction) | `unzip -l`, `unzip -t`, re-extract and re-parse | Passed at packaging time. That unredacted ZIP is not published; §3.1 hashes now describe this redacted public copy. |

---

## 10. How to use this export

1. Open the redacted public export directory. The earlier, unredacted ZIP is intentionally not included.
2. Read `PROJECT_HANDOFF.md` (this file) and `deobf/README.md` first.
3. Read the deobfuscated code in `deobf/03_main.lua` (main), `deobf/02_ui_library.lua` (UI), `deobf/01_loading.lua` (loading), or the combined `StealAnEggg.deobf.lua`.
4. To reproduce the deobfuscation, follow §5.3 with the tools in `tools/`.
5. To examine the redacted original-format payload and decoded VM, see `original/StealAnEggg.txt` and `intermediate/stage2.lua`. Neither is byte-identical to its pre-redaction version.

---

*End of PROJECT_HANDOFF.md*
