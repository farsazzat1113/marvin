--!nonstrict
local t = require("./framework")
local Finder = require("../src/Marvin/product/Finder")
local Selection = require("../src/Marvin/product/Selection")

return function()
    t.describe("finder and selection integration", function()
        local clock, calls, current
        local finder
        local function setup()
            clock, calls = 100, 0
            current = { { id = "local-a", name = "Aurora", displayedRate = "2B/s", rarityTier = 8 },
                { id = "local-b", name = "Unknown" } }
            finder = Finder.new({ now = function() return clock end, source = function()
                calls += 1; return current
            end })
        end
        t.it("starts local-only, scans and exposes unresolved results", function()
            setup()
            t.eq(calls, 0); t.isFalse(finder.readConsent); t.isFalse(finder.shareConsent)
            t.isTrue(finder:refresh()); t.eq(calls, 1)
            local v = finder:view()
            t.eq(#v.rows, 2); t.eq(v.rows[1].entry.name, "Aurora")
            t.isNil(v.rows[2].entry.rate); t.eq(v.summary.max, 2e9)
        end)
        t.it("enforces independent sharing and read consent", function()
            setup(); finder:setConsent(false, true)
            t.isTrue(finder.shareConsent); t.isFalse(finder.readConsent)
            t.isFalse(finder:setScope("all")); t.isFalse(finder:setSmartJoin(true))
            t.eq(finder:choose().reason, "feed_disabled")
        end)
        t.it("rejects late feed after revocation and clears smart join", function()
            setup(); finder:setConsent(true, false)
            local g = finder:feedGeneration()
            finder:setSmartJoin(true); finder:setConsent(false, false)
            local ok, reason = finder:setShared({ {key="a", rate=3e9, target="f1:1", ageSeconds=1} }, g)
            t.isFalse(ok); t.eq(reason, "cancelled"); t.eq(#finder.sharedEntries, 0); t.isFalse(finder.smartJoin)
        end)
        t.it("normalizes feed, filters stale results and exposes score reasons", function()
            setup(); finder:refresh(); finder:setConsent(true, false); finder:setScope("all")
            t.isTrue(finder:setShared({
                { key = "shared-a", name = "Better", rate = 4e9, provenance = "owner", target = "f1:1", ageSeconds = 2 },
                { key = "shared-b", name = "Old", rate = 9e9, target = "f1:2", ageSeconds = 46 },
                { key = "shared-c", rate = 3e9, target = "invalid target", ageSeconds = 2 },
            }, finder:feedGeneration()))
            t.eq(#finder.sharedEntries, 1)
            -- Rank-one quarantine (legacy publicPriorityVisible,
            -- UNKNOWN.lua:1290-1296): a brand-new top shared report stays
            -- hidden for five seconds after its first sighting.
            t.eq(finder:view().rows[1].entry.name, "Aurora")
            clock += 5
            local v = finder:view()
            t.eq(v.rows[1].entry.name, "Better"); t.notNil(v.rows[1].breakdown.rate)
            t.eq(v.rows[1].entry.displayRank, 1)
            t.eq(finder:choose().action, "join"); t.eq(finder:choose().target, "f1:1")
            clock += 46; t.eq(finder:choose().action, "none"); t.eq(#finder:view().rows, 2)
        end)
        t.it("selects only a strictly better eligible remote server", function()
            local localRows = { {key="local", rate=3e9, seenAt=10} }
            local shared = { {key="r", rate=4e9, seenAt=10, target="f1:1"} }
            t.eq(Selection.choose(localRows, shared, 1e9, 11).action, "join")
            shared[1].rate = 3e9
            t.eq(Selection.choose(localRows, shared, 1e9, 11).action, "stay")
            shared[1].rate = 2e9
            t.eq(Selection.choose(localRows, shared, 1e9, 11).action, "stay")
            shared[1].rate = 5e9; shared[1].seenAt = 100
            t.eq(Selection.choose(localRows, shared, 1e9, 11).action, "stay")
            t.eq(Selection.choose({}, shared, 1e9, 0/0).reason, "invalid_inputs")
        end)
        t.it("ignores local scans older than ten seconds for join decisions", function()
            -- Legacy parity (UNKNOWN.lua:3878): entries were exposed only while
            -- os.clock()-lastScan < 10. A stale local egg must not block a join.
            local shared = { {key="r", rate=4e9, seenAt=44, target="f1:1"} }
            local freshLocal = { {key="l", rate=6e9, seenAt=41} } -- age 3: counts
            t.eq(Selection.choose(freshLocal, shared, 1e9, 44).action, "stay")
            local staleLocal = { {key="l", rate=6e9, seenAt=33} } -- age 11: ignored
            t.eq(Selection.choose(staleLocal, shared, 1e9, 44).action, "join")
            -- Shared listings still keep the longer 45s window.
            shared[1].seenAt = 44 - 40
            t.eq(Selection.choose({}, shared, 1e9, 44).action, "join")
        end)
        t.it("searches and filters without hiding unknowns", function()
            setup(); finder:refresh(); finder:setQuery("unknown")
            t.eq(#finder:view().rows, 1); t.isNil(finder:view().rows[1].entry.rate)
            finder:setQuery(""); t.isTrue(finder:setThreshold("serversMinValue", "3B"))
            t.eq(#finder:view().rows, 1); t.isNil(finder:view().rows[1].entry.rate)
            t.isFalse(finder:setThreshold("serversMinValue", "51B"))
            t.isTrue(finder:setRank(10)); t.eq(#finder:view().rows, 1)
        end)
        t.it("import preserves consent boundaries and handles legacy offsets", function()
            setup()
            local r = finder:import({ autoExecute = true, autoJoin = true, readFeed = true,
                panel = {0.5, -300, 0.5, 900}, minRank = 10 })
            t.isFalse(finder.readConsent); t.isFalse(finder.smartJoin); t.isFalse(r.config.autoExecute)
            t.eq(finder:export().panel[2], -300); t.eq(finder:export().minRank, 10)
        end)
        t.it("exposes a failed source rather than silently using stale local data", function()
            setup(); finder:refresh(); current = nil
            t.isFalse(finder:refresh()); t.eq(finder:view().status, "scan_failed")
            t.eq(#finder:view().rows, 0); t.eq(finder:view().quality.grade, "no-data")
        end)
        t.it("stop is idempotent and fences future callbacks", function()
            setup(); finder:setConsent(true, true); local g = finder:feedGeneration()
            finder:stop(); finder:stop()
            t.isFalse(finder:setShared({}, g)); t.isFalse(finder:refresh()); t.isFalse(finder:setScope("all"))
            t.isFalse(finder.readConsent); t.isFalse(finder.shareConsent)
        end)
        t.it("exposes the feed connection state (off/connecting/ok/error)", function()
            setup()
            t.eq(finder:view().feed.state, "off")
            finder:setConsent(true, false)
            t.eq(finder:view().feed.state, "connecting") -- consent, no data yet
            finder:noteFeedError("http_503")
            t.eq(finder:view().feed.state, "error")
            t.eq(finder:view().feed.error, "http_503")
            t.isTrue(finder:setShared({ {key="a", rate=3e9, target="f1:1", ageSeconds=1} }, finder:feedGeneration()))
            local feed = finder:view().feed
            t.eq(feed.state, "ok"); t.eq(feed.count, 1); t.eq(feed.ageSeconds, 0)
            clock += 7
            t.eq(finder:view().feed.ageSeconds, 7)
            -- Revoking consent clears the bookkeeping back to off.
            finder:setConsent(false, false)
            t.eq(finder:view().feed.state, "off"); t.eq(finder:view().feed.count, 0)
        end)
        t.it("never selects the caller's own server as a join target", function()
            setup() -- clock = 100
            local f = Finder.new({ now = function() return clock end, source = function() return {} end,
                currentTarget = "self-job" })
            f:setConsent(true, false); f:setScope("all")
            t.isTrue(f:setShared({
                { key = "mine", rate = 9e9, target = "self-job", ageSeconds = 1 },
                { key = "other", rate = 5e9, target = "f1:other", ageSeconds = 1 },
            }, f:feedGeneration()))
            local choice = f:choose()
            t.eq(choice.action, "join"); t.eq(choice.target, "f1:other")
        end)
        t.it("skips failed targets for the failure TTL (legacy failedJobIds)", function()
            setup(); finder:setConsent(true, false); finder:setScope("all")
            t.isTrue(finder:setThreshold("autoJoinMinValue", "5B")) -- above locals: no "stay"
            t.isTrue(finder:setShared({ {key="a", rate=6e9, target="f1:9", ageSeconds=1} }, finder:feedGeneration()))
            t.eq(finder:choose().target, "f1:9")
            finder:noteJoinFailed("f1:9")
            t.eq(finder:choose().action, "none") -- skipped for 180s
            clock += 181
            -- The TTL has expired; a fresh sighting of the same server (the
            -- feed repolls every 10s) is joinable again.
            t.isTrue(finder:setShared({ {key="a", rate=6e9, target="f1:9", ageSeconds=0} }, finder:feedGeneration()))
            t.eq(finder:choose().target, "f1:9")
        end)
        t.it("retires shared reports whose deadline passes (tombstones)", function()
            setup(); finder:refresh(); finder:setConsent(true, false); finder:setScope("all")
            t.isTrue(finder:setThreshold("autoJoinMinValue", "5B"))
            t.isTrue(finder:setShared({ {key="x", name="Doomed", rate=6e9, target="f1:5",
                ageSeconds=1, resetEstimated=false, expiresAt=clock+8} }, finder:feedGeneration()))
            -- First view starts the rank-one quarantine; the deadline (8s) is later.
            t.eq(finder:view().rows[1].entry.name, "Aurora")
            clock += 6 -- quarantine over, deadline not yet
            t.eq(finder:view().rows[1].entry.name, "Doomed")
            t.eq(finder:choose().target, "f1:5")
            clock += 3 -- deadline passed: retired from view AND candidates
            t.eq(finder:view().rows[1].entry.name, "Aurora")
            t.eq(finder:choose().action, "none")
            -- Tombstone: re-sharing the same key never revives it.
            t.isTrue(finder:setShared({ {key="x", name="Doomed", rate=9e9, target="f1:5",
                ageSeconds=0, resetEstimated=false, expiresAt=clock+100} }, finder:feedGeneration()))
            for _, row in ipairs(finder:view().rows) do
                t.neq(row.entry.key, "x")
            end
            t.eq(finder:choose().action, "none")
        end)
        t.it("keeps full servers visible with a disabled join state", function()
            setup(); finder:refresh(); finder:setConsent(true, false); finder:setScope("all")
            t.isTrue(finder:setShared({ {key="fullone", name="Packed", rate=6e9, target="f1:7",
                ageSeconds=1, full=true} }, finder:feedGeneration()))
            finder:view() -- start the rank-one quarantine clock
            clock += 6
            local found = false
            for _, row in ipairs(finder:view().rows) do
                if row.entry.key == "fullone" then found = true end
            end
            t.isTrue(found) -- shown (legacy showed FULL rows)...
            t.eq(finder:choose().action, "stay") -- ...but never a candidate
        end)
    end)
end
