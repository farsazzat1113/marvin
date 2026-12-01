--!nonstrict
-- Bundle equivalence & provenance tests for package/MarvinFinder.lua.
--
-- Proves, under the plain Luau CLI (no Roblox engine), that:
--   1. the standalone bundle is COMPLETE -- exactly the client dependency
--      closure, every module loads, and the engine-free modules are
--      behaviourally identical to the release/src modules they were built
--      from (same API surface, same semantics on spot checks);
--   2. the bundle is NOT the legacy UNKNOWN script -- it is generated from
--      release/src only, contains no server-only modules, no HTTP, no key
--      system, and consent still defaults to off;
--   3. its public surface matches the documented client modules.
--
-- Run via tests/run.luau (needs package/MarvinFinder.modules.luau built:
-- `python3 tools/build_bundle.py`).
local t = require("./framework")

local bundleRequire = require("../package/MarvinFinder.modules")

-- The exact expected client closure (19 modules). If the source tree grows
-- or shrinks, this list must be updated deliberately -- that is the point.
local EXPECTED = {
    "Marvin.adapters.FieldSource",
    "Marvin.adapters.Roblox.ClientPrefs",
    "Marvin.core.config",
    "Marvin.core.lifecycle",
    "Marvin.core.log",
    "Marvin.core.parse",
    "Marvin.core.present",
    "Marvin.core.ratelimit",
    "Marvin.core.ringbuffer",
    "Marvin.core.scoring",
    "Marvin.core.smartjoin",
    "Marvin.core.stats",
    "Marvin.core.util",
    "Marvin.core.validate",
    "Marvin.product.ClientSession",
    "Marvin.product.Finder",
    "Marvin.product.Scanner",
    "Marvin.product.Selection",
    "Marvin.ui.FinderPanel",
}

-- Modules that touch Roblox APIs at load time cannot be exercised under the
-- plain CLI (ClientPrefs reads TeleportService; FinderPanel builds Color3
-- theme tables). They are compile-checked, registry-verified via the ids
-- list below, and covered by the packaged-tree layout verification.
local LOAD_ONLY_IN_ROBLOX = {
    ["Marvin.adapters.Roblox.ClientPrefs"] = true,
    ["Marvin.ui.FinderPanel"] = true,
}

-- Server-only modules must never appear in a client bundle.
local SERVER_ONLY = {
    "Marvin.product.ServerBridge",
    "Marvin.product.SharedService",
    "Marvin.adapters.Roblox.MemoryStoreDirectory",
    "Marvin.adapters.Roblox.OwnerConfig",
    "Marvin.adapters.Roblox.TeleportAdapter",
}

local function sortedKeys(module)
    local keys = {}
    for key in pairs(module) do
        table.insert(keys, tostring(key))
    end
    table.sort(keys)
    return table.concat(keys, ",")
end

local function suite()
    t.describe("bundle completeness", function()
        t.it("registry contains exactly the 19 expected module ids", function()
            t.eq(table.concat(bundleRequire.ids, ","), table.concat(EXPECTED, ","))
        end)
        t.it("loads every engine-free module exactly once (cached)", function()
            for _, id in ipairs(EXPECTED) do
                if not LOAD_ONLY_IN_ROBLOX[id] then
                    local module = bundleRequire(id)
                    t.notNil(module, id)
                    t.eq(bundleRequire(id), module, id .. " must be cached")
                end
            end
        end)
        t.it("rejects unknown module ids", function()
            local ok = pcall(bundleRequire, "Marvin.core.doesNotExist")
            t.isFalse(ok)
        end)
    end)

    t.describe("bundle equivalence with release/src", function()
        local pairsToCheck = {
            { "Marvin.core.parse", "../src/Marvin/core/parse" },
            { "Marvin.core.util", "../src/Marvin/core/util" },
            { "Marvin.core.stats", "../src/Marvin/core/stats" },
            { "Marvin.core.scoring", "../src/Marvin/core/scoring" },
            { "Marvin.core.validate", "../src/Marvin/core/validate" },
            { "Marvin.core.smartjoin", "../src/Marvin/core/smartjoin" },
            { "Marvin.core.lifecycle", "../src/Marvin/core/lifecycle" },
            { "Marvin.core.ringbuffer", "../src/Marvin/core/ringbuffer" },
            { "Marvin.core.present", "../src/Marvin/core/present" },
            { "Marvin.core.config", "../src/Marvin/core/config" },
            { "Marvin.core.ratelimit", "../src/Marvin/core/ratelimit" },
            { "Marvin.core.log", "../src/Marvin/core/log" },
            { "Marvin.product.Finder", "../src/Marvin/product/Finder" },
            { "Marvin.product.Scanner", "../src/Marvin/product/Scanner" },
            { "Marvin.product.Selection", "../src/Marvin/product/Selection" },
            { "Marvin.product.ClientSession", "../src/Marvin/product/ClientSession" },
            { "Marvin.adapters.FieldSource", "../src/Marvin/adapters/FieldSource" },
        }
        t.it("bundled API surface matches source module for module", function()
            for _, pair in ipairs(pairsToCheck) do
                local bundled = bundleRequire(pair[1])
                local source = require(pair[2])
                t.eq(sortedKeys(bundled), sortedKeys(source), pair[1])
            end
        end)
        t.it("bundled semantics match source on spot checks", function()
            local bundledParse = bundleRequire("Marvin.core.parse")
            local sourceParse = require("../src/Marvin/core/parse")
            for _, case in ipairs({ " $ 1.5 B ", "2.5M/s", "junk", "1e19", "1 2" }) do
                t.eq(bundledParse.parseValue(case), sourceParse.parseValue(case), case)
            end
            local bundledFinder = bundleRequire("Marvin.product.Finder")
            local sourceFinder = require("../src/Marvin/product/Finder")
            for _, factory in ipairs({ bundledFinder, sourceFinder }) do
                local f = factory.new({ now = os.clock, source = function()
                    return {}
                end })
                t.isFalse(f.readConsent, "read consent defaults off")
                t.isFalse(f.shareConsent, "share consent defaults off")
                t.isFalse(f.smartJoin, "smart join defaults off")
            end
        end)
    end)

    t.describe("bundle provenance and safety", function()
        t.it("contains no server-only modules", function()
            for _, id in ipairs(SERVER_ONLY) do
                local ok = pcall(bundleRequire, id)
                t.isFalse(ok, id .. " must not be bundled")
            end
        end)
        -- The no-HTTP / no-loader / no-key-system token scan of the bundle
        -- file itself runs in Python (tools/audit_noauth.py package/... in
        -- check.sh stage 11): the bare Luau CLI has no `io` library.
    end)
end

return suite
