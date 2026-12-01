--!nonstrict
local t = require("./framework")
local config = require("../src/Marvin/core/config")
local http = require("../src/Marvin/net/http")
local keys = require("../src/Marvin/net/keys")
local log = require("../src/Marvin/core/log")

return function()
    t.describe("security and configuration", function()
        t.it("starts without execution, sharing or automatic joining", function()
            local c = config.validate(nil).config
            t.isFalse(c.autoExecute)
            t.isFalse(c.autoJoin)
            t.isNil(c.shareServer)
            t.isNil(c.readFeed)
            t.isFalse(http.new().enabled)
            t.isFalse(keys.status().enabled)
        end)
        t.it("never treats legacy default-on flags as consent", function()
            for _, version in ipairs({ 1, 2 }) do
                local r = config.validate({ schemaVersion = version, autoExecute = true, autoJoin = true,
                    readFeed = true, shareServer = true, telemetry = true })
                t.isFalse(r.config.autoExecute); t.isFalse(r.config.autoJoin)
                t.isNil(r.config.readFeed); t.isNil(r.config.shareServer); t.isNil(r.config.telemetry)
                t.isTrue(#r.warnings >= 5)
            end
        end)
        t.it("migrates legacy rank and separate coordinate units", function()
            local r = config.validate({ minRank = 10, panel = { 0.5, -300, 1, 900 }, icon = { 0, 120, 0, -50 } })
            t.eq(r.config.minRank, 10); t.eq(r.config.panel[2], -300)
            t.eq(r.config.panel[4], 900); t.eq(r.config.icon[2], 120)
        end)
        t.it("rejects future, corrupt, throwing or oversized profiles", function()
            t.eq(config.validate({ schemaVersion = 99, minRank = 10 }).config.minRank, 0)
            local codec = { decode = function() error("private detail") end }
            local r = config.load("x", codec)
            t.notNil(r.error); t.isFalse(string.find(r.error, "private detail", 1, true) ~= nil)
            t.notNil(config.load(string.rep("x", 17000), codec).error)
        end)
        t.it("does not echo unknown keys or values in warnings", function()
            local r = config.validate({ ["sensitive-name"] = "sensitive-value", minRank = "sensitive-value" })
            for _, w in ipairs(r.warnings) do
                t.neq(w.field, "sensitive-name"); t.isNil(w.value)
            end
        end)
        t.it("storage checks write failures and read-back", function()
            local codec = { encode = function() return "safe" end }
            local adapter = { write = function() return true end, read = function() return "bad" end }
            local ok, err = config.store(adapter, "prefs", {}, codec)
            t.isFalse(ok); t.contains(err, "mismatch")
            adapter.read = function() return "safe" end
            t.isTrue(config.store(adapter, "prefs", {}, codec))
            adapter.write = function() error("private detail") end
            ok, err = config.store(adapter, "prefs", {}, codec)
            t.isFalse(ok); t.isFalse(string.find(err, "private detail", 1, true) ~= nil)
        end)
        t.it("denies HTTP even with malicious or mislabeled injected transports", function()
            local calls = 0
            local client = http.new({ allowedHosts = { "example.invalid" }, allowTelemetry = true,
                transport = function() calls += 1 end })
            t.isFalse(client:authorise("https://example.invalid/x", "feed"))
            t.isFalse(client:get("https://example.invalid/x"))
            t.isFalse(client:postJson("https://example.invalid/x", {}, { purpose = "other" }))
            t.eq(calls, 0); t.eq(#http.ALLOWED_HOSTS, 0); t.eq(client:getStats().requests, 0)
        end)
        t.it("logger sends only allowlisted codes and numeric fields", function()
            local captured
            local logger = log.new({ sink = function(line, level, fields) captured = {line, level, fields} end })
            logger:warn("synthetic_secret", { token = "synthetic_secret", count = 3, status = "synthetic_secret" })
            t.contains(captured[1], "invalid_event")
            t.isNil(captured[3].token); t.isNil(captured[3].status); t.eq(captured[3].count, 3)
            t.eq(log.describeError("synthetic_secret"), "operation_failed")
        end)
    end)
end
