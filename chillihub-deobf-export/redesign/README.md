# Chilli Hub — GLASS EDITION

## ⭐ Primary deliverable: `ChilliGlass.lua` (runtime overlay)

**The official script runs 100% untouched — every feature, event handler and
contextual button works exactly as shipped. The glass design and the MARVIN
Hop Finder card are applied on top at runtime.**

Why this approach: the static deobf rebuild (`StealAnEggg.glass.lua`, below)
can never restore the 11 `q:Gl` closures whose bodies live only inside the
Luraph VM. The overlay sidesteps that completely by launching the original
script (`../original/StealAnEggg_v2422.txt`) and restyling its live instances.

### How it works
1. **Launch original** — `loadstring(game:HttpGet(original raw URL))()`, untouched.
2. **Live skin engine** (`skinAll`, every 0.25 s) — scans `gethui()`/CoreGui for
   the hub's GUIs (`ChilliRB` / `ChilliLibraryOwned` attributes,
   `ChilliHubLoading`, `ChilliQuickBar`) and remaps the stock palette in place:

| Stock Chilli | Glass |
|---|---|
| Green accent `58,255,55` | Cyan `56,205,255` |
| Navy `0,36,84` / `0,31,54` | `26,30,46` / `13,15,23` |
| Titlebar `253,86,89` / `255,11,15` | Cyan `56,205,255` / purple `140,110,255` |
| Dark red `111,0,2` / `175,0,0` | `16,19,29` / `140,35,55` |
| Reds `239,28,28` | Refined `215,45,70` |
| Grays `89,89,89` / `44,44,52` / `32,32,38` / `42,42,50` | Blue-gray glass family |

   Because the skin re-runs continuously, anything the library repaints on its
   own (state changes, tab switches) is re-glassed automatically.

3. **Chrome upgrade** (`upgradeChrome`, once per window via `GlassChrome`
   attribute) — 12 px `UICorner`, `ClipsDescendants`, glass transparency 0.12,
   and a 1.4 px cyan→purple→pink gradient stroke on the main window.

4. **MARVIN Hop Finder card** (`ensureCard`) — injected at the top of the real
   **Egg Finder** section, wired to the hub's **real** controls:
   - big ON/OFF button → clicks the hub's own Auto Hop toggle
     (`firesignal` / VirtualInputManager) so the hub's warning flow stays intact
   - **Rarity** / **Mode** buttons → open the hub's real dropdowns; labels
     mirror the current real values
   - **Min value** box → types into the real Min Value slider box and fires its
     `FocusLost` so the hub parses it with its own logic
   - status dot + text mirror the hub's own status label
     (IDLE / SCANNING / FILTER EGG HERE / NIGHT / …)
   - the skin engine never touches the card subtree (`inCard` guard)

5. Guarded by `getgenv().ChilliGlassLoaded`; safe against double execution.

### Loader
```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/farsazzat1113/marvin/arena/f7db326c-marvin/chillihub-deobf-export/redesign/ChilliGlass.lua?v=" .. os.time()))()
```
(`LOADER.lua` also has a queue_on_teleport variant for Auto Hop sessions.)

### Verification
- `luau-compile --only-parse` — PASS.
- `../tools/glass_skin_test.lua` — full simulation against a fake Chilli UI tree:
  palette remap, chrome upgrade, card injection, card protection from the skin,
  real-toggle click-through, ON-state mirror, status mirror, rarity/mode value
  mirror, min-value write-through + FocusLost, real dropdown open — **ALL PASS**.

---

## Static rebuild: `StealAnEggg.glass.lua` (superseded)

Standalone re-themed build of the deobfuscated parts (1,514,766 B, parse OK,
smoke-verified window + tabs + card). **Feature-incomplete by construction:**
the 11 `q:Gl` VM-internal closures (sites in `02_admin`, `10_steal`, `20_farm`)
never existed as Lua source, so those sub-features are inert. Kept for
reference; use `ChilliGlass.lua` instead.

### Static-build internals (reference)
- `apply_glass_theme.py` — 54 counted color replacements over fresh deobf parts
- `01_loading.lua` / `02_ui_library.lua` / `03_main.lua` — themed parts
- `finder_card_block.lua` — self-contained card source injected after the
  Auto Hop toggle anchor in `03_main.lua`
- `build_glass.py` — assembles the combined file, wires `u`/`q` shims
- Verified by `../tools/mock_roblox.lua` smoke test (MarvinHopFinder card
  created with all 9 children) and `../tools/finder_card_test.lua`
  (toggle paint, rarity/mode cycle, `50m` parse, status mirror).

### Rebuild (static, reference only)
```sh
python3 apply_glass_theme.py   # only on a FRESH copy of ../deobf parts
python3 build_glass.py         # assemble StealAnEggg.glass.lua
```
