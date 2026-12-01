# MARVIN — defect and risk register

Every entry: **id · severity · evidence · impact · intended fix · status in this branch**.
Severity: **S1** supply-chain/security, **S2** user-visible wrongness or hang, **S3** performance
or maintainability, **S4** polish. Line numbers refer to `UNKNOWN.lua` at `93bf1b6`.

Status legend: `won't fix` (product decision), `dev` (solved by a module in `dev/src/marvin`),
`roadmap Pn` (planned, see `ROADMAP.md`).

---

## A. Supply chain / security

### SEC-1 · S1 · Auto-execute is on by default and re-loads remote code
**Evidence:** 28 `autoExecuteEnabled = true`; 36-58 build the payload
`loadstring(game:HttpGet('<RAW_SCRIPT_URL>?v=<os.time>'))()` and queue it for the next teleport.
The payload is **fail-open** (line 51): `if not ok or type(s)~='table' or s.autoExecute~=false then
<execute> end` — a deleted, unreadable or legacy settings file therefore *re-enables* remote
execution. 1519 persists `true` for every new user.
**Impact:** the script re-establishes itself in a new server by fetching and executing whatever the
repository serves at that moment. No hash, no signature, no version pin. A compromised repo or a
MITM at the raw-GitHub layer silently becomes code execution in the user's client — forever, across
teleports, for every new user who never touched the setting.
**Fix:** default **off**; execute only a pinned, hashed payload; show the hash/version before
queueing; make the setting explicit on first run.
**Status:** `dev` — `core/config.luau` defaults `autoExecute = false`; the trusted-host and
size/retry policy lands in `net/http.luau`. Pinning/verification: `roadmap P1`.

### SEC-2 · S1 · The report endpoint and room key come from a third-party config
**Evidence:** 2329-2344 fetch `syss1211/Tenshi-script/main/NYX-Finder-Config.json`, validate the
host with `^https://[%w%.%-]+$`, then use `config.endpoint` and `config.room` for every broadcast
(2345-2400) and feed read (2407+).
**Impact:** whoever controls that repository decides where every installed client sends its
reports, and which room they join. The regex accepts any host, including a lookalike. This is the
single largest trust hole in the design: the product is *remote-configurable from an account the
maintainer may not own*.
**Fix:** ship the endpoint in-repo (not remotely), require an allowlist of exact hosts, refuse
`http://`, ports, userinfo, and redirects to unlisted hosts.
**Status:** `dev` — `net/http.luau` is deny-by-default with an exact/wildcard host allowlist and
path prefixes; `roadmap P0` moves the endpoint in-repo with a config signature.

### SEC-3 · S2 · Telemetry is on, silent, and not user-controllable
**Evidence:** 2295-2328; a worker POSTs feature metadata to `experimental/…/v1/report` every 8 s
(`reporterId = Http:GenerateGUID(false)`), gated only by whether the *experimental* config exists.
**Impact:** undocumented outbound traffic; the user has no switch, no notice, no disclosure.
**Fix:** delete it, or keep it behind a visible setting that defaults to off and states exactly
what is sent.
**Status:** `dev` — `net/http.luau` refuses `purpose="telemetry"` unless `allowTelemetry` was
passed explicitly; `core/config.luau` has no telemetry field at all. `roadmap P2` removes the worker.

### SEC-4 · S2 · Client-side key gate presented as an access control
**Evidence:** 4009-4037; keys are a public `keys.json` on raw GitHub, compared upper-cased in
memory, with a 24 h client-clock expiry stored in a local file (4033-4056).
**Impact:** anyone can read the key list or patch the two `if` statements; the gate provides
*no* protection. That is an acceptable product choice (it is an ad-gate, not a licence), but the
file and README describe it as a "Cloudflare Key Gate", which invites users to trust it as one.
**Fix:** keep the funnel, stop calling it security; store a versioned record; re-check against the
remote list on a timer; never grant features based on a local file alone.
**Status:** `dev` — `net/keys.luau` (versioned records, skew tolerance, revocation-aware
`recordValid`, `needsRevalidation`). `roadmap P3` for the UI wording.

### SEC-5 · S3 · Global namespace collisions
**Evidence:** 1259 `_G.__MARVIN_ULTIMATE = engine`; 3981-3993 `getgenv().__MARVIN_RUNNING_JOB`.
**Impact:** any other script can overwrite either key; the guard can be spoofed to stop MARVIN
from starting, or to start it twice.
**Fix:** keep `_G.__MARVIN_ULTIMATE` for compatibility (users reference it) but validate it before
trusting it; store the run guard under a namespaced table with a fingerprint.
**Status:** `roadmap P3`.

---

## B. Network stack

### NET-1 · S2 · Every HTTP call blocks the caller for up to 12 s
**Evidence:** 2173-2204; `network()` spins `while active and not done do task.wait(0.05) end` with
an `os.clock()+12` deadline.
**Impact:** the scan loop, the UI and the auto-join path all stall behind a slow endpoint; the
whole panel freezes while a report is in flight.
**Fix:** non-blocking single-flight with a completion callback / promise; cap the wait by policy
rather than by a polling loop.
**Status:** `dev` — `net/http.luau` never blocks: it returns "in flight" immediately and reports
completion via the callback; `roadmap P0` for the call-site rewrite.

### NET-2 · S2 · One global lock serialises unrelated requests
**Evidence:** 2173 `networkBusy` is a single module-wide flag; 2180 returns
`false,'Network request still pending'` for *any* second caller.
**Impact:** a feed refresh and a broadcast cannot overlap, and a report that outlives its ticket
can leave the flag set, so subsequent requests are rejected until it clears.
**Fix:** per-URL in-flight keys with a bounded table.
**Status:** `dev` — `net/http.luau` keys in-flight by URL, and clears on every exit path
(`getStats().inFlight` is asserted to return to 0 by the tests).

### NET-3 · S2 · No retry, no backoff, no status classification
**Evidence:** 2186-2200 — one shot; any failure is final; `pCall` result only inspected for
`Success`.
**Impact:** a single 503 or a cold GitHub cache produces a user-visible "Failed" and an empty
panel.
**Fix:** retry 429/5xx with exponential backoff + jitter, never retry 4xx.
**Status:** `dev` — `net/http.luau` (tests cover 503→3 attempts, 404→1 attempt, backoff caps).

### NET-4 · S2 · Response bodies are unbounded
**Evidence:** 2191 `response.Body` is decoded directly.
**Impact:** a hostile or broken endpoint can hand the client a multi-megabyte string, freezing the
frame while `JSONDecode` runs.
**Fix:** reject bodies over a cap before decoding.
**Status:** `dev` — `maxBytes` (default 512 KiB), tested.

### NET-5 · S3 · Feed pagination trusts the cursor
**Evidence:** 2407-2482; `nextOffset` from the response, 30-page cap, `seenPages` guard.
**Impact:** mostly guarded already (good), but a page that repeats with a *new* cursor still
re-appends duplicates — the dedupe is by cursor, not by record.
**Fix:** dedupe by `entry.key` while appending.
**Status:** `dev` — `core/validate.luau` `normaliseAll` dedupes by signature and keeps the fresher
record.

---

## C. Data handling

### DATA-1 · S2 · Four incompatible number parsers
**Evidence:** `money` 188, `displayedRate` 176, `parseValue` 3869 (k/m/b/t/qa/qi, `$`, commas),
`parseServersMinValue` 2217 and `parseAutoJoinMinValue` 2245 (strict `1B..50B`), `fitFinanceText`
3090.
**Impact:** `"1.5 B"` is accepted in one place and rejected in another; a user who types `2b` in
one field and `2B` in the other can get different results; the broadcast payload and the display
can disagree on the same egg.
**Fix:** one parser, one formatter, used everywhere.
**Status:** `dev` — `core/parse.luau` (+ 12 tests) replaces all four.

### DATA-2 · S2 · Missing data is silently turned into zero
**Evidence:** ~40 `tonumber(x) or 0` sites; 195 `valid()`; 198 `computedRate`.
**Impact:** an egg whose rate the game failed to replicate is ranked *below* every real egg and
can be "joined" as if it were worthless; conversely `or 0` masks NaN.
**Fix:** distinguish "unavailable" from "zero" at the boundary; reject rather than coerce; report
coverage.
**Status:** `dev` — `core/validate.luau` (`invalid-number`, `missing` issues + `accuracyReport`).

### DATA-3 · S3 · Settings file is unversioned and unverified
**Evidence:** 1516-1523 writes 9 keys with no schema field; 1397-1470 reads with independent
`type()` checks; `writefile` result ignored.
**Impact:** no way to migrate later; a truncated write (executor killed mid-write) silently resets
the user's configuration on next launch; a stale field can never be retired.
**Fix:** `schemaVersion`, per-field validation with warnings, write-then-read-back verification,
and a one-step migrator.
**Status:** `dev` — `core/config.luau` (+ 16 tests).

### DATA-4 · S3 · Duplicate detection is keyed by a mutable signature
**Evidence:** 3076 `cardSignature` decides re-render; 3210-3211 merge by `key` only.
**Impact:** two servers' eggs with the same in-game key collapse into one card; a rate change
mutates the signature and causes a full re-render of the row.
**Fix:** signature over identity + *coarse* value buckets; dedupe on identity, not on the
rendered string.
**Status:** `dev` — `core/validate.luau` `signature` (identity only), FNV-1a via `core/util.luau`.

### DATA-5 · S4 · Unbounded bookkeeping tables
**Evidence:** 1289/1292/1318 `D.publicPrioritySeen[key] = os.clock()` — inserted, never pruned.
**Impact:** slow growth for the lifetime of a long session (one entry per distinct egg seen).
**Fix:** bounded ring buffer or timed sweep.
**Status:** `dev` — `core/ringbuffer.luau` (`pushUnique` with a window).

---

## D. Reliability / lifecycle

### REL-1 · S2 · Startup can terminate silently
**Evidence:** 3938-3953 `while alive do local ok = pcall(run); if ok then return end; task.wait(...) end`.
**Impact:** if `run()` returns normally — which it does on several early `return`s (missing module,
no player) — the loop exits and the script is simply gone, with only a `warn` in some paths.
**Fix:** classify exit reason; retry only on transient failure, and surface a persistent status for
fatal ones.
**Status:** `roadmap P2`.

### REL-2 · S2 · The advertised 60 s key re-validation does not exist
**Evidence:** banner lines 7-8 claim "re-validated every 60 s while running"; the only key fetches
are the startup auth-restore (4040-4056) and the Verify button (4304-4320).
**Impact:** a key revoked on the server keeps working for the rest of the session; documentation
and behaviour disagree.
**Fix:** implement the timer, or delete the claim.
**Status:** `dev` — `net/keys.luau` `needsRevalidation`/`refresh` makes it a one-liner; `roadmap P1`
wires the timer.

### REL-3 · S3 · No task or connection registry
**Evidence:** 12 `task.spawn`, 12 `task.defer`, `RunService` handlers; nothing tracks handles.
**Impact:** re-executing the script in the same session stacks loops (`heartbeat` handlers, scan
loop, network pollers) because only the *first* `launch` is guarded, and the guard is keyed on
JobId.
**Fix:** registry with `cleanupAll()` and a single owner per concern.
**Status:** `dev` — `core/ratelimit.luau` (`Debouncer`) + `roadmap P2` registry.

---

## E. Performance

### PERF-1 · S3 · Four full-descendant restyle passes
**Evidence:** 1925, 2009, 2054, 3708 each iterate `panel:GetDescendants()` and restyle.
**Impact:** every theme/scale/settings change walks and re-touches the entire tree; the panel has
hundreds of instances, so each pass is O(n) with several property writes per instance.
**Fix:** style at construction; keep a list of styled instances; never scan the tree again.
**Status:** `roadmap P1`.

### PERF-2 · S3 · Polling instead of events
**Evidence:** 2173-2204 (12 s / 50 ms poll), 3931 `task.wait(1)` scan cadence, 60 s config poll.
**Impact:** up to 240 wake-ups per HTTP call; a 1 s scan re-renders even when nothing changed
(only `cardSignature` prevents the writes).
**Fix:** event-driven waits with a watchdog; scan on `EggState` change with a floor interval.
**Status:** `dev` — `core/ratelimit.luau` token bucket replaces flag polling; `roadmap P2`.

### PERF-3 · S3 · 928 dead lines (21 % of the file)
**Evidence:** §3 of `FEATURE_AUDIT.md`.
**Impact:** larger parse time, worse cold-start errors, and every reader is misled about the
feature set.
**Fix:** delete, or move to a branch and re-land one module at a time behind tests.
**Status:** `roadmap P0` (delete) — the useful kernels are re-implemented in `dev/src/marvin`
with tests, so nothing is lost.

---

## F. Missing features that users would notice

| # | Missing | Why it matters | Planned |
|---|---|---|---|
| M1 | No way to see *why* an egg is recommended | the ranking is invisible | `core/scoring.luau` returns reasons + breakdown; UI in P2 |
| M2 | No sound or desktop-style alert for a top egg | users watch the panel constantly | P3 |
| M3 | No export/import of settings | switching device loses setup | `core/config.luau` encode/decode; P3 |
| M4 | No theme choice | one hard-coded theme | P3 (feature 34 done properly) |
| M5 | No error log the user can send | support is guesswork | `core/log.luau` + `describeError`; P2 |
| M6 | No rate-limit feedback | "Network busy" appears without explanation | `net/http.luau` `retryAfter`; P1 |

---

## G. What is already good (keep it)

* `saveTop5Cache` (3173) throttles to 1 write/s **and** skips identical bytes — the right pattern.
* Feed pagination has a page cap **and** a duplicate-cursor guard (2407-2482).
* `retiredLocal` tombstones are pruned (3271).
* Teleport settings survive the hop (`SetTeleportSetting`, 1373) — better than a file.
* Startup feedback exists before the game is ready (3851).
* The scanner tolerates a missing game module (`pcall` + assert fallback, 3860).

---

## H. Counts

| Severity | Count |
|---|---|
| S1 | 2 (SEC-1, SEC-2) |
| S2 | 9 |
| S3 | 9 |
| S4 | 1 |
| **Total** | **21** |

Solved by code in `dev/src/marvin` (with tests): SEC-1 (default), SEC-2, SEC-3, SEC-4, NET-1..4,
DATA-1..5, REL-2, PERF-2. Remaining are roadmap items with named files.
