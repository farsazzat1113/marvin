--!nonstrict
-- End-to-end protocol tests: ClientSession and ServerBridge wired through an
-- in-memory transport to a real SharedService and Finder.
local t = require("./framework")
local Finder = require("../src/Marvin/product/Finder")
local Shared = require("../src/Marvin/product/SharedService")
local Bridge = require("../src/Marvin/product/ServerBridge")
local Client = require("../src/Marvin/product/ClientSession")

local LOCAL = "11111111-1111-1111-1111-111111111111"
local REMOTE = "22222222-2222-2222-2222-222222222222"

return function()
    t.describe("client/server protocol", function()
        local now, database, calls, player, service, bridge, client, finder, inbox, scheduled
        local function remote(rate)
            return { version=1, public=true, placeId=123, observedAt=now, players=2, capacity=10,
                entries={{key="r1", name="Nova", rate=rate or 4e9, provenance="display", rarityTier=9}} }
        end
        local function setup(options)
            options = options or {}
            now, database, scheduled, inbox = 1000, {}, {}, {}
            calls = {teleport=0}
            player = {}
            local source = function()
                return {{id="egg-a", name="Aurora", displayedRate="2B/s", rarityTier=8}}
            end
            service = Shared.new({
                now = function() return now end,
                store = {
                    set = function(k, v) database[k] = v end,
                    get = function(k) return database[k] end,
                    list = function() local out = {}; for k, v in pairs(database) do table.insert(out, {key=k, value=v}) end; return out end,
                    remove = function(k) database[k] = nil end,
                },
                snapshot = source, counts = function() return 1, 10 end,
                teleport = function() calls.teleport += 1 end,
                present = function(p) return p == player end,
                jobId = LOCAL, placeId = 123, isPublic = true,
                allowRead = options.allowRead ~= false,
                allowPublish = true, allowJoin = true,
            })
            bridge = Bridge.new({ service = service,
                send = function(_, message) table.insert(inbox, message); client:handle(message) end,
                delay = function(seconds, fn) table.insert(scheduled, {at = now + seconds, fn = fn}) end })
            finder = Finder.new({ now = function() return now end, source = source })
            client = Client.new({ finder = finder, now = function() return now end,
                send = function(message) bridge:handle(player, message); return true end })
        end
        local function deadlines()
            local due, remaining = scheduled, {}
            scheduled = remaining
            for _, item in ipairs(due) do
                if item.at <= now then item.fn() else table.insert(remaining, item) end
            end
        end
        t.it("sends no traffic before consent, even on tick", function()
            setup(); client:tick(); client:tick()
            t.eq(client.status, "local_only")
            t.isFalse(finder.readConsent); t.isFalse(finder.shareConsent)
            t.isNil(service.states[player]); t.eq(#inbox, 0); t.eq(#scheduled, 0)
        end)
        t.it("completes a consent handshake and activates read only after ack", function()
            setup()
            t.isTrue(client:setConsent(true, false))
            t.eq(client.status, "consent_active")
            t.isTrue(finder.readConsent); t.isFalse(finder.shareConsent)
            local state = service.states[player]
            t.isTrue(state.read); t.isFalse(state.share); t.eq(state.expiresAt, now + 30)
        end)
        t.it("reports owner-disabled read without enabling it locally", function()
            setup({allowRead = false})
            t.isTrue(client:setConsent(true, true))
            t.eq(client.status, "owner_disabled")
            t.isFalse(finder.readConsent); t.isTrue(finder.shareConsent)
            t.isFalse(service.states[player].read); t.isTrue(service.states[player].share)
        end)
        t.it("fails consent when the transport is unavailable and stays local", function()
            setup(); client.send = function() return false end
            t.isFalse(client:setConsent(true, true))
            t.eq(client.status, "server_unavailable")
            t.isFalse(client.desiredRead); t.isFalse(finder.readConsent)
            t.isNil(service.states[player])
        end)
        t.it("fetches the feed into the finder and ignores mismatched sequences", function()
            setup(); database[REMOTE] = remote(); client:setConsent(true, false)
            t.isTrue(client:requestFeed())
            t.eq(client.status, "feed_updated")
            t.eq(#finder.sharedEntries, 1)
            client:handle({op = "feed_result", seq = 999999999999, ok = false, error = "disabled"})
            t.eq(client.status, "feed_updated"); t.eq(#finder.sharedEntries, 1)
        end)
        t.it("joins through an issued handle and reports issued-not-arrived", function()
            setup(); database[REMOTE] = remote(); client:setConsent(true, false)
            client:requestFeed()
            local feed
            for _, m in ipairs(inbox) do if m.op == "feed_result" then feed = m end end
            local row = feed.rows[1]
            t.isTrue(client:requestJoin(row.target, row.key, "manual"))
            t.eq(client.status, "join_issued"); t.eq(calls.teleport, 1)
        end)
        t.it("rejects joins without consent, with a pending join or bad mode", function()
            setup(); database[REMOTE] = remote()
            t.isFalse(client:requestJoin("f1:1", "r1", "manual"))
            client:setConsent(true, false); client:requestFeed()
            local feed; for _, m in ipairs(inbox) do if m.op == "feed_result" then feed = m end end
            t.isFalse(client:requestJoin(feed.rows[1].target, feed.rows[1].key, "bogus"))
            client.joinPending = {seq = 1, generation = 0, at = now}
            t.isFalse(client:requestJoin(feed.rows[1].target, feed.rows[1].key, "manual"))
            client.joinPending = nil; t.eq(calls.teleport, 0)
        end)
        t.it("cancelJoin clears the pending request and notifies the server", function()
            setup(); database[REMOTE] = remote(); client:setConsent(true, false)
            client:requestFeed()
            local sent = {}
            client.send = function(message) table.insert(sent, message); return true end
            local feed; for _, m in ipairs(inbox) do if m.op == "feed_result" then feed = m end end
            t.isTrue(client:requestJoin(feed.rows[1].target, feed.rows[1].key, "manual"))
            client:cancelJoin()
            t.isNil(client.joinPending)
            t.eq(sent[2].op, "cancel_join"); t.eq(calls.teleport, 0)
            -- The server cancels its in-flight join work for this player.
            bridge:handle(player, sent[2])
            t.eq(service.states[player].joinVersion, 1)
        end)
        t.it("times out unanswered consent and revokes server-side", function()
            setup()
            local sent = {}
            client.send = function(message) table.insert(sent, message); return true end
            t.isTrue(client:setConsent(true, false))
            t.isFalse(finder.readConsent) -- never acknowledged, never enabled
            now += 8; client:tick()
            t.eq(client.status, "consent_timeout")
            t.isFalse(client.desiredRead)
            t.eq(sent[2].op, "consent"); t.isFalse(sent[2].read); t.isFalse(sent[2].share)
        end)
        t.it("times out an unanswered feed and asks the server to cancel", function()
            setup(); database[REMOTE] = remote(); client:setConsent(true, false)
            local sent = {}
            client.send = function(message) table.insert(sent, message); return true end
            t.isTrue(client:requestFeed())
            now += 10; client.lastFeedAt = now -- suppress the automatic retry so the timeout is observable
            client:tick()
            t.eq(client.status, "feed_timeout"); t.isNil(client.feedPending)
            t.eq(sent[#sent].op, "cancel_feed")
            bridge:handle(player, sent[#sent])
            t.eq(service.states[player].readVersion, 1)
        end)
        t.it("marks an unanswered join as outcome-unknown and cancels", function()
            setup(); database[REMOTE] = remote(); client:setConsent(true, false)
            client:requestFeed()
            local feed; for _, m in ipairs(inbox) do if m.op == "feed_result" then feed = m end end
            local sent = {}
            client.send = function(message) table.insert(sent, message); return true end
            t.isTrue(client:requestJoin(feed.rows[1].target, feed.rows[1].key, "manual"))
            now += 10; client.lastFeedAt = now -- suppress the automatic feed retry
            client:tick()
            t.eq(client.status, "join_timeout_outcome_unknown"); t.isNil(client.joinPending)
            t.eq(sent[#sent].op, "cancel_join")
        end)
        t.it("renews consent before the lease expires and keeps the server state", function()
            setup(); client:setConsent(false, true) -- share-only: no feed auto-refresh noise
            now += 15; client:tick()
            t.eq(client.status, "consent_active")
            t.eq(service.states[player].expiresAt, now + 30)
            t.isTrue(service.states[player].share)
        end)
        t.it("revokes on stop and the next publish removes the listing", function()
            setup(); database[REMOTE] = remote(2e9); client:setConsent(true, true)
            t.isTrue(service:publish())
            t.notNil(database[LOCAL])
            client:stop()
            t.isFalse(service.states[player].read); t.isFalse(service.states[player].share)
            local ok, why = service:publish()
            t.isTrue(ok); t.eq(why, "removed"); t.isNil(database[LOCAL])
        end)
        t.it("bridge ignores malformed and out-of-rate-limit messages safely", function()
            setup()
            bridge:handle(player, {}); bridge:handle(player, "x")
            bridge:handle(player, {op = "feed", seq = "1"})
            bridge:handle(nil, {op = "feed", seq = 1})
            t.eq(#inbox, 0); t.isNil(service.states[player])
            bridge:handle(player, {op = "unknown", seq = 1})
            t.eq(#inbox, 0)
        end)
        t.it("bridge deadline fences a stuck feed and suppresses the late reply", function()
            setup(); database[REMOTE] = remote()
            service.store.list = function() coroutine.yield("pending"); return {} end
            client:setConsent(true, false)
            local results = 0
            local worker = coroutine.create(function() client:requestFeed() end)
            t.isTrue(coroutine.resume(worker))
            deadlines() -- nothing due yet
            now += 8; deadlines() -- fire the bridge deadline: cancel + timeout reply
            t.eq(client.status, "feed_failed")
            t.isNil(client.feedPending)
            for _, m in ipairs(inbox) do if m.op == "feed_result" then results += 1 end end
            t.eq(results, 1) -- exactly one reply; the cancelled result is suppressed
            t.isTrue(coroutine.resume(worker))
            t.eq(coroutine.status(worker), "dead")
        end)
        t.it("a stopped session ignores late server messages", function()
            setup(); database[REMOTE] = remote(); client:setConsent(true, false)
            client:requestFeed(); client:stop()
            local count = #finder.sharedEntries
            client:handle({op = "feed_result", seq = 1, ok = true, rows = {}})
            client:tick()
            t.eq(#finder.sharedEntries, count); t.isFalse(client.alive)
        end)
        t.it("a smart join timeout marks the target failed (legacy parity)", function()
            -- UNKNOWN.lua:1664-1671: the 10s Smart Join timeout skips the
            -- target for the failure TTL and moves to the next candidate.
            setup(); database[REMOTE] = remote(); client:setConsent(true, false)
            client:requestFeed(); finder:setSmartJoin(true)
            local feed; for _, m in ipairs(inbox) do if m.op == "feed_result" then feed = m end end
            local sent = {}
            client.send = function(message) table.insert(sent, message); return true end
            t.isTrue(client:requestJoin(feed.rows[1].target, feed.rows[1].key, "smart"))
            now += 10; client.lastFeedAt = now -- suppress the automatic feed retry
            client:tick()
            t.eq(client.status, "join_timeout_outcome_unknown")
            t.isTrue(finder.joinTracker:isFailed(feed.rows[1].target, now))
        end)
        t.it("a manual join timeout does NOT mark the target failed", function()
            -- UNKNOWN.lua:2603: a manual-join timeout only clears the pending state.
            setup(); database[REMOTE] = remote(); client:setConsent(true, false)
            client:requestFeed()
            local feed; for _, m in ipairs(inbox) do if m.op == "feed_result" then feed = m end end
            local sent = {}
            client.send = function(message) table.insert(sent, message); return true end
            t.isTrue(client:requestJoin(feed.rows[1].target, feed.rows[1].key, "manual"))
            now += 10; client.lastFeedAt = now
            client:tick()
            t.eq(client.status, "join_timeout_outcome_unknown")
            t.isFalse(finder.joinTracker:isFailed(feed.rows[1].target, now))
        end)
        t.it("a rejected join marks the target failed for the TTL", function()
            setup(); database[REMOTE] = remote(); client:setConsent(true, false)
            client:requestFeed()
            local feed; for _, m in ipairs(inbox) do if m.op == "feed_result" then feed = m end end
            local sent = {}
            client.send = function(message) table.insert(sent, message); return true end
            t.isTrue(client:requestJoin(feed.rows[1].target, feed.rows[1].key, "manual"))
            client:handle({op = "join_result", seq = client.joinPending.seq, ok = false, error = "teleport_rejected"})
            t.eq(client.status, "join_failed")
            t.isTrue(finder.joinTracker:isFailed(feed.rows[1].target, now))
            t.isFalse(finder.joinTracker:isFailed(feed.rows[1].target, now + 181))
        end)
        t.it("a failed feed surfaces the reason on the connection status", function()
            setup(); client:setConsent(true, false)
            local sent = {}
            client.send = function(message) table.insert(sent, message); return true end
            t.isTrue(client:requestFeed())
            client:handle({op = "feed_result", seq = client.feedPending.seq, ok = false, error = "store_down"})
            t.eq(client.status, "feed_failed")
            t.eq(finder:view().feed.state, "error")
            t.eq(finder:view().feed.error, "store_down")
        end)
        t.it("stamps the join target through the noteTarget hook", function()
            setup(); database[REMOTE] = remote(); client:setConsent(true, false)
            client:requestFeed()
            local feed; for _, m in ipairs(inbox) do if m.op == "feed_result" then feed = m end end
            local noted = nil
            client.noteTarget = function(target) noted = target end
            t.isTrue(client:requestJoin(feed.rows[1].target, feed.rows[1].key, "manual"))
            t.eq(noted, feed.rows[1].target) -- hop-safe redirect detection
        end)
        t.it("an empty feed is a valid update, not an error", function()
            setup(); client:setConsent(true, false) -- directory empty: nobody sharing
            t.isTrue(client:requestFeed())
            t.eq(client.status, "feed_updated")
            t.eq(#finder.sharedEntries, 0)
            local feed = finder:view().feed
            t.eq(feed.state, "ok"); t.eq(feed.count, 0) -- connected, zero rows
            t.eq(finder:choose().action, "none") -- no candidates, no crash
        end)
        t.it("a malformed feed payload is rejected and surfaced", function()
            setup(); client:setConsent(true, false)
            local sent = {}
            client.send = function(message) table.insert(sent, message); return true end
            t.isTrue(client:requestFeed())
            client:handle({op = "feed_result", seq = client.feedPending.seq, ok = true, rows = "garbage"})
            t.eq(client.status, "feed_invalid")
            t.eq(finder:view().feed.state, "error")
            t.eq(finder:view().feed.error, "feed_invalid")
            t.eq(#finder.sharedEntries, 0) -- nothing partial was applied
        end)
    end)
end
