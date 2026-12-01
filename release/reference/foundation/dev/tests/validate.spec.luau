--!nonstrict
local t = require("./framework")
local validate = require("../src/marvin/core/validate")

return function()
    t.describe("validate.normaliseEntry", function()
        t.it("accepts a well formed entry", function()
            local entry, issues = validate.normaliseEntry({
                key = "egg-1", rate = 1200, mutationMultiplier = 2, rarityTier = 3, latencyMs = 120,
            })
            t.notNil(entry)
            t.len(issues, 0)
            t.eq(entry.key, "egg-1")
            t.eq(entry.rate, 1200)
            t.eq(entry.mutationMultiplier, 2)
            t.eq(entry.rarityTier, 3)
        end)
        t.it("rejects entries without identity", function()
            local entry, issues = validate.normaliseEntry({ rate = 1 })
            t.isNil(entry)
            t.eq(issues[1].code, "missing")
            t.eq(issues[1].field, "key")
        end)
        t.it("rejects unusable rates instead of treating them as zero", function()
            t.isNil(validate.normaliseEntry({ key = "a", rate = 0 }))
            t.isNil(validate.normaliseEntry({ key = "a", rate = -5 }))
            t.isNil(validate.normaliseEntry({ key = "a", rate = 0 / 0 }))
            t.isNil(validate.normaliseEntry({ key = "a", rate = "abc" }))
            local entry, issues = validate.normaliseEntry({ key = "a", rate = 0 / 0 })
            t.isNil(entry)
            t.eq(issues[1].code, "invalid-number")
        end)
        t.it("repairs out-of-range optional fields and reports it", function()
            local entry, issues = validate.normaliseEntry({
                key = "a", rate = 10, rarityTier = 99, mutationMultiplier = 0.2, latencyMs = -1,
            })
            t.eq(entry.rarityTier, 1)
            t.eq(entry.mutationMultiplier, 1)
            t.eq(entry.latencyMs, 0)
            t.isTrue(#issues >= 3)
        end)
        t.it("rejects non-tables", function()
            t.isNil(validate.normaliseEntry("nope"))
            t.isNil(validate.normaliseEntry(nil))
        end)
        t.it("carries identity fields through", function()
            local entry = validate.normaliseEntry({
                key = "a", rate = 5, uid = "u1", mutation = "Gold", jobId = "job-9",
            })
            t.eq(entry.uid, "u1")
            t.eq(entry.mutation, "Gold")
            t.eq(entry.serverId, "job-9")
        end)
    end)

    t.describe("validate.normaliseAll", function()
        t.it("counts rejects, issues and duplicates", function()
            local result = validate.normaliseAll({
                { key = "a", rate = 10 },
                { key = "a", rate = 10 },
                { key = "b", rate = 0 },
                { key = "c", rate = 20 },
                "garbage",
            })
            t.eq(result.duplicates, 1)
            t.eq(result.rejected, 2)
            t.eq(#result.entries, 2)
            t.isTrue(#result.issues >= 2)
        end)
        t.it("keeps the fresher duplicate", function()
            local result = validate.normaliseAll({
                { key = "a", rate = 10, seenAt = 100 },
                { key = "a", rate = 12, seenAt = 200 },
            })
            t.eq(#result.entries, 1)
            t.eq(result.entries[1].rate, 12)
        end)
        t.it("signature ignores volatile fields", function()
            local a = validate.signature({ key = "a", rate = 10, latencyMs = 5 })
            local b = validate.signature({ key = "a", rate = 999, latencyMs = 900 })
            t.eq(a, b)
        end)
    end)

    t.describe("validate.accuracyReport", function()
        t.it("grades a clean scan as excellent", function()
            local report = validate.accuracyReport({ scanned = 100, usable = 100, latencyMs = 12 })
            t.eq(report.coverage, 100)
            t.eq(report.grade, "excellent")
        end)
        t.it("downgrades on coverage or anomalies", function()
            t.eq(validate.accuracyReport({ scanned = 100, usable = 85 }).grade, "good")
            t.eq(validate.accuracyReport({ scanned = 100, usable = 60 }).grade, "fair")
            t.eq(validate.accuracyReport({ scanned = 100, usable = 10 }).grade, "poor")
            t.eq(validate.accuracyReport({ scanned = 100, usable = 100, anomalies = 2 }).grade, "good")
        end)
        t.it("handles zero scans", function()
            t.eq(validate.accuracyReport({ scanned = 0, usable = 0 }).coverage, 0)
        end)
    end)
end
