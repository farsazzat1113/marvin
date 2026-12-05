--!nonstrict
local t = require("./framework")
local config = require("../src/marvin/core/config")

local codec = {
    encode = function(value)
        return "JSON:" .. tostring(value.schemaVersion)
    end,
    decode = function(text)
        if text == "BROKEN" then
            return nil, "bad json"
        end
        return { schemaVersion = 2, autoJoin = true, minRank = 3 }, nil
    end,
}

return function()
    t.describe("config defaults and validation", function()
        t.it("has autoExecute off by default", function()
            t.isFalse(config.DEFAULTS.autoExecute)
        end)
        t.it("fills defaults for an empty table", function()
            local result = config.validate({})
            t.eq(result.config.minRank, config.DEFAULTS.minRank)
            t.eq(#result.warnings, 0)
        end)
        t.it("accepts valid values", function()
            local result = config.validate({ minRank = 2, serversMinValue = 2e9, autoJoin = true })
            t.eq(result.config.minRank, 2)
            t.eq(result.config.serversMinValue, 2e9)
            t.isTrue(result.config.autoJoin)
        end)
        t.it("clamps ranges and warns", function()
            local result = config.validate({ serversMinValue = 1e12, sizeFactor = 5 })
            t.eq(result.config.serversMinValue, 50e9)
            t.eq(result.config.sizeFactor, 1.25)
            t.isTrue(#result.warnings >= 2)
        end)
        t.it("rejects wrong types without losing the rest", function()
            local result = config.validate({ autoJoin = "yes", minRank = 3 })
            t.isFalse(result.config.autoJoin)
            t.eq(result.config.minRank, 3)
            t.eq(result.warnings[1].field, "autoJoin")
        end)
        t.it("reports unknown keys", function()
            local result = config.validate({ mystery = 1 })
            t.eq(result.warnings[1].code, "unknown")
        end)
        t.it("rejects malformed coordinates", function()
            local result = config.validate({ panel = { 1, 2 } })
            t.len(result.config.panel, 4)
            t.isTrue(#result.warnings >= 1)
        end)
        t.it("survives a non-table", function()
            local result = config.validate("nope")
            t.eq(result.config.schemaVersion, config.SCHEMA_VERSION)
        end)
    end)

    t.describe("config.migrate / load / encode / store", function()
        t.it("migrates version 1 truthy strings to booleans", function()
            local migrated = config.migrate({ autoExecute = "true", autoJoin = "false" })
            t.isTrue(migrated.autoExecute)
            t.isFalse(migrated.autoJoin)
            t.eq(migrated.schemaVersion, 2)
        end)
        t.it("loads and validates through a codec", function()
            local loaded = config.load("anything", codec)
            t.isTrue(loaded.config.autoJoin)
            t.eq(loaded.config.minRank, 3)
        end)
        t.it("falls back to defaults on decode failure", function()
            local loaded = config.load("BROKEN", codec)
            t.notNil(loaded.error)
            t.eq(loaded.config.minRank, config.DEFAULTS.minRank)
        end)
        t.it("treats empty input as defaults", function()
            t.eq(config.load(nil, codec).config.schemaVersion, config.SCHEMA_VERSION)
        end)
        t.it("encodes only schema fields", function()
            local encoded = config.encode({ minRank = 1, junk = true })
            t.eq(encoded.minRank, 1)
            t.isNil(encoded.junk)
            t.eq(encoded.schemaVersion, config.SCHEMA_VERSION)
        end)
        t.it("stores and verifies through the adapter", function()
            local stored = {}
            local adapter = {
                write = function(name, text)
                    stored[name] = text
                    return true
                end,
                read = function(name)
                    return stored[name]
                end,
            }
            local ok = config.store(adapter, "settings.json", config.DEFAULTS, codec)
            t.isTrue(ok)
            t.notNil(stored["settings.json"])
        end)
        t.it("reports a failed write", function()
            local adapter = { write = function() return false, "disk full" end }
            local ok, err = config.store(adapter, "x", config.DEFAULTS, codec)
            t.isFalse(ok)
            t.contains(err, "disk full")
        end)
        t.it("reports a truncated write via read-back", function()
            local adapter = {
                write = function() return true end,
                read = function() return "different" end,
            }
            local ok, err = config.store(adapter, "x", config.DEFAULTS, codec)
            t.isFalse(ok)
            t.contains(err, "verification")
        end)
        t.it("diffs configs", function()
            local changed = config.diff({ minRank = 1 }, { minRank = 2, autoJoin = true })
            t.eq(#changed, 2)
        end)
    end)
end
