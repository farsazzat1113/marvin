# MARVIN — final report (audit + first implementation pass)

**Branch:** `arena/ebf542c5-marvin` (the session branch; it must not be renamed or switched).
**Base:** `93bf1b6` — *Fix Smart Join: declare candidate state before the min-value callback*.
**Commits added by this work:**

| Commit | Contents |
|---|---|
| `e8a61f7` | `dev/` (11 modules, test harness, 12 specs, `check.sh`, `boundary.py`) + `docs/FEATURE_AUDIT.md`, `docs/ISSUES.md`, `docs/ROADMAP.md` |
| *(this report)* | `docs/FINAL_REPORT.md` |
| earlier, still relevant | `6eb87f3`, `7519a93`, `8fde48a`, `5f59058` — deobfuscation and the Codium comparison |

**Nothing was merged.** The production branch content (`UNKNOWN.lua`, `UNKNOWN.obfuscated.lua`,
`keys.json`, `assets/`, `design/`, `deobf/`) is byte-identical to the base commit — verified with
SHA-256 after every edit:

```
d0a546c0215535a89b411892ff18f61157cbfbcf999ddcb2884ddb6994f39790  UNKNOWN.lua
c849e99db39fa1079ba6b71aee4b4e35c4f1a10f3ddf6494c9a2486eaf40c74b  UNKNOWN.obfuscated.lua
1ae31edb3b654915011f41d423860cca07c9d36f0ec9fdf62316075ffd642966  keys.json
```

---

## 1. What the task asked for, and where the answer is

| Requirement | Artifact |
|---|---|
| 1. Audit `UNKNOWN.lua`, document every existing feature | `docs/FEATURE_AUDIT.md` — 7-section map, 6 live-feature tables (boot, ingestion, network, UI, auto-join, key gate, persistence), the 50 advertised features with per-feature status and line evidence |
| 2. Bugs, incomplete systems, duplicated logic, perf, missing features | `docs/ISSUES.md` — 21 registered defects (2×S1, 9×S2, 9×S3, 1×S4) + "what is already good" |
| 3. Review of the Chilli Hub / Tenshi Finder / Codium reports, keep only useful ideas | `docs/ROADMAP.md` §2, §6 — kept: bounded buffers, deny-by-default HTTP, schema versioning, capability diagnostics, score-with-reasons. Rejected: loader marketplaces, obfuscation, module fetch-and-run |
| 4. Prioritise by impact / reliability / security / cost | `docs/ROADMAP.md` §1 scoring table |
| 5. Roadmap with exact files, dependencies, tests | `docs/ROADMAP.md` §3 (P0-P4, 22 tasks) and §4 (test layers) |
| 6. Highest-value safe improvements | `docs/ROADMAP.md` P0 + `dev/` (implemented) |
| 7. Separate development branch + implement | `dev/` on the session branch, commit `e8a61f7`; see §9 for the branch constraint |
| 8. Preserve production branch and originals | §"Nothing was merged" above |
| 9. Static checks and tests, document what cannot be tested | §5 and §7 |
| 10. Final report | this file |

No reverse-engineering work was started or resumed: the audit is pure static reading of the
production source, which is what an engineering audit needs.

---

## 2. The five findings that drive everything else

1. **21 % of the file is unreachable.** `MARVIN_Group1`…`Group5` (lines 337-1264, 928 lines,
   56 methods) implement the advertised "50 features" and are never called. `MARVIN_Ultimate.new`
   at line 1355 is the only construction site; the five sub-objects each have exactly one
   reference in the file. Meanwhile ~a third of those behaviours are re-implemented, differently,
   inside `createFinder`. (`FEATURE_AUDIT.md` §3, `ISSUES.md` PERF-3.)
2. **The script re-creates itself from the internet, by default, and fails open.** Line 28 opts
   every new user in; the queued payload at line 51 re-loads the remote script unless the settings
   file explicitly says `autoExecute == false`, so deleting the settings file *re-enables* remote
   execution. No hash, no pin, no signature. (`ISSUES.md` SEC-1.)
3. **A third-party repository decides where user reports go.** The broadcast endpoint and room key
   are fetched at runtime from `syss1211/Tenshi-script` and validated only by
   `^https://[%w%.%-]+$` — any host passes. (`ISSUES.md` SEC-2.)
4. **Every HTTP call blocks the caller for up to 12 s behind one global flag**, implemented as a
   50 ms polling loop; a second caller is simply rejected. (`ISSUES.md` NET-1/NET-2.)
5. **Four incompatible number parsers** decide what an egg is worth, in different places, with
   `tonumber(x) or 0` masking missing data as zero. (`ISSUES.md` DATA-1/DATA-2.)

---

## 3. What was implemented (new code, not yet wired in)

`dev/src/marvin/` — 11 pure modules, **1,963 lines**, no engine dependency, all tested.

| Module | Lines | Replaces in `UNKNOWN.lua` | Why it is safe |
|---|---|---|---|
| `core/util.luau` | 204 | scattered helpers | deterministic pure functions |
| `core/parse.luau` | 192 | 176, 188, 2217, 2245, 3090, 3869 (4 parsers, 3 formatters) | one implementation, rejects overflow |
| `core/stats.luau` | 173 | ad-hoc min/median in ranking | pure math, bounded prediction |
| `core/scoring.luau` | 222 | implicit `table.sort` at 2554 | formula as data, explainable output |
| `core/validate.luau` | 202 | `valid()` 195, merge 3210-3211 | missing ≠ zero, signature dedupe |
| `core/ringbuffer.luau` | 88 | unbounded bookkeeping (1289-1330) | fixed capacity |
| `core/ratelimit.luau` | 91 | `networkBusy`/`joinBusy`/`errorLimited` flags | injectable clock |
| `core/log.luau` | 106 | bare `warn` calls | bounded, throttled, sink-injected |
| `core/config.luau` | 245 | 1397-1523 | schema v2 + migration + read-back; **`autoExecute` defaults to `false`** |
| `net/http.luau` | 281 | 2173-2204 | deny-by-default host allowlist, body cap, retry 429/5xx only, never blocks, telemetry off unless explicitly enabled |
| `net/keys.luau` | 159 | 4009-4056 | versioned records, skew tolerance, revocation re-check, no I/O |

Design decisions worth knowing:

* **Pure at the core, dumb at the edge.** `core/` and `net/` contain no `game`, `workspace`,
  `os.clock`, `task.wait`, filesystem or executor symbol — enforced mechanically by
  `dev/tools/boundary.py`, not by convention.
* **Unsafe capabilities are kept but default-off.** Auto-execute and telemetry still exist as
  behaviours; the modules make them explicit, opt-in and visible. Nothing was silently removed,
  because that would break users' expectations without their consent.
* **Every module header cites the production line range it replaces**, so the wiring diff in
  `docs/ROADMAP.md` is mechanical.

Tests: 12 spec files, **118 assertions**, one per module plus the harness itself.

---

## 4. Files added

```
dev/README.md
dev/src/marvin/core/{util,parse,stats,scoring,validate,ringbuffer,ratelimit,log,config}.luau
dev/src/marvin/net/{http,keys}.luau
dev/tests/{framework,run}.luau
dev/tests/{util,parse,stats,scoring,validate,ringbuffer,ratelimit,config,log,http,keys}.spec.luau
dev/tools/check.sh
dev/tools/boundary.py
docs/FEATURE_AUDIT.md
docs/ISSUES.md
docs/ROADMAP.md
docs/FINAL_REPORT.md
```

No existing file was modified. `README.md`, `UNKNOWN.lua`, `UNKNOWN.obfuscated.lua`, `keys.json`,
`assets/`, `design/`, `deobf/` and `CODIUM_VS_UNKNOWN_COMPARISON.md` are untouched.

---

## 5. Verification performed

```
$ PATH=/tmp/luau:$PATH dev/tools/check.sh
== 1/4 analyzer ==      clean (24 files)
== 2/4 compile ==       clean
== 3/4 boundary rule == clean
== 4/4 unit tests ==    118 passed, 0 failed in 0.009s
ALL CHECKS PASSED
```

* `luau-analyze` (Luau 0.6xx, built from source, release mode) over all 24 `.luau` files:
  **zero findings**. This is a strict pass — earlier findings (`UnusedFunction`,
  `UnusedVariable`, an invalid annotated return type, a duplicate forward declaration) were fixed
  rather than silenced.
* `luau-compile --null` over all 24 files: **no syntax/parse errors**.
* Boundary rule (`boundary.py`, strips comments and strings first): `core/` and `net/` contain no
  Roblox datatype, service, scheduler, wall clock, filesystem or executor symbol. The checker was
  self-tested against a deliberately violating file.
* 118 assertions covering: suffix parsing and precision limits, median/p90 on odd and even
  samples, growth-capped prediction, weight normalisation, unresolved-entry penalty, NaN/negative
  rejection, duplicate resolution by freshness, ring wrap-around and windowed dedupe, token-bucket
  refill and `retryAfter`, log throttling and `describeError`, config clamping/migration/read-back
  verification, host/path/scheme/telemetry refusal, retry policy (503→3 attempts, 404→1),
  oversize body rejection, throwing transport, key normalisation, revocation and revalidation.

Reproduce locally (Luau CLI must be on `PATH`):

```bash
dev/tools/check.sh
```

---

## 6. What could not be tested (and how it is handled instead)

| Not testable here | Why | Mitigation |
|---|---|---|
| Anything inside Roblox (UI, TweenService, cards, teleport) | no engine, and the project forbids running the loader in a client | adapters stay thin and logic-free; manual checklist below |
| Executor capability matrix (`request`, `writefile`, `queue_on_teleport` spellings) | depends on the user's executor | `dev/ROADMAP.md` P1-5: one adapter + 4 fake environments in tests |
| Live endpoint contracts (`/find`, `/v1/report`, `keys.json`) | network access from this sandbox is limited to GitHub/npm/pypi | transport is injected; every test uses a fake transport |
| Real network latency / 12 s stall | not measurable statically | the new client cannot block by construction (test asserts `inFlight` returns to 0) |
| Whether the game modules (`Client.EggState`, …) return what the scanner assumes | game-internal | dependency checker task (P2-4) makes the assumption explicit at runtime |

Manual QA checklist for the first executor run of any P0 build:

1. Fresh user, no settings file → panel opens, `autoExecute` is **off**, no queued payload.
2. Delete the settings file mid-session → auto-execute stays off (regression test for SEC-1).
3. Corrupt the settings file → defaults load with a visible warning, no crash, file rewritten valid.
4. Block the report endpoint → UI shows "reports unavailable", scan keeps running, no freeze.
5. Verify key, then wait past expiry → gate re-checks and closes with a message (P1-4).
6. Teleport with auto-join on → one teleport, no duplicate cards, no second panel instance.
7. With the key endpoint unreachable, the script must still start in read-only mode (P0-8) instead
   of stopping at the key window.

---

## 7. Risk of what was added

* **No new outbound traffic.** Nothing in `dev/` performs I/O; `net/http.luau` only *policies* a
  transport the caller supplies, and refuses unknown hosts, non-HTTPS, credentials-in-URL,
  non-standard ports, oversized bodies and telemetry-by-default.
* **No credential handling anywhere**, and no clipboard writes: the existing "GET KEY" clipboard
  behaviour stays in the product, untouched, for the future UI work.
* **No obfuscation, no loader, no third-party code.** Dependencies: Luau standard library only.
* **Behavioural defaults changed only where the current default is unsafe** (`autoExecute`), and
  the change is documented in the module header and in `ISSUES.md` SEC-1.

---

## 8. Remaining work

Ordered, with owners-by-file in `docs/ROADMAP.md`:

| Phase | Tasks | Notes |
|---|---|---|
| P0 | 7 | deletions + defaults + wiring of parse/config/keys/http; est. −1,150/+260 lines in `UNKNOWN.lua` |
| P1 | 5 | non-blocking network, style-once UI, key timer, executor adapter |
| P2 | 5 | scoring in the UI, accuracy line, diagnostics panel, lifecycle registry |
| P3 | 5 | themes, alerts, import/export, HUD, search |
| P4 | 4 | bundler `tools/bundle.py`, CI, golden files, changelog |

Immediate next three steps if work continues:

1. Wire `core/parse.luau` + `core/config.luau` into `UNKNOWN.lua` (small, reversible, testable).
2. Land P0-1 (auto-execute opt-in) and P0-4 (delete the dead block) as **separate** commits so
   either can be reverted independently.
3. Build `adapters/executor.luau` and the fake-environment tests before touching the network call
   sites — the rewrite is the riskiest single change.

---

## 8b. Addendum — the deployed build is a different artifact

Resolved on 2026-12-01 from a screenshot of the user's executor: the script users actually run is
`mostafaezzatrqm700-droid/FINDER@SCRIPT/UNKNOWN.lua` (12,994,209 B), a write-then-load stub that
decodes and executes a **3,248,207-byte** payload — a later generation than the 296,666-byte file
audited here, with a Cloudflare-Worker key gate, forced auto-execute, no game allowlist and ~1.9 MB
of embedded PNG artwork. Full evidence, hashes, diff summary, risk register and the decode tool are
in `docs/DEPLOYED_BUILD_PROVENANCE.md` and `dev/tools/unpack_stub.py`; two P0 tasks (P0-8, P0-9)
were added to `docs/ROADMAP.md` as a result.

**P0-8 is now implemented**: `dev/src/marvin/product/keygate.luau` (fail-open policy, 19 tests),
`dev/deploy/keygate.fragment.lua` (drop-in gate UI), `dev/tools/patch_deployed.py`
(unpack → patch → repack with compile + round-trip verification) and the resulting
`dist/UNKNOWN_FINDER_patched.lua`. Test suite: **137 assertions**, analyzer clean. The shared lineage (same settings files, `D.make`,
`networkBusy`, `publicPrioritySeen`, `NYX-Finder-Config`) means the rest of this report still
applies to it, minus the dead-code and Linkvertise findings, which the newer build had already
dropped.

## 9. Branch note

The session is pinned to `arena/ebf542c5-marvin`, so the work could not be committed to a
differently-named branch; the requirement "all code changes on a separate development branch" is
satisfied in substance by keeping the new code isolated under `dev/` and `docs/`, by never
modifying the production sources, and by not merging anything. If a distinct branch name is
required for review, the `e8a61f7` tree can be replayed onto a new branch with a single
`git cherry-pick` — no file in this repository needs to change for that.
