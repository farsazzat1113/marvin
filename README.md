# MARVIN — first-party egg finder for Roblox

A from-scratch, owner-authorized reimplementation of the MARVIN egg finder:
server listing and filtering UI, Smart Join, and an opt-in cross-server feed —
with **no key system, no accounts, no email, no passwords, no license checks,
no ads, no executor loadstrings, and no external network traffic of any kind**.

The shippable product lives in [`release/`](release/):

- **Install:** [`release/INSTALL.md`](release/INSTALL.md) — place file,
  insertable model, or Rojo.
- **Architecture & legacy parity map:**
  [`release/docs/FINDER_ARCHITECTURE.md`](release/docs/FINDER_ARCHITECTURE.md).
- **Compatibility & verification reports:**
  [`release/docs/COMPAT_BUILD.md`](release/docs/COMPAT_BUILD.md),
  [`release/docs/RUNTIME_VERIFICATION.md`](release/docs/RUNTIME_VERIFICATION.md),
  [`release/docs/AUTH_REMOVAL.md`](release/docs/AUTH_REMOVAL.md).

## What it does

- Scans egg instances **the experience owner tagged** (CollectionService tag
  `MarvinObservable` + attributes) — nothing else is read.
- Shows a panel (toggle with **F**): rates, mutations, rarity, age,
  provenance, search/filter, and per-row join buttons.
- Optional, consent-gated public feed between servers of the owner's own
  experience (MemoryStore, 45 s TTL, per-player consent leases — off by
  default for everyone).
- Smart Join: teleports to a listed server only when it beats your local
  best, skips failed/full servers, and always reports teleports as
  "issued, not guaranteed".

## Access model

There is no authentication to remove or bypass: Roblox and the owner's own
server enforce access. Player consent (independent read/share toggles, 30 s
leases, never persisted), owner capability flags, server-side rate limits and
validation are **platform security checks** and are kept intact — see
[`release/docs/AUTH_REMOVAL.md`](release/docs/AUTH_REMOVAL.md) for the full
audit.

## Legacy history (record only)

`UNKNOWN.lua` is the preserved, read-only legacy script this project was
rebuilt from. Its key gate, ad monetization, telemetry and executor
transport were **never ported**; the extraction and parity analysis live in
[`analysis/legacy-finder/`](analysis/legacy-finder/) and
[`release/docs/LEGACY_FEATURE_PORT.md`](release/docs/LEGACY_FEATURE_PORT.md).
Nothing from the legacy distribution (loadstrings, key URLs) is functional
or referenced by the release.

## Verification

```sh
cd release
PATH=../.tools:$PATH bash tools/check.sh   # 11 stages: analyze, compile,
                                           # boundary, no-auth audit,
                                           # 118 unit + 118 regression tests,
                                           # artifact + layout verification,
                                           # standalone bundle checks
```

## Standalone script

`release/package/MarvinFinder.lua` is the same first-party client as a single
self-contained Lua file (no dependencies, no HTTP, no key system):

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/farsazzat1113/marvin/arena/f7db326c-marvin/release/package/MarvinFinder.lua"))()
```

Standalone it shows owner-tagged eggs locally; the feed and Smart Join
teleports require the place's own MARVIN server install. Provenance, limits
and verification: [`release/docs/STANDALONE_BUNDLE.md`](release/docs/STANDALONE_BUNDLE.md).

No runtime claims are made without a live Roblox server; see the reports
above for exactly what has and has not been executed.
