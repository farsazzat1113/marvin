# MARVIN — development roadmap

Companion documents: `docs/FEATURE_AUDIT.md` (what exists), `docs/ISSUES.md` (what is wrong),
`dev/README.md` (the code that already exists in this branch), `docs/FINAL_REPORT.md` (status).

**Ground rules for every task below**

1. No external loader URL, no `loadstring` of remote code except the project's own pinned build.
2. No credential, token or browser-store access — not even to "help" the user.
3. No hidden outbound traffic: every request must be visible in the UI, listed in the docs, and
   pointed at an endpoint that ships in this repository.
4. No third-party code: dependencies are the Roblox API, the executor's own `request`-class
   functions, and this repo.
5. Original files are never modified in place on the production branch. Work happens on a
   development branch, lands as a reviewed diff, and the old build stays downloadable.
6. Every behavioural change ships with tests in `dev/tests`.

---

## 1. How the work is ordered

Score = (**user impact** × **reach**) ÷ (**cost** × **risk**), each 1-5, computed per task and
rounded. The table below is the resulting order; it is what P0/P1 follow.

| Task | Impact | Reach | Cost | Risk | Score | Phase |
|---|---|---|---|---|---|---|
| Auto-execute opt-in + fail-closed payload | 5 | 5 | 1 | 1 | 25 | P0 |
| Delete dead 50-feature block | 2 | 5 | 2 | 1 | 5 | P0 |
| Unify number parsing | 4 | 4 | 1 | 1 | 16 | P0 |
| Versioned + verified settings | 4 | 5 | 1 | 1 | 20 | P0 |
| Endpoint in-repo + host allowlist | 5 | 5 | 2 | 2 | 6 | P0 |
| Remove telemetry worker | 3 | 5 | 1 | 1 | 15 | P0 |
| Non-blocking HTTP + retry/backoff | 5 | 3 | 3 | 2 | 5 | P1 |
| Style-once UI (kill 4 tree scans) | 3 | 3 | 3 | 1 | 3 | P1 |
| Key revalidation timer | 3 | 2 | 1 | 1 | 6 | P1 |
| Score breakdown in the card UI | 4 | 3 | 3 | 1 | 4 | P2 |
| Accuracy report + error panel | 3 | 3 | 2 | 1 | 5 | P2 |
| Task/connection registry + exit classification | 3 | 2 | 2 | 1 | 3 | P2 |
| Themes / sound alerts / import-export | 2 | 4 | 3 | 1 | 3 | P3 |
| Bundler + CI gate | 2 | 5 | 2 | 1 | 5 | P4 |

---

## 2. Target architecture

Today: one 4,356-line chunk, no seams. Target: small pure modules plus one thin Roblox adapter,
bundled back into the single file that executors need.

```
dev/src/marvin/
  core/util.luau        (done)
  core/parse.luau       (done)
  core/stats.luau       (done)
  core/scoring.luau     (done)
  core/validate.luau    (done)
  core/ringbuffer.luau  (done)
  core/ratelimit.luau   (done)
  core/log.luau         (done)
  core/config.luau      (done)
  net/http.luau         (done)
  net/keys.luau         (done)
  adapters/roblox.luau  (P1)  services, GUI factory, card renderer
  adapters/executor.luau(P1)  request/readfile/writefile/queue_on_teleport wrappers
  product/finder.luau   (P1)  createFinder() rewritten on top of the above
  product/keygate.luau  (P1)
tools/bundle.py         (P4)  dev/src/** + a loader shim -> dist/MARVIN.lua
```

**Why a bundle step:** executors load a single string, so the shipped artifact must stay one file.
`tools/bundle.py` inlines each module as a local table in dependency order, producing
`dist/MARVIN.lua` with a header carrying version, module list and the SHA-256 of the sources.
That makes "one-file delivery" a build output instead of a design constraint — which is what
allowed today's 4,356-line monolith in the first place.

**Dependency rule:** `core/*` may not require anything outside `core/`; `net/*` may require
`core/`; `product/*` may require everything; `adapters/*` own every Roblox/executor symbol. This
is enforced by `dev/tools/check.sh` (grep for `game`, `workspace`, `game:GetService`,
`getgenv`, `writefile`, `request` inside `core/` and `net/`).

---

## 3. Phases

### P0 — safety and correctness (small diffs, big consequences)

| ID | Task | Files | Depends on | Tests |
|---|---|---|---|---|
| P0-1 | **Auto-execute becomes opt-in and fails closed.** `autoExecuteEnabled = false`; payload condition changes from `s.autoExecute ~= false` to `type(s)=='table' and s.autoExecute == true`; settings write `false` for new users. | `UNKNOWN.lua` 28, 36-58, 1519; `core/config.luau` (done) | — | `config.spec` (default-off assertion) + a new fixture test for the payload string |
| P0-2 | **Remove the telemetry worker** (2295-2328) and the experimental-config poller. | `UNKNOWN.lua` 2295-2344 | — | manual: no `/v1/report` in the request log |
| P0-3 | **Ship the endpoint in-repo** and allowlist hosts. `config.luau` holds `endpoint`, `allowedHosts`; the remote config may only *confirm*, never redirect. | `UNKNOWN.lua` 2329-2344; `net/http.luau` (done) | P0-2 | `http.spec` (host/path/telemetry tests) |
| P0-4 | **Delete the dead 50-feature block** (337-1264) and the `MARVIN_Ultimate.new` call at 1355, keeping `_G.__MARVIN_ULTIMATE` as a compatibility stub table so user snippets do not break. | `UNKNOWN.lua` | — | byte-size check; smoke launch |
| P0-5 | **One parser and one formatter** replace `money`, `displayedRate`, `parseValue`, `parseServersMinValue`, `parseAutoJoinMinValue`, `fitFinanceText`. | `UNKNOWN.lua` 176-210, 2217-2265, 3090, 3869 | — | `parse.spec` (12 tests, done) |
| P0-6 | **Versioned settings with read-back verification.** `schemaVersion: 2`; clamps + warnings; migrate v1 (string booleans) in one step; verify after write. | `UNKNOWN.lua` 1397-1523; `core/config.luau` (done) | — | `config.spec` (16 tests, done) |
| P0-7 | **Key gate honest-by-default:** keep the funnel, stop describing it as security; store `{version,key,issuedAt,expiresAt}` instead of a bare timestamp. | `UNKNOWN.lua` 4033-4056, 4325-4340; `net/keys.luau` (done) | — | `keys.spec` (13 tests, done) |

| P0-8 ✅ | **Key gate must fail *open*, not closed.** Today an unreachable Worker means the script never starts at all (`docs/DEPLOYED_BUILD_PROVENANCE.md` §4). Split the gate into "verify" and "run": a transport failure enters a read-only mode with a visible banner; only an explicit `403` blocks. | `product/keygate.luau` (new), `UNKNOWN.lua` 2985-3072 (deployed build) | P0-7, P1-1 | fake-transport tests: 200 / 403 / 500 / timeout → run, block, read-only, read-only |
| P0-9 | **Remove write-then-load delivery.** The 13 MB stub writes 3.2 MB to disk and `loadstring`s it, and auto-execute re-reads that file instead of the pinned source: any other script can swap the payload. Load the pinned build directly, keep the on-disk copy only as an opt-in offline cache, and never execute it without a hash check. | stub (packaging), `UNKNOWN.lua` 5, 21 | P0-1 | digest check in the bundle tool; manual: tampered cache file must be rejected |

**P0-8 is implemented** in this branch: `dev/src/marvin/product/keygate.luau` (policy, 19 tests),
`dev/deploy/keygate.fragment.lua` (drop-in block with UI) and `dev/tools/patch_deployed.py`
(unpack → patch → repack, with compile and round-trip verification). The patched build is
`dist/UNKNOWN_FINDER_patched.lua`; see `docs/DEPLOYED_BUILD_PROVENANCE.md` §8. Still open: a real
executor run (checklist step 7) and P0-9, which the patcher does not yet change.

Discovered on 2026-12-01 while resolving what the executor actually loads — see
`docs/DEPLOYED_BUILD_PROVENANCE.md`. They outrank every other P0 item because they decide whether
the script runs at all (P0-8) and what code runs (P0-9).

**Exit criteria for P0:** a fresh install sends zero requests to any host outside the in-repo
allowlist, executes no remote code on teleport, and keeps the user's settings across a forced
re-execution. Estimated diff: **−1,150 / +260 lines** (dominated by P0-4).

### P1 — network and UI under load

| ID | Task | Files | Depends on | Tests |
|---|---|---|---|---|
| P1-1 | **Non-blocking HTTP with callbacks.** Replace the `networkBusy` flag and the 12 s poll loop with `net/http.luau`; call sites (`broadcast`, `feed`, `loadConfig`) get a completion callback and a "refreshing" state. | `UNKNOWN.lua` 2173-2204, 2344-2500 | P0-3 | `http.spec`; new integration test with a fake transport that resolves after N ticks |
| P1-2 | **Per-URL single flight, retry 429/5xx only, 512 KiB body cap.** | `net/http.luau` (done) | P1-1 | `http.spec` (done) |
| P1-3 | **Style once.** Drop all four `panel:GetDescendants()` restyle passes; register each styled instance at creation in a list; theme/scale changes iterate that list. | `UNKNOWN.lua` 1925, 2009, 2054, 3708 | — | manual: measure `os.clock()` around a theme change (expect >10× faster) |
| P1-4 | **Key revalidation timer** (60 s) using `keys.needsRevalidation` + `refresh`; the gate closes with a clear message instead of silently continuing. | `UNKNOWN.lua` 4040-4075; `net/keys.luau` (done) | P0-7 | `keys.spec` (done) + fake-clock integration test |
| P1-5 | **Executor adapter.** One place that resolves `request`/`writefile`/`queue_on_teleport` spellings and reports which are missing; UI shows a capability line instead of failing silently. | `adapters/executor.luau` (new) | P0-3 | unit test with 4 fake environments (full / request-only / no-fs / nothing) |

**Exit criteria for P1:** no network call can stall a frame for more than one tick; a 503 is
transparent to the user; theme switching is O(styled instances), not O(tree).

### P2 — make the intelligence real

| ID | Task | Files | Depends on | Tests |
|---|---|---|---|---|
| P2-1 | **Scoring in the product.** `core/scoring.luau` drives card ordering; each card shows its score and the top reason; the auto-join threshold becomes a score floor *in addition to* the value floor. | `UNKNOWN.lua` 2554, 2676-2700, 3076; `core/scoring.luau` (done) | P0-5 | `scoring.spec` (done) + golden ranking fixture |
| P2-2 | **Accuracy + anomaly reporting.** `core/validate.luau` feeds a small "scan quality" line (coverage %, rejected rows, median latency) so users can tell "no eggs" from "scan failed". | `UNKNOWN.lua` 3856-3900; `core/validate.luau` (done) | P0-5 | `validate.spec` (done) |
| P2-3 | **Error panel.** `core/log.luau` with a bounded in-memory ring, a "copy diagnostics" button (clipboard only, no upload). | `UNKNOWN.lua` 3851-3953; `core/log.luau` (done) | P1-5 | `log.spec` (done) |
| P2-4 | **Lifecycle registry + exit classification.** One owner per background concern; `run()` returns a typed reason; the retry loop retries only transient ones. | `UNKNOWN.lua` 1355-1372, 3848-3953 | P1-1 | unit test for the classifier; manual kill/restart |
| P2-5 | **Bounded bookkeeping** for `D.publicPrioritySeen` and similar maps. | `UNKNOWN.lua` 1289-1330; `core/ringbuffer.luau` (done) | — | `ringbuffer.spec` (done) |

### P3 — user-visible features (all requested by users, none of them risky)

| ID | Task | Files | Notes |
|---|---|---|---|
| P3-1 | Theme switcher (2-3 themes) | `adapters/roblox.luau` | the shell for this already exists in `createFinder`; do not resurrect `MARVIN_Group4` |
| P3-2 | Alert on a top-score egg (sound + optional Roblox notification) | `product/finder.luau` | sound IDs must be Roblox asset IDs, not remote files |
| P3-3 | Settings export/import as text (clipboard) | `core/config.luau` | `encode`/`decode` already exist |
| P3-4 | Compact HUD mode | `product/finder.luau` | needs P1-3 first |
| P3-5 | Search / multi-filter in the list | `product/finder.luau` | replaces features 21-30 with something that works |

### P4 — build and CI

| ID | Task | Files | Notes |
|---|---|---|---|
| P4-1 | `tools/bundle.py` → `dist/MARVIN.lua` with version header + source hash | `tools/`, `dist/` | enables reviewable source without changing delivery |
| P4-2 | `dev/tools/check.sh` in CI: analyzer + compiler + unit tests + "core has no Roblox symbols" rule | `.github/workflows/ci.yml` | the script already exists in this branch |
| P4-3 | Golden-file tests for the rendered card model (pure part extracted) | `dev/tests/golden/` | needs P1-3 |
| P4-4 | Changelog + version stamping in the banner | `UNKNOWN.lua` header | replaces the hand-maintained "Public v0.4.3 / UI20" string |

---

## 4. Testing requirements

| Layer | What | Where | Gate |
|---|---|---|---|
| Unit | pure modules: parse, stats, scoring, validate, ringbuffer, ratelimit, log, config, http, keys | `dev/tests/*.spec.luau` | 118 assertions today, all green |
| Static | `luau-analyze` (all warnings are errors in CI), `luau-compile --null` | `dev/tools/check.sh` | zero findings |
| Boundary | `core/` and `net/` must not touch Roblox/executor globals | `dev/tools/check.sh` grep rule | zero hits |
| Integration (P1) | fake Roblox + fake executor harness driving `product/finder.luau` with a scripted feed | `dev/tests/integration/` | deterministic scenarios: happy path, 503 storm, revoked key, corrupt settings |
| Manual | the checklist in `docs/FINAL_REPORT.md` §6 (executor run) | PR template | human sign-off, since Roblox cannot run here |

Nothing in the repo can execute Roblox's engine, so the boundary between `adapters/*` and the
engine is validated by construction (thin, dumb, no logic) and by the manual checklist.

---

## 5. Integration recipe (how a dev module replaces production code)

Example — parsing (P0-5). Production, before:

```lua
-- UNKNOWN.lua 2217
local function parseServersMinValue(text) ... 18 lines, strict 1B..50B ... end
-- UNKNOWN.lua 2245
local function parseAutoJoinMinValue(text) ... 20 lines, duplicate ... end
-- UNKNOWN.lua 3869
local function parseValue(v) ... 14 lines, different suffixes ... end
```

After (the module is inlined by the bundler, or pasted as a local at the top of section [2]):

```lua
local parse = require('marvin/core/parse')          -- bundler rewrites this
local function parseServersMinValue(text)
    return parse.parseBounded(text, 1e9, 50e9)      -- same semantics as before, one implementation
end
local parseValue = parse.parseValue
```

Rules: keep the old function names as one-line wrappers for the duration of one release so the
diff stays readable; delete the wrappers in the next release; never leave two implementations.

---

## 6. What this roadmap deliberately excludes

* Reviving Chilli-Hub-style "loader + module marketplace" architecture.
* Any key/licence *collection*: the gate stays a client-side ad funnel, and we say so.
* Any analytics that identifies a user, a device or a session.
* Obfuscation of the shipped file: the source is the documentation, and the hash is the trust
  anchor.
* Rewriting the UI framework: the existing Glass Premium shell works; P1-3/P3 change it
  incrementally.

---

## 7. Schedule (order of work, not calendar promises)

1. **P0** — 7 tasks, mostly deletions and defaults, all testable offline.
2. **P1-1/P1-2/P1-5** — the network rewrite plus the executor adapter; highest user-visible win.
3. **P1-3/P1-4** — UI pass and the key timer.
4. **P2** — intelligence becomes visible; this is where the product starts to feel different.
5. **P3/P4** — features and delivery hygiene, in parallel once P1 lands.

Each phase ends with: all tests green, `check.sh` clean, a manual executor run, and the diff
reviewed against §Ground rules.
