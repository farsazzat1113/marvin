--!nonstrict
--[[
    selftest.luau -- checks deobf_autorun.lua without an executor.

        luau deobf/tools/selftest.luau

    The Luau CLI sandbox makes `string`/`table` read-only, so the hooks cannot be
    installed here; the test drives the same entry point they use (`pool.keep`)
    and asserts the pool behaviour that matters: capture, dedupe, filtering,
    keyword search and the summary. In a real executor the hooks call exactly
    this function.
]]

local pool = require("./deobf_autorun")

local function check(name, ok, detail)
    if not ok then
        error(string.format("FAIL %s (%s)", name, tostring(detail)), 2)
    end
    print("ok   " .. name)
end

check("module loaded", type(pool) == "table", type(pool))
check("hooks table exposed", type(pool.hooks) == "table", type(pool.hooks))
if pool.hooks.char then
    print("note: hooks are live in this environment")
else
    print("note: sandbox blocks hook installation (expected outside an executor)")
end

local url = "https://unknown-keys.unknownsystem.workers.dev/api/check"
local gate = "UNKNOWN_KeyGate"
local noise = "ab"

pool.keep(url)
pool.keep(gate)
pool.keep(noise) -- too short, must be dropped
pool.keep(url) -- duplicate, must not grow the pool

local stats = pool.stats()
check("captures strings", stats.strings == 2, stats.strings)
check("drops short strings", stats.dropped == 1, stats.dropped)
check("deduplicates", stats.bytes == #url + #gate, stats.bytes)

local urls = pool.urls()
check("finds the url", #urls == 1 and urls[1] == url, #urls)
check("keyword search", #pool.hits("keygate") == 1, #pool.hits("keygate"))

local listed = pool.dump(1)
check("dump respects the limit", #listed == 1 and listed[1] == url, #listed)
local summary = pool.report()
check("report returns stats", summary.strings == 2, summary.strings)

print("\nall selftest checks passed")
