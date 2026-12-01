# `build/` — ready-to-use artifacts

## `UNKNOWN_FINDER_patched.lua`

Drop-in replacement for the file your executor loads today
(`https://raw.githubusercontent.com/mostafaezzatrqm700-droid/FINDER/SCRIPT/UNKNOWN.lua`).

| | |
|---|---|
| Size | 13,053,457 bytes (original: 12,994,209) |
| sha256 | `5e0d1d0bc031343ae96e652af3c51f97319f6faed3c8ad62cba07ca739f34372` |
| Decodes to | 3,263,019 bytes, sha256 `a23ab7986fcd21ab80c5bd2ce63d449f0b132545a810a4ef85e67ed9ce831d56` |
| Original decodes to | 3,248,207 bytes, sha256 `81262071515df9ae549928c0bfed7d617b6c44e5da8146af48e51937dcafafe7` |
| Verified | syntax (`luau-compile --null`), unpack/patch/repack round trip |

### What is inside

It is the same self-writing stub as the original — it decodes its payload, writes
`UNKNOWN_AutoExecute_120.luau` and runs it — with **one block replaced**: the key gate
(the last `do … end` of the payload). Everything else is byte-identical to the build that is
deployed right now.

The gate no longer bricks the script when the key Worker is unreachable:

* transient failures retry with backoff (2s → 4s → 8s, cap 16s, honours `Retry-After`);
* after 3 failures the script **starts in grace mode** with a red banner and does **not** save the key;
* an explicit `400 / 401 / 403` still blocks, and still stops a running session within one cycle;
* the key file is written only after a verified `200 + {ok:true}`;
* `getgenv().__UNKNOWN_GATE` exposes a diagnostic snapshot (state, message, failures, next check).

### How to use

Paste this file's raw URL instead of the old one, or upload it over `UNKNOWN.lua` on the branch your
executor fetches:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/farsazzat1113/marvin/<commit>/build/UNKNOWN_FINDER_patched.lua"))()
```

Pin the URL to a commit, not to a branch: that is the whole point of P0-1/P0-9 in
`docs/ROADMAP.md`.

### Reverting

The previous artifact is unchanged and still reachable: `FINDER@SCRIPT/UNKNOWN.lua`,
sha256 `9e1dcf1db60a22019e83f26b71bb488d25ddcff22bde7a9e4c962e0d5713d8d0`.

### Reproducing this file

```bash
python3 dev/tools/unpack_stub.py /path/to/FINDER_SCRIPT_UNKNOWN.lua --out /tmp/payload.lua
python3 dev/tools/patch_deployed.py --stub /path/to/FINDER_SCRIPT_UNKNOWN.lua \
    --out /tmp/patched.lua --repack build/UNKNOWN_FINDER_patched.lua
```

The patcher refuses to run if the block it is about to replace no longer contains the key API, and
it verifies that the repacked stub decodes back to the patched payload.

### Not changed by this build

Write-then-load delivery (P0-9), forced auto-execute, hard-coded teleport place
`80978566387592`, the missing game allowlist, and the mojibake UI strings. See
`docs/DEPLOYED_BUILD_PROVENANCE.md` §8 and `docs/ROADMAP.md` P0/P1.
