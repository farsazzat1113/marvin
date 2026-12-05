# MARVIN — Stage 8: runtime verification

**Date:** 2026-11-30 · **Branch:** `arena/f7db326c-marvin`
**Scope:** verify the compatibility build's installation hierarchy and
execution order, add an opt-in runtime diagnostic mode, verify feed
error-handling, and provide a repeatable live test checklist. **No packaged
source was modified** and `MarvinFinderRelease.rbxlx` is byte-unchanged
(`38535a59…`); the Finder is fully preserved.

This report separates **automated results** (actually executed here) from
**live-server checks** (require Roblox; not claimed).

## 1. Compatibility build inspection (automated — done)

`package/MarvinFinderCompat.rbxmx` parsed with `xml.etree.ElementTree`:

```
roblox v4
└─ MarvinFinder [Folder]
   ├─ ReplicatedStorage [Folder]   → Marvin [Folder: core(13) net(2) product(6) adapters(5) ui(1)]
   ├─ ServerScriptService [Folder] → MarvinServer [Script, source embedded]
   └─ StarterPlayerScripts [Folder]→ MarvinClient [LocalScript, source embedded]
```

29 script-bearing Items; all classes are standard Studio-serializable
classes; every source round-trips byte-identically against `release/src`
(`tools/build_compat.py --verify`).

## 2. Installation hierarchy & script execution order (static analysis)

| # | What runs | When | Order guarantees / race handling |
|---|---|---|---|
| 1 | `ServerScriptService/MarvinServer` (Script) | Server start, before players join | Requires all modules synchronously at load (any missing module errors loudly in the server log — installation mistakes are visible). Creates `ReplicatedStorage/Marvin/MarvinRemote` **only on public live servers**; returns early on Studio/private/reserved (by design). |
| 2 | `StarterPlayerScripts/MarvinClient` (LocalScript) | Each player join | Requires modules synchronously at load; `Marvin:WaitForChild("MarvinRemote", 15)` tolerates server/client startup races — on timeout it runs local-only, no error. |
| 3 | Refresh loop 4 s / session tick 2 s | After client init | Independent `task.spawn` loops; UI renders from Finder state every refresh. |

Roblox does not guarantee run order between sibling Scripts, which is why
every cross-script dependency is a `WaitForChild` with a timeout rather than
an assumption. Module `require` order is deterministic (synchronous, at
load).

## 3. Runtime diagnostic mode (new, opt-in, zero modification)

`package/MarvinDiagnostics.rbxmx` (14,358 bytes, sha256 `8a86707e…`) — an
insertable overlay for a **published test place** that instruments the
installed tree read-only. Remove it after verifying.

```
MarvinDiagnostics [Folder]
├─ ServerScriptService [Folder]   → MarvinDiagnostics [Script]
└─ StarterPlayerScripts [Folder]  → MarvinDiagnosticsClient [LocalScript]
```

It logs (prefix `[MarvinDiag]`, each line ending `— OK` / `— FAIL`):

- **Server initialization**: probe reached; `MarvinServer` Script presence;
  environment gate detection (Studio/private/reserved correctly creates no
  remote); module require graph incl. all adapters; MemoryStore
  write/remove liveness probe on live servers.
- **RemoteEvent connectivity**: server side waits for `MarvinRemote`
  (created by the real `MarvinServer` init — presence proves init
  completed); client side independently waits for it (proves replication).
- **Server→client replication**: server publishes results to
  `ReplicatedStorage.MarvinDiagnosticsStatus` attributes; the client reads
  them (proves both probes ran and state replicated).
- **Client initialization**: hierarchy replication, 14-module require graph,
  FieldSource scan pipeline.
- **Feed connection status**: a throwaway Finder reports
  `view().feed.state` — must be `off` (the probe never requests consent).
- **Smart Join readiness**: consent gate must *refuse* arming without
  consent; with local throwaway consent it arms and `choose()` returns the
  standby decision.
- **Finder panel initialization**: constructs the real `FinderPanel` against
  the throwaway session (proves UI builds in-engine), then destroys it 2 s
  later so it never duplicates the real panel.

The probe sends **no network traffic** (its session `send` is a stub) and
takes no consent. Both probes are pcall-wrapped throughout.

## 4. Feed empty/unavailable error handling (automated — done)

New unit tests in `release/tests/protocol.spec.luau` (suite now 118 cases):

- *Empty feed*: a successful `feed_result` with zero rows is a valid update
  (`feed_updated`, `feed.state == "ok"`, `count == 0`), not an error;
  `choose()` returns a standby `none`.
- *Malformed feed*: a non-table payload is rejected (`feed_invalid`), the
  connection status flips to `error` with reason surfaced, and no partial
  data is applied.
- Already covered before Stage 8: `feed_failed` reason surfacing, feed
  timeout (10 s) with server cancel, consent timeout/revocation, late-reply
  fencing, bridge deadline fencing of a stuck feed.

In the UI (statically verified): empty list shows
"Loading public feed…" while a fetch is in flight, the feed error reason
when failed, "No servers report eggs above your filters…" when connected
and empty.

## 5. Repeatable test checklist (published test place)

Prereqs: the experience is yours; you have publish rights; two test accounts
(or two Studio-launched clients + a live server) help but one suffices for
most steps.

**Setup (once per test place)**
1. Insert `MarvinFinderCompat.rbxmx`; drag the three children to their
   services (see `INSTALL.md` Option B). Tag ≥1 egg instance with
   `MarvinObservable` + `MarvinId/MarvinName/MarvinDisplayedRate`.
2. Insert `MarvinDiagnostics.rbxmx`; drag its two children likewise.
3. Publish to a **private test slot** of the experience.

**Run (each verification round)**
4. Join the published server. Open the Output/log console (both server and
   client views).
5. `[MarvinDiag] server:` lines — expect all `— OK`; on a live server the
   MemoryStore probe must be OK; `MarvinRemote present` must be OK.
6. `[MarvinDiag] client:` lines — expect all `— OK`, including
   "MarvinRemote visible to client", "feed connection status: off", the
   Smart Join consent-gate check, and "Finder panel initialized".
7. The real panel is visible; press **F** to hide/show. Status line reads
   "Local scan only…". The tagged egg appears as a row with its displayed
   rate.
8. Toggle **View public feed: ON** → consent handshake → status "Consent
   active…" and feed line "feed: ok, Ns ago (M entries)" (M=0 until another
   server shares — that is success, not failure).
9. Toggle **Share this server: ON** (requires owner `allowPublish=true`) →
   from a second live server/account, the feed lists this server's egg with
   a `Join` button; pressing it issues a teleport (status
   "join_issued — arrival is not guaranteed").
10. Enable **Smart Join** with a minimum below the shared egg's rate → the
    client teleports to the sharing server; on arrival the panel restores
    Smart Join state (TeleportSettings) and the egg shows as local.
11. Shutdown/full-target case: join a server that fills or shuts down →
    status "join_failed"/redirect skip; the target is skipped for 3 min and
    Smart Join tries the next candidate.
12. Revoke both consents → feed clears, scope returns to Local, Smart Join
    turns off; server-side listing expires (≤45 s TTL).
13. Remove the diagnostics overlay and republish.

**Pass criteria:** all `[MarvinDiag]` lines OK; steps 7–12 behave as
described; no errors in either console. **Rollback:** delete the three
installed objects (and diagnostics) and republish — nothing else was
touched.

## 6. Automated results (executed in this environment)

`PATH=.tools:$PATH bash release/tools/check.sh` → **ALL CHECKS PASSED (9/9
after the auth-removal pass; 8/8 at the time of this stage)**:

| Stage | Result |
|---|---|
| 1 luau-analyze (src + tests + diagnostics) | clean, **42 files**, 0 findings |
| 2 luau-compile (same set) | clean |
| 3 boundary rule (core/net engine-free) | clean |
| 4 no-auth audit (added later) | clean |
| 5 release unit tests | **118/118 passed** (incl. 2 new feed error-handling cases) |
| 6 reference foundation regression | 118/118 passed |
| 7 v1 `.rbxlx` frozen-hash check + v2 rebuild + verify | v1 `38535a59…` preserved; v2 `b04dd98a…` (28 scripts) |
| 8 `MarvinFinderCompat.rbxmx` rebuild + verify + embedded compile | `a041a197…` (28 scripts) |
| 9 `MarvinDiagnostics.rbxmx` rebuild + verify + embedded compile | `8a86707e…` |

## 7. Live-server checks (NOT executed — no Roblox runtime here)

Steps 4–13 of the checklist, specifically: actual RemoteEvent traffic, real
MemoryStore read/write, real teleports, TeleportSettings persistence across
hops, panel rendering, and the two-server feed. These are prepared
(diagnostics + checklist) but **not claimed**.

## 8. Remaining blockers

| Blocker | Impact | Unblocked by |
|---|---|---|
| No Roblox runtime in this environment | Live behavior unverified | Owner runs §5 checklist on a published test place |
| MemoryStore `ListItemsAsync` unreliable in Studio | Feed must be verified live, not in Studio | Live server (documented in checklist) |
| Diagnostics can't observe the real client's internal Finder (no shared handle) | Probe uses a throwaway Finder; the real session is verified via its visible panel + status lines | Acceptable by design; a future debug attribute bridge could expose it |
