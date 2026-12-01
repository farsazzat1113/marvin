# Provenance of the deployed build (what users actually run)

Recorded 2026-12-01. This note exists because the script an executor loads and the script that is
in this repository are **not the same artifact**. Everything below is static analysis; nothing was
executed, and no credentials or keys were used.

## 1. What the screenshot showed

```
loadstring(game:HttpGet("https://raw.githubusercontent.com/mostafa ezzatrqm700-droid/FINDER/SCRIPT...
```

Resolution (the account name is the one in the URL, the rest is clipped by the editor):

| Field | Value |
|---|---|
| Account | `mostafaezzatrqm700-droid` (created 2026-11-05, 2 public repos) |
| Repository | `FINDER`, default branch **`SCRIPT`** |
| File | `UNKNOWN.lua`, **12,994,209 bytes**, one line |
| sha256 | `9e1dcf1db60a22019e83f26b71bb488d25ddcff22bce7a9e4c962e0d5713d8d0` |

The same account also publishes `UNKNOWN@main/UNKNOWN.lua` — **3,253,536 bytes**, 3,128 lines,
readable, sha256 `efcd23f21c60533343e7d587bfce1a02afa6e51e82ae300aa294381337f38880`.

This repository's audited file (`UNKNOWN.lua`, **296,666 bytes**, 4,356 lines,
sha256 `d0a546c0…f39790`) is a **third, older generation** and is not what the executor runs.

## 2. The 13 MB file is a self-writing stub

It is one statement: six strings are decoded with

```
byte[i] = (raw[i] - offset - (i+1) * step) % 256
```

(per-string `offset`/`step`, `raw` being Lua `\NNN` escapes), then:

```lua
local payload = _f(1)
if type(writefile) == _f(2) then pcall(writefile, _f(3), payload) end   -- _f(2) = "function"
local chunk = loadstring(payload)
chunk()
```

Decoded strings:

| # | Bytes | Meaning |
|---|---|---|
| 1 | 3,248,207 | the actual script (head: `-- UNKNOWN | Direct launch; key verification disabled.`) |
| 2 | 8 | `function` |
| 3 | 28 | `UNKNOWN_AutoExecute_120.luau` — the file it writes and later re-reads |
| 4 | 51 | `UNKNOWN Auto Execute: could not save local script: ` |
| 5 | 77 | `UNKNOWN Auto Execute: writefile is unavailable; automatic reload may not work` |
| 6 | 41 | `UNKNOWN: could not compile saved script: ` |

Payload: **3,248,207 bytes**, 3,073 lines,
sha256 `81262071515df9ae549928c0bfed7d617b6c44e5da8146af48e51937dcafafe7`.

Reproduce with the tool added in this commit (arithmetic only, never executes the payload):

```bash
python3 dev/tools/unpack_stub.py /path/to/FINDER_SCRIPT_UNKNOWN.lua --out /tmp/payload.luau
```

## 3. The payload is a variant of `UNKNOWN@main`, not of this repository

Diff of `UNKNOWN@main` against the decoded payload: **25 changed hunks** over ~3,100 lines, i.e.
the same code base with local edits. The differences that matter:

| Area | `UNKNOWN@main` | deployed payload |
|---|---|---|
| Game guard | `TARGET_UNIVERSE_ID` + `ALLOWED_PLACE_IDS` allowlist, refuses other games | **removed** — runs anywhere |
| Auto-execute | respects `autoExecute` from settings before *and* after load | **forced on** at launch (`-- Auto Execute starts enabled on every fresh script launch`) plus the settings check inside the queued payload |
| Teleport target | `teleportToStealAnEggServer(...)` with a validated place id | hard-coded `Teleports:TeleportToPlaceInstance(80978566387592, target.jobId, D.player)` |
| Server validation | `isAllowedStealAnEggPlace(place)` | `place and place > 0` |
| Encoding | `•`, `…`, `—` | mojibake `â€¢`, `â€¦`, `â€”` (UTF-8 re-encoded as Latin-1) |
| Layout | label offsets 13/14 px | offsets `-137`/`-92` px (hand-tuned) |

Lineage markers shared with this repository's file: `D.make` ×104, `NYX-Finder-Config` ×1,
`networkBusy` ×7, `publicPrioritySeen` ×5, `parseServersMinValue` ×2, and the same settings files
(`tenshi_beta_ui.json`, `tenshi_public_sighting_lifecycle_v1.json`, `tenshi_beta_top5_cycle_v2.json`).
So it is the same project, several generations later, wearing different branding.

What the new generation **does not** contain: the `MARVIN_Group1..5` / `MARVIN_Ultimate` block
(0 references), "Glass Premium" (0), Smart Join/Sniper (0), the Linkvertise gate (0), `keys.json` (0).

Most of the payload's size is artwork, not code: four base64 PNGs on lines 2572-2575 —
`background` 650 KB, `frame` 635 KB, `settingsgalaxy` 620 KB, `settingsgear` 6 KB — about 1.9 MB
of the 3.25 MB file. The actual code is roughly 1.3 MB.

## 4. The deployed build gates on a Cloudflare Worker

Last block of the payload (`do … end`, lines 2985-3072):

* Creates a full-screen `UNKNOWN_KeyGate` ScreenGui (`DisplayOrder = 5000`) before anything runs.
* `POST https://unknown-keys.unknownsystem.workers.dev/api/check` with
  `{ userId = tostring(player.UserId), key = <entered key> }`.
* `200` + `{ok=true}` → `begin()` → destroys the gate → `startUnknown()`.
* `403` → *"Invalid, expired, or already used by another account."*
* Other status / transport error → *"Server unavailable. Try again."*, gate stays.
* The key is cached in plain text as `UNKNOWN_saved_key.txt` and auto-checked on the next launch.
* While running, the key is re-checked every 30 s; on `valid == false` it calls
  `getgenv().__UNKNOWN_STOP_ACTIVE` and shows a Roblox notification.
* "GET KEY" copies `https://discord.gg/u4E3MAxXh`.

One-line health check the user can run in the executor (sends a deliberately invalid key, no real
credential, so it cannot consume an account's key):

```lua
local req = (type(request)=='function' and request) or (type(http_request)=='function' and http_request)
local h = game:GetService('HttpService')
local ok, res = pcall(req, {Url='https://unknown-keys.unknownsystem.workers.dev/api/check',
    Method='POST', Headers={['Content-Type']='application/json'},
    Body=h:JSONEncode({userId=tostring(game:GetService('Players').LocalPlayer.UserId), key='DIAGNOSTIC'})})
print(ok, type(res)=='table' and res.StatusCode, type(res)=='table' and res.Body)
```

`403` + a JSON body means the Worker is alive and the gate will work; a transport failure means the
gate can never pass and the script will never start.

**Consequence:** the gate is the single point of failure. If that Worker is down, renamed, rate
limited, or unreachable from the user's executor, `startUnknown()` is never called and the script
shows only the key window — with no way past it. The header comment "key verification disabled" is
stale: verification is enabled and mandatory.

## 5. Risk register for this delivery path

| # | Risk | Severity | Detail |
|---|---|---|---|
| D1 | **Write-then-load from disk** | high | the executed code is a file in the executor's workspace folder; any other script (or a stale/partial write) can change what runs, and there is no hash check |
| D2 | ~3.2 MB written on every launch, then re-read on every teleport | medium | slow on executors with synchronous `writefile`; a truncated write produces "could not compile saved script" after a teleport |
| D3 | Auto-execute forced on | high | ignoring the user's setting; combined with D1 the relaunch reads the on-disk copy, not GitHub |
| D4 | No game allowlist in the deployed variant | medium | runs in any experience, including ones where egg teleports are meaningless or against the rules |
| D5 | Roblox `UserId` + key sent to a third-party Worker | medium | account-bound keys ("already used by another account"); the payload cannot be used offline |
| D6 | Key cached in plain text | low | `UNKNOWN_saved_key.txt` is readable by every script in the session |
| D7 | Obfuscation of a 13 MB stub around a readable 3.2 MB payload | low | the packaging adds no protection — §2 decodes it in one arithmetic pass |

## 6. What this means for the audit and the roadmap in this repository

**Still valid** (present in the deployed payload, verified by marker counts): the single global
`networkBusy` lock, `publicPrioritySeen` bookkeeping, the duplicated `parseServersMinValue` parser
family, the third-party `NYX-Finder-Config` indirection, the settings file without a schema
version.

**Not applicable** to the deployed build: the dead `MARVIN_Group1..5` block (it was already removed
there), "Glass Premium", the Linkvertise + `keys.json` gate, Smart Join.

**New, and higher priority than anything in the old audit:** the delivery path itself (D1-D3) and
the Worker-gated startup (§4). The `dev/src/marvin` modules still apply unchanged — `net/http.luau`
would replace `networkBusy`, `core/config.luau` gives the settings file a schema, and a single
`gates.luau` could make the key check fail *open* to a read-only mode instead of blocking the whole
script.

## 7. Limits of this note

* No part of either build was executed.
* The Worker could not be probed from this environment: DNS resolves
  (`unknown-keys.unknownsystem.workers.dev` → Cloudflare), but TLS from this sandbox is blocked by
  egress policy, so "is the endpoint healthy right now?" remains **unknown** — test it from the
  executor with the probe in §4.
* The two GitHub repositories are third-party to this checkout; they were read, not imported.

## 8. Patched build (P0-8 delivered)

`dist/UNKNOWN_FINDER_patched.lua` — a drop-in replacement for the stub in the screenshot, produced
entirely in-sandbox:

```
stub 12,994,209 B  --unpack-->  payload 3,248,207 B  --patch-->  3,263,019 B  --repack-->  13,053,457 B
```

| Stage | Tool | Check |
|---|---|---|
| unpack | `dev/tools/unpack_stub.py` | decodes to `81262071…` (matches the live stub byte for byte) |
| patch | `dev/tools/patch_deployed.py` | old block removed (5/5 unique markers gone), header preserved, one gate block, `luau-compile --null` **OK** |
| repack | same | round-trips: the new stub decodes to sha256 `a23ab798…`, identical to the patched payload |

What the patched gate does differently:

| Situation | Before | After |
|---|---|---|
| Worker unreachable / 5xx / timeout | key window forever, `startUnknown()` never runs | retries 2s → 4s → 8s (max 16s, honours `Retry-After`); after 3 failures **starts the script** in grace mode with a permanent red banner and does **not** save the key |
| Executor has no `request`-class function | "Executor does not support HTTP requests." — dead end | same retry path, grace mode |
| 200 without `{ok:true}` | treated as failure and blocked silently | treated as transient, retried |
| Transient failure during a working session | stop after one bad check | ignored; the next verdict decides |
| 403 / 401 / 400 | stays as before (block, then stop) | unchanged — this is the rule that enforces "already used by another account" |
| Saved key at launch | one silent attempt, dead window on failure | auto-retried with backoff, then grace |
| Key persisted to `UNKNOWN_saved_key.txt` | on every accepted check | only after a verified `200`, never in grace |
| Diagnostics | none | `getgenv().__UNKNOWN_GATE` snapshot (state, message, transient count, next check) |

The gate block is 88 lines lighter than the original in *logic* terms but the file grows by ~14 KB
because the policy module is inlined verbatim — one implementation, no drift between the tested
rules and the shipped rules.

Not changed by this patch (still roadmap work): the write-then-load delivery (P0-9), the forced
auto-execute, the hard-coded teleport place id, the missing game allowlist, and the mojibake
strings. The patcher only touches the last `do … end` block and refuses to run if that block no
longer contains the key API.
