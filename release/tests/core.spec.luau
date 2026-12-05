--!nonstrict
local t = require("./framework")
local parse = require("../src/Marvin/core/parse")
local stats = require("../src/Marvin/core/stats")
local scoring = require("../src/Marvin/core/scoring")
local validate = require("../src/Marvin/core/validate")
local Ring = require("../src/Marvin/core/ringbuffer")
local rate = require("../src/Marvin/core/ratelimit")
local Scanner = require("../src/Marvin/product/Scanner")

return function()
    t.describe("correctness regressions", function()
        t.it("parses numeric and text inputs under the same limits", function()
            t.eq(parse.parseValue(" $ 1.5 B "), 1.5e9)
            t.eq(parse.parseValue(9e18), 9e18)
            t.isNil(parse.parseValue(1e19)); t.isNil(parse.parseValue("1e19"))
            t.isNil(parse.parseValue("1 2")); t.isNil(parse.parseValue(0/0))
        end)
        t.it("keeps unknown observations and distinguishes zero", function()
            local r = validate.normaliseAll({ { key = "one" }, { key = "two", rate = 0 } })
            t.eq(#r.entries, 2); t.isNil(r.entries[1].rate); t.isTrue(r.entries[1].unresolved)
            t.eq(r.entries[2].rate, 0); t.isFalse(r.entries[2].unresolved)
        end)
        t.it("newer duplicates win even when their value falls or traits change", function()
            local r = validate.normaliseAll({ { key = "one", rate = 90, mutation = "old", seenAt = 1 },
                { key = "one", rate = 10, mutation = "new", seenAt = 2 } })
            t.eq(r.duplicates, 1); t.eq(#r.entries, 1); t.eq(r.entries[1].rate, 10)
            t.eq(r.entries[1].mutation, "new")
        end)
        t.it("keeps same identity in distinct source targets separate", function()
            local r = validate.normaliseAll({ { key = "egg", source = "local", rate = 1 },
                { key = "egg", source = "shared", target = "f1:1", rate = 2 },
                { key = "egg", source = "shared", target = "f1:2", rate = 3 } })
            t.eq(#r.entries, 3)
        end)
        t.it("rejects bad identities and never invents optional facts", function()
            local r = validate.normaliseAll({ { key = "bad key", rate = 1 }, { key = "a", rate = 1 } })
            t.eq(r.rejected, 1); t.isNil(r.entries[1].mutationMultiplier); t.isNil(r.entries[1].rarityTier)
        end)
        t.it("always ranks known positive values before unresolved outliers", function()
            local r = scoring.rank({ { key = "unknown", rate = 1e18, unresolved = true, mutationMultiplier = 100 },
                { key = "known", rate = 1 } })
            t.eq(r[1].entry.key, "known"); t.eq(r[2].entry.key, "unknown")
            t.eq(scoring.score({rate = 100}, {maxRate = 100}).breakdown.latency, 0.5)
        end)
        t.it("breaks score and rate ties by key, not arrival order", function()
            -- Legacy parity: deterministic value-then-key ordering across scans.
            local a = { key = "zeta", rate = 2e9, seenAt = 10 }
            local b = { key = "alpha", rate = 2e9, seenAt = 10 }
            local r1 = scoring.rank({ a, b }); local r2 = scoring.rank({ b, a })
            t.eq(r1[1].entry.key, "alpha"); t.eq(r2[1].entry.key, "alpha")
            t.eq(r1[1].entry.key, r2[1].entry.key); t.eq(r1[2].entry.key, r2[2].entry.key)
        end)
        t.it("uses displayed value before an explicitly supplied estimate", function()
            local r = Scanner.scan({ { id = "a", name = "Aurora", displayedRate = "$2B/s", baseRate = 3,
                mutationMultiplier = 2, rarityTier = 10 },
                { id = "b", baseRate = "1B", mutationMultiplier = 2 },
                { id = "c", baseRate = "3B" } }, 10)
            t.eq(r.entries[1].rate, 2e9); t.eq(r.entries[1].provenance, "display")
            t.eq(r.entries[2].rate, 2e9); t.eq(r.entries[2].provenance, "estimate")
            t.isNil(r.entries[3].rate); t.eq(r.entries[3].provenance, "unknown")
            t.eq(r.summary.count, 2)
        end)
        t.it("bounds scans and handles failed sources", function()
            local records = {}
            for i = 1, 600 do records[i] = { id = "item-" .. i, displayedRate = 1 } end
            local r = Scanner.scan(records, 1)
            t.eq(r.scanned, 500); t.isTrue(r.truncated); t.eq(#r.entries, 500)
            t.isFalse(Scanner.scan(nil, 1).ok)
        end)
        t.it("bounds both event data and dedupe bookkeeping", function()
            local b = Ring.new(20)
            for i = 1, 10000 do b:pushUnique("k" .. i, i, 1000000, i) end
            local count = 0; for _ in pairs(b._seen) do count += 1 end
            t.eq(b:len(), 20); t.isTrue(count <= 20)
            b:clear(); t.eq(b:len(), 0); t.isNil(next(b._seen))
        end)
        t.it("rejects negative, nonfinite and impossible token costs", function()
            local b = rate.RateLimiter.new(1, 1)
            t.isFalse(b:allow(0, -1)); t.isFalse(b:allow(0, 0/0)); t.isFalse(b:allow(0, 2))
            t.isTrue(b:allow(0)); t.isFalse(b:allow(0)); t.isTrue(b:allow(1))
        end)
        t.it("uses chronological endpoints for unsorted trend inputs", function()
            local data = { {t = 20, v = 300}, {t = 0, v = 100}, {t = 10, v = 200} }
            t.eq(stats.trend(data), "rising"); t.eq(stats.predict(data, 10), 400)
            t.eq(stats.slope({false, {t = 1, v = 2}}), 0)
        end)
    end)
end
