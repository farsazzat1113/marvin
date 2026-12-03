# Standalone client bundle — `MarvinFinder.lua`

`package/MarvinFinder.lua` is the current first-party MARVIN client compiled
into **one self-contained Lua file** (19 modules + the client entry, internal
module registry, no external dependencies). It is the script form of the same
sources that ship inside `MarvinFinderRelease-v2.rbxlx`.

- Bytes: 119,275
- sha256: `02de2b6971c0647abc5df32dd3444bfb8a7ebfc47026d44dcde44fe8d7e5588f`
- Built by: `python3 release/tools/build_bundle.py` (deterministic; rebuilt
  and verified in `check.sh` stage 11)

## Run it

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/farsazzat1113/marvin/arena/f7db326c-marvin/release/package/MarvinFinder.lua"))()
```

(The repository is public, so the raw link needs no token. In Studio you can
also paste the file into the command bar instead.)

### Without HttpGet (executors that do not implement it)

The one-liner is only transport; the bundle itself needs no special APIs:

1. Open the raw link above in a browser, select all (Ctrl+A), copy.
2. Paste the whole file into the executor's script editor.
3. Execute. The editor itself loads the code — no `loadstring`, no
   `HttpGet`, and no network call from inside the executor.

### Expected result by environment

- **Your own place with the MARVIN install + tagged eggs:** the panel fills
  with live data; feed and Smart Join work.
- **Studio play-test / a place without the install:** local-only panel.
- **Someone else's public server:** an empty panel — by design. The bundle
  reads only instances the place owner tagged `MarvinObservable`; untagged
  games expose nothing, and the legacy game-scraping exploit logic is not
  part of this build.

## Provenance — this is NOT the legacy UNKNOWN script

- Generated **exclusively from `release/src`** (the clean first-party
  rebuild). `UNKNOWN.lua` and the deobfuscation/analysis archives are never
  read by the build tool and are not part of the bundle.
- `tests/bundle.spec.luau` proves it: the bundle's registry contains exactly
  the 19 expected client modules; every engine-free module is behaviorally
  identical to its `release/src` counterpart (API surface + semantics spot
  checks); no server-only module is present; consent and Smart Join still
  default to off.

## What works standalone vs. what needs the owner install

| Capability | Standalone (any place) | Place with the MARVIN server install |
|---|---|---|
| Local scan of owner-tagged `MarvinObservable` instances | ✔ (empty if the owner tagged nothing) | ✔ |
| Finder panel UI, F hotkey, filters | ✔ | ✔ |
| Read/share consent model (off by default, never persisted) | ✔ | ✔ |
| Cross-server feed (MemoryStore) | ✘ — server-side only | ✔ |
| Smart Join teleports | ✘ — teleports are server-mediated | ✔ |
| RemoteEvent session | ✘ — `MarvinRemote` absent → local-only | ✔ |

In a place whose owner never installed MARVIN and never tagged anything, the
script shows an empty local panel and does nothing else. It cannot read other
games' private data — nothing is tagged there, and the bundle contains no
game-specific scraping logic (that legacy logic lives only in the archived
`UNKNOWN.lua`, deliberately excluded).

## What the bundle never does

No HTTP requests, no `loadstring`, no external code loading, no key system,
no credentials, no telemetry, no persistence of consent. Enforced three ways:
the build tool hard-fails on banned tokens, `tools/audit_noauth.py` scans the
built file in `check.sh` stage 11, and the no-auth audit covers all sources.

## Verification (actual, this environment)

`check.sh` stage 11: bundle rebuild → `luau-compile` clean → no-auth audit
clean → 6/6 bundle equivalence tests pass. Full pipeline: 11/11 PASS.
