--!nonstrict
-- Client protocol state. No background traffic until an explicit consent.
local util = require(if script then script.Parent.Parent.core.util else "../core/util")
local ClientSession = {}
ClientSession.__index = ClientSession

function ClientSession.new(deps: any)
    assert(type(deps) == "table" and deps.finder and type(deps.now) == "function"
        and type(deps.send) == "function", "client dependencies required")
    local now = deps.now()
    local first = util.isFinite(now) and math.max(0, math.floor(now * 1000000)) or 0
    return setmetatable({ finder = deps.finder, now = deps.now, send = deps.send, alive = true,
        noteTarget = type(deps.noteTarget) == "function" and deps.noteTarget or nil,
        sequence = first, desiredRead = false, desiredShare = false, consentPending = nil,
        feedPending = nil, joinPending = nil, lastConsentAt = -math.huge, lastFeedAt = -math.huge,
        status = "local_only" }, ClientSession)
end
function ClientSession:_next()
    self.sequence += 1
    return self.sequence
end
function ClientSession:_send(message)
    local called, sent = pcall(self.send, message)
    return called and sent ~= false
end
function ClientSession:_consentMessage()
    local seq, now = self:_next(), self.now()
    self.consentPending = { seq = seq, at = now }
    self.lastConsentAt = now
    if not self:_send({ op = "consent", seq = seq, read = self.desiredRead, share = self.desiredShare }) then
        self.consentPending = nil
        return false
    end
    return true
end
function ClientSession:setConsent(read: boolean, share: boolean): boolean
    if not self.alive or type(read) ~= "boolean" or type(share) ~= "boolean" then return false end
    self.desiredRead, self.desiredShare = read, share
    -- Disable locally immediately; positive consent awaits a server acknowledgement.
    self.finder:setConsent(self.finder.readConsent and read, self.finder.shareConsent and share)
    if not read then
        if self.feedPending then self:_send({ op = "cancel_feed", seq = self:_next() }) end
        self.feedPending = nil
        self:cancelJoin()
    end
    self.status = (read or share) and "consent_pending" or "revocation_pending"
    if not self:_consentMessage() then
        self.desiredRead, self.desiredShare = false, false
        self.finder:setConsent(false, false)
        self.status = "server_unavailable"
        return false
    end
    return true
end
function ClientSession:requestFeed(): boolean
    if not self.alive or not self.desiredRead or not self.finder.readConsent or self.feedPending then return false end
    local now, seq = self.now(), self:_next()
    self.lastFeedAt = now
    self.feedPending = { seq = seq, generation = self.finder:feedGeneration(), at = now }
    self.status = "feed_pending"
    if not self:_send({ op = "feed", seq = seq }) then
        self.feedPending = nil; self.status = "server_unavailable"; return false
    end
    return true
end
function ClientSession:requestJoin(target: any, key: any, mode: string): boolean
    if not self.alive or not self.desiredRead or not self.finder.readConsent or self.joinPending
        or (mode ~= "manual" and mode ~= "smart") or (mode == "smart" and not self.finder.smartJoin)
        or type(target) ~= "string" or type(key) ~= "string" then return false end
    local seq = self:_next()
    self.joinPending = { seq = seq, generation = self.finder:feedGeneration(), at = self.now(), target = target, key = key, mode = mode }
    local minimum = mode == "smart" and self.finder.preferences.autoJoinMinValue or self.finder.preferences.serversMinValue
    self.status = "join_pending"
    if not self:_send({ op = "join", seq = seq, target = target, key = key,
        minimum = minimum, mode = mode }) then
        self.joinPending = nil; self.status = "server_unavailable"; return false
    end
    -- Let the host stamp the target (e.g. TeleportService settings) so a
    -- redirect on arrival can be recognised after the hop.
    if self.noteTarget then pcall(self.noteTarget, target) end
    return true
end
function ClientSession:cancelJoin()
    if self.joinPending then
        self.joinPending = nil
        -- Cancellation is best effort; an already-issued teleport cannot be undone.
        self:_send({ op = "cancel_join", seq = self:_next() })
    end
end
function ClientSession:handle(message: any)
    if not self.alive or type(message) ~= "table" then return end
    if message.op == "consent_result" then
        local pending = self.consentPending
        if not pending or message.seq ~= pending.seq then return end
        self.consentPending = nil
        if message.ok ~= true or type(message.read) ~= "boolean" or type(message.share) ~= "boolean" then
            self.desiredRead, self.desiredShare = false, false
            self.finder:setConsent(false, false)
            self.status = "consent_failed"
            -- A failed/ambiguous acknowledgement does not establish revocation.
            self:_send({ op = "consent", seq = self:_next(), read = false, share = false })
            return
        end
        local refused = (self.desiredRead and not message.read) or (self.desiredShare and not message.share)
        self.desiredRead = self.desiredRead and message.read
        self.desiredShare = self.desiredShare and message.share
        self.finder:setConsent(self.desiredRead, self.desiredShare)
        self.status = refused and "owner_disabled" or ((self.desiredRead or self.desiredShare) and "consent_active" or "local_only")
    elseif message.op == "feed_result" then
        local pending = self.feedPending
        if not pending or message.seq ~= pending.seq then return end
        self.feedPending = nil
        if not self.desiredRead or not self.finder.readConsent then return end
        if message.ok == true then
            local ok = self.finder:setShared(message.rows, pending.generation)
            self.status = ok and "feed_updated" or "feed_invalid"
            if not ok then self.finder:noteFeedError("feed_invalid") end
        else
            self.status = "feed_failed"
            self.finder:noteFeedError(message.error)
        end
    elseif message.op == "join_result" then
        local pending = self.joinPending
        if not pending or message.seq ~= pending.seq or pending.generation ~= self.finder:feedGeneration() then return end
        self.joinPending = nil
        if message.ok == true and message.error == "issued_not_arrived" then
            self.finder:setSmartJoin(false)
            self.status = "join_issued"
        else
            -- Legacy parity (UNKNOWN.lua:2603-2608): a failed target is skipped
            -- for the failure TTL before Smart Join considers it again.
            self.finder:noteJoinFailed(pending.target)
            self.status = "join_failed"
        end
    elseif message.op == "share_status" and self.finder.shareConsent then
        self.status = message.ok == true and "sharing_active" or "share_failed"
    end
end
function ClientSession:tick()
    if not self.alive then return end
    local now = self.now()
    if self.consentPending and now - self.consentPending.at >= 8 then
        self.consentPending = nil
        self.desiredRead, self.desiredShare = false, false
        self.finder:setConsent(false, false)
        self:cancelJoin()
        self:_send({ op = "consent", seq = self:_next(), read = false, share = false })
        self.status = "consent_timeout"
        return
    end
    if self.feedPending and now - self.feedPending.at >= 10 then
        self.feedPending = nil
        self:_send({ op = "cancel_feed", seq = self:_next() })
        self.status = "feed_timeout"
        self.finder:noteFeedError("feed_timeout")
    end
    if self.joinPending and now - self.joinPending.at >= 10 then
        local timedOut = self.joinPending
        self:cancelJoin()
        -- Legacy parity (UNKNOWN.lua:1664-1671): a Smart Join timeout marks
        -- the target failed (180s skip) and moves to the next candidate; a
        -- manual-join timeout only clears the pending state
        -- (UNKNOWN.lua:2603).
        if timedOut.mode == "smart" then
            self.finder:noteJoinFailed(timedOut.target)
        end
        self.status = "join_timeout_outcome_unknown"
    end
    if (self.desiredRead or self.desiredShare) and not self.consentPending and now - self.lastConsentAt >= 15 then
        if not self:_consentMessage() then
            self.desiredRead, self.desiredShare = false, false
            self.finder:setConsent(false, false)
            self.status = "server_unavailable"
        end
    end
    if self.finder.readConsent and self.desiredRead and not self.feedPending and now - self.lastFeedAt >= 10 then
        self:requestFeed()
    end
end
function ClientSession:stop()
    if not self.alive then return end
    local hadConsent = self.desiredRead or self.desiredShare or self.finder.readConsent or self.finder.shareConsent
    self:cancelJoin()
    if self.feedPending then self:_send({ op = "cancel_feed", seq = self:_next() }) end
    self.desiredRead, self.desiredShare = false, false
    self.finder:setConsent(false, false)
    self.feedPending, self.consentPending = nil, nil
    if hadConsent then self:_send({ op = "consent", seq = self:_next(), read = false, share = false }) end
    self.alive = false
end
return ClientSession
