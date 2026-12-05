# Chilli Hub — GLASS EDITION (redesign of the deobfuscated build)

**Main deliverable:** `StealAnEggg.glass.lua` — the full Chilli Hub script,
completely re-themed, runnable standalone, with the MARVIN glass Hop Finder
panel integrated.

## What changed vs. the plain deobf (`../deobf/`)

### 1. Complete visual redesign (glass theme)
Every color in the UI library and loading screen was remapped
(`apply_glass_theme.py` — 54 exact, counted replacements; logic untouched):

| Before (stock Chilli) | After (glass) |
|---|---|
| Green accent `58,255,55` | Cyan `56,205,255` |
| Navy window gradient `0,36,84 → 0,31,54` | Glass `26,30,46 → 13,15,23` |
| Green toggle gradient | Cyan → purple `56,205,255 → 140,110,255` |
| Red title bar `253,86,89 → 255,11,15` | Cyan → purple gradient |
| Dark red top bar `111,0,2` | Glass dark `16,19,29` + cyan stroke |
| Flat red danger `239,28,28` | Refined red-pink `215,45,70` |
| Gray buttons `89,89,89` / `44,44,52` / `32,32,38` | Glass `44,50,68` / `40,46,62` / `26,30,42` |
| Loading bar red→orange | Cyan → purple |

Window chrome upgrades in `02_ui_library.lua` (`w.Window`):
- main window: 12 px rounded corners + `ClipsDescendants`
- main stroke: 1.4 px cyan→purple→pink `UIGradient` (rotation 30), 0.35 transparency
- background transparency `0.4 → 0.12` (solid glass panel instead of washed-out)

### 2. MARVIN glass Hop Finder panel
Injected into **Auto Hop → Egg Finder** (top of the section), built with plain
`Instance.new` so it does not depend on the library internals
(`finder_card_block.lua` — injected into `03_main.lua` right after the
"Auto Hop" toggle is created):

- Title **HOP FINDER** + live status dot + status text (mirrors the hub's own
  hop status: Idle / Scanning / Filter Egg Here / Night / …)
- **Rarity** cycle button → `By.rar = W[20].minRar(name)`
- **Mode** cycle button → `W[25].hopWhen` (Steal Then Hop / Until Egg Matches /
  After Rare Spawns)
- **Min value** box (`250k`, `50m`, `1.5b`) → `By.minV`
- Big red/green **ON/OFF** button → the section's own Auto Hop toggle
  (`Fy:Set(...)` — keeps the hub's warning-dialog flow intact)
- Live paint loop on `RunService.Heartbeat` reflects the real hub state even if
  you change the original controls instead.

Nothing was removed — all original controls, tabs, and features are still there.

### 3. Standalone runtime wiring
The deobfuscated parts were analysis-grade: the main chunk expected the Luraph
VM to inject `u` (UI library) and `q` (VM utils) into its environment.
`build_glass.py` re-wires them:

- `local u = UI;` — the UI library from part 2
- `q` shim implementing the observed semantics: `q:al` (append list),
  `q:cl` (collect + `.n`), `q:Wl` (identity for generic-for), `q[92]`
  (varargs passthrough), `q:Gl` (register-table closure factory — see caveat)

## Caveat: q:Gl closures
11 call sites (in `02_admin#1`, `10_steal#1/#2`, `20_farm#1/#8`) instantiate
closures whose bodies stayed **inside the Luraph VM** (they never existed as
Lua source in the dump). The shim returns a callable register table so those
paths degrade safely inside their xpcall-protected feature registrations; the
affected sub-features may be partially inert. Everything else (61 feature
registrations, UI, hop/finder, ESP, config system) runs.

## Verification
- `luau-compile --only-parse` passes for all 3 parts and the combined build.
- Full-build smoke test under a mock Roblox environment
  (`../tools/mock_roblox.lua`): script runs to completion, window + 7 tabs +
  sections build, and the **MarvinHopFinder card is created with all 9
  children** (title, dot, status, rarity, mode, min-value, toggle…).
- Isolated interaction test (`../tools/finder_card_test.lua`): toggle, rarity
  cycle, mode cycle, min-value parsing (`50m` → 50,000,000), status mirroring
  and settings persistence pokes all pass.

## Rebuild
```sh
python3 apply_glass_theme.py   # only on a FRESH copy of ../deobf parts
python3 build_glass.py         # assemble StealAnEggg.glass.lua
```
(The theme script is idempotent-checked: it asserts every replacement exists,
so only run it on un-themed files.)
