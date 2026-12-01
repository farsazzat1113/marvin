--!nonstrict
-- Specs for core/smartjoin.luau: candidate filtering, ordering and the
-- failure tracker (legacy UNKNOWN.lua:1406-1417, 2497-2620).
local t = require("./framework")
local smartjoin = require("../src/Marvin/core/smartjoin")
local Selection = require("../src/Marvin/product/Selection")

local function entry(overrides)
    local e = { key = "k", rate = 5e9, target = "f1:9", seenAt = 100 }
    for k, v in pairs(overrides or {}) do e[k] = v end
    return e
end
local function opts(overrides)
    local o = { threshold = 1e9, now = 100 }
    for k, v in pairs(overrides or {}) do o[k] = v end
    return o
end

return function()
    t.describe("smartjoin candidate pipeline", function()
        t.it("accepts a clean entry at or above the threshold", function()
            t.isTrue(smartjoin.isCandidate(entry(), opts()))
            t.isTrue(smartjoin.isCandidate(entry({ rate = 1e9 }), opts())) -- inclusive
        end)
        t.it("rejects unusable entries one gate at a time", function()
            t.isFalse(smartjoin.isCandidate(nil, opts()))
            t.isFalse(smartjoin.isCandidate(entry(), nil))
            t.isFalse(smartjoin.isCandidate({ target = "f1:9", key = "k" }, opts())) -- no rate
            t.isFalse(smartjoin.isCandidate(entry({ rate = 1e9 - 1 }), opts())) -- below min
            t.isFalse(smartjoin.isCandidate({ rate = 5e9, key = "k" }, opts())) -- no target
            t.isFalse(smartjoin.isCandidate(entry({ target = "" }), opts()))
            t.isFalse(smartjoin.isCandidate(entry({ full = true }), opts()))
            t.isFalse(smartjoin.isCandidate(entry({ unavailable = true }), opts()))
            t.isFalse(smartjoin.isCandidate(entry({ takenConfirmed = true }), opts()))
            t.isFalse(smartjoin.isCandidate(entry({ expiresAt = 100 }), opts())) -- expired
            -- No identity at all (key/uid both absent).
            t.isFalse(smartjoin.isCandidate({ rate = 5e9, target = "f1:9" }, opts()))
            t.isTrue(smartjoin.isCandidate({ rate = 5e9, target = "f1:9", uid = 5 }, opts()))
            t.isTrue(smartjoin.isCandidate(entry({ expiresAt = 101 }), opts()))
        end)
        t.it("rejects the caller's own server", function()
            t.isFalse(smartjoin.isCandidate(entry(), opts({ currentTarget = "f1:9" })))
            t.isTrue(smartjoin.isCandidate(entry(), opts({ currentTarget = "f1:8" })))
        end)
        t.it("rejects recently failed targets via the injected predicate", function()
            local failed = { ["f1:9"] = true }
            local isFailed = function(target) return failed[target] == true end
            t.isFalse(smartjoin.isCandidate(entry(), opts({ isFailed = isFailed })))
            t.isTrue(smartjoin.isCandidate(entry({ target = "f1:8" }), opts({ isFailed = isFailed })))
        end)
        t.it("rejects non-finite thresholds and clocks", function()
            t.isFalse(smartjoin.isCandidate(entry(), opts({ threshold = 0/0 })))
            t.isFalse(smartjoin.isCandidate(entry(), opts({ now = "x" })))
        end)
        t.it("filters without mutating the input list", function()
            local list = { entry({ target = "f1:1" }), entry({ target = "f1:2", full = true }),
                entry({ target = "f1:3", rate = 1 }) }
            local out = smartjoin.filterCandidates(list, opts())
            t.len(out, 1)
            t.eq(out[1].target, "f1:1")
            t.len(list, 3) -- untouched
        end)
        t.it("orders by rate descending with a target tiebreak", function()
            local ordered = smartjoin.order({
                entry({ target = "f1:9", rate = 5e9 }),
                entry({ target = "f1:1", rate = 5e9 }), -- tie: lower target first
                entry({ target = "f1:2", rate = 9e9 }),
            })
            t.eq(ordered[1].target, "f1:2")
            t.eq(ordered[2].target, "f1:1")
            t.eq(ordered[3].target, "f1:9")
        end)
    end)

    t.describe("smartjoin failure tracker (legacy failedJobIds)", function()
        t.it("skips a failed target for the TTL, then forgets it lazily", function()
            local tracker = smartjoin.newTracker()
            tracker:markFailed("f1:1", 100)
            t.isTrue(tracker:isFailed("f1:1", 100))
            t.isTrue(tracker:isFailed("f1:1", 100 + 179))
            t.isFalse(tracker:isFailed("f1:1", 100 + smartjoin.FAIL_TTL)) -- expired
            t.isNil(tracker.failures["f1:1"]) -- lazily removed
            t.eq(smartjoin.FAIL_TTL, 180) -- legacy TTL
        end)
        t.it("honours a custom TTL and ignores garbage", function()
            local tracker = smartjoin.newTracker(10)
            tracker:markFailed("f1:1", 0)
            t.isFalse(tracker:isFailed("f1:1", 11))
            tracker:markFailed("", 0); tracker:markFailed("f1:2", nil)
            t.isFalse(tracker:isFailed("f1:2", 0))
            t.isFalse(tracker:isFailed(nil, 0))
        end)
        t.it("pre-marks a redirected target (legacy UNKNOWNLastTargetJobId)", function()
            local tracker = smartjoin.newTracker()
            -- Last target differs from where we arrived: it redirected us.
            t.isTrue(tracker:noteRedirected("f1:old", "f1:here", 100))
            t.isTrue(tracker:isFailed("f1:old", 100))
            t.isTrue(tracker:isFailed("f1:old", 100 + 239))
            t.isFalse(tracker:isFailed("f1:old", 100 + smartjoin.REDIRECT_TTL))
            t.eq(smartjoin.REDIRECT_TTL, 240)
            -- Arriving where we asked to go is NOT a redirect.
            t.isFalse(tracker:noteRedirected("f1:here", "f1:here", 100))
            t.isFalse(tracker:noteRedirected(nil, "f1:here", 100))
            t.isFalse(tracker:noteRedirected("f1:x", "f1:y", "not a number"))
        end)
    end)

    t.describe("selection legacy gates", function()
        local shared
        local function fresh()
            shared = {
                { key = "self", rate = 9e9, seenAt = 100, target = "f1:self" },
                { key = "other", rate = 5e9, seenAt = 100, target = "f1:other" },
            }
        end
        t.it("never selects the caller's own server", function()
            fresh()
            local choice = Selection.choose({}, shared, 1e9, 105, { currentTarget = "f1:self" })
            t.eq(choice.action, "join")
            t.eq(choice.target, "f1:other") -- best eligible, own server skipped
        end)
        t.it("skips recently failed targets and falls through to the next", function()
            fresh()
            local tracker = smartjoin.newTracker()
            tracker:markFailed("f1:self", 100)
            local choice = Selection.choose({}, shared, 1e9, 105, {
                isFailed = function(target, now) return tracker:isFailed(target, now) end,
            })
            t.eq(choice.action, "join")
            t.eq(choice.target, "f1:other")
        end)
        t.it("returns standby when every candidate is excluded", function()
            fresh()
            local tracker = smartjoin.newTracker()
            tracker:markFailed("f1:self", 100); tracker:markFailed("f1:other", 100)
            local choice = Selection.choose({}, shared, 1e9, 105, {
                currentTarget = "f1:self",
                isFailed = function(target, now) return tracker:isFailed(target, now) end,
            })
            t.eq(choice.action, "none")
            t.eq(choice.reason, "no_eligible_candidate")
        end)
        t.it("keeps four-argument calls working exactly as before", function()
            fresh()
            local choice = Selection.choose({}, shared, 1e9, 105)
            t.eq(choice.action, "join")
            t.eq(choice.target, "f1:self") -- no currentTarget: best wins
        end)
        t.it("rejects expired reports (legacy expiresAt gate)", function()
            fresh()
            shared[1].expiresAt = 104 -- in the past at now=105
            local choice = Selection.choose({}, shared, 1e9, 105)
            t.eq(choice.target, "f1:other")
        end)
    end)
end
