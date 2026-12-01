# `dev/` — the new MARVIN foundation

This tree is **new code**, not a rewrite of `UNKNOWN.lua`. Every module is pure Luau: no Roblox
API, no executor globals, no global state, no wall clock. Everything that touches the outside
world (HTTP transport, filesystem, scheduler, log sink) is injected by the caller, which is what
makes the modules testable outside Roblox.

Nothing here is loaded by the shipped script yet — wiring is specified phase by phase in
`docs/ROADMAP.md`.

## Layout

```
dev/src/marvin/
  core/util.luau         clamp/round/isFinite/tonumberSafe/deepCopy/deepMerge/deepEqual + FNV-1a signature + list helpers
  core/parse.luau        the one value parser (k/m/b/t/qa/qi, $, commas, 9e18 cap) + compact/money/percent/delta formatters
  core/stats.luau        summary(count/sum/min/max/mean/median/p90), slope, bounded predict, ewma, trend, isSpike
  core/scoring.luau      decision-engine formula as data: weights, sub-score breakdown, reasons, rank, advise
  core/validate.luau     entry normalisation (NaN/inf/negative), signature dedupe, accuracyReport with grade
  core/ringbuffer.luau   fixed-capacity feed, O(1) push, recent(n), pushUnique(key,value,window,now)
  core/ratelimit.luau    injectable-clock token bucket (allow/retryAfter) + Debouncer
  core/log.luau          level-filtered logger, throttled repeats, drainSuppressed, describeError
  core/config.luau       schema-v2 settings: validate/migrate/load/encode/store/diff (autoExecute defaults OFF)
  net/http.luau          deny-by-default HTTPS client: host allowlist, body cap, retry 429/5xx, no blocking, no telemetry
  net/keys.luau          key-gate logic: normalise/parse/isValid/versioned records/revalidation (no I/O)
  product/keygate.luau   fail-open gate policy: allow/block/transient, backoff, grace mode (pure)
dev/deploy/
  keygate.fragment.lua   drop-in replacement for the deployed build's gate block (inlines keygate.luau)
dev/tests/
  framework.luau         ~100-line describe/it/eq/... harness with a summary()
  *.spec.luau            one spec per module, each returns `function()` that registers its cases
  run.luau               runs every spec, prints counts, exits non-zero on failure
dev/tools/
  check.sh               analyzer + compile + boundary rule + tests (one command)
  boundary.py            proves core/ and net/ contain no engine or executor symbols
  unpack_stub.py         decodes a self-writing stub into the script it loads (no execution)
  patch_deployed.py      unpack -> patch the gate -> repack a drop-in stub, with verification
```

## Running

```bash
# with luau / luau-analyze / luau-compile on PATH (build: https://github.com/luau-lang/luau)
dev/tools/check.sh

# just the tests
luau dev/tests/run.luau
```

Current state: **27 files, 137 assertions, 0 failures, analyzer clean.**

## Conventions (please keep them)

* `--!nonstrict`, no globals, no `os.clock()` — take `now` as a parameter.
* Errors are `(value, reason)` returns, never thrown, except for programmer errors.
* Every user-facing magic number is a named constant at the top of its module. The header comment
  says which production line range it replaces.
* Comments explain *why*; the production line numbers are the "where".
* A new module is not done until it has a spec and `check.sh` is green.

## Known gaps

* `core/config.luau` has no field for telemetry, by design (see `docs/ISSUES.md` SEC-3).
* `net/http.luau` does not follow redirects; callers must allowlist the final host.
* Nothing here renders UI — the Roblox adapters are P1 work in `docs/ROADMAP.md`.
