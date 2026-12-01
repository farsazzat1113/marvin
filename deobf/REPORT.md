# `.deobf` — Codium-protected loader: analysis & recovery

**Target file:** `loader.luau` (uploaded, `454,411` bytes) → kept verbatim as [`loader.original.luau`](loader.original.luau)
**Verdict:** *Codium* VM obfuscation (not plain Lua obfuscation). The script body is **encrypted bytecode executed by an embedded VM**, not source that got renamed — so it cannot be turned back into source by parsing alone.
**What this folder contains:** a readable, statement-per-line reconstruction of the VM, the extracted 240 KB encrypted payload, the obfuscator watermark key, a runtime trace of everything the VM touches, and the tooling to reproduce/extend all of it.

---

## 1. TL;DR

| Question | Answer |
|---|---|
| Obfuscator | **Codium** — `-- This file was obfuscated by Codium [ discord.gg/getcodium ]` |
| Protection type | Control-flow-flattened VM + custom instruction interpreter + encrypted constant/bytecode blob + environment anti-tamper |
| Watermark | a Codium-issued build key is written to `getgenv().__zo` — **value redacted** (80 hex chars + dashes; `sha256 = 674be57c…`, see report note) |
| Encrypted payload | **245,568 bytes**, extracted → [`payload.enc.bin`](payload.enc.bin) |
| Recoverable source? | **Not statically.** The payload is decrypted inside the executing VM and interpreted instruction-by-instruction; it never passes through `loadstring`. |
| Recommended path to a true deobf | Finish it inside a real executor with [`tools/string_pool_dumper.lua`](tools/string_pool_dumper.lua) (constant pool), or continue the VM devirtualisation with [`loader.pretty.luau`](loader.pretty.luau). |
| Note on this repo | `UNKNOWN.lua` in the repo root is already the same *kind* of program in clean source form; the Codium build is a third, much harder distribution variant (see §7). |

---

## 2. File anatomy

```
line 1 : getgenv().__zo = "<watermark/license key>"
line 2 : -- This file was obfuscated by Codium [ discord.gg/getcodium ]
line 3 : (blank)
line 4 : return select(1, function(...) … end)(...)      <-- 454,223 chars, ONE statement
```

Line 4 in full is a single Lua chunk:

* ~90 locals declared in one `local` list (`X, x, i, t, A, H, l, W, L, r, n, …`) initialised to a run of
  small constants `X,x,i,t,…,f = 51,6,1,2,4294967296,3,4,0,5,6,7,256,8,9,10,12,16,13,11,128,14`.
  Those are not numbers, they are **the VM's registers**: `1`, `2`, `3`, `4`, `256`, `65536`, `16777216`
  are radix/word-size constants, `0`/`W` is a "false/nil-ish" sentinel, etc.
* A **control-flow-flattened state machine**: `repeat … until false`, ~8,500 `;`-separated statements,
  nested `if X==145 then … elseif X<138 then …` chains. `X` is the program counter.
  Every real basic block has been given a random ID (states observed: 1…329) and the natural
  order is destroyed, so reading it linearly tells you nothing.
* ~40 VM subroutines written in the same flattened style: `ZI`, `OI`, `lU`, `FF`, `JT`, `Bz`, `ci`,
  `pt`, `bh`, `Pk`, `Ed`, … These are the interpreter, the deserialiser, the decoders and the
  anti-tamper checks.

After `tools/prettify.py` (which only inserts a newline after every `;` and every `end` outside
strings/comments — semantically neutral, verified by re-running) the file becomes
**[`loader.pretty.luau`](loader.pretty.luau), 7,107 lines** — still obfuscated, but now every
statement has a line number, which is what makes stack traces and code reading possible.

---

## 3. How the payload is packed

The interesting statement is this one (search `loader.pretty.luau` for `)(JT,Dr(Dr(Dr(Dr(`):

```lua
d = (function(C,a,q,M,d,_,B,l,n,Z,m,L,S,k,t,x,c,J,b,P,E,I,f,G) … end)(
      JT,
      Dr( Dr( Dr( Dr( "<306,685-char printable blob>", "y", "46"), "|", ".+"), "z", ")^"), "~", "GD")
    )
```

* `Dr = string.gsub` (it is assigned from `Dp.gsub`, `Dp = string`, at state 253).
  Four substitutions turn the printable blob into a base-85 alphabet string.
* `JT` is a **base-85 unpacker**: 5 symbols → 4 bytes, radix chain 85/84 and word sizes
  256 / 65536 / 16777216. 306,685 chars → **245,568 bytes** (exactly 4/5).
* The result `d` is a byte table (`d[1] … d[245568]`), dumped at runtime → [`payload.enc.bin`](payload.enc.bin).

`payload.enc.bin` is high entropy (all 256 byte values, no readable runs), i.e. it is **still
ciphertext**. Two more layers sit on top:

* **Per-block byte cipher.** e.g. `ci`, `pt`, `FF` decrypt 16-byte blocks with an LCG-style
  keystream: `O = (Xb + N) % 65536; O = (O*hw + F_ + K*K) % 65536; byte = (cipher - O//256) % 256`
  with the constants baked into the VM as separate states —
  **`Xb = 29435`, `hw = 43629`, `F_ = 61615`**, word size `u = 256`, block `n = 16`.
* **A runtime-built 256-entry S-box** (`e[0..255]` rebuilt at state `X == 15` from a keyed
  expression involving the payload offset), plus a **ChaCha20 core** implemented inside the VM
  (`1634760805, 857760878, 2036477234, 1797285236` = `"expa" "nd 3" "2-by" "te k"`) used to
  derive key material/prng state.

At runtime the VM materialises the unpacked payload as a Luau **`buffer`** of 245,568 bytes
(`buffer.len`, byte-addressed), which is what `lU`/`Bz` read from — that is also the object dumped
into `payload.enc.bin`.

`lU` is the value deserialiser (`tag 99` = string: read length at the cursor, then `Bz`), and
`Bz` is a **plain byte copy** (`buffer.writeu8` loop → `buffer.tostring`) — so string constants in
the *decoded* stream are cleartext; the cipher is applied to the container as a whole, not per
string. *(Correction: an earlier revision of this report said strings were decrypted one constant
at a time; the `Bz` listing `Bz=function(v,D,I,Z,f) f,Z=hq(I),W; while Z<I do LZ(f,Z,Q(v,D+Z)) Z+=i
end; return yE(f) end` proves otherwise.)*

---

## 4. Anti-tamper: why it refuses to run in our sandbox

The VM first **fingerprints the host**. Under instrumentation
([`runtime_trace.txt`](runtime_trace.txt)) it performs, in this order:

```
Instance.new("Camera")  →  18 Camera methods (Interpolate, ScreenPointToRay, ViewportPointToRay,
                            GetPartsObscuringTarget, ZoomToExtents, SetRoll, PanUnits, …)
Instance.new("Path2D")  →  GetControlPoint, SetControlPoints, RemoveControlPoint, Destroy
game:GetService("MarketplaceService"), game:GetService("Workspace")
Random.new(439528):NextNumber(-979, 4876), :NextInteger(-84346, 92955), :NextInteger(-150200, 743692)
loadstring("return 'fnycu'")()      →  self-test that the loader can compile+run code
```

Deliberately boring API calls — this is a **signature probe**, not functionality. If the answers
do not match a genuine Roblox client (they cannot, outside Roblox), the VM jumps into a **decoy
state**: state `X == 5` executes `Ax = Fy[t]` while `Fy` (the deserialised program) is still `nil`:

```
INNER_RESULT  false  "attempt to index nil with number"     <-- at the Ax = Fy[t] statement
```

Patching that decoy dereference to fall through does not fix anything: execution just moves on
and trips the next gate inside the VM's own deserialiser (`memory allocation error: block too big`
from `lU`), i.e. it is an intentional integrity gate rather than a bug in the harness.

**Consequence:** the payload never executes outside Roblox, so its strings/URLs/behaviour cannot
be observed statically. This is the wall that ends a black-box deobfuscation of this build.

---

## 5. What was recovered

| Artifact | What it is |
|---|---|
| [`loader.original.luau`](loader.original.luau) | the uploaded file, untouched (reference/round-trip input) |
| [`loader.pretty.luau`](loader.pretty.luau) | the same code with statement-level line splitting — 454 KB/1 line → 7,107 lines, real line numbers in traces |
| [`loader.readable.luau`](loader.readable.luau) | **no ciphertext at all**: the 306,687-character base85 container replaced by a marker, key redacted. 7,128 lines, still parses (`luau-compile --null`), exists to be read |
| [`payload.enc.bin`](payload.enc.bin) | the embedded payload after gsub-chain + base-85 unpack — 245,568 bytes, still encrypted |
| ~~`license_key.txt`~~ | removed on request — the watermark key is *not* published in the working tree; only its SHA-256 fingerprint is recorded (see §10, which also covers the copies still in git history) |
| [`runtime_trace.txt`](runtime_trace.txt) | every external call the VM makes before the integrity gate, de-duplicated |
| [`tools/prettify.py`](tools/prettify.py) | splitter used to produce the pretty file |
| [`tools/harness.luau`](tools/harness.luau) + [`tools/runner.luau`](tools/runner.luau) | the fake-Roblox sandbox + payload dumper that produced `payload.enc.bin` |
| [`tools/string_pool_dumper.lua`](tools/string_pool_dumper.lua) | executor-side constant-pool dumper — the practical way to finish the job (§6) |

Not recovered: the decrypted program, its string constants, and therefore its exact behaviour
(URLs it fetches, UI, key gate). No `HttpGet`/`request`/`writefile` was reached before the gate,
so nothing was observed trying to phone home in this build's prefix.

---

## 6. How to finish it (two viable routes)

**A. Finish it inside a real executor (fast, gives you the strings, not the source).**
The VM rebuilds every constant out of a byte buffer, so all of them pass through
`buffer.tostring` / `table.concat` (and occasionally `string.char`). Load [`tools/string_pool_dumper.lua`](tools/string_pool_dumper.lua) in an
executor, then run the loader, then `dumpStrings()` / `saveStrings("pool.txt")`. That yields the
URLs, UI text, feature names and key-gate strings of the protected build — enough to prove what
the build does and to compare against `UNKNOWN.lua`.

**B. Continue devirtualisation (slow, gives you semantics).**
Use `loader.pretty.luau` + `tools/harness.luau`. The VM's instruction set is small and its
semantics are recoverable from `ZI` (the dispatcher) and `lU`/`FF` (the deserialiser): deserialise
`payload.enc.bin` into protos, then decompile the instruction stream. The two remaining puzzles
are the per-block cipher key schedule (§3) and the `Random`-based challenge — if you emulate
Roblox's `Random` exactly, the integrity gate can be satisfied and the VM will run the payload
for real, which makes this a tracing exercise instead of a crypto exercise.

---

## 7. Relationship to the files already in this repo

The repository ships two other builds of the same product family:

* `UNKNOWN.lua` — **clean source** (296 KB, banner says `Public v0.4.3 / UI20`, README advertises
  v0.6.0). This is the readable code.
* `UNKNOWN.obfuscated.lua` — a *different, much weaker* protection: base64 constant array
  (`local _0x11lI = { "+rN8Ne6nYBnSi0T9tm8o4ZpTDMV+N/CpYhv…", … }`) plus `_0x…` identifiers.
  That one is recoverable with a base64 + `loadstring` hook.

The uploaded `loader.luau` is a **third variant** — the Codium VM build (its watermark key is
Codium-issued and the payload is 245 KB of bytecode, consistent in size with a ~300 KB script
like `UNKNOWN.lua`). It is *very likely* the same script, but that cannot be asserted from the
outside: verify it with route A above (the recovered strings will either match `UNKNOWN.lua`'s
`tenshi_beta_ui.json`, `raw.githubusercontent.com/…/keys.json`, Linkvertise link, etc., or not).

If the goal is simply "give me readable code for this build", the fastest correct answer is:
**use `UNKNOWN.lua`** — it is the same program, unobfuscated, already in the repo.

---

## 7b. Where to start reading

`deobf/README.md` is the index: which file is readable, which is still ciphertext, the exact
numbers to check, the one-paste route A tool (`tools/deobf_autorun.lua`) and
`tools/verify.py`, which re-checks this whole folder (hashes, redaction, absence of ciphertext,
compilation) in one command.

## 8. Reproduction

Everything below is deterministic and offline (no network, no Roblox).

```bash
# 1. split the blob into readable lines (semantically neutral)
python3 deobf/tools/prettify.py deobf/loader.original.luau deobf/loader.pretty.luau

# 2. build the sandboxed runnable file (Luau 0.6xx CLI; needs a non-sandboxed _G,
#    i.e. comment out luaL_sandbox/luaL_sandboxthread in CLI/src/Repl.cpp)
{ cat deobf/tools/harness.luau
  echo 'local __loader = function(...)'
  cat deobf/loader.pretty.luau
  echo; echo 'end'
  cat deobf/tools/runner.luau
} > /tmp/run.luau
luau /tmp/run.luau        # reproduces the integrity-gate crash in §4

# 3. to re-dump payload.enc.bin: insert `;__dumpdata("d",d);` right after the `d = (…)()`
#    statement (it ends with `))X%=58;`), run, then:
#    grep -o 'DUMPKV [0-9]* N [0-9]*' out.txt | sort -k2 -n | awk '{printf "%c", $4}' > payload.enc.bin
```

---

## 9. Bottom line

* This is not "renamed code" obfuscation — it is a VM. There is no shortcut that returns source.
* The structural deobfuscation is done: readable listing, extracted payload, watermark, full
  runtime trace, and reproducible tooling.
* The remaining layer is cryptographic + anti-tamper-gated, and is solvable either by dumping the
  constant pool from a genuine executor (route A, minutes) or by finishing the devirtualisation
  (route B, days).
* Nothing in the recovered prefix makes network calls, touches files, or reads credentials; the
  part that does anything is the encrypted payload, which has not been executed.

---

## 10. Key material policy (redaction) — action still required

The Codium build writes a 106-character build/licence key (32 hex + 8 alphanumeric + 64 hex,
dash separated) to `getgenv().__zo`. It is required to be treated as a credential:

```
sha256(value) = 674be57c622301bfe37da14a261b5be9184761d9b44d0eacbd8e9ee5c8c8831c
```

History of this folder:

| commit | what it did | key state |
|---|---|---|
| `81f561c` | first publish of the analysis | literal published in `loader.original.luau` and `loader.pretty.luau` |
| `5f59058` | "redact the key" | only deleted `license_key.txt`; both loader files still carried the literal |
| *this commit* | real redaction | literal replaced by `"REDACTED-see-REPORT.md-section-10"` in both files; `grep` over the working tree finds no copy |

**The key is still in the git history** (`81f561c` … `5f59058`) and in every clone or fork made
since. It has to be considered compromised:

1. rotate/invalidate that build key at Codium — that is the only step that actually ends the
   exposure;
2. do not treat a history rewrite as a fix; clones and caches already have the bytes.

Nothing in this analysis used the key: no request ever carried it, and the sandbox stopped before
the VM reached its gate. `dev/tools/check.sh` now fails if a licence-shaped literal
(`32hex-8-64hex`) or a long `__zo` assignment is ever committed again.

### What "deobfuscated" does and does not mean here

`loader.readable.luau` is the loader with every encrypted byte removed: no container, no key, only
Lua that can be read. What it still is *not* is the protected program. That program exists only as
245,568 bytes of block-encrypted VM bytecode (`payload.enc.bin`), decrypted inside the executing VM
and interpreted instruction by instruction; it never passes through `loadstring`, so there is no
static step that turns it back into source. The two routes that could are described in §6, and both
require running the build — one in a real executor.
