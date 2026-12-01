--!nonstrict
-- Specs for core/lifecycle.luau: sighting deadlines, retirement tombstones,
-- rank-one quarantine and the save throttle (legacy UNKNOWN.lua:1290-1340).
local t = require("./framework")
local lifecycle = require("../src/Marvin/core/lifecycle")

return function()
    t.describe("sighting lifecycle", function()
        local clock
        local function state(opts)
            clock = 1000
            local o = { now = function() return clock end }
            for k, v in pairs(opts or {}) do o[k] = v end
            return lifecycle.new(o)
        end

        t.it("allows fresh reports and requires a table", function()
            local s = state()
            t.isFalse(s:allowed(nil))
            t.isTrue(s:allowed({ key = "k1" }))
            t.isTrue(s:allowed({ name = "no key" })) -- keyless reports are always allowed
        end)
        t.it("tracks the earliest deadline and retires once it passes", function()
            local s = state()
            t.isTrue(s:allowed({ key = "k", resetEstimated = false, expiresAt = 1010 }))
            t.isTrue(s:dirty()) -- tracking a new deadline marks the state dirty
            -- A later deadline never extends the tracked one.
            t.isTrue(s:allowed({ key = "k", resetEstimated = false, expiresAt = 2000 }))
            clock = 1011
            t.isFalse(s:allowed({ key = "k", resetEstimated = false, expiresAt = 2000 }))
            -- Retired is a tombstone: the report never comes back.
            t.isFalse(s:allowed({ key = "k" }))
            t.isFalse(s:allowed({ key = "k", resetEstimated = false, expiresAt = 99999 }))
        end)
        t.it("an earlier deadline tightens the tracked one", function()
            local s = state()
            t.isTrue(s:allowed({ key = "k", resetEstimated = false, expiresAt = 2000 }))
            t.isTrue(s:allowed({ key = "k", resetEstimated = false, expiresAt = 1005 }))
            clock = 1006
            t.isFalse(s:allowed({ key = "k" }))
        end)
        t.it("never retires reports without a resetEstimated deadline", function()
            local s = state()
            t.isTrue(s:allowed({ key = "k", expiresAt = 1001 })) -- resetEstimated not false
            clock = 5000
            t.isTrue(s:allowed({ key = "k", expiresAt = 1001 }))
            t.isFalse(s:dirty()) -- nothing was ever tracked
        end)
        t.it("hides the rank-one report for the quarantine window", function()
            local s = state()
            t.isTrue(s:visible({ key = "k" }, 2)) -- other ranks always visible
            t.isFalse(s:visible({ key = "k" }, 1)) -- first sighting at 1000
            clock = 1004
            t.isFalse(s:visible({ key = "k" }, 1))
            clock = 1005
            t.isTrue(s:visible({ key = "k" }, 1)) -- 5s legacy quarantine elapsed
            t.eq(lifecycle.DEFAULT_QUARANTINE, 5)
            -- Keyless entries cannot be tracked: always visible.
            t.isTrue(s:visible({ name = "no key" }, 1))
        end)
        t.it("shares the first-sighting clock between allowed and visible", function()
            local s = state()
            t.isTrue(s:allowed({ key = "k" })) -- marks first sighting at 1000
            clock = 1006
            t.isTrue(s:visible({ key = "k" }, 1)) -- no second quarantine
        end)
        t.it("throttles saves to the interval and only when dirty", function()
            local s = state()
            t.isFalse(s:dirty())
            t.isFalse(s:shouldSave()) -- nothing to save
            s:allowed({ key = "k", resetEstimated = false, expiresAt = 2000 })
            t.isTrue(s:shouldSave()) -- dirty, never saved before
            s:noteSaved(true)
            t.isFalse(s:dirty())
            t.isFalse(s:shouldSave())
            -- New change: still throttled until the interval passes.
            s:allowed({ key = "k2", resetEstimated = false, expiresAt = 3000 })
            t.isFalse(s:shouldSave())
            clock = 1002
            t.isTrue(s:shouldSave())
            -- A failed save keeps the state dirty and does not re-arm the timer.
            s:noteSaved(false)
            t.isTrue(s:dirty())
            t.isTrue(s:shouldSave())
            t.eq(lifecycle.DEFAULT_SAVE_INTERVAL, 2)
        end)
        t.it("exports and restores with legacy readfile validation", function()
            local s = state() -- clock = 1000
            s:allowed({ key = "deadline", resetEstimated = false, expiresAt = 2000 })
            -- Already-past deadline: retires on first sighting.
            t.isFalse(s:allowed({ key = "retired", resetEstimated = false, expiresAt = 500 }))
            local saved = s:export()
            t.eq(saved.version, 1)
            local freshState = state()
            t.eq(lifecycle.restore(freshState, saved), 2)
            t.isFalse(freshState:allowed({ key = "retired" })) -- tombstone survives
            t.isTrue(freshState:allowed({ key = "deadline" })) -- 2000 > 1000
            clock = 2001
            t.isFalse(freshState:allowed({ key = "deadline" })) -- deadline still tracked
        end)
        t.it("rejects malformed snapshots", function()
            local s = state()
            t.eq(lifecycle.restore(s, nil), 0)
            t.eq(lifecycle.restore(s, {}), 0)
            t.eq(lifecycle.restore(s, { version = 2, items = {} }), 0)
            t.eq(lifecycle.restore(s, { version = 1, items = "no" }), 0)
            t.eq(lifecycle.restore("not a state", { version = 1, items = {} }), 0)
        end)
        t.it("skips invalid keys and values and caps the restore", function()
            local s = state({ maxEntries = 2 })
            local items = {
                a = { deadline = 100 },                     -- ok
                [string.rep("x", 513)] = { deadline = 1 },  -- key too long
                b = { deadline = "nope" },                  -- bad deadline
                c = { retired = true },                     -- ok tombstone
                d = {},                                     -- neither retired nor deadline
            }
            local restored = lifecycle.restore(s, { version = 1, items = items })
            t.eq(restored, 2) -- both valid items, cap honoured
            t.isNil(s.sightings[string.rep("x", 513)])
            t.isNil(s.sightings.b)
            t.isNil(s.sightings.d)
        end)
    end)
end
