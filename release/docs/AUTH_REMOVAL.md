# MARVIN — authentication / access-requirement removal report

**Date:** 2026-11-30 · **Branch:** `arena/f7db326c-marvin`
**Scope:** remove every unnecessary authentication and access requirement from
the shipped project; verify repo-wide; preserve the original package and the
preserved legacy sources; ship the result as a separate updated build.
Nothing is claimed removed unless verified in the source tree.

## 1. Audit result: what actually existed

The first-party release was built without authentication, so the audit found
exactly **one** removable component plus repository-front-page material:

| Component | Where | Disposition |
|---|---|---|
| Retired key-gate stub module (`keys.status()` returning "disabled") | `release/src/Marvin/net/keys.luau` | **Removed** (file deleted). It had no runtime callers; only `tests/security.spec.luau` required it. |
| Test reference to the stub | `release/tests/security.spec.luau` | **Removed** (require + assertion dropped). |
| Legacy key-system advertisement: Linkvertise 24-hour key gate, dynamic `keys.json`, "GET KEY (ADS)", executor loadstrings | top-level `README.md` | **Removed** — README rewritten to describe the current first-party project. |
| Key-gate mentions in release docs (negations like "no key gate", "net/keys denies") | `release/README.md`, `release/docs/*` | **Updated** to state the module no longer exists. Kept as factual history where they document the legacy script. |
| Email login / email verification | — | **Never existed** in the release (verified by repo-wide search; see §4). |
| Password / account registration screens | — | **Never existed** (verified). |
| License-key checks / activation prompts | — | **Never existed** (verified). |
| Auth-related configuration fields or UI elements | — | **None existed**: `core/config` schema contains no auth fields; `ui/FinderPanel` has no credential UI (verified). |
| Unused auth dependencies | — | **None existed**: no auth module was required by any entry point; all 51 `require`s resolve in-tree (verified). |

## 2. What was deliberately NOT touched

Requirement 9 and standing preservation constraints:

- **Roblox platform permissions / server-side security checks — kept:**
  per-player consent model (independent read/share toggles, off by default,
  30 s server-side leases, never persisted), owner capability flags
  (`OwnerConfig.allowRead/allowPublish/allowJoin`), public-server-only remote
  creation, per-player rate limits, sequence fencing, feed payload
  minimization, and server-side revalidation before any teleport. These are
  safety checks, not authentication.
- **`net/http.luau` deny stub — kept.** It is not auth; it is the enforced
  guarantee of "no external network" (requirement 6: nothing may transmit
  credentials, or anything else).
- **Preserved legacy record — untouched:** `UNKNOWN.lua` (read-only,
  sha256 `d0a546c0…`), `analysis/legacy-finder/`,
  `chillihub-deobf-export/`, and the tracked `MARVIN_*.md` analysis docs.
  These *describe* the legacy script (including its key system) as history;
  they are not part of the shipped product and contain no functional access
  requirement.
- **Original package — preserved:** `package/MarvinFinderRelease.rbxlx`
  stays byte-frozen at sha256
  `38535a59a7d0863242f31be192262f5b7c8781a4153d88b498692f72f9ce7508`;
  `check.sh` now *verifies that hash* instead of regenerating the file.

## 3. Updated build (separate artifact)

| Artifact | Scripts | Bytes | sha256 |
|---|---|---|---|
| `package/MarvinFinderRelease-v2.rbxlx` (**current**) | 28 | 156,126 | `5e0475b32f06505fa80825554570fb414c0209d07f87e68dc0ec10ef90bd427b` |
| `package/MarvinFinderCompat.rbxmx` (rebuilt in place) | 28 | 156,288 | `6aeeea0488a8cf2e8e41684b9ef62139aec33e243a38c5d4fcd74bca6ceee140` |
| `package/MarvinFinderRelease.rbxlx` (v1, frozen) | 29 | 156,724 | `38535a59…` (unchanged) |
| `package/MarvinDiagnostics.rbxmx` (unchanged) | 2 | 14,360 | `8a86707e…` |

v2 differs from v1 by the absence of `net/keys` (29 → 28 embedded
scripts); a later runtime-preparation pass also corrected a CLI fallback
require path in `MemoryStoreDirectory` (dead in Roblox, wrong on disk).
Every other script is byte-identical to v1 (round-trip verified against
`release/src` by the build tool).

## 4. Repo-wide verification of removal (actual searches)

- **Code-level audit (comments stripped, strings matched)** over
  `release/src` + `release/diagnostics` — new tool
  `release/tools/audit_noauth.py`, wired into `check.sh` stage 4.
  Patterns: key-gate/key-system, license/activation, email, password,
  login/signup/registration, HWID, auth\*, Linkvertise/`keys.json`/GetKey,
  any `http(s)://` URL, `HttpService`/`HttpGet`/`HttpPost`/`RequestAsync`,
  executor primitives (`loadstring`, `getgenv`, `readfile`/`writefile`, …).
  Result: **clean** (tool self-tested: planted violations are detected).
- **Tracked-file search** (95 files, excluding `UNKNOWN.lua`, `analysis/`,
  and the pinned `release/reference/` fixture) for
  `linkvertise|keys.json|key-gate/key-system|license key|hwid|get-key`:
  remaining hits are **negations and history only** ("no key gate",
  "module removed", legacy-analysis docs, preserved deobfuscation archive).
- **UNKNOWN.lua**: 146 legacy `key` references remain there by design — it
  is the read-only historical source, not the product.

## 5. Exact files changed

| File | Change |
|---|---|
| `release/src/Marvin/net/keys.luau` | **Deleted** (retired key-gate stub). |
| `release/tests/security.spec.luau` | Dropped the stub's require/assertion. |
| `release/tools/audit_noauth.py` | **New** no-auth audit tool. |
| `release/tools/build_place.py` | Added `--out NAME` (v1 stays frozen; v2 is the current output). |
| `release/tools/check.sh` | New stage 4 (no-auth audit); stage 7 = frozen-v1 hash check + v2 build/verify; renumbered /8 → /9. |
| `release/package/MarvinFinderRelease-v2.rbxlx` | **New** updated build. |
| `release/package/MarvinFinderCompat.rbxmx` | Rebuilt from current src (28 scripts). |
| `README.md` | Rewritten: key-system/monetization/loadstring content removed. |
| `release/README.md`, `release/INSTALL.md`, `release/COMPATIBILITY.md`, `release/docs/LEGACY_FEATURE_PORT.md`, `release/docs/FINDER_ARCHITECTURE.md`, `release/docs/COMPAT_BUILD.md`, `release/docs/RUNTIME_VERIFICATION.md` | Counts/hashes/wording updated to match reality. |
| `release/docs/AUTH_REMOVAL.md` | **New** — this report. |

## 6. Test results (actual)

`PATH=.tools:$PATH bash release/tools/check.sh` → **ALL CHECKS PASSED (9/9)**:
analyzer clean (41 files), compile clean, boundary clean, **no-auth audit
clean**, **118/118** release unit tests, **118/118** reference regression,
v1 frozen-hash verified, v2 + compat + diagnostics artifacts rebuilt,
byte-verified, and embedded-compile clean. Finder, Smart Join, feed, UI and
all consent/security behavior unchanged (no functional module was modified).
