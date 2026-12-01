# MARVIN — first-party release (unfinished prototype)

This is a from-scratch, owner-authorized reimplementation of the MARVIN egg
finder. It is **not** the legacy script: there is no key gate, no external
HTTP, no auto-execution, no persistence, and no player-tracking feed. It is
also **not finished**: the engine-facing adapters are written against the
documented Roblox APIs but have **not yet been run inside Roblox Studio** (see
[Verification gaps](#verification-gaps)).

## Layout

```
release/
  default.project.json    Rojo project (ReplicatedStorage + server + client)
  .luaurc                 analyzer config (Roblox globals for adapters/UI)
  src/
    Marvin/
      core/               hardened pure modules (config, parse, stats, scoring,
                          validate, ratelimit, ringbuffer, log, util,
                          feedpages, smartjoin, lifecycle, present)
      net/                retired: the HTTP interface denies everything; no
                          key/auth module exists anywhere in the tree
      product/            Scanner, Finder, Selection (engine-agnostic);
                          SharedService, ServerBridge, ClientSession (injected I/O)
      adapters/
        FieldSource.luau  reads only owner-tagged, already-replicated instances
        Roblox/           concrete engine adapters (MemoryStore, Teleport,
                          OwnerConfig) — thin, untested in-engine
      ui/FinderPanel.luau plain-Instance UI; owns no state
    server/init.server.luau   server lifecycle (public servers only)
    client/init.client.luau   client lifecycle (local-only by default)
  tests/                  CLI test suite (framework + specs + runner)
  tools/check.sh          analyzer + compile + boundary + both test suites
  package/MarvinFinder.lua  standalone single-file client bundle (see
                          docs/STANDALONE_BUNDLE.md); built and verified by
                          check.sh stage 11
  reference/foundation/   unchanged pinned development fixture + notice;
                          historical code, not runtime
```

## Owner integration

1. Tag each egg/spawn instance you want scanned with CollectionService tag
   `MarvinObservable`, and set attributes on the instance:
   - `MarvinId` (string, stable unique id), `MarvinName` (string),
     `MarvinDisplayedRate` (string like `"2B/s"` or number per second — the
     value you show players is preferred over any estimate),
   - optional: `MarvinBaseRate` (number), `MarvinMultiplier` (number 1–100),
     `MarvinMutation` (string), `MarvinRarity` (integer 1–10).
   Only instances you tag are read. Nothing outside the tag is touched.
2. Sync with Rojo: `rojo build -o marvin.rbxl` from `release/`, or
   `rojo serve` into Studio. (Rojo is not vendored here.)
3. Edit `src/Marvin/adapters/Roblox/OwnerConfig.luau`:
   - `allowPublish` defaults to **false** — your servers do not broadcast
     anything until you opt in as the owner.
   - `allowRead` / `allowJoin` default to true but still require each player's
     own in-game consent; both are meaningless without the remote, which only
     exists on public servers.

## Privacy model

- **Off by default, independent consents.** Read-feed consent and share
  consent are separate switches, both off until the player toggles them in the
  panel. Enabling one never enables the other.
- **Leased, in-memory only.** Consent lives for 30 seconds server-side and is
  renewed only while the feature stays on. Nothing is persisted; leaving the
  game or closing the UI revokes (best-effort; the lease is the backstop).
- **Minimized payload.** Published rows contain only egg key/name/rate/
  provenance/mutation/rarity plus player count and capacity. No user IDs, no
  player lists, no device or session identifiers — this is enforced by
  construction in `SharedService` and covered by tests.
- **Bounded retention.** Directory entries expire via MemoryStore TTL (45 s)
  even if removal fails; revocation removes once and does not retry-storm.
- **Public servers only.** Private servers, reserved servers and Studio
  play-tests (empty `JobId`) never create the remote or touch the store.

## What joining honestly means

`TeleportOptions.ServerInstanceId` targets a specific public server of your
own place. If that server filled up or shut down, Roblox may deliver the
player to a *different* server, and a nonthrowing `TeleportAsync` only means
the request was accepted. The UI therefore always reports **"Teleport
requested — arrival is not guaranteed"**, and Smart Join re-checks both the
remote listing (fresh `GetAsync` immediately before teleporting) and the
local scan (it will not leave a local egg that is at least as good) before
issuing anything.

## Removed legacy behavior (by design)

- Key gate, key storage, and periodic key revalidation — gone entirely; the
  `net/keys` deny-stub module was removed, so no key-related code exists at
  all (see `docs/AUTH_REMOVAL.md`).
- All external HTTP, telemetry, Discord webhook/reporting, feature sync — gone
  (`net/http` has an empty allowlist and denies every call).
- Bootstrap auto-execution and remote code download — gone.
- Saved-settings restore that could silently re-enable auto-join — gone
  (there is no persistence at all).
- Reporting other players' eggs or IDs — gone. Sharing publishes only the
  sharing server's own tagged eggs, and only while a present player consents.

## Verification

With Luau 0.748 tools on `PATH`:

```sh
release/tools/check.sh
```

Latest result (this checkout): **ALL CHECKS PASSED** —

1. analyzer clean (31 files), 2. compile clean,
3. boundary rule clean for `core/`+`net/` (no engine globals, wall clock or
   scheduler in the pure layer),
4. release suite **62 passed, 0 failed**,
5. unchanged reference foundation fixture **118 passed, 0 failed**,
6. distribution artifact verified byte-identical to `src/`.

The pinned foundation's own `dev/tools/check.sh` was also run independently
against the pristine fixture and passes all four of its stages.

## Verification gaps (must be closed before calling this done)

- **No Roblox Studio run yet.** Rojo packaging, the server/client lifecycle,
  RemoteEvent wiring, `MemoryStoreService` behavior and `TeleportService`
  behavior are unverified in-engine. `ListItemsAsync` is documented by the
  community to behave inconsistently in Studio; verify on live servers.
- **No UI runtime verification.** `FinderPanel` is plain-Instance code checked
  only by compile/analyze.
- CLI tests cannot prove real teleports, arrival, cross-server MemoryStore
  replication timing, or quota behavior.
- Rate-provenance honesty depends on owners supplying truthful
  `MarvinDisplayedRate` attributes.

## Test coverage summary

- `security.spec` — retired HTTP/key interfaces deny; config v2 never restores
  unsafe flags; logger allowlist; no persisted secrets.
- `core.spec` — hardened parse/stats/scoring/validate/rate-limit/ring
  behavior, unknown-vs-zero preservation, bounds.
- `finder.spec` — local scan, thresholds, search, rank, history, consent
  fencing, feed validation.
- `shared.spec` — public-only directory, leases, revocation, expiry, filtering
  of stale/full/wrong-place/private rows, join revalidation, adapter failure
  contract (throw **or** explicit `false`), cancellation fencing.
- `protocol.spec` — end-to-end client↔bridge↔service: handshake, owner
  disable, timeouts with cancellation, renewal, stop-revocation, malformed
  messages, deadline fencing of a stuck feed, late-message rejection.
