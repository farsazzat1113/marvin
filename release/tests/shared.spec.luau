--!nonstrict
local t = require("./framework")
local Shared = require("../src/Marvin/product/SharedService")

local LOCAL = "11111111-1111-1111-1111-111111111111"
local REMOTE = "22222222-2222-2222-2222-222222222222"
local OTHER = "33333333-3333-3333-3333-333333333333"

return function()
    t.describe("authorized public feed and teleport", function()
        local now, database, calls, player, service, store, source, joinTarget
        local function setup(options)
            now, database, calls, player = 1000, {}, {set=0, get=0, list=0, remove=0, teleport=0}, {}
            source = { {id="egg-a", name="Aurora", displayedRate="2B/s", rarityTier=8} }
            store = {
                set = function(key, value, ttl) calls.set += 1; t.eq(ttl, 45); database[key] = value end,
                get = function(key) calls.get += 1; return database[key] end,
                list = function(_limit)
                    calls.list += 1
                    local out = {}; for key, value in pairs(database) do table.insert(out, {key=key, value=value}) end
                    return out
                end,
                remove = function(key) calls.remove += 1; database[key] = nil end,
            }
            local d = {
                now = function() return now end, store = store, snapshot = function() return source end,
                counts = function() return 3, 10 end, teleport = function(_, job) calls.teleport += 1; joinTarget = job end,
                present = function(p) return p == player end,
                jobId = LOCAL, placeId = 123, isPublic = true,
                allowRead = true, allowPublish = true, allowJoin = true,
            }
            for k,v in pairs(options or {}) do d[k] = v end
            service = Shared.new(d)
            joinTarget = nil
        end
        local function remote(rate)
            return { version=1, public=true, placeId=123, observedAt=now, players=2, capacity=10,
                entries={{key="r1", name="Nova", rate=rate or 4e9, provenance="display", rarityTier=9}} }
        end
        t.it("performs zero I/O by default and refuses private server use", function()
            setup({allowRead=false, allowPublish=false, allowJoin=false})
            t.isFalse(service:publish()); t.isFalse(service:readFeed(player))
            local ok, state = service:setConsent(player, 1, true, true)
            t.isTrue(ok); t.isFalse(state.read); t.isFalse(state.share)
            t.eq(calls.set + calls.get + calls.list + calls.remove + calls.teleport, 0)
            setup({isPublic=false}); service:setConsent(player, 1, true, true)
            t.isFalse(service:publish()); t.isFalse(service:readFeed(player))
            t.eq(calls.set + calls.list, 0)
        end)
        t.it("separates publication from feed consent and minimizes payload", function()
            setup(); service:setConsent(player, 1, false, true)
            t.isFalse(service:readFeed(player)); t.isTrue(service:publish())
            local r = database[LOCAL]
            t.eq(r.placeId, 123); t.eq(r.players, 3); t.eq(r.entries[1].name, "Aurora")
            t.isNil(r.userId); t.isNil(r.playerIds); t.isNil(r.deviceId); t.isNil(r.token)
            t.isNil(r.entries[1].userId); t.eq(calls.list, 0)
        end)
        t.it("removes once after revocation; expiry is bounded", function()
            setup(); service:setConsent(player, 1, false, true); service:publish()
            service:setConsent(player, 2, false, false)
            local ok, reason = service:publish(); t.isTrue(ok); t.eq(reason, "removed")
            t.isNil(database[LOCAL]); t.eq(calls.remove, 1)
            service:publish(); t.eq(calls.remove, 1)
        end)
        t.it("stops sharing when the lease expires or player leaves", function()
            setup(); service:setConsent(player, 1, false, true); service:publish()
            now += 31; service:publish(); t.isNil(database[LOCAL]); t.eq(calls.remove, 1)
            service:setConsent(player, 2, false, true); service:publish()
            service:removePlayer(player); service:publish(); t.isNil(database[LOCAL])
        end)
        t.it("rejects old or malformed consent sequences", function()
            setup(); t.isTrue(service:setConsent(player, 2, true, false))
            t.isFalse(service:setConsent(player, 1, true, true))
            t.isFalse(service:setConsent(player, 3, "true", false))
            t.isFalse(service.states[player].share)
            -- Revocation is accepted even if the ordinary consent bucket is depleted.
            service.states[player].consentLimiter.tokens = 0
            t.isTrue(service:setConsent(player, 4, false, false))
            t.isFalse(service.states[player].read)
        end)
        t.it("filters wrong-place, full, stale, invalid and private-marked listings", function()
            setup(); service:setConsent(player, 1, true, false)
            database[REMOTE] = remote()
            database[OTHER] = remote(); database[OTHER].public = false
            database["invalid"] = remote()
            local ok, rows = service:readFeed(player)
            t.isTrue(ok); t.eq(#rows, 1); t.eq(rows[1].name, "Nova")
            t.isNil(rows[1].jobId); t.isNil(rows[1].placeId); t.isNil(rows[1].players)
            now += 11; database[REMOTE].placeId = 999
            ok, rows = service:readFeed(player); t.isTrue(ok); t.eq(#rows, 0)
            now += 11; database[REMOTE] = remote(); database[REMOTE].players = 10
            ok, rows = service:readFeed(player); t.isTrue(ok); t.eq(#rows, 0)
            service:setConsent(player, 2, true, false) -- renew the separate 30 s consent lease
            now += 11; database[REMOTE] = remote(); database[REMOTE].observedAt = now - 46
            ok, rows = service:readFeed(player); t.isTrue(ok); t.eq(#rows, 0)
        end)
        t.it("joins only an issued handle and revalidated current row", function()
            setup(); database[REMOTE] = remote(); service:setConsent(player, 1, true, false)
            local ok, rows = service:readFeed(player); t.isTrue(ok)
            local handle = rows[1].target
            ok = service:join(player, REMOTE, "r1", 1e9, "manual")
            t.isFalse(ok); t.eq(calls.teleport, 0); now += 12
            local result; ok, result = service:join(player, handle, "r1", 1e9, "manual")
            t.isTrue(ok); t.eq(result, "issued_not_arrived"); t.eq(joinTarget, REMOTE)
        end)
        t.it("rejects changed, missing, full and unauthorized targets", function()
            setup(); database[REMOTE] = remote(); service:setConsent(player, 1, true, false)
            local _, rows = service:readFeed(player); local handle = rows[1].target
            database[REMOTE].entries[1].rate = 0.5e9
            local ok, why = service:join(player, handle, "r1", 1e9, "manual")
            t.isFalse(ok); t.eq(why, "target_changed"); t.eq(calls.teleport, 0)
            now += 12; ok = service:join(player, handle, "other", 1e9, "manual")
            t.isFalse(ok); t.eq(calls.teleport, 0)
            service:setConsent(player, 2, false, false)
            now += 12; t.isFalse(service:join(player, handle, "r1", 1e9, "manual"))
        end)
        t.it("rechecks local value before smart teleport", function()
            setup(); database[REMOTE] = remote(1.5e9); service:setConsent(player, 1, true, false)
            local _, rows = service:readFeed(player)
            local ok, why = service:join(player, rows[1].target, "r1", 1e9, "smart")
            t.isFalse(ok); t.eq(why, "local_not_worse"); t.eq(calls.teleport, 0)
            now += 12; database[REMOTE].entries[1].rate = 4e9
            t.isTrue(service:join(player, rows[1].target, "r1", 1e9, "smart"))
            t.eq(calls.teleport, 1)
        end)
        t.it("surfaces store errors without leaking raw exception text", function()
            setup(); service:setConsent(player, 1, true, false)
            store.list = function() error("synthetic_private_details") end
            local ok, why = service:readFeed(player)
            t.isFalse(ok); t.eq(why, "feed_failed")
        end)
        t.it("fences a slow feed result after revocation and caps in-flight work", function()
            setup(); service:setConsent(player, 1, true, false)
            database[REMOTE] = remote()
            store.list = function() calls.list += 1; coroutine.yield("pending"); return {{key=REMOTE,value=database[REMOTE]}} end
            local worker = coroutine.create(function() return service:readFeed(player) end)
            local resumed, marker = coroutine.resume(worker); t.isTrue(resumed); t.eq(marker, "pending")
            local ok, why = service:readFeed(player); t.isFalse(ok); t.eq(why, "in_flight")
            service:setConsent(player, 2, false, false)
            local success, result, reason = coroutine.resume(worker)
            t.isTrue(success); t.isFalse(result); t.eq(reason, "cancelled")
            t.eq(calls.list, 1); t.isNil(next(service.states[player].targets))
        end)
        t.it("fences a timed-out join before any teleport", function()
            setup(); database[REMOTE] = remote(); service:setConsent(player, 1, true, false)
            local _, rows = service:readFeed(player)
            store.get = function(key) calls.get += 1; coroutine.yield("pending"); return database[key] end
            local worker = coroutine.create(function() return service:join(player, rows[1].target, "r1", 1e9, "manual") end)
            t.isTrue(coroutine.resume(worker)); service:cancelJoin(player)
            local success, result, reason = coroutine.resume(worker)
            t.isTrue(success); t.isFalse(result); t.eq(reason, "cancelled"); t.eq(calls.teleport, 0)
        end)
        t.it("removes a write that finishes after sharing is revoked", function()
            setup(); service:setConsent(player, 1, false, true)
            store.set = function(key, row) calls.set += 1; coroutine.yield("pending"); database[key] = row end
            local worker = coroutine.create(function() return service:publish() end)
            t.isTrue(coroutine.resume(worker))
            service:setConsent(player, 2, false, false)
            local success, result, reason = coroutine.resume(worker)
            t.isTrue(success); t.isFalse(result); t.eq(reason, "cancelled")
            t.isNil(database[LOCAL]); t.eq(calls.remove, 1)
        end)
        t.it("surfaces teleport errors and distinguishes issue from arrival", function()
            setup({teleport=function() error("private transport error") end})
            database[REMOTE] = remote(); service:setConsent(player, 1, true, false)
            local _, rows = service:readFeed(player)
            local ok, why = service:join(player, rows[1].target, "r1", 1e9, "manual")
            t.isFalse(ok); t.eq(why, "teleport_failed")
        end)
        t.it("treats an explicit false adapter return as failure", function()
            setup(); service:setConsent(player, 1, false, true)
            store.set = function() return false end
            local ok, why = service:publish(); t.isFalse(ok); t.eq(why, "publish_failed")
            t.isFalse(service.published)
            store.set = function(key, value) database[key] = value end -- nil return = success
            t.isTrue(service:publish())
            store.remove = function() return false end
            service:setConsent(player, 2, false, false)
            ok, why = service:publish(); t.isFalse(ok); t.eq(why, "remove_failed_ttl")
            setup(); database[REMOTE] = remote(); service:setConsent(player, 1, true, false)
            local _, rows = service:readFeed(player)
            service.teleport = function() return false end
            ok, why = service:join(player, rows[1].target, "r1", 1e9, "manual")
            t.isFalse(ok); t.eq(why, "teleport_failed")
        end)
        t.it("never shares unknown or non-positive rates", function()
            setup(); source = { {id="unknown"}, {id="zero", displayedRate=0} }
            service:setConsent(player, 1, false, true)
            local ok, why = service:publish(); t.isFalse(ok); t.eq(why, "nothing_shareable"); t.eq(calls.set, 0)
        end)
    end)
end
