# `deobf/` — Codium loader: what is here, what is readable, what is not

One folder, one question: *can the protected build be turned back into source?*
Short answer: **the loader, yes — the program inside it, not statically.** This file is the index;
the evidence is in [`REPORT.md`](REPORT.md).

---

## 1. The files

| File | Size | sha256 (first 16) | What it is |
|---|---|---|---|
| [`loader.original.luau`](loader.original.luau) | 454,338 B | `ed9a671780c1fcb7` | the uploaded build, verbatim **except** line 1, where the build key is redacted |
| [`loader.pretty.luau`](loader.pretty.luau) | 461,442 B | `8e2febdaf4b8bf6c` | same code, one statement per line (7,107 lines), readable line numbers in traces |
| [`loader.readable.luau`](loader.readable.luau) | 155,778 B | `80de0b6712777950` | **no ciphertext at all**: the 306,687-character base85 container replaced by a marker, key redacted, 7,128 lines, still parses |
| [`payload.enc.bin`](payload.enc.bin) | 245,568 B | `f33d7734e04b56b2` | the embedded payload after the gsub chain + base-85 decode — **still encrypted** (entropy 7.999) |
| [`runtime_trace.txt`](runtime_trace.txt) | 2,288 B | `81dae44c4b8f95bc` | every external call the VM makes before its integrity gate |
| [`REPORT.md`](REPORT.md) | 15 KB | — | the analysis: anatomy, packing, anti-tamper, what was recovered, how to finish |

Tooling:

| Tool | Runs on | Purpose |
|---|---|---|
| [`tools/prettify.py`](tools/prettify.py) | Python | produces `loader.pretty.luau` |
| [`tools/harness.luau`](tools/harness.luau) + [`tools/runner.luau`](tools/runner.luau) | Luau CLI | fake-Roblox sandbox that produced `payload.enc.bin` and the trace |
| [`tools/string_pool_dumper.lua`](tools/string_pool_dumper.lua) | executor | minimal constant-pool hook |
| [`tools/deobf_autorun.lua`](tools/deobf_autorun.lua) | executor | one-paste route A: hooks, optional auto-load, `dump()/urls()/save()` |
| [`tools/verify.py`](tools/verify.py) | Python | integrity check: hashes, key absence, no ciphertext, optional compile |

`.luau` = runs/parses as Luau; `.lua` = paste-into-executor script.

Arabic quickstart for route A: [`ROUTE_A.ar.md`](ROUTE_A.ar.md) — one paste line, three commands,
what to send back.

## 2. Readable vs encrypted, precisely

```
loader.readable.luau      155,778 B   entropy 5.5   ← Lua you can read
payload.enc.bin           245,568 B   entropy 8.0   ← block-encrypted VM bytecode
```

The readable half is the whole machine: the gsub chain that decodes the container, the
deserialiser (`lU`/`FF`), the instruction dispatcher (`ZI`), the anti-tamper gate. The encrypted
half is what that machine *executes*. The VM decrypts block-by-block in memory and interprets
instructions one at a time; the payload never reaches `loadstring`, so no static pass produces
source from it.

## 3. Route A — recover the vocabulary (minutes, needs an executor)

This is the practical finish and the only one that produces something you can read today.

```lua
-- 1. paste deobf/tools/deobf_autorun.lua into the executor and run it
-- 2. run the loader as usual (or set AUTORUN_URL in the file first)
-- 3. after a few seconds:
__deobf.dump(40)      -- the 40 longest captured strings
__deobf.urls()        -- only http(s)/ws(s) strings
__deobf.save("pool")  -- writes pool.txt locally
```

What you get: URLs, UI strings, feature names, key-gate messages — enough to prove what the build
does and to diff it against `UNKNOWN.lua`. What you do **not** get: control flow, so not source.

## 4. Route B — devirtualise (days, no executor)

Work from `loader.readable.luau` + `tools/harness.luau`: deserialise `payload.enc.bin` into protos,
then decompile the instruction stream. Two open problems, both documented in `REPORT.md` §6: the
per-block key schedule and the `Random`-driven integrity challenge.

## 5. Reproduce everything from the two originals

```bash
python3 deobf/tools/prettify.py deobf/loader.original.luau > deobf/loader.pretty.luau   # pretty
luau deobf/tools/runner.luau deobf/loader.pretty.luau                                   # dump payload
python3 deobf/tools/verify.py                                                           # check folder
```

## 6. Security note — read this before publishing the folder

The build key that Codium writes to `getgenv().__zo` **was public** in this repository from
`81f561c` until `7fffdfe`: `5f59058` deleted `license_key.txt` but left the literal inside both
loader files. It is now redacted everywhere in the working tree, but it remains in the git history.

* Treat it as compromised: **invalidate/rotate that build key at Codium.**
* A history rewrite is not a fix — clones, forks and fetch caches already contain it.
* `tools/verify.py` fails if the key reappears, and `dev/tools/check.sh` scans every commit for
  licence-shaped literals.
* Only the fingerprint is published: `sha256(value) = 674be57c…c8831c` (`REPORT.md` §10).

## 7. Scope

Nothing in this folder was executed except inside the fake-Roblox Luau sandbox built for it; the
protected program itself has never run here, and no network request carried the key. Analysing a
commercial obfuscator's output is fine for your own build; redistributing someone else's protected
script is a licensing question, not a technical one.
