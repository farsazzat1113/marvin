# Codium build vs UNKNOWN builds — static comparison

**Files under comparison**

| # | File | Role |
|---|---|---|
| A | `UNKNOWN.lua` | clean source, in repo |
| B | `UNKNOWN.obfuscated.lua` | "distribution build", in repo |
| C | `loader.luau` (kept as `deobf/loader.original.luau`) | uploaded Codium VM build |

**Question:** are A, B and C variants of the same underlying program?

**Short answer**

* **A ↔ B: settled, verified.** `UNKNOWN.obfuscated.lua` is a thin base64 + XOR wrapper around
  `UNKNOWN.lua`. Decoded, the two files are **byte-identical except for one relocated 3-line
  block** — and that block is exactly the fix introduced by commit `93bf1b6` ("Fix Smart Join:
  declare candidate state before the min-value callback"). B is the *pre-fix* build of A.
* **A/B ↔ C: unresolved.** C is a Codium VM build: its program body is a **245,568-byte encrypted
  container** that only decrypts inside a genuine Roblox client, and the wrapper exposes
  **zero** script-specific plaintext. Nothing in C can be matched to A/B by string, constant or
  structure at the current level of analysis. One quantitative indicator is consistent with C
  being the same program (payload size = Luau bytecode size of A within 1.25 %); it is *not*
  proof. §11 gives the decisive test.

**Constraints honoured:** no Roblox/executor was used, the loader was never run in a live client,
no licence key or token is reproduced here (§7), and A, B, C are preserved unmodified.

---

## 1. Method

1. **Static inventory** of A (parser-level: literals, URLs, API surface, UI factory usage,
   section layout).
2. **Static unwrap** of B: re-implemented its decoder in Python (base64 → position-keyed XOR),
   then diffed the result against A byte-for-byte.
3. **Static + sandboxed analysis** of C: statement splitting, literal/constant extraction, data
   table reconstruction (base-85 unpack → `deobf/payload.enc.bin`), routine classification, and
   execution in a **stubbed** Luau CLI environment (no network, no filesystem, no Roblox) purely
   to observe which host APIs the wrapper touches.
4. **Quantitative cross-checks:** string-set overlap, API-surface overlap, payload entropy,
   compressed/encrypted discrimination, and compiled-bytecode size comparison using
   `luau-compile` (`-g{0,1,2} × -O{1,2}`).

Nothing was executed from A or B; C was executed only inside the stub harness described above,
with `game.*`, `Instance.new`, `loadstring` etc. replaced by logging stubs.

---

## 2. Corpus and integrity

| File | Bytes | Lines | SHA-256 |
|---|---:|---:|---|
| `UNKNOWN.lua` (A) | 296,666 | 4,356 | `d0a546c0215535a89b411892ff18f61157cbfbcf999ddcb2884ddb6994f39790` |
| `UNKNOWN.obfuscated.lua` (B) | 437,924 | 5,021 | `c849e99db39fa1079ba6b71aee4b4e35c4f1a10f3ddf6494c9a2486eaf40c74b` |
| `loader.luau` (C) | 454,411 | 4 (3 newlines) | `6f86b257ff0da35c8ea1cc6e1afe5ff203c10cfd14628853ada2a0de0a67a461` |
| `deobf/payload.enc.bin` (C's extracted body) | 245,568 | — | `f33d7734e04b56b232b220c593d0248195342d74e2162f477d798233de6aaa40` |
| B decoded (`--out`) | 296,666 | 4,356 | `e6799460fd7e86be04932b48c495b5f64749e120ceb445ae434a3ed275af1239` |
| `keys.json` | 198 | 11 | `1ae31edb3b654915011f41d423860cca07c9d36f0ec9fdf62316075ffd642966` |
| `README.md` | 6,991 | 98 | `f9038de71bf4fb998e7a9f43afe0c641eaa3f9e673e5834d5777ab5c127f1931` |

Reproduce B's decode at any time:

```bash
python3 deobf/tools/decode_unknown_obf.py UNKNOWN.obfuscated.lua --compare UNKNOWN.lua
```

---

## 3. Variant A — `UNKNOWN.lua` (reference source)

| Property | Value |
|---|---|
| Banner | `UNKNOWN :: Shared Egg Finder + Cloudflare Key Gate`, `Public v0.4.3 / UI20 "Glass Premium + Auto Steal"` |
| Lines / bytes | 4,356 / 296,666 |
| Functions | 400 `function` tokens (97 `local function`, 15 anonymous) |
| String literals | 1,202 occurrences, **574 unique**, 93,063 literal bytes |
| Literal fingerprint | `sha256(sorted unique literals) = 71de693e71f85808ce281191d405da2da03f9a65aa4f4dd8dd47d0cf778304f8` |
| Sections | 7 (`[1] Bootstrap`, `[2] Finder core`, `[3] Glass Premium UI`, `[4] Network`, `[5] Card renderer`, `[6] Scan loop`, `[7] Key gate`) |
| Services | `CoreGui`, `HttpService`, `Players`, `RunService`, `TweenService` |
| Instance.new | 30 calls / 9 classes: `UIStroke`×7, `UICorner`×6, `TextLabel`×5, `UIScale`×4, `ScreenGui`×2, `TextButton`×2, `UIGradient`×2, `Frame`, `TextBox` |
| Executor surface | `game:HttpGet`, `getgenv`, `isfile`, `loadstring`, `readfile`, `request`, `syn.request`, `setclipboard`, `writefile` |
| External URLs | 9 (see below) |

URLs (all literal, in-file):

```
https://direct-link.net/3852708/7hzx0OtX0UJe                       (Linkvertise key gate)
https://raw.githubusercontent.com/farsazzat1113/marvin/Marvin/UNKNOWN.lua?v=      (self-update)
https://raw.githubusercontent.com/farsazzat1113/marvin/Marvin/keys.json           (dynamic keys)
https://raw.githubusercontent.com/syss1211/Tenshi-script/main/NYX-Finder-Config.json?nyx=
https://raw.githubusercontent.com/syss1211/Tenshi-script/experimental/NYX-Finder-Experimental-Config.json?features=
https://discord.com/users/1078459357185970268
https://www.dafont.com/minecraft.font
https://i.scdn.co/image/ab67616d0000b273d85c932f1ebfa1ad27758dfc
https://[%w%.%-]+$                                                  (URL validation pattern)
```

Local-state markers used later as identity tests: `tenshi_beta_ui.json` (3×),
`NYX-Finder-Config.json`, `keys.json` (2×), `direct-link.net` (2×), `dafont.com`,
`i.scdn.co`, `discord.com/users/1078459357185970268` (2×), `SMART JOIN` (3×).

Note: A contains **no** reference to `Camera`, `Path2D`, `MarketplaceService`, `Codium` or
`__zo` (0 occurrences each).

---

## 4. Variant B — `UNKNOWN.obfuscated.lua` (thin wrapper, fully solved)

Structure (5,021 lines):

```
--[[ banner: "MARVIN | EGG FINDER SYSTEM [OBFUSCATED DISTRIBUTION BUILD]" v0.6.0 / UI31 ]]
return (function(...)
    local _0xlllI, _0x111I, _0xI11I = 205, 133, 52          -- keystream parameters
    local _0x11lI = { <4,945 base64 chunks> }               -- 395,556 base64 chars
    ...  standard base64 decode  ...
    k  = (205 + i*133 + (i % 251)*52) % 256                -- position-keyed XOR
    out[i] = (byte[i] - k) % 256
    ...
    local _compiled = (loadstring or load)(_payload, "=MARVIN")
    return _compiled(...)
end)(...)
```

Decoded: 296,666 bytes of plain Lua source.

**Diff against A (whole file):**

```diff
@@ -2251,5 +2251,2 @@
     end
-    local autoJoinCandidates={}
-    local autoJoinCandidateIndex=1
-    local autoJoinRetryRequested=false
     minValueInput.FocusLost:Connect(function()
@@ -2271,2 +2268,5 @@
     local autoJoinBusy=false
+    local autoJoinCandidates={}
+    local autoJoinCandidateIndex=1
+    local autoJoinRetryRequested=false
     local autoJoinButton=D.make('TextButton',{Name='AutoJoin',Text='SMART JOIN: OFF', ...})
```

* That is the **only** difference: 3 statements moved, 14-line unified diff, nothing else.
* Removing that block from both files makes them **byte-identical** (296,518 bytes each).
* The change is precisely the fix in commit `93bf1b6` — *"Fix Smart Join: declare candidate state
  before the min-value callback"* (a `local` declared after the callback that captured it would
  read `nil` on first fire).
* Consequences: B was built from a revision **before** that fix; the banner claims `v0.6.0 / UI31`
  while A's banner claims `v0.4.3 / UI20`, so the banner is not a reliable revision marker — the
  code is what identifies the build.

Protection strength: none to speak of. No integrity checks, no anti-tamper, no VM — just
base64 + a repeating keystream, i.e. ~40 lines of obfuscation around the full source.

---

## 5. Variant C — `loader.luau` (Codium VM build, opaque)

| Property | Value |
|---|---|
| Bytes / lines | 454,411 / 4 (`getgenv().__zo = …`, Codium banner comment, blank, one giant statement) |
| Statement size | 454,223 chars, 8,568 `;`-separated statements, control-flow flattened (`repeat … until false`, `X` as PC) |
| Routine definitions | 37 `name=function(` sites over 35 distinct names (`ZI, OI, lU, uC, uD, ly, Pk, ci, TD, Ap, XY, EW, x, qy, Oy, f, z, tA, Bz, XL, qq, xA, Ed, Lb, UX, JM, KD, AG, J, c, BL, bh, FF, pt, JT, …`) |
| State constants compared against `X` | 315 distinct values |
| String literals in wrapper | **14 total**: one 306,685-char blob, 8 gsub arguments (`y`→`46`, `\|`→`.+`, `z`→`)^`, `~`→`GD`) and 5 type names (`function`, `number`, `string`, `table`, `function`) |
| Host API surface (library aliases) | `string` (byte, char, gsub, match, rep, sub), `bit32` (band, bor, bxor, lshift, rshift, lrotate, rrotate), `table` (clone, concat, create, freeze, insert, move, remove), `buffer` (14 fns incl. readu8/i8/u16/i16/u32/i32/f64, fromstring, tostring), `coroutine` (resume, running, yield), `math` (exp, floor) |
| `loadstring` / `load` in wrapper | **0 occurrences** |
| `io` / `os` / `debug` / `require` / HTTP in wrapper | 0 occurrences (HTTP is only reachable from the interpreted payload) |
| Watermark | `getgenv().__zo = <106-char Codium build key>` — redacted, fingerprint in §7 |
| Payload | 306,685-char base-85 blob → **245,568 bytes** (`deobf/payload.enc.bin`), entropy **7.9993 bit/byte**, length divisible by 16, not zlib/deflate/inflate-decodable at any offset |
| Crypto evidence inside the VM | ChaCha20 core in `ZI` (`0x61707865/0x3320646e/0x79622d32/0x6b206574`); LCG keystream constants `Xb=29435`, `hw=43629`, `F_=61615`, word `256`, 8-byte blocks in `ci`/`pt`/`uC`/`XY`/`XL` |
| Runtime probes (stub harness) | `Instance.new("Camera")` + 18 Camera methods, `Instance.new("Path2D")` + 5 methods, `game:GetService("MarketplaceService"/"Workspace")`, `Random.new(439528):NextNumber/NextInteger ×3`, `loadstring("return 'fnycu'")()` |
| Behaviour outside Roblox | integrity gate trips → decoy state dereferences the not-yet-deserialised program (`attempt to index nil with number`) |

Details of the packing, the anti-tamper behaviour and the tooling are in
[`deobf/REPORT.md`](deobf/REPORT.md).

---

## 6. Head-to-head matrix

| Dimension | A `UNKNOWN.lua` | B `UNKNOWN.obfuscated.lua` | C `loader.luau` |
|---|---|---|---|
| Nature | readable source | same source, wrapped | VM + encrypted program |
| Obfuscator | — | custom, ~40 lines (base64 + XOR keystream) | **Codium** (binary-visible banner) |
| Program text recoverable | n/a | **yes, fully** | **no** (interpreted, never `loadstring`ed) |
| Source bytes | 296,666 | 437,924 → 296,666 | 245,568 encrypted |
| Script-specific strings visible | 574 unique | 0 (base64) | **0** (only 5 Lua type names) |
| Anti-tamper | none | `loadstring` availability check only | env fingerprint + decoy state |
| Update/key-gate URLs visible | 9 | hidden | hidden |
| UUID / product markers visible | yes (`tenshi_beta_ui.json`, `NYX-Finder-Config.json`, …) | hidden | none |
| Roblox API surface visible | 5 services, 9 Instantiable classes | hidden | only generic probes |
| Executor surface visible | 9 functions | hidden | none (all inside payload) |
| Shared plaintext with A | — | 574/574 literals (identical file) | **0/574** |
| Build provenance in repo | yes (README loadstring #2) | yes (README loadstring #1) | **none** — README never mentions Codium |
| Verified relation | — | **≡ A (pre-fix revision)** | undetermined |

---

## 7. Verified findings

> "Verified" = reproduced from the files themselves, reproducible with the committed tools.

**V1 — B decodes to A.** `deobf/tools/decode_unknown_obf.py` reproduces a 296,666-byte file,
`sha256 e6799460…`. It differs from `UNKNOWN.lua` only by one relocated 3-line block; after
removing that block both files are byte-identical (296,518 bytes). No other differences exist
(checked with a full-file diff, not a sample).

**V2 — B is the pre-fix revision of A.** The relocated block is exactly the change described by
commit `93bf1b6`; A contains the fixed ordering, B contains the broken ordering. So B was built
before that commit (or from a branch that lacked it). Banner versions (`v0.6.0/UI31` vs
`v0.4.3/UI20`) do **not** track the code and cannot be used for ordering.

**V3 — B's obfuscation is content-neutral.** Decoder is deterministic and key-free:
`k = (205 + i*133 + (i % 251)*52) mod 256`, applied to base64 output, then
`loadstring(payload, "=MARVIN")`. No integrity check beyond "loadstring exists".

**V4 — C shares no plaintext with A/B.** C's wrapper contains 14 string literals total (one
306,685-char base-85 blob, 8 gsub arguments, 5 Lua type names). Intersecting with A's 574 unique
literals yields only the generic type names `function`, `number`, `string`, `table` — i.e. zero
script-specific overlap.

**V5 — C is not a `loadstring` wrapper.** C contains 0 occurrences of `loadstring`/`load`; the
payload is executed by the embedded interpreter. (B by contrast calls `loadstring` explicitly.)
This is a structural difference in protection architecture, not in program content.

**V6 — C's payload is genuinely encrypted, not merely encoded.** 245,568 bytes; entropy
7.9993 bit/byte; length divisible by 16; no zlib/deflate/LZ4 header at offsets 0/2/4/8; the
in-VM LCG keystream constants (`Xb/hw/F_`) applied over the whole buffer produce no printable
plaintext at any offset (85 of ~245,560 eight-byte windows pass a printable test, *below* the ~270
expected by chance — i.e. pure noise). Eighteen key derivations from the build watermark
(six key materials: SHA-256/MD5/first-32-bytes/hex-decoded group/… × {ChaCha20 counter 0,
ChaCha20 counter 1, raw XOR}) also produce no plausible plaintext. The key schedule is therefore **not** the watermark alone.

**V7 — C's wrapper is library-poor by design.** It touches only `string`, `bit32`, `table`,
`buffer`, `coroutine`, `math` — no `io`, `os`, `debug`, `require`, and no HTTP primitive. Any
network/file/credential access can only come from the interpreted payload, i.e. from code we
cannot read.

**V8 — C's runtime probes are obfuscator-generic, not script-specific.** The probe set is
`Camera`, `Path2D`, `MarketplaceService`, `Workspace`, `Random`, `loadstring`. A contains
**0** occurrences of `Camera`, `Path2D` or `MarketplaceService` (it uses `CoreGui`, `Players`,
`RunService`, `TweenService`, `HttpService`). A's only `Random` use is a UI starfield
(`Random.new(7319)` with `NextNumber(0.02, 0.98)`); C's probe uses negative-range
`NextNumber(-979, 4876)` and `NextInteger(-84346, 92955)`. The probes therefore characterise
*Codium*, not the payload.

**V9 — C's payload size matches A's compiled bytecode size class.**

| Compile | Bytes | vs C payload (245,568) |
|---|---:|---:|
| `-g0 -O1` | 235,986 | −3.9 % |
| **`-g0 -O2`** | **242,540** | **+1.25 %** |
| `-g1 -O1` | 292,023 | +18.9 % |
| `-g1 -O2` | 303,888 | +23.7 % |
| `-g2 -O2` | 320,494 | +30.5 % |

The closest match is debug-stripped, optimised bytecode of A — exactly what a production
obfuscator would compile. This is *consistent with* C being A's program; it is not proof, because
any ~297 KB Luau script would land in the same size class.

**V10 — C's watermark is unrelated to the product's key system.** `keys.json` holds 5 user keys
of 6–15 characters plus a `direct-link.net` ad link and `durationSeconds: 86400`; the Codium
watermark is a 106-character 3-group hex-ish value. Two different systems (obfuscator licence vs.
24-hour access key), no overlap in format or purpose.

**V11 — C has no provenance in the repository.** `README.md` publicises exactly two artefacts —
`UNKNOWN.lua` and `UNKNOWN.obfuscated.lua` (via `raw.githubusercontent.com/.../arena/25a40565-marvin`).
Codium is never mentioned, no Codium file is committed, and the uploaded file's name
(`loader.luau`) matches neither. So C is an external/undocumented build.

**V12 — C cannot be executed outside Roblox (re-verified).** Under the stub harness the VM probes
the host, then takes the decoy branch (state `X == 5`, `Ax = Fy[t]` with the program still `nil`).
Patching that dereference moves the failure into the VM's deserialiser
(`memory allocation error: block too big`). The gate is intentional, not a harness defect.
Consequence: no behavioural comparison of A vs C is possible without Roblox.

---

## 8. Hypotheses (explicitly *not* verified)

**H1 — C is a Codium build of the same Marvin/UNKNOWN program (v0.6.0-era or later).**
*For:* payload size ≈ A's `-g0 -O2` bytecode (+1.25 %); A and C come from the same working
context; the product is distributed obfuscated in two other forms already; nothing in C
contradicts A.
*Against:* zero shared plaintext is expected under encryption, so this is not evidence either
way; the size test cannot discriminate between two ~300 KB Luau scripts; C could be a build of
the *other* large script in this product family, or of a newer revision we do not have.
*Confidence:* **moderate-low.** *Falsified by:* T1 below returning a string set that does not
contain A's 574 literals.

**H2 — C is an unrelated script (third-party loader / stealer / different product).**
*For:* no provenance in the repo, no plaintext tie to A, and Codium is heavily used to wrap
exactly this kind of Roblox loader.
*Against:* nothing positive either; the payload size coincidentally matching A's bytecode is at
least suggestive.
*Confidence:* **cannot be excluded** at current evidence. *Falsified by:* T1 succeeding.

**H3 — C is a Codium build layered on top of B (double obfuscation).**
*Against:* a Codium build of B would have to parse the 437,924-byte wrapper text; its payload is
245,568 bytes — smaller than B and equal to compiled-source size, which is what you get when
compiling the *program*, not the wrapper. *Confidence:* **low/unlikely.**

**H4 — The decoy failure indicates C contains self-integrity checks over its own source.**
*Against:* we ran C both as-is and re-formatted (`loader.pretty.luau`) and the failure point is
identical, so it is host-environment-driven, not source-hash-driven. *Confidence:* **rejected**.

---

## 9. Codium VM routine → role map

This maps **VM infrastructure** to roles. It is *not* a mapping onto `UNKNOWN.lua` functions, and
that mapping is impossible today: the script's functions live inside the encrypted container as
interpreted opcodes, and Codium strips debug information, so even after decryption there would be
no function names or line numbers to align with A.

| Routine | Inference | Evidence | Confidence |
|---|---|---|---|
| `JT` | base-85 unpacker (5 symbols → 4 bytes) | `B=85`, `J=84`, powers 256/65536/16777216; 306,685 chars → 245,568 bytes = exactly 4/5 | **High (verified)** |
| `Bz` | byte-copy reader (buffer → string; `LZ`/`yE`/`hq` resolve to `buffer` helpers) | `f,Z=hq(I),W; while Z<I do LZ(f,Z,Q(v,D+Z)) end; return yE(f)` | **High (verified)** |
| `lU` | tagged value reader (deserialiser) | dispatch on tag: `99` = string (length + `Bz`), `180`/`195` = other kinds, falls through to `TD` | **High (verified)** |
| `ZI` | ChaCha20-based block function (hash/PRNG for key material) | all four `"expand 32-byte k"` constants + 20-round quarter-round rotation sequence inside the routine | **High (verified)** |
| `ci`, `pt`, `uC`, `XY`, `XL` | keystream/block decoders (LCG) | `O=(Xb+N)%65536; O=(O*hw+F_+K*K)%65536; byte=(src-O//256)%256` with `Xb=29435`, `hw=43629`, `F_=61615`, `u=256`, 8-byte blocks | **Medium-high** |
| `TD` | fallback reader for non-string tags (called from `lU`) | call sites `TD(f,C,H)` on every unhandled tag | **Medium-high** |
| `Pk` | applies a list of environment checks to an env table, deduped via `wR` | `wR[p]=true` guard, iterates `c[1..#U]`, calls `Ed(Ed_env, p[i], …)` | **Medium-high** |
| `Ed` | builds the fake/proxied environment for those checks (`__metatable=false`, `__index=…`) | metatable literal + `__index` closure | **Medium** |
| `OI` | table/aggregate builder used by the reader | `K={}`, `c[e]={}`, returns `XY(...)` | **Medium** |
| `XY` | multi-value return helper (referenced by `OI`, carries LCG constant references) | `return XY(c[i],c[t],…)` | **Low-medium** |
| `bh` | arithmetic junk / opaque constant generator (decoy maths) | 5.2 KB of modular arithmetic with no observable output | **Low** |
| `FF`, `Ap`, `ly`, `qy`, `Oy`, `tA`, `qq`, `xA`, `EW`, `x`, `z`, `f`, `c`, `J`, `AG`, `BL`, `KD`, `JM`, `UX`, `Lb`, `uD` | unresolved — control-flow-flattened bodies whose spans cross dozens of states | — | **Unresolved** |

Wrapper-level names that are *not* routines: `Dp`=`string`, `Lz`=`bit32`, `Uh`=`table`,
`z`=`buffer`, `bP`=`coroutine`, `wA`=`math` (verified from the member functions each alias
dereferences).

---

## 10. Unresolved / encrypted / virtualised inventory

| Item | Status |
|---|---|
| `payload.enc.bin` (245,568 B) — the entire program | **unread** (encrypted, 7.9993 bit/byte) |
| Container key schedule / KDF | **unknown** — not the watermark, not the in-VM LCG constants, not 12 obvious watermark derivations |
| 256-entry S-box built at state `X==15` | **identified, key unknown** (depends on payload offset) |
| `ZI` opcode/type dispatch (values ≤ 20 and 99…239 observed) | **partially observed**, semantics unknown |
| 21 of 37 routines | **unresolved** (§9) |
| 315 state IDs of the outer machine | enumeration only; no block-to-source mapping |
| Debug info / line numbers | **absent by design** (no `debug.*`, no `require`, no `loadstring`) |
| Product strings, URLs, key-gate logic inside C | **unread** |
| Any behavioural equivalence A ↔ C | **unproven** (V12 blocks execution) |

---

## 11. Decisive tests (ranked)

**T1 — constant-pool dump in a genuine executor (decisive, ~5 minutes).**
Load `deobf/tools/string_pool_dumper.lua`, run C once, then `dumpStrings()`. The VM rebuilds
every string constant through its buffer→string helpers (`buffer.tostring`, `table.concat`), so the
pool is recoverable.
Then compare against:

* all **574 unique literals** of A (fingerprint
  `sha256(sorted unique literals) = 71de693e…`);
* the 9 URLs of §3 (at minimum `direct-link.net`, `keys.json`, `raw.githubusercontent.com/farsazzat1113/marvin/…`);
* the local markers `tenshi_beta_ui.json`, `NYX-Finder-Config.json`, `discord.com/users/1078459357185970268`;
* UI class names `UIStroke`, `UICorner`, `TextLabel`, `UIScale`, `UIGradient`, `ScreenGui`, `TextBox`.

*Verdict rule:* if ≥90 % of A's unique literals appear, **C ≡ A's program** (hypothesis H1, and the
remaining delta is a revision difference, exactly as B showed). If the pool contains unrelated
strings (payment APIs, `HttpGet` to foreign hosts, credential paths), **C is a different program**
(H2) and should be treated as untrusted regardless of where it came from.

**T2 — pool *fingerprint* comparison, no strings needed.** From the dumped pool compute
`sha256` over the sorted unique set and compare with `71de693e…`; equality means the payload is
literally A's literal set.

**T3 — payload decrypt-by-emulation.** Satisfy the `Random` challenge by mirroring Roblox's
`Random` exactly (xoshiro256** seeding), then let the VM deserialise; dump protos and compare the
constant/proto counts with A's `luau-compile -g0 -O2` output. Most work, most detail.

**Not permitted here:** running C in a live client/executor ourselves (user constraint), so T1–T3
are specified for a controlled run by the file's owner.

---

## 12. Reproduction

```bash
# B: unwrap and diff (pure static, no execution)
python3 deobf/tools/decode_unknown_obf.py UNKNOWN.obfuscated.lua --compare UNKNOWN.lua

# C: readable listing
python3 deobf/tools/prettify.py deobf/loader.original.luau deobf/loader.pretty.luau

# C: build the stub harness run (see deobf/tools/harness.luau header)
{ cat deobf/tools/harness.luau; echo 'local __loader = function(...)';
  cat deobf/loader.pretty.luau; echo; echo 'end'; cat deobf/tools/runner.luau; } > /tmp/run.luau
luau /tmp/run.luau            # reproduces V12

# size-class check (needs luau-compile from the Luau repo)
for g in 0 1 2; do for O in 1 2; do
  luau-compile --binary -g$g -O$O UNKNOWN.lua > /tmp/a_g${g}_O${O}.bc
  printf 'g%s O%s %s\n' $g $O $(stat -c%s /tmp/a_g${g}_O${O}.bc)
done; done
```

---

## 13. Bottom line

1. **B is A** — proven byte-for-byte, modulo one relocated 3-line block that corresponds exactly
   to the Smart-Join fix in `93bf1b6`. Same program, B is the earlier build, and B's "obfuscation"
   is trivially reversible.
2. **C cannot be tied to A/B statically.** Its program body is encrypted, its wrapper carries no
   script-specific plaintext, and its runtime gates prevent execution outside Roblox. Every piece
   of the protection is *obfuscator-generic* (Codium), so nothing in C fingerprints the payload.
3. **One indicator points toward "same program"** — payload size equals A's debug-stripped,
   `-O2` bytecode size within 1.25 % — but that is a size-class argument, not identity.
4. **C remains untrusted until T1 is run.** Until the constant pool is compared against A's 574
   literals, treat `loader.luau` as "unknown Codium-wrapped program of the right size", not as
   "MARVIN".
