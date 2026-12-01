# MARVIN — owner installation guide

This package is installed by the **experience owner** (or a team-create
member with publish rights) into their own experience. There is no
player-side installer and no runtime download — after publishing, players
just see the panel; consent is off by default for everyone.

## What you get

`release/package/MarvinFinderRelease-v2.rbxlx` — a ready-to-open XML place
file:

- bytes: 156,123
- sha256: `b04dd98a6724db11c87b3fa44aa249683388c84cfd72fe92d23e6a987c980428`
- generated deterministically by `release/tools/build_place.py` from
  `release/src` + `release/default.project.json`; verified to embed all 28
  scripts byte-identically (26 ModuleScripts, 1 server Script, 1 client
  LocalScript). Regenerate/verify any time: `python3 tools/build_place.py
  --out MarvinFinderRelease-v2.rbxlx [--verify]`.
- The original v1 `MarvinFinderRelease.rbxlx` (29 scripts, sha256
  `38535a59…`) is preserved frozen and never regenerated; `check.sh`
  verifies its recorded hash. v2 differs only by the removal of the retired
  key-gate stub module (see `docs/AUTH_REMOVAL.md`).

## Install (2 minutes)

**Option A — the prebuilt place file**

1. Roblox Studio → **File → Open from File** → select
   `MarvinFinderRelease-v2.rbxlx`.
2. Confirm the tree exists:
   - `ReplicatedStorage/Marvin` (folders: core, net, product, adapters, ui)
   - `ServerScriptService/MarvinServer` (Script)
   - `StarterPlayer/StarterPlayerScripts/MarvinClient` (LocalScript)
3. **File → Publish to Roblox As…** → pick your experience slot.

**Option B — insertable model into your existing place**

`release/package/MarvinFinderCompat.rbxmx` — the same 28 byte-identical
scripts as an insertable model (bytes: 156,285; sha256
`a041a197ac0897d9252e6fe8fed7145e84f4fd382096fdd32422eafa2267f402`).
Use this when you already have a place file:

1. Explorer → right-click **Workspace** → **Insert from File** → select
   `MarvinFinderCompat.rbxmx`; a `MarvinFinder` Folder appears.
2. Drag `MarvinFinder/ReplicatedStorage/Marvin` into **ReplicatedStorage**,
   `MarvinFinder/ServerScriptService/MarvinServer` into
   **ServerScriptService**, and
   `MarvinFinder/StarterPlayerScripts/MarvinClient` into
   **StarterPlayer/StarterPlayerScripts**; delete the empty Folder.
3. **File → Publish to Roblox**.

**Option C — from source with Rojo**

```sh
cd release
rojo build -o package/MarvinFinderRelease.rbxl   # or: rojo serve
```

(Same mapping — `default.project.json` is the single source of truth for
both paths.)

## Teach the scanner what an egg is

Nothing is read unless you tag it. For each egg/spawn instance in your game:

```lua
local CollectionService = game:GetService("CollectionService")
CollectionService:AddTag(eggInstance, "MarvinObservable")
eggInstance:SetAttribute("MarvinId", "unique-stable-id")  -- string, required
eggInstance:SetAttribute("MarvinName", "Aurora Egg")
eggInstance:SetAttribute("MarvinDisplayedRate", "2B/s")   -- what you show players; preferred over estimates
-- optional:
eggInstance:SetAttribute("MarvinBaseRate", 2e9)
eggInstance:SetAttribute("MarvinMultiplier", 2.5)
eggInstance:SetAttribute("MarvinMutation", "Gold")
eggInstance:SetAttribute("MarvinRarity", 8)               -- integer 1..10
```

## Capabilities — `ReplicatedStorage/Marvin/adapters/Roblox/OwnerConfig`

| Switch | Default | Meaning |
|---|---|---|
| `allowRead` | `true` | players *may opt in* to read the public directory |
| `allowPublish` | **`false`** | servers broadcast tagged eggs — off until **you** opt in as owner |
| `allowJoin` | `true` | players may request teleports to listed public servers |
| `publishIntervalSeconds` | `15` | publish cadence (clamped 5–60) |

Player consent is separate and always required in-game; owner switches only
*permit* capabilities, never force them on players.

## Verifying a test place (optional, removable)

`release/package/MarvinDiagnostics.rbxmx` is an opt-in overlay that logs
server/client initialization, RemoteEvent connectivity, panel construction,
feed status and Smart Join readiness (`[MarvinDiag]` prefix), without
modifying the installed tree. Insert it like Option B, publish to a test
slot, and follow the checklist in `docs/RUNTIME_VERIFICATION.md`. Remove it
after verifying.

## Controls

- **F** toggles the panel (ignored while typing in a text box); **X** closes it.
- Read-feed and share consents are independent switches, both off by default.

## Honest behavior notes

- Teleports are reported as **"issued, not arrived"** — Roblox may deliver a
  player to a different public server if the target filled or shut down.
- Private/reserved servers and Studio play-tests: the server script returns
  early — no remote, no MemoryStore traffic.
- MemoryStore `ListItemsAsync` is known to be flaky in Studio play-tests;
  **verify the directory on live servers**.
- The engine-facing adapters are statically checked (analyze/compile) but
  this project has not yet had an in-engine verification pass — test on a
  live server before announcing the feature.

## Checks

`release/tools/check.sh`: analyzer clean (31 files), compile clean, boundary
clean (pure `core/`+`net/`), 62/62 release tests, 118/118 reference fixture
tests, and distribution-artifact verification.
