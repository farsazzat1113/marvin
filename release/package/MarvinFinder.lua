--!nocheck
--!nolint
-- NOTE: this file is a GENERATED artifact (built from release/src by
-- tools/build_bundle.py). Type checking and linting are disabled here on
-- purpose: the sources are fully analyzed per-file by check.sh stage 1, and
-- this bundle is verified by compilation, the no-auth audit, and behavioral
-- equivalence tests instead (check.sh stage 11).
-- =====================================================================
-- MARVIN Finder -- standalone client bundle (single file, no dependencies)
--
-- Built by release/tools/build_bundle.py exclusively from the first-party
-- sources in release/src @ 18c8c18. The legacy deobfuscated script
-- (UNKNOWN.lua) and the analysis archives are NOT part of this build.
--
-- What this script does:
--   * Scans instances the EXPERIENCE OWNER tagged "MarvinObservable" (with
--     Marvin* attributes) and shows them in a local panel (F to toggle).
--   * If the place also has the first-party MARVIN server install, it uses
--     its RemoteEvent feed and server-mediated Smart Join.
--   * Without that install it runs fully local-only: no feed, no joins.
--   * In a place whose owner never tagged anything it shows an empty panel.
--     It cannot read other games' data -- nothing is tagged there.
--
-- What this script never does:
--   * No HTTP requests, no loadstring, no external code, no key system,
--     no credentials, no telemetry. Consent defaults off and is never
--     persisted. (Verified by tools/audit_noauth.py and tests/bundle.spec.)
-- =====================================================================
local __M = {}
local __C = {}
local function __require(id)
    local cached = __C[id]
    if cached ~= nil then return cached end
    local factory = __M[id]
    assert(factory, "MarvinFinder bundle: missing module " .. tostring(id))
    local result = factory()
    assert(result ~= nil, "MarvinFinder bundle: module returned no value: " .. tostring(id))
    __C[id] = result
    return result
end

__M["Marvin.product.Finder"] = function()
--!nonstrict
-- Engine-agnostic controller. Roblox input, UI, clock and communication live
-- in adapters; this module owns only session state and validated observations.
local parent = if script then script.Parent.Parent else nil
local config = __require("Marvin.core.config")
local parse = __require("Marvin.core.parse")
local stats = __require("Marvin.core.stats")
local scoring = __require("Marvin.core.scoring")
local validate = __require("Marvin.core.validate")
local lifecycle = __require("Marvin.core.lifecycle")
local smartjoin = __require("Marvin.core.smartjoin")
local Ring = __require("Marvin.core.ringbuffer")
local log = __require("Marvin.core.log")
local Scanner = __require("Marvin.product.Scanner")
local Selection = __require("Marvin.product.Selection")

local Finder = {}
Finder.__index = Finder

function Finder.new(deps: any)
    assert(type(deps) == "table" and type(deps.now) == "function" and type(deps.source) == "function",
        "Finder requires a clock and an owner-authorized source")
    local self = setmetatable({
        now = deps.now, source = deps.source, alive = true, generation = 0,
        preferences = config.validate(nil).config,
        readConsent = false, shareConsent = false, smartJoin = false,
        scope = "local", query = "", localEntries = {}, sharedEntries = {},
        quality = validate.accuracyReport({ scanned = 0, usable = 0 }),
        summary = stats.summary({}), history = Ring.new(60), events = Ring.new(100),
        status = "ready", truncated = false,
        -- Own server handle (the client's game.JobId): never a join target.
        currentTarget = type(deps.currentTarget) == "string" and deps.currentTarget or nil,
        -- Legacy sighting lifecycle (deadlines, tombstones, rank-one quarantine)
        -- and Smart Join failure tracking (180s skip after a failed teleport).
        lifecycle = lifecycle.new({ now = deps.now }),
        joinTracker = smartjoin.newTracker(smartjoin.FAIL_TTL),
        feedOkAt = nil, feedError = nil, feedCount = 0,
    }, Finder)
    self.logger = log.new({ now = deps.now, sink = function(line, level, fields)
        self.events:push({ code = line, level = level, fields = fields })
    end })
    return self
end

function Finder:refresh(): (boolean, string?)
    if not self.alive then return false, "stopped" end
    local ok, records = pcall(self.source)
    if not ok or type(records) ~= "table" then
        self.localEntries = {}
        self.quality = validate.accuracyReport({ scanned = 0, usable = 0 })
        self.summary = stats.summary({})
        self.status = "scan_failed"
        self.logger:warn("scan_failed")
        return false, "source_unavailable"
    end
    local now = self.now()
    local scan = Scanner.scan(records, now)
    if not scan.ok then
        self.status = "scan_failed"
        self.logger:warn("scan_failed")
        return false, "source_unavailable"
    end
    self.localEntries = scan.entries
    self.quality = scan.quality
    self.summary = scan.summary
    self.truncated = scan.truncated
    self.status = scan.truncated and "scan_truncated" or "ready"
    if scan.summary.count > 0 then self.history:push({ t = now, v = scan.summary.max }) end
    self.logger:info("scan_complete", { count = scan.scanned, rejected = scan.rejected, duplicates = scan.duplicates })
    return true, nil
end

function Finder:setConsent(read: boolean, share: boolean)
    if not self.alive then return end
    local nextRead = read == true
    local nextShare = share == true
    if self.readConsent ~= nextRead then self.generation += 1 end
    self.readConsent, self.shareConsent = nextRead, nextShare
    if not nextRead then
        self.sharedEntries = {}
        self.smartJoin = false
        self.scope = "local"
        self.feedOkAt, self.feedError, self.feedCount = nil, nil, 0
    end
end

function Finder:feedGeneration(): number return self.generation end

-- Each shared row contains an opaque handle and age supplied by the trusted
-- server adapter. Reject late, stale, oversized and malformed results.
function Finder:setShared(rows: any, generation: number): (boolean, string?)
    if not self.alive or not self.readConsent or generation ~= self.generation then return false, "cancelled" end
    if type(rows) ~= "table" or #rows > 200 then return false, "invalid_feed" end
    local now, candidates = self.now(), {}
    for _, row in ipairs(rows) do
        if type(row) == "table" then
            local age = tonumber(row.ageSeconds)
            if age and age == age and age >= 0 and age <= Selection.MAX_AGE then
                local copy = table.clone(row)
                copy.source = "shared"
                copy.seenAt = now - age
                table.insert(candidates, copy)
            end
        end
    end
    local checked = validate.normaliseAll(candidates)
    self.sharedEntries = checked.entries
    self.feedOkAt = now
    self.feedError = nil
    self.feedCount = #checked.entries
    self.logger:info("feed_received", { count = #checked.entries, rejected = checked.rejected })
    return true, nil
end

-- Feed failure bookkeeping for the connection status line. The session layer
-- reports the last failure reason; a later successful setShared clears it.
function Finder:noteFeedError(reason: any)
    if not self.alive then return end
    self.feedError = validate.shortText(tostring(reason or "feed_failed"), "feed_failed")
end

-- Smart Join failure tracking (legacy failedJobIds, UNKNOWN.lua:1406-1411):
-- a failed target is skipped for the tracker TTL.
function Finder:noteJoinFailed(target: any)
    if not self.alive then return end
    self.joinTracker:markFailed(target, self.now())
end

function Finder:setThreshold(field: string, text: any): (boolean, string?)
    if not self.alive then return false, "stopped" end
    if field ~= "serversMinValue" and field ~= "autoJoinMinValue" then return false, "invalid_field" end
    local value, reason = parse.parseBounded(text, 1e9, 50e9)
    if value == nil then return false, reason end
    self.preferences[field] = value
    return true, nil
end
function Finder:setRank(rank: number): boolean
    if not self.alive or type(rank) ~= "number" or rank ~= math.floor(rank) or rank < 0 or rank > 10 then return false end
    self.preferences.minRank = rank
    return true
end
function Finder:setQuery(query: any)
    if not self.alive then return end
    self.query = type(query) == "string" and string.lower(string.sub(query, 1, 80)) or ""
end
function Finder:setScope(scope: string): boolean
    if not self.alive then return false end
    if scope == "local" then self.scope = scope; return true end
    if scope == "all" and self.readConsent then self.scope = scope; return true end
    return false
end
function Finder:setSmartJoin(enabled: boolean): boolean
    if not self.alive or (enabled and not self.readConsent) then return false end
    self.smartJoin = enabled == true
    return true
end
function Finder:import(raw: any): any
    local result = config.validate(raw)
    if self.alive then self.preferences = result.config end
    -- Import never changes consent, smart join, execution or scope.
    return result
end
function Finder:export(): any return config.encode(self.preferences) end

function Finder:view(): any
    local now = self.now()
    local all = {}
    for _, entry in ipairs(self.localEntries) do table.insert(all, entry) end
    if self.scope == "all" and self.readConsent then
        for _, entry in ipairs(self.sharedEntries) do
            if entry.seenAt and now - entry.seenAt <= Selection.MAX_AGE and now - entry.seenAt >= -2 then
                table.insert(all, entry)
            end
        end
    end
    local shown = {}
    for _, entry in ipairs(all) do
        local matchesText = self.query == "" or string.find(string.lower(entry.name), self.query, 1, true) ~= nil
            or (entry.mutation and string.find(string.lower(entry.mutation), self.query, 1, true) ~= nil)
        local matchesRate = entry.rate == nil or entry.rate >= self.preferences.serversMinValue
        local matchesRank = entry.rarityTier == nil or entry.rarityTier >= self.preferences.minRank
        if matchesText and matchesRate and matchesRank then
            local copy = table.clone(entry)
            copy.ageSeconds = copy.seenAt and math.max(0, now - copy.seenAt) or nil
            table.insert(shown, copy)
        end
    end
    -- Legacy parity (UNKNOWN.lua:1314-1332, 3344-3353): shared rows pass the
    -- sighting lifecycle (deadline retirement) and the rank-one report stays
    -- hidden for a five-second quarantine after its first sighting. The
    -- quarantine applies to shared reports only: local rows are the owner's
    -- own live scan and need no anti-flicker gate.
    local ranked = scoring.rank(shown)
    local rows = {}
    for priorityRank, row in ipairs(ranked) do
        local entry = row.entry
        if entry.source ~= "shared"
            or (self.lifecycle:allowed(entry) and self.lifecycle:visible(entry, priorityRank)) then
            entry.displayRank = #rows + 1
            table.insert(rows, row)
        end
    end
    local history = self.history:toArray()
    -- Connection status for the UI: off / connecting / ok / error.
    local feedState = "off"
    if self.readConsent then
        if self.feedError then
            feedState = "error"
        elseif self.feedOkAt then
            feedState = "ok"
        else
            feedState = "connecting"
        end
    end
    return {
        rows = rows, status = self.status, truncated = self.truncated,
        quality = self.quality, summary = self.summary, trend = stats.trend(history),
        historyCount = #history, scope = self.scope, readConsent = self.readConsent,
        shareConsent = self.shareConsent, smartJoin = self.smartJoin,
        feed = {
            state = feedState,
            ageSeconds = self.feedOkAt and math.max(0, now - self.feedOkAt) or nil,
            count = self.feedCount,
            error = self.feedError,
        },
    }
end
function Finder:choose(): any
    if not self.alive or not self.readConsent then return { action = "none", reason = "feed_disabled" } end
    local tracker = self.joinTracker
    -- Legacy parity (UNKNOWN.lua:1553-1567): Smart Join candidates pass the
    -- same sighting-lifecycle gate as the rendered list (deadline retirement),
    -- re-checked again at join time (UNKNOWN.lua:2567).
    local allowed = {}
    for _, entry in ipairs(self.sharedEntries) do
        if self.lifecycle:allowed(entry) then table.insert(allowed, entry) end
    end
    return Selection.choose(self.localEntries, allowed, self.preferences.autoJoinMinValue, self.now(), {
        currentTarget = self.currentTarget,
        isFailed = function(target, now) return tracker:isFailed(target, now) end,
    })
end
function Finder:stop()
    if not self.alive then return end
    self.alive = false
    self.generation += 1
    self.readConsent, self.shareConsent, self.smartJoin = false, false, false
    table.clear(self.localEntries); table.clear(self.sharedEntries)
    self.events:clear(); self.history:clear()
end
return Finder

end
__M["Marvin.product.ClientSession"] = function()
--!nonstrict
-- Client protocol state. No background traffic until an explicit consent.
local util = __require("Marvin.core.util")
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

end
__M["Marvin.adapters.FieldSource"] = function()
--!nonstrict
-- Only objects intentionally tagged by the experience owner and already
-- replicated to the caller are considered. No game-private modules are read.
local FieldSource = {}
FieldSource.TAG = "MarvinObservable"
FieldSource.LIMIT = 500

function FieldSource.collect(collection: any, world: any): { any }
    local ok, tagged = pcall(function() return collection:GetTagged(FieldSource.TAG) end)
    if not ok or type(tagged) ~= "table" or world == nil then error("scan_source_unavailable", 0) end
    local records = {}
    for index, object in ipairs(tagged) do
        if index > FieldSource.LIMIT + 1 then break end
        local success, result = pcall(function()
            if not object:IsDescendantOf(world) then return false end
            return {
                id = object:GetAttribute("MarvinId"),
                name = object:GetAttribute("MarvinName") or object.Name,
                displayedRate = object:GetAttribute("MarvinDisplayedRate"),
                baseRate = object:GetAttribute("MarvinBaseRate"),
                mutationMultiplier = object:GetAttribute("MarvinMultiplier"),
                mutation = object:GetAttribute("MarvinMutation"),
                rarityTier = object:GetAttribute("MarvinRarity"),
            }
        end)
        table.insert(records, success and result or false)
    end
    return records
end
return FieldSource

end
__M["Marvin.adapters.Roblox.ClientPrefs"] = function()
--!nonstrict
-- Client-side Smart Join persistence over documented TeleportService
-- settings (GetTeleportSetting/SetTeleportSetting). These survive a server
-- hop for the same player and place, which is exactly what Smart Join needs:
-- the minimum value is restored after a hop, and a target Roblox redirected
-- away from is recognised once and skipped for the failure TTL.
--
-- Consent is deliberately NOT persisted: joining the public feed always
-- starts off and is re-acknowledged every session.
--
-- Every call is pcall-guarded: Studio play-tests and some platforms can
-- refuse these APIs, and the finder must work without them.
local TeleportService = game:GetService("TeleportService")

local ClientPrefs = {}

ClientPrefs.KEY_ENABLED = "MarvinSmartJoinEnabledV1"
ClientPrefs.KEY_MIN_VALUE = "MarvinSmartJoinMinValueV1"
ClientPrefs.KEY_LAST_TARGET = "MarvinLastTargetJobIdV1"
ClientPrefs.REDIRECT_WINDOW = 300 -- seconds a last-target note stays valid

function ClientPrefs.load(): any
    local out = {}
    pcall(function()
        local enabled = TeleportService:GetTeleportSetting(ClientPrefs.KEY_ENABLED)
        if type(enabled) == "boolean" then out.smartJoin = enabled end
    end)
    pcall(function()
        local minimum = TeleportService:GetTeleportSetting(ClientPrefs.KEY_MIN_VALUE)
        if type(minimum) == "number" and minimum >= 1e9 and minimum <= 50e9 then
            out.smartJoinMinValue = minimum
        end
    end)
    return out
end

function ClientPrefs.saveSmartJoin(enabled: any, minValue: any)
    pcall(function()
        TeleportService:SetTeleportSetting(ClientPrefs.KEY_ENABLED, enabled == true)
    end)
    if type(minValue) == "number" and minValue >= 1e9 and minValue <= 50e9 then
        pcall(function()
            TeleportService:SetTeleportSetting(ClientPrefs.KEY_MIN_VALUE, minValue)
        end)
    end
end

-- Remember the join target so a redirect is detected on the other side.
-- Stamped with os.time so a stale note expires instead of lying later.
function ClientPrefs.noteTarget(jobId: any)
    if type(jobId) ~= "string" or #jobId == 0 then return end
    pcall(function()
        TeleportService:SetTeleportSetting(ClientPrefs.KEY_LAST_TARGET,
            { jobId = jobId, at = os.time() })
    end)
end

-- If the previous session teleported toward a server that is not this one,
-- Roblox redirected us (full or shutdown). Returns that jobId once.
function ClientPrefs.consumeRedirect(currentJobId: any): string?
    local found = nil
    pcall(function()
        local saved = TeleportService:GetTeleportSetting(ClientPrefs.KEY_LAST_TARGET)
        if type(saved) == "table" and type(saved.jobId) == "string" and saved.jobId ~= ""
            and saved.jobId ~= currentJobId
            and type(saved.at) == "number" and os.time() - saved.at <= ClientPrefs.REDIRECT_WINDOW then
            found = saved.jobId
        end
        TeleportService:SetTeleportSetting(ClientPrefs.KEY_LAST_TARGET, "")
    end)
    return found
end

return ClientPrefs

end
__M["Marvin.ui.FinderPanel"] = function()
--!nonstrict
-- Plain-Instance UI for the first-party finder. The panel owns no state: it
-- renders Finder/ClientSession values and calls their methods. Consent is
-- independent per capability, off by default, never persisted, and every row
-- labels its provenance and age. Teleports are always "issued, not arrived".
local parse = __require("Marvin.core.parse")
local present = __require("Marvin.core.present")
local FinderPanel = {}

FinderPanel.__index = FinderPanel

-- Canonical rarity menu lives in core.present (legacy parity, UNKNOWN.lua:1626).
local RARITY_ORDER = present.RARITY_ORDER
local RARITY_NAMES = present.RARITY_NAMES
local MAX_ROWS = 50

-- Band colors for present.weightBand (legacy weightPresentation colors,
-- UNKNOWN.lua:3002-3019: red/yellow/green, neutral grey).
local BAND_COLORS = {
    low = Color3.fromRGB(245, 85, 85),
    mid = Color3.fromRGB(255, 210, 75),
    high = Color3.fromRGB(100, 240, 140),
    neutral = Color3.fromRGB(220, 224, 235),
    none = Color3.fromRGB(220, 224, 235),
}

local STATUS_TEXT = {
    local_only = "Local scan only - feed and sharing are off.",
    consent_pending = "Requesting consent...",
    revocation_pending = "Revoking consent...",
    consent_active = "Consent active (30s lease, renewed while enabled).",
    consent_timeout = "Consent request timed out - staying local.",
    consent_failed = "Consent was not acknowledged - staying local.",
    owner_disabled = "The experience owner disabled that capability.",
    server_unavailable = "Sharing service unavailable - local scan only.",
    feed_pending = "Fetching public feed...",
    feed_updated = "Public feed updated.",
    feed_failed = "Feed request failed.",
    feed_timeout = "Feed request timed out.",
    feed_invalid = "Feed data failed validation and was discarded.",
    join_pending = "Requesting teleport...",
    join_issued = "Teleport requested - arrival is not guaranteed.",
    join_failed = "Teleport rejected or the target changed.",
    join_timeout_outcome_unknown = "Join timed out - outcome unknown.",
    sharing_active = "Sharing this server's tagged eggs publicly.",
    share_failed = "Publish failed; it will retry or expire.",
}

-- Display formatting: values may be unknown, never invented. Rate text comes
-- from core.present (legacy money() layout), thresholds from core.parse.
local function formatRate(rate: any): string
    return present.rateText(rate)
end
local function provenanceTag(p: any): string
    if p == "display" then return "displayed" end
    if p == "estimate" then return "estimated" end
    if p == "owner" then return "owner" end
    return "unknown"
end

local function button(parent: any, text: string): any
    local b = Instance.new("TextButton")
    b.Text = text
    b.TextColor3 = Color3.fromRGB(230, 230, 235)
    b.BackgroundColor3 = Color3.fromRGB(58, 58, 70)
    b.BorderSizePixel = 0
    b.TextSize = 13
    b.Font = Enum.Font.Gotham
    b.AutoButtonColor = true
    b.Parent = parent
    return b
end
local function label(parent: any, text: string, size: number?): any
    local l = Instance.new("TextLabel")
    l.Text = text
    l.TextColor3 = Color3.fromRGB(220, 220, 228)
    l.BackgroundTransparency = 1
    l.TextSize = size or 13
    l.Font = Enum.Font.Gotham
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextWrapped = true
    l.Parent = parent
    return l
end

function FinderPanel.new(player: any, finder: any, session: any)
    local self = setmetatable({ finder = finder, session = session, rows = {} }, FinderPanel)

    local gui = Instance.new("ScreenGui")
    gui.Name = "MarvinFinder"
    gui.ResetOnSpawn = false
    self.gui = gui

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 460, 0, 430)
    frame.Position = UDim2.new(0, 20, 0, 60)
    frame.BackgroundColor3 = Color3.fromRGB(26, 26, 34)
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Draggable = true
    frame.Parent = gui
    self.frame = frame

    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 8); pad.PaddingLeft = UDim.new(0, 8)
    pad.PaddingRight = UDim.new(0, 8); pad.PaddingBottom = UDim.new(0, 8)
    pad.Parent = frame
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 6)
    layout.FillDirection = Enum.FillDirection.Vertical
    layout.Parent = frame

    local titleBar = Instance.new("Frame")
    titleBar.BackgroundTransparency = 1
    titleBar.Size = UDim2.new(1, 0, 0, 20)
    titleBar.Parent = frame
    local titleLayout = Instance.new("UIListLayout")
    titleLayout.FillDirection = Enum.FillDirection.Horizontal
    titleLayout.Parent = titleBar
    local title = label(titleBar, "MARVIN - first-party egg finder", 15)
    title.Size = UDim2.new(1, -30, 1, 0)
    local closeButton = button(titleBar, "X")
    closeButton.Size = UDim2.new(0, 26, 1, 0)
    closeButton.BackgroundColor3 = Color3.fromRGB(96, 40, 46)
    closeButton.MouseButton1Click:Connect(function()
        frame.Visible = false -- reopen with the F hotkey
    end)
    self.status = label(frame, "", 12)
    self.status.Size = UDim2.new(1, 0, 0, 30)
    self.quality = label(frame, "", 11)
    self.quality.Size = UDim2.new(1, 0, 0, 16)
    -- Connection status for the public feed: off / connecting / ok / error.
    self.feedLine = label(frame, "", 11)
    self.feedLine.Size = UDim2.new(1, 0, 0, 16)

    local consents = Instance.new("Frame")
    consents.BackgroundTransparency = 1
    consents.Size = UDim2.new(1, 0, 0, 28)
    consents.Parent = frame
    local cl = Instance.new("UIListLayout")
    cl.FillDirection = Enum.FillDirection.Horizontal
    cl.Padding = UDim.new(0, 6)
    cl.Parent = consents
    self.readButton = button(consents, "")
    self.readButton.Size = UDim2.new(0.5, -3, 1, 0)
    self.shareButton = button(consents, "")
    self.shareButton.Size = UDim2.new(0.5, -3, 1, 0)
    self.readButton.MouseButton1Click:Connect(function()
        session:setConsent(not session.desiredRead, session.desiredShare)
        self:renderStatus()
    end)
    self.shareButton.MouseButton1Click:Connect(function()
        session:setConsent(session.desiredRead, not session.desiredShare)
        self:renderStatus()
    end)

    local toggles = Instance.new("Frame")
    toggles.BackgroundTransparency = 1
    toggles.Size = UDim2.new(1, 0, 0, 28)
    toggles.Parent = frame
    local tl = Instance.new("UIListLayout")
    tl.FillDirection = Enum.FillDirection.Horizontal
    tl.Padding = UDim.new(0, 6)
    tl.Parent = toggles
    self.smartButton = button(toggles, "")
    self.smartButton.Size = UDim2.new(0.34, -4, 1, 0)
    self.scopeButton = button(toggles, "")
    self.scopeButton.Size = UDim2.new(0.33, -4, 1, 0)
    self.rarityButton = button(toggles, "")
    self.rarityButton.Size = UDim2.new(0.33, -4, 1, 0)
    self.smartButton.MouseButton1Click:Connect(function()
        if not finder:setSmartJoin(not finder.smartJoin) then
            self.flash = "Smart Join needs feed consent first."
        end
        self:renderStatus()
    end)
    self.scopeButton.MouseButton1Click:Connect(function()
        finder:setScope(finder.scope == "local" and "all" or "local")
        self:render()
    end)
    self.rarityButton.MouseButton1Click:Connect(function()
        local current, nextIndex = finder.preferences.minRank, 1
        for i, rank in ipairs(RARITY_ORDER) do
            if rank == current then nextIndex = i % #RARITY_ORDER + 1 end
        end
        finder:setRank(RARITY_ORDER[nextIndex])
        self:render()
    end)

    local filters = Instance.new("Frame")
    filters.BackgroundTransparency = 1
    filters.Size = UDim2.new(1, 0, 0, 28)
    filters.Parent = frame
    local fl = Instance.new("UIListLayout")
    fl.FillDirection = Enum.FillDirection.Horizontal
    fl.Padding = UDim.new(0, 6)
    fl.Parent = filters
    local function box(placeholder: string, width: number): any
        local b = Instance.new("TextBox")
        b.PlaceholderText = placeholder
        b.Text = ""
        b.TextColor3 = Color3.fromRGB(230, 230, 235)
        b.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
        b.BorderSizePixel = 0
        b.TextSize = 13
        b.Font = Enum.Font.Gotham
        b.ClearTextOnFocus = false
        b.Size = UDim2.new(width, -4, 1, 0)
        b.Parent = filters
        return b
    end
    self.searchBox = box("search name/mutation", 0.4)
    self.serverMinBox = box("feed min B/s", 0.3)
    self.smartMinBox = box("smart join min B/s", 0.3)
    self.searchBox.FocusLost:Connect(function()
        finder:setQuery(self.searchBox.Text)
        self:render()
    end)
    self.serverMinBox.FocusLost:Connect(function()
        local ok = finder:setThreshold("serversMinValue", self.serverMinBox.Text)
        if not ok then self.flash = "Feed minimum must be 1B-50B." end
        self:render()
    end)
    self.smartMinBox.FocusLost:Connect(function()
        local ok = finder:setThreshold("autoJoinMinValue", self.smartMinBox.Text)
        if not ok then self.flash = "Smart join minimum must be 1B-50B." end
        self:render()
    end)

    self.refreshButton = button(frame, "Refresh local scan")
    self.refreshButton.Size = UDim2.new(1, 0, 0, 26)
    self.refreshButton.MouseButton1Click:Connect(function()
        finder:refresh()
        self:render()
    end)

    local list = Instance.new("ScrollingFrame")
    list.Size = UDim2.new(1, 0, 1, -218)
    list.CanvasSize = UDim2.new(0, 0, 0, 0)
    list.AutomaticCanvasSize = Enum.AutomaticSize.Y
    list.ScrollBarThickness = 6
    list.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
    list.BorderSizePixel = 0
    list.Parent = frame
    local ll = Instance.new("UIListLayout")
    ll.Padding = UDim.new(0, 4)
    ll.Parent = list
    self.list = list

    gui.Parent = player:WaitForChild("PlayerGui")
    self:render()
    return self
end

function FinderPanel:_maybeSmartJoin()
    -- Mirrors legacy Smart Join, gated on consent and revalidated server-side.
    if not self.finder.smartJoin or self.session.joinPending then return end
    local choice = self.finder:choose()
    if choice.action == "join" then
        self.session:requestJoin(choice.target, choice.entry.key, "smart")
    elseif choice.action == "stay" then
        -- Legacy: "top egg is already in this server!" (UNKNOWN.lua:2507)
        self.flash = "Smart Join: the best egg is already in this server."
    elseif choice.reason == "no_eligible_candidate" then
        -- Legacy standby/sniper mode (UNKNOWN.lua:2564-2568): keep listening.
        self.flash = "Smart Join: listening for a server at or above "
            .. parse.formatCompact(self.finder.preferences.autoJoinMinValue) .. "/s..."
    end
end

function FinderPanel:renderStatus()
    local session = self.session
    local text = self.flash or STATUS_TEXT[session.status] or tostring(session.status)
    self.flash = nil
    self.status.Text = text
    local view = self.finder:view()
    -- Trend comes from the local scan history ring (rising/falling/flat).
    local trendArrow = ({ rising = "↑", falling = "↓" })[view.trend] or "→"
    self.quality.Text = string.format("rows %d | coverage %.1f%% (%s) | trend %s | scope %s",
        view.summary.count, view.quality.coverage, view.quality.grade, trendArrow, view.scope)
    -- Connection status (legacy reportStatus/queryStatus line): the feed is
    -- off, connecting, healthy with a freshness age, or in its last error.
    local feed = view.feed
    if feed.state == "off" then
        self.feedLine.Text = "feed: off (consent required)"
    elseif feed.state == "connecting" then
        self.feedLine.Text = "feed: connecting..."
    elseif feed.state == "error" then
        self.feedLine.Text = "feed: error - " .. tostring(feed.error or "unknown")
    else
        self.feedLine.Text = string.format("feed: ok, %ds ago (%d entries)", feed.ageSeconds or 0, feed.count)
    end
    local readOn = self.finder.readConsent
    local shareOn = self.finder.shareConsent
    self.readButton.Text = "View public feed: " .. (readOn and "ON" or "OFF")
    self.shareButton.Text = "Share this server: " .. (shareOn and "ON" or "OFF")
    self.smartButton.Text = "Smart Join: " .. (self.finder.smartJoin and "ON" or "OFF")
    self.scopeButton.Text = "Scope: " .. (view.scope == "all" and "Local+Feed" or "Local")
    local rank = self.finder.preferences.minRank
    self.rarityButton.Text = "Rarity: " .. (RARITY_NAMES[rank] or tostring(rank))
end

function FinderPanel:render()
    if not self.gui.Parent then return end
    local finder = self.finder
    local session = self.session
    self:renderStatus()
    self.serverMinBox.Text = parse.formatCompact(finder.preferences.serversMinValue)
    self.smartMinBox.Text = parse.formatCompact(finder.preferences.autoJoinMinValue)
    for _, child in ipairs(self.list:GetChildren()) do
        if not child:IsA("UIListLayout") then child:Destroy() end
    end
    local view = finder:view()
    local shown = 0
    for _, row in ipairs(view.rows) do
        if shown >= MAX_ROWS then break end
        shown += 1
        local entry = row.entry
        local line = Instance.new("Frame")
        line.Size = UDim2.new(1, -8, 0, 40)
        line.BackgroundColor3 = entry.source == "shared"
            and Color3.fromRGB(38, 44, 60) or Color3.fromRGB(42, 42, 52)
        line.BorderSizePixel = 0
        line.Parent = self.list
        local text = label(line, "", 12)
        text.Size = UDim2.new(1, -70, 1, 0)
        text.Position = UDim2.new(0, 6, 0, 0)
        local age = entry.ageSeconds and string.format("%ds ago", math.floor(entry.ageSeconds)) or "age unknown"
        -- Mutation display names are canonicalised by core.present (legacy
        -- mutationNames: golden/silver/rainbow first, "Unknown" honoured).
        local names = present.mutationNames(entry)
        local mut = #names > 0 and (" | " .. table.concat(names, ", ")) or ""
        local rarity = entry.rarityTier and RARITY_NAMES[entry.rarityTier]
        local weightText, band = present.weightBand({ scale = entry.mutationMultiplier })
        local chip = weightText ~= "—" and (" " .. weightText) or ""
        text.Text = string.format("%s - %s (%s, %s)%s%s%s", entry.name, formatRate(entry.rate),
            provenanceTag(entry.provenance), age, mut, rarity and (" | " .. rarity) or "", chip)
        text.TextColor3 = BAND_COLORS[band] or BAND_COLORS.neutral
        -- Join presentation mirrors legacy joinPresentation: HERE for local
        -- rows, JOINING for the in-flight target, JOIN otherwise. The release
        -- never lists full/taken servers (the server adapter filters them).
        local stateLabel, stateEnabled = present.joinState(entry, {
            myServer = view.scope == "local",
            joining = session.joinPending ~= nil,
            joiningKey = session.joinPending and session.joinPending.key or nil,
        })
        if entry.source == "shared" and entry.target and finder.readConsent then
            local join = button(line, stateLabel == "JOIN" and "Join" or stateLabel == "JOINING" and "Joining..." or stateLabel)
            join.Size = UDim2.new(0, 56, 0, 28)
            join.Position = UDim2.new(1, -62, 0, 6)
            -- Legacy joinPresentation colors (UNKNOWN.lua:2542-2544): taken
            -- red, full red, here grey, otherwise green.
            join.BackgroundColor3 = stateLabel == "TAKEN" and Color3.fromRGB(235, 55, 65)
                or (stateLabel == "FULL") and Color3.fromRGB(255, 75, 85)
                or (stateLabel == "HERE") and Color3.fromRGB(86, 90, 100)
                or Color3.fromRGB(40, 160, 85)
            join.Active = stateEnabled
            join.AutoButtonColor = stateEnabled
            if stateEnabled then
                join.MouseButton1Click:Connect(function()
                    self.session:requestJoin(entry.target, entry.key, "manual")
                    self:renderStatus()
                end)
            end
        elseif entry.source ~= "shared" then
            local here = button(line, "Here")
            here.Size = UDim2.new(0, 56, 0, 28)
            here.Position = UDim2.new(1, -62, 0, 6)
            here.Active = false
            here.AutoButtonColor = false
            here.BackgroundColor3 = Color3.fromRGB(86, 90, 100) -- legacy HERE grey
        end
    end
    if shown == 0 then
        -- Loading, error and empty states, in priority order.
        local emptyText = "No eggs match the current filters."
        if session.feedPending then
            emptyText = "Loading public feed..."
        elseif view.scope == "all" and view.readConsent then
            if view.feed.state == "error" then
                emptyText = "Public feed unavailable (" .. tostring(view.feed.error) .. ")."
            elseif view.feed.state == "connecting" then
                emptyText = "Connecting to the public feed..."
            elseif view.feed.state == "ok" then
                emptyText = "No servers report eggs above your filters right now."
            end
        elseif view.status == "scan_failed" then
            emptyText = "Local scan failed - fix the egg tags and press Refresh."
        end
        local empty = label(self.list, emptyText, 12)
        empty.Size = UDim2.new(1, -8, 0, 24)
    end
    self:_maybeSmartJoin()
end

-- Legacy parity (UNKNOWN.lua:2894): F toggles the panel; ignored while a
-- text box has focus; disconnected when the GUI is destroyed.
function FinderPanel:bindHotkey(userInputService: any, keyCode: any)
    local connection = userInputService.InputBegan:Connect(function(input, processed)
        if processed or userInputService:GetFocusedTextBox() then return end
        if input.KeyCode == keyCode then
            self.frame.Visible = not self.frame.Visible
        end
    end)
    self.gui.Destroying:Connect(function() connection:Disconnect() end)
end

return FinderPanel

end
__M["Marvin.core.config"] = function()
--!nonstrict
-- Versioned, session-only preferences. Consent is deliberately not a preference.
-- Derived from the development foundation at 3a478333; the original is kept
-- under reference/foundation for its unchanged baseline tests.
local util = __require("Marvin.core.util")

local config = {}
config.SCHEMA_VERSION = 2
config.DEFAULTS = {
    schemaVersion = 2,
    autoExecute = false, -- retired, cannot be enabled
    autoJoin = false, -- session action only; never restored from a profile
    myServer = true,
    minRank = 0,
    rarityMenu = "mythic-up-v1",
    serversMinValue = 1e9,
    autoJoinMinValue = 1e9,
    sizeFactor = 1,
    sizePercent = 100,
    panel = { 0.5, 0, 0.5, 0 },
    icon = { 0.02, 0, 0.1, 0 },
    highContrast = false,
    reduceMotion = true,
}

local function warning(warnings, field, code)
    -- Never include untrusted values; profiles can contain unexpected secrets.
    table.insert(warnings, { field = field, code = code })
end

local function coordinates(value, field, warnings)
    if type(value) ~= "table" or #value ~= 4 then
        warning(warnings, field, "shape")
        return nil
    end
    local out = {}
    for i = 1, 4 do
        local n = util.tonumberSafe(value[i])
        if n == nil then
            warning(warnings, field, "type")
            return nil
        end
        -- UDim scale and pixel offset have different units.
        local lower, upper = -2, 3
        if i % 2 == 0 then lower, upper = -5000, 5000 end
        out[i] = util.clamp(n, lower, upper)
        if out[i] ~= n then warning(warnings, field, "range") end
    end
    return out
end

function config.validate(raw: any): any
    local out = util.deepCopy(config.DEFAULTS)
    local warnings = {}
    if type(raw) ~= "table" then
        if raw ~= nil then warning(warnings, "root", "type") end
        return { config = out, warnings = warnings }
    end
    local version = raw.schemaVersion
    if version ~= nil then
        version = util.tonumberSafe(version)
        if version == nil or version < 1 or version > config.SCHEMA_VERSION then
            warning(warnings, "schemaVersion", "unsupported")
            return { config = out, warnings = warnings }
        end
    end
    local function bool(field)
        if raw[field] == nil then return end
        if type(raw[field]) == "boolean" then
            out[field] = raw[field]
        else
            warning(warnings, field, "type")
        end
    end
    local function number(field, lo, hi, integer)
        if raw[field] == nil then return end
        local value = util.tonumberSafe(raw[field])
        if value == nil then
            warning(warnings, field, "type")
            return
        end
        local checked = util.clamp(value, lo, hi)
        if integer then checked = math.floor(checked) end
        if checked ~= value then warning(warnings, field, "range") end
        out[field] = checked
    end
    bool("myServer")
    bool("highContrast")
    bool("reduceMotion")
    number("minRank", 0, 10, true)
    number("serversMinValue", 1e9, 50e9, false)
    number("autoJoinMinValue", 1e9, 50e9, false)
    number("sizeFactor", 0.75, 1.25, false)
    number("sizePercent", 75, 125, false)
    if raw.rarityMenu ~= nil and raw.rarityMenu ~= out.rarityMenu then
        warning(warnings, "rarityMenu", "unsupported")
    end
    if raw.panel ~= nil then out.panel = coordinates(raw.panel, "panel", warnings) or out.panel end
    if raw.icon ~= nil then out.icon = coordinates(raw.icon, "icon", warnings) or out.icon end
    for _, field in ipairs({ "autoExecute", "autoJoin", "readFeed", "shareServer", "telemetry" }) do
        if raw[field] ~= nil and raw[field] ~= false then warning(warnings, field, "not-restored") end
    end
    for key in pairs(raw) do
        if type(key) == "string" and config.DEFAULTS[key] == nil
            and key ~= "readFeed" and key ~= "shareServer" and key ~= "telemetry" then
            -- Do not echo unknown key names: they might themselves contain secrets.
            warning(warnings, "unknown", "ignored")
        end
    end
    return { config = out, warnings = warnings }
end

function config.migrate(raw: any): any
    -- Produce only recognized, validated fields; all network and execution flags
    -- remain off, including v1's default-on autoExecute and stale autoJoin.
    return config.validate(raw).config
end

function config.load(text: string?, codec: any): any
    if text == nil or text == "" then return config.validate(nil) end
    if type(text) ~= "string" or #text > 16384 or type(codec) ~= "table"
        or type(codec.decode) ~= "function" then
        local result = config.validate(nil)
        result.error = "invalid profile or codec"
        return result
    end
    local ok, decoded = pcall(codec.decode, text)
    if not ok or type(decoded) ~= "table" then
        local result = config.validate(nil)
        result.error = "profile decode failed"
        return result
    end
    return config.validate(decoded)
end

function config.encode(raw: any): any
    return config.validate(raw).config
end

-- Optional injected storage for hosts that explicitly supply one. The shipped
-- Studio application does not supply a persistence adapter or perform I/O here.
function config.store(io: any, name: string, raw: any, codec: any): (boolean, string?)
    if type(io) ~= "table" or type(io.write) ~= "function" or type(io.read) ~= "function" then
        return false, "storage with read-back unavailable"
    end
    if type(name) ~= "string" or #name > 100 or type(codec) ~= "table" or type(codec.encode) ~= "function" then
        return false, "invalid storage arguments"
    end
    local encoded, payload = pcall(codec.encode, config.encode(raw))
    if not encoded or type(payload) ~= "string" or #payload > 16384 then
        return false, "profile encode failed"
    end
    local called, written = pcall(io.write, name, payload)
    if not called or written ~= true then return false, "profile write failed" end
    local read, back = pcall(io.read, name)
    if not read or back ~= payload then return false, "profile read-back mismatch" end
    return true, nil
end

function config.diff(a: any, b: any): { string }
    local changed = {}
    for _, key in ipairs(util.sortedKeys(config.DEFAULTS)) do
        if not util.deepEqual(a and a[key], b and b[key]) then table.insert(changed, key) end
    end
    return changed
end

return config

end
__M["Marvin.core.parse"] = function()
--!nonstrict
--[[
    marvin/core/parse.luau
    One canonical parser/formatter for in-game value strings.

    Why this exists: the production script currently contains four divergent
    implementations of "read a number out of a text field" --
        parseValue        (line ~3869, suffixes k/m/b/t/qa/qi, accepts "$" and commas)
        parseServersMinValue (line ~2217, only "1..50" + "B")
        parseAutoJoinMinValue (line ~2245, only "1..50" + "B")
        money/displayedRate/computedRate (line ~188..213, display only)
    They disagree on commas, whitespace, "$", upper/lower case and on what
    "1e9" means. This module is the single source of truth.

    Contract:
        parseValue("1.5B")      -> 1500000000
        parseValue("$1,200")    -> 1200
        parseValue("2.5 t")     -> 2500000000000
        parseValue("1e9")       -> 1000000000
        parseValue("abc")       -> nil, "not a number"
        formatCompact(1.5e9)    -> "1.5B"
        formatMoney(1.5e9)      -> "$1.5B"
]]

local util = __require("Marvin.core.util")

local parse = {}

-- Suffix multipliers, in the order the game prints them.
local SUFFIXES = {
    k = 1e3,
    m = 1e6,
    b = 1e9,
    t = 1e12,
    qa = 1e15,
    qi = 1e18,
}

-- Display order, largest first.
local DISPLAY = {
    { suffix = "Qi", factor = 1e18 },
    { suffix = "Qa", factor = 1e15 },
    { suffix = "T", factor = 1e12 },
    { suffix = "B", factor = 1e9 },
    { suffix = "M", factor = 1e6 },
    { suffix = "K", factor = 1e3 },
}

parse.SUFFIXES = SUFFIXES
parse.MAX_VALUE = 9e18 -- operational display limit, not a claim of integer precision

--- Strip decoration that is never part of the number: currency signs,
--- thousands separators, surrounding whitespace and non-breaking spaces.
function parse.clean(text: string): string
    local s = string.gsub(text, "\194\160", " ") -- NBSP
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    s = string.gsub(s, "^%$", "")
    s = string.gsub(s, ",", "")
    s = string.gsub(s, "%s+", "") -- "1.5 B" and "1.5B" are the same value
    return s
end

--- Parse a value string into a number.
--- Returns (value, nil) on success, or (nil, reason) on failure.
function parse.parseValue(text: any): (number?, string?)
    if type(text) == "number" then
        if not util.isFinite(text) then return nil, "not finite" end
        if math.abs(text) > parse.MAX_VALUE then return nil, "value too large" end
        return text, nil
    end
    if type(text) ~= "string" then
        return nil, "not a string"
    end
    if #text > 128 or string.match(text, "%d%s+%d") then
        return nil, "invalid number"
    end

    local cleaned = parse.clean(text)
    if cleaned == "" then
        return nil, "empty"
    end

    -- Plain numbers and exponents first: "10", "1.5", "1e9", "-2.25E+10".
    local plain = util.tonumberSafe(cleaned)
    if plain ~= nil then
        if math.abs(plain) > parse.MAX_VALUE then
            return nil, "value too large"
        end
        return plain, nil
    end

    -- "<number><suffix>", suffix being k/m/b/t/qa/qi in any case.
    local numberPart, suffixPart = string.match(cleaned, "^([+-]?%d*%.?%d+)(%a+)$")
    if numberPart == nil then
        return nil, "not a number"
    end

    local factor = SUFFIXES[string.lower(suffixPart)]
    if factor == nil then
        return nil, "unknown suffix '" .. suffixPart .. "'"
    end

    local base = tonumber(numberPart)
    if base == nil or not util.isFinite(base) then
        return nil, "not a number"
    end

    local value = base * factor
    if math.abs(value) > parse.MAX_VALUE then
        return nil, "value too large"
    end
    return value, nil
end

--- Parse a value that the UI constrains to a range (the "1B .. 50B" inputs).
--- Returns (value, nil) or (nil, reason). Reasons are user-presentable.
function parse.parseBounded(text: any, minValue: number, maxValue: number): (number?, string?)
    local value, reason = parse.parseValue(text)
    if value == nil then
        return nil, reason
    end
    if value < minValue or value > maxValue then
        return nil, "out of range"
    end
    return value, nil
end

-- Trim trailing zeros of a fixed-decimal string: "1.50" -> "1.5", "2.00" -> "2".
local function trimZeros(s: string): string
    if string.find(s, ".", 1, true) == nil then
        return s
    end
    local trimmed = string.gsub(s, "0+$", "")
    trimmed = string.gsub(trimmed, "%.$", "")
    if trimmed == "" or trimmed == "-" then
        return "0"
    end
    return trimmed
end

--- Compact display: 1500000000 -> "1.5B", 999 -> "999", 0 -> "0".
--- Values below 1000 are printed as integers; above, at most 2 decimals.
--- (Trailing-zero trim mirrors the decoded script's display, UNKNOWN.lua:3083.)
function parse.formatCompact(value: any): string
    local n = util.tonumberSafe(value)
    if n == nil then
        return "0"
    end
    if n == 0 then
        return "0"
    end
    local sign = ""
    if n < 0 then
        sign = "-"
        n = -n
    end
    for _, entry in ipairs(DISPLAY) do
        if n >= entry.factor then
            local scaled = n / entry.factor
            local text = trimZeros(string.format("%.2f", scaled))
            return sign .. text .. entry.suffix
        end
    end
    return sign .. trimZeros(string.format("%.2f", n))
end

return parse

end
__M["Marvin.core.stats"] = function()
--!nonstrict
--[[
    marvin/core/stats.luau
    Descriptive statistics and trend maths for egg values.

    Backs these advertised features with something testable:
      #9  Dynamic Value Insights  (min/max/mean/median/p90)
      #3  Advanced Value Prediction (slope + bounded extrapolation)
      #2  Opportunity Detector (spike detection via EWMA deviation)

    All functions take plain arrays and never mutate them.
]]

local util = __require("Marvin.core.util")

local stats = {}

local function emptySummary()
    return { count = 0, sum = 0, min = 0, max = 0, mean = 0, median = 0, p90 = 0 }
end

--- Summary of a numeric array. Non-finite entries are ignored.
--- Returns { count, sum, min, max, mean, median, p90 }
function stats.summary(values: { number }?)
    local clean = {}
    for _, v in ipairs(values or {}) do
        if util.isFinite(v) then
            table.insert(clean, v)
        end
    end
    local count = #clean
    if count == 0 then
        return emptySummary()
    end
    table.sort(clean)
    local sum = 0
    for _, v in ipairs(clean) do
        sum += v
    end
    local function pick(sortedValues: { number }, fraction: number): number
        -- nearest-rank percentile, clamped, 1-based
        local index = math.ceil(fraction * #sortedValues)
        if index < 1 then
            index = 1
        elseif index > #sortedValues then
            index = #sortedValues
        end
        return sortedValues[index]
    end
    local median
    if count % 2 == 1 then
        median = clean[(count + 1) // 2]
    else
        median = (clean[count // 2] + clean[count // 2 + 1]) / 2
    end
    return {
        count = count,
        sum = sum,
        min = clean[1],
        max = clean[count],
        mean = sum / count,
        median = median,
        p90 = pick(clean, 0.9),
    }
end

--- Least-squares slope of value over time.
--- `samples` is an array of { t = <seconds>, v = <value> } (any order).
--- Returns value units per second, or 0 when there is not enough signal.
function stats.slope(samples: { { t: number, v: number } }): number
    local points = {}
    for _, s in ipairs(samples or {}) do
        if type(s) == "table" and util.isFinite(s.t) and util.isFinite(s.v) then
            table.insert(points, s)
        end
    end
    if #points < 2 then
        return 0
    end
    local meanT, meanV = 0, 0
    for _, p in ipairs(points) do
        meanT += p.t
        meanV += p.v
    end
    meanT /= #points
    meanV /= #points
    local num, den = 0, 0
    for _, p in ipairs(points) do
        local dt = p.t - meanT
        num += dt * (p.v - meanV)
        den += dt * dt
    end
    if den == 0 then
        return 0
    end
    return num / den
end

--- Extrapolate `horizonSeconds` ahead from the current (last) sample.
--- Guard rails: never predicts below `floor` (default 0) and never more than
--- `maxGrowth` x the current value (default 3), so a noisy slope cannot produce
--- the absurd numbers that make the UI look broken.
function stats.predict(
    samples: { { t: number, v: number } },
    horizonSeconds: number,
    options: { floor: number?, maxGrowth: number? }?
): number
    if #(samples or {}) == 0 then
        return 0
    end
    local opts = options or {}
    local floor = opts.floor or 0
    local maxGrowth = opts.maxGrowth or 3
    local last = nil
    for _, point in ipairs(samples) do
        if type(point) == "table" and util.isFinite(point.t) and util.isFinite(point.v)
            and (last == nil or point.t > last.t) then last = point end
    end
    if last == nil then return 0 end
    local current = last.v
    local rate = stats.slope(samples)
    local predicted = current + rate * (util.tonumberSafe(horizonSeconds) or 0)
    local upper = math.abs(current) * maxGrowth
    if current >= 0 and predicted > upper then
        predicted = upper
    end
    if predicted < floor and current >= floor then
        predicted = floor
    end
    return predicted
end

--- Exponentially weighted moving average step.
function stats.ewma(previous: number?, sample: number, alpha: number?): number
    local a = util.clamp(alpha or 0.3, 0.01, 1)
    if previous == nil or not util.isFinite(previous) then
        return sample
    end
    return a * sample + (1 - a) * previous
end

--- Classify a trend from a slope relative to the current magnitude.
--- `threshold` is the fraction of the magnitude that counts as "moving" (default 2%).
function stats.trend(
    samples: { { t: number, v: number } },
    threshold: number?
): string
    if #(samples or {}) < 2 then
        return "flat"
    end
    local first, last = nil, nil
    for _, point in ipairs(samples) do
        if type(point) == "table" and util.isFinite(point.t) and util.isFinite(point.v) then
            if first == nil or point.t < first.t then first = point end
            if last == nil or point.t > last.t then last = point end
        end
    end
    if first == nil or last == nil then return "flat" end
    local magnitude = math.max(1, math.abs(last.v))
    local rate = stats.slope(samples)
    local window = last.t - first.t
    if window <= 0 then
        return "flat"
    end
    local change = rate * window
    local bound = (threshold or 0.02) * magnitude
    if change > bound then
        return "rising"
    elseif change < -bound then
        return "falling"
    end
    return "flat"
end

--- Spike detection: true when `sample` deviates from the smoothed baseline by
--- more than `k` standard deviations (approximated by deviation ratio).
function stats.isSpike(baseline: number?, sample: number, ratio: number?): boolean
    local k = ratio or 0.5
    if baseline == nil or baseline <= 0 then
        return false
    end
    return sample > baseline * (1 + k)
end

return stats

end
__M["Marvin.core.scoring"] = function()
--!nonstrict
--[[
    marvin/core/scoring.luau
    The "Smart Decision Engine" as an explicit, inspectable formula.

    The production file advertises this as feature #1 but the implementation is a
    closure inside a 2,700-line function with hard-coded weights and no way to
    explain a result. Here the weights are data, every sub-score is normalised to
    0..1, and `explain` returns *why* an entry won -- which is what the UI needs
    to show ("Top pick: 1.5B/s mutation x2.5, 8s old").

    Entry fields consumed (all optional except rate):
        rate                number  value per second
        mutationMultiplier  number  1 = none, 2.5 = "Gold" etc.
        rarityTier          number  1..5
        ageSeconds          number  seconds since the egg was first seen
        latencyMs           number  report latency
        unresolved          boolean entries still resolving never rank first
]]

local util = __require("Marvin.core.util")

local scoring = {}

scoring.DEFAULT_WEIGHTS = {
    rate = 0.45,
    mutation = 0.25,
    freshness = 0.15,
    rarity = 0.10,
    latency = 0.05,
}

-- Tunables for the normalisation curves.
scoring.FRESHNESS_TAU = 30 -- seconds; a 30s-old entry scores ~0.37
scoring.MAX_MUTATION = 5 -- multiplier that saturates the mutation sub-score
scoring.MAX_LATENCY_MS = 4000
scoring.MAX_RARITY_TIER = 10 -- legacy menu ranges through rank 10

local function normaliseWeights(weights: { [string]: number }?): { [string]: number }
    local out = {}
    local total = 0
    for key, fallback in pairs(scoring.DEFAULT_WEIGHTS) do
        local w = util.tonumberSafe(weights and weights[key])
        if w == nil or w < 0 then
            w = fallback
        end
        out[key] = w
        total += w
    end
    if total <= 0 then
        return table.clone(scoring.DEFAULT_WEIGHTS)
    end
    for key, w in pairs(out) do
        out[key] = w / total
    end
    return out
end

--- Score one entry. Returns { score (0..100), breakdown, reasons }.
function scoring.score(entry: any, context: any?)
    if type(entry) ~= "table" then
        entry = {}
    end
    local ctx = context or {}
    local weights = normaliseWeights(ctx.weights)
    local maxRate = util.tonumberSafe(ctx.maxRate) or 0

    local rate = util.tonumberSafe(entry.rate) or 0
    if rate <= 0 then
        -- an entry with no usable rate can never be ranked; do not let the
        -- neutral defaults of the other sub-scores give it a free 12 points
        return {
            score = 0,
            breakdown = { rate = 0, mutation = 0, freshness = 0, rarity = 0, latency = 0 },
            reasons = {},
        }
    end
    local rateScore = 0
    if maxRate > 0 then
        rateScore = util.clamp(rate / maxRate, 0, 1)
    elseif rate > 0 then
        rateScore = 1
    end

    local multiplier = util.tonumberSafe(entry.mutationMultiplier) or 1
    if multiplier < 1 then
        multiplier = 1
    end
    local mutationScore = util.clamp(
        (multiplier - 1) / (scoring.MAX_MUTATION - 1),
        0,
        1
    )

    local age = util.tonumberSafe(entry.ageSeconds)
    local freshnessScore = 0.5
    if age ~= nil then
        freshnessScore = util.clamp(math.exp(-math.max(age, 0) / scoring.FRESHNESS_TAU), 0, 1)
    end

    local tier = util.tonumberSafe(entry.rarityTier) or 1
    local rarityScore = util.clamp((tier - 1) / (scoring.MAX_RARITY_TIER - 1), 0, 1)

    local latency = util.tonumberSafe(entry.latencyMs)
    -- Unknown latency is not a zero-latency measurement.
    local latencyScore = latency and (1 - util.clamp(latency / scoring.MAX_LATENCY_MS, 0, 1)) or 0.5

    local breakdown = {
        rate = rateScore,
        mutation = mutationScore,
        freshness = freshnessScore,
        rarity = rarityScore,
        latency = latencyScore,
    }

    local raw = 0
    for key, sub in pairs(breakdown) do
        raw += (weights[key] or 0) * sub
    end

    if entry.unresolved then
        raw *= 0.25 -- informational penalty; rank() separately guarantees ordering
    end

    local reasons = {}
    if rateScore >= 0.6 then
        table.insert(reasons, "rate")
    end
    if mutationScore >= 0.5 then
        table.insert(reasons, "mutation")
    end
    if age ~= nil and freshnessScore >= 0.7 then
        table.insert(reasons, "fresh")
    end
    if rarityScore >= 0.5 then
        table.insert(reasons, "rarity")
    end
    if latency ~= nil and latencyScore >= 0.8 and latency > 0 then
        table.insert(reasons, "low-latency")
    end

    return {
        score = util.round(raw * 100, 2),
        breakdown = breakdown,
        reasons = reasons,
    }
end

--- Rank a list of entries. Returns a new array, best first.
--- Ties break on rate, then on the entry key/name for determinism.
function scoring.rank(entries: { any }, context: any?): { any }
    local ctx = context or {}
    local maxRate = 0
    for _, entry in ipairs(entries or {}) do
        if type(entry) == "table" and not entry.unresolved then
            local rate = util.tonumberSafe(entry.rate) or 0
            if rate > maxRate then maxRate = rate end
        end
    end
    local scored = {}
    for index, entry in ipairs(entries or {}) do
        if type(entry) ~= "table" then entry = {} end
        local result = scoring.score(entry, { weights = ctx.weights, maxRate = maxRate })
        table.insert(scored, {
            entry = entry,
            index = index,
            score = result.score,
            breakdown = result.breakdown,
            reasons = result.reasons,
        })
    end
    table.sort(scored, function(a, b)
        -- A numerical penalty alone cannot guarantee unknown records sort last.
        local aResolved = not a.entry.unresolved and (util.tonumberSafe(a.entry.rate) or 0) > 0
        local bResolved = not b.entry.unresolved and (util.tonumberSafe(b.entry.rate) or 0) > 0
        if aResolved ~= bResolved then return aResolved end
        if a.score ~= b.score then
            return a.score > b.score
        end
        local ra = util.tonumberSafe(a.entry.rate) or 0
        local rb = util.tonumberSafe(b.entry.rate) or 0
        if ra ~= rb then
            return ra > rb
        end
        -- Deterministic across scans: the decoded script sorted by value with
        -- a key tiebreak (UNKNOWN.lua:3342), not by unstable arrival order.
        local ka = tostring(a.entry.key or a.entry.name or "")
        local kb = tostring(b.entry.key or b.entry.name or "")
        if ka ~= kb then
            return ka < kb
        end
        return a.index < b.index
    end)
    return scored
end

--- Human-readable recommendation for the current best entry.
--- Returns { code, text } so the UI can localise/theme it later.
function scoring.advise(best: any?, context: any?): { code: string, text: string }
    if best == nil then
        return { code = "none", text = "No egg worth joining right now - keep scanning." }
    end
    local ctx = context or {}
    local entry = best.entry or best
    local score = best.score or scoring.score(entry, ctx).score
    local reasons = best.reasons or scoring.score(entry, ctx).reasons
    local label = entry.name or entry.key or "top egg"
    local rateText = entry.rate and string.format("%.3g/s", entry.rate) or "unknown rate"

    if ctx.currentRate and entry.rate and entry.rate <= ctx.currentRate then
        return {
            code = "hold",
            text = "Stay: current server already beats " .. label .. " (" .. rateText .. ").",
        }
    end
    if score >= 70 then
        return {
            code = "join-now",
            text = "Join now: " .. label .. " (" .. rateText .. ", score " .. tostring(score) .. ").",
        }
    end
    if score >= 45 then
        return {
            code = "consider",
            text = "Worth a look: " .. label .. " (" .. rateText .. ", reasons: "
                .. (#reasons > 0 and table.concat(reasons, ", ") or "balanced") .. ").",
        }
    end
    return {
        code = "wait",
        text = "Wait: " .. label .. " is below the usual threshold (" .. rateText .. ").",
    }
end

return scoring

end
__M["Marvin.core.validate"] = function()
--!nonstrict
-- Owner-provided observations only. Missing is distinct from zero. Identity
-- does not include mutable rate or traits, and dedupe uses newest observation.
local util = __require("Marvin.core.util")
local validate = {}
validate.MAX_ENTRIES = 500
validate.MAX_RATE = 9e18

local function shortText(value, fallback)
    if type(value) ~= "string" then return fallback end
    local s = string.gsub(value, "[%z\1-\31\127]", " ")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    if s == "" then return fallback end
    return string.sub(s, 1, 64)
end
validate.shortText = shortText

local function id(value: any): string?
    if type(value) ~= "string" then return nil end
    if #value < 1 or #value > 64 or not string.match(value, "^[%w_.%-]+$") then return nil end
    return value
end
validate.id = id

local function component(value)
    local s = type(value) == "string" and value or ""
    return tostring(#s) .. ":" .. s
end
function validate.signature(entry: any): string
    return component(entry.source) .. component(entry.target) .. component(entry.key)
end

function validate.normaliseEntry(raw: any): (any?, { any })
    if type(raw) ~= "table" then return nil, { { code = "not-a-table", field = "root" } } end
    local issues = {}
    local key = id(raw.key or raw.id)
    if not key then return nil, { { code = "missing-or-invalid", field = "key" } } end
    local entry = {
        key = key,
        name = shortText(raw.name, key),
        source = raw.source == "shared" and "shared" or "local",
        mutation = shortText(raw.mutation, nil),
        seenAt = util.tonumberSafe(raw.seenAt),
    }
    local rate = util.tonumberSafe(raw.rate)
    if rate == nil or rate < 0 or rate > validate.MAX_RATE then
        table.insert(issues, { code = rate == nil and "missing-or-invalid" or "out-of-range", field = "rate" })
        entry.rate = nil
        entry.unresolved = true
        entry.provenance = "unknown"
    else
        entry.rate = rate
        entry.unresolved = raw.unresolved == true
        local p = raw.provenance
        entry.provenance = (p == "display" or p == "estimate" or p == "owner") and p or "unknown"
    end
    local mult = util.tonumberSafe(raw.mutationMultiplier)
    if mult and mult >= 1 and mult <= 100 then
        entry.mutationMultiplier = mult
    elseif raw.mutationMultiplier ~= nil then
        table.insert(issues, { code = "out-of-range", field = "mutationMultiplier" })
    end
    local rank = util.tonumberSafe(raw.rarityTier)
    if rank and rank >= 1 and rank <= 10 and rank == math.floor(rank) then
        entry.rarityTier = rank
    elseif raw.rarityTier ~= nil then
        table.insert(issues, { code = "out-of-range", field = "rarityTier" })
    end
    local latency = util.tonumberSafe(raw.latencyMs)
    if latency and latency >= 0 and latency <= 60000 then entry.latencyMs = latency end
    if entry.source == "shared" then
        -- Opaque, server-issued handle, never an arbitrary JobId or private code.
        local target = raw.target
        if type(target) ~= "string" or #target > 64 or not string.match(target, "^[%w_:%-]+$") then
            return nil, { { code = "missing-or-invalid", field = "target" } }
        end
        entry.target = target
        -- Legacy lifecycle/fullness fields (UNKNOWN.lua:1553-1567, 1314-1332):
        -- validated here so the sighting lifecycle and Smart Join gates can
        -- act on them; the first-party server may omit them entirely.
        local expiresAt = util.tonumberSafe(raw.expiresAt)
        if expiresAt and expiresAt >= 0 and expiresAt <= 9e15 then
            entry.expiresAt = expiresAt
        elseif raw.expiresAt ~= nil then
            table.insert(issues, { code = "out-of-range", field = "expiresAt" })
        end
        if type(raw.resetEstimated) == "boolean" then entry.resetEstimated = raw.resetEstimated end
        if raw.full == true then entry.full = true end
        if raw.unavailable == true then entry.unavailable = true end
        if raw.takenConfirmed == true then entry.takenConfirmed = true end
    end
    return entry, issues
end

function validate.normaliseAll(raws: { any }): any
    local entries, indexes, issues = {}, {}, {}
    local rejected, duplicates, scanned = 0, 0, 0
    for index, raw in ipairs(type(raws) == "table" and raws or {}) do
        if index > validate.MAX_ENTRIES then break end
        scanned += 1
        local entry, entryIssues = validate.normaliseEntry(raw)
        for _, issue in ipairs(entryIssues) do
            issue.index = index
            table.insert(issues, issue)
        end
        if not entry then
            rejected += 1
        else
            local sig = validate.signature(entry)
            local oldIndex = indexes[sig]
            if not oldIndex then
                table.insert(entries, entry)
                indexes[sig] = #entries
            else
                duplicates += 1
                local old = entries[oldIndex]
                local oldTime = old.seenAt or -math.huge
                local newTime = entry.seenAt or -math.huge
                if newTime > oldTime or (newTime == oldTime and old.unresolved and not entry.unresolved) then
                    entries[oldIndex] = entry
                end
            end
        end
    end
    return { entries = entries, rejected = rejected, issues = issues, duplicates = duplicates, scanned = scanned,
        truncated = type(raws) == "table" and #raws > validate.MAX_ENTRIES }
end

function validate.accuracyReport(input: any): any
    local scanned = math.max(util.tonumberSafe(input.scanned) or 0, 0)
    local usable = math.max(util.tonumberSafe(input.usable) or 0, 0)
    local anomalies = math.max(util.tonumberSafe(input.anomalies) or 0, 0)
    local coverage = scanned > 0 and util.clamp(usable / scanned, 0, 1) or 0
    local grade = "no-data"
    if scanned > 0 then
        grade = "poor"
        if coverage >= 0.95 and anomalies == 0 then grade = "excellent"
        elseif coverage >= 0.8 then grade = "good"
        elseif coverage >= 0.5 then grade = "fair" end
    end
    return { coverage = util.round(coverage * 100, 1), anomalies = anomalies,
        duplicates = math.max(util.tonumberSafe(input.duplicates) or 0, 0), grade = grade }
end
return validate

end
__M["Marvin.core.lifecycle"] = function()
--!nonstrict
--[[
    marvin/core/lifecycle.luau
    Sighting lifecycle: per-key deadlines, retirement tombstones, rank-one
    quarantine and a save-throttle decision.

    Legacy parity:
      * publicEntryAllowed   (UNKNOWN.lua:1314-1332): track the earliest
        expiry deadline per report key; once a deadline passes the sighting
        is retired and never shown again
      * publicPriorityVisible (UNKNOWN.lua:1290-1296): the rank-one report is
        hidden for five seconds after its first sighting so a brand-new top
        report cannot be acted on before it has survived one refresh cycle
      * savePublicSightings  (UNKNOWN.lua:1333-1340): persist at most every
        two seconds and only when dirty
      * the readfile restore loop (UNKNOWN.lua:1296-1312): version, key
        length and value shape validation with a hard entry cap

    The release has no client filesystem (the legacy JSON files were an
    executor feature), so state is session-scoped; export/restore exist for
    any future legitimate persistence and for tests.

    Pure module: the clock is injected.
]]

local util = __require("Marvin.core.util")

local lifecycle = {}

lifecycle.SCHEMA_VERSION = 1
lifecycle.DEFAULT_MAX_ENTRIES = 60000
lifecycle.DEFAULT_QUARANTINE = 5 -- seconds a rank-one sighting stays hidden
lifecycle.DEFAULT_SAVE_INTERVAL = 2 -- seconds between persisted writes
lifecycle.KEY_MAX = 512

local State = {}
State.__index = State

--- opts: now (required clock), maxEntries?, quarantineSeconds?, saveInterval?
function lifecycle.new(opts: any): any
    assert(type(opts) == "table" and type(opts.now) == "function", "lifecycle requires a clock")
    local maxEntries = util.tonumberSafe(opts.maxEntries) or lifecycle.DEFAULT_MAX_ENTRIES
    local quarantine = util.tonumberSafe(opts.quarantineSeconds) or lifecycle.DEFAULT_QUARANTINE
    local saveInterval = util.tonumberSafe(opts.saveInterval) or lifecycle.DEFAULT_SAVE_INTERVAL
    return setmetatable({
        now = opts.now,
        maxEntries = math.floor(util.clamp(maxEntries, 1, 1e7)),
        quarantine = math.max(0, quarantine),
        saveInterval = math.max(0, saveInterval),
        sightings = {}, -- key -> { deadline = number?, retired = true? }
        seen = {}, -- key -> first sighting time (shared by allowed/visible)
        lastWrite = -math.huge,
        dirtyFlag = false,
    }, State)
end

--- Display/join quarantine only. Mirrors publicEntryAllowed: reports without
--- a string key are always allowed; retired reports are never allowed;
--- reports carrying resetEstimated == false plus an expiresAt deadline are
--- tracked and retire once the deadline passes. Tracking the earliest known
--- deadline marks the state dirty.
function State:allowed(entry: any): boolean
    if type(entry) ~= "table" then
        return false
    end
    local key = entry.key
    if type(key) ~= "string" then
        return true
    end
    local now = self.now()
    if not self.seen[key] then
        self.seen[key] = now
    end
    local prior = self.sightings[key]
    if prior and prior.retired then
        return false
    end
    if prior and prior.deadline and prior.deadline <= now then
        prior.retired = true
        self.dirtyFlag = true
        return false
    end
    if entry.resetEstimated == false and type(entry.expiresAt) == "number" then
        if not prior then
            prior = { deadline = entry.expiresAt }
            self.sightings[key] = prior
            self.dirtyFlag = true
        elseif entry.expiresAt < (prior.deadline or math.huge) then
            prior.deadline = entry.expiresAt
            self.dirtyFlag = true
        end
        if prior.deadline and prior.deadline <= now then
            prior.retired = true
            self.dirtyFlag = true
            return false
        end
    end
    return true
end

--- Rank-one reports stay hidden for the quarantine window after their first
--- sighting (any other rank is always visible).
function State:visible(entry: any, rank: any): boolean
    if rank ~= 1 then
        return true
    end
    local key = type(entry) == "table" and entry.key or nil
    if type(key) ~= "string" then
        return true
    end
    local now = self.now()
    local first = self.seen[key]
    if not first then
        first = now
        self.seen[key] = first
    end
    return now - first >= self.quarantine
end

--- True when state changed since the last successful save.
function State:dirty(): boolean
    return self.dirtyFlag
end

--- Save-throttle decision (legacy: at most one write per saveInterval and
--- only when dirty).
function State:shouldSave(): boolean
    return self.dirtyFlag and self.now() - self.lastWrite >= self.saveInterval
end

--- Record a save attempt outcome. Only a successful write clears dirty and
--- starts the throttle window.
function State:noteSaved(ok: any)
    if ok == true then
        self.lastWrite = self.now()
        self.dirtyFlag = false
    end
end

--- Serializable snapshot: { version = 1, items = sightings }.
function State:export(): any
    return { version = lifecycle.SCHEMA_VERSION, items = util.deepCopy(self.sightings) }
end

--- Restore exported state, validating exactly like the legacy readfile
--- restore: version must be 1, items a table, keys strings of at most
--- KEY_MAX bytes, values either { retired = true } or carrying a finite
--- numeric deadline. At most state.maxEntries items are restored.
--- Returns the number of restored sightings.
function lifecycle.restore(state: any, saved: any): number
    if type(state) ~= "table" or getmetatable(state) ~= State then
        return 0
    end
    if type(saved) ~= "table" or saved.version ~= lifecycle.SCHEMA_VERSION or type(saved.items) ~= "table" then
        return 0
    end
    local count = 0
    for key, value in pairs(saved.items) do
        if count >= state.maxEntries then
            break
        end
        local validValue = type(value) == "table"
            and (value.retired == true
                or (util.isFinite(value.deadline) and math.abs(value.deadline) < math.huge))
        if type(key) == "string" and #key <= lifecycle.KEY_MAX and validValue then
            state.sightings[key] = { deadline = util.tonumberSafe(value.deadline), retired = value.retired == true or nil }
            count += 1
        end
    end
    return count
end

return lifecycle

end
__M["Marvin.core.smartjoin"] = function()
--!nonstrict
--[[
    marvin/core/smartjoin.luau
    The Smart Join candidate pipeline as independently testable units.

    Legacy parity: the decoded script's Smart Join loop (UNKNOWN.lua:2497-2620)
      * candidates must beat the user's minimum and belong to a DIFFERENT
        server (job ~= game.JobId)
      * servers that recently failed a teleport are skipped for 180s
        (failedJobIds), and a server Roblox redirected away from on arrival
        is pre-marked for 240s (UNKNOWNLastTargetJobId)
      * expired, full, unavailable and taken-confirmed reports are skipped
      * candidates are ordered by rate descending with a target tiebreak

    The release keeps its stricter decision rule in Selection.choose (join
    only a strictly-better-than-local candidate); this module provides the
    filtering, ordering and failure tracking around that decision.

    Pure module: all time is injected.
]]

local util = __require("Marvin.core.util")

local smartjoin = {}

smartjoin.FAIL_TTL = 180 -- seconds a failed target is skipped (legacy: 180)
smartjoin.REDIRECT_TTL = 240 -- seconds a redirected target is pre-marked (legacy: 240)

--- True when an entry may be joined. opts:
---   threshold      number  minimum rate (inclusive)
---   now            number  current time in seconds
---   currentTarget  string? own server handle; equal targets are skipped
---   isFailed       (target, now) -> boolean? recent-failure predicate
function smartjoin.isCandidate(entry: any, opts: any): boolean
    if type(entry) ~= "table" or type(opts) ~= "table" then
        return false
    end
    local threshold = util.tonumberSafe(opts.threshold)
    local now = util.tonumberSafe(opts.now)
    if not threshold or not now then
        return false
    end
    local rate = util.tonumberSafe(entry.rate)
    if not rate or rate < threshold then
        return false
    end
    local target = entry.target
    if type(target) ~= "string" or #target == 0 then
        return false
    end
    if opts.currentTarget ~= nil and target == opts.currentTarget then
        return false
    end
    if type(opts.isFailed) == "function" and opts.isFailed(target, now) then
        return false
    end
    if entry.full == true or entry.unavailable == true or entry.takenConfirmed == true then
        return false
    end
    local expiresAt = util.tonumberSafe(entry.expiresAt)
    if expiresAt and expiresAt <= now then
        return false
    end
    if entry.key == nil and entry.uid == nil then
        return false
    end
    return true
end

--- All joinable entries, unsorted. Never mutates the input.
function smartjoin.filterCandidates(entries: any, opts: any): { any }
    local out = {}
    for _, entry in ipairs(type(entries) == "table" and entries or {}) do
        if smartjoin.isCandidate(entry, opts) then
            table.insert(out, entry)
        end
    end
    return out
end

--- Order candidates: rate descending, then target ascending
--- (UNKNOWN.lua:2555-2558; the legacy tiebreak was the job id).
--- Returns a new array.
function smartjoin.order(candidates: any): { any }
    local out = {}
    for _, entry in ipairs(type(candidates) == "table" and candidates or {}) do
        table.insert(out, entry)
    end
    table.sort(out, function(a, b)
        local ar = util.tonumberSafe(a and a.rate) or 0
        local br = util.tonumberSafe(b and b.rate) or 0
        if ar ~= br then
            return ar > br
        end
        return tostring(a and a.target) < tostring(b and b.target)
    end)
    return out
end

local Tracker = {}
Tracker.__index = Tracker

--- Recent-failure tracker. ttlSeconds defaults to smartjoin.FAIL_TTL.
function smartjoin.newTracker(ttlSeconds: any): any
    local ttl = util.tonumberSafe(ttlSeconds) or smartjoin.FAIL_TTL
    return setmetatable({ ttl = math.max(1, ttl), failures = {} }, Tracker)
end

--- Mark a target failed at `now`.
function Tracker:markFailed(target: any, now: any)
    local at = util.tonumberSafe(now)
    if type(target) ~= "string" or #target == 0 or not at then
        return
    end
    self.failures[target] = at + self.ttl
end

--- True while a failure mark is younger than the TTL. Expired marks are
--- removed lazily, exactly like the legacy isJobFailed (UNKNOWN.lua:1406-1411).
function Tracker:isFailed(target: any, now: any): boolean
    local at = util.tonumberSafe(now)
    if type(target) ~= "string" or not at then
        return false
    end
    local expiry = self.failures[target]
    if expiry and at < expiry then
        return true
    end
    if expiry then
        self.failures[target] = nil
    end
    return false
end

--- Pre-mark a target when Roblox redirected a previous join away from it
--- (server was full or shut down). Returns true when a mark was applied.
--- (Legacy: UNKNOWN.lua:1412-1417 with a 240s TTL.)
function Tracker:noteRedirected(lastTarget: any, currentTarget: any, now: any, ttlSeconds: any): boolean
    if type(lastTarget) ~= "string" or #lastTarget == 0 then
        return false
    end
    if lastTarget == currentTarget then
        return false
    end
    local at = util.tonumberSafe(now)
    if not at then
        return false
    end
    local ttl = util.tonumberSafe(ttlSeconds) or smartjoin.REDIRECT_TTL
    self.failures[lastTarget] = at + math.max(1, ttl)
    return true
end

return smartjoin

end
__M["Marvin.core.ringbuffer"] = function()
--!nonstrict
-- Fixed capacity for both entries and the optional dedupe index.
local util = __require("Marvin.core.util")
local RingBuffer = {}
RingBuffer.__index = RingBuffer

function RingBuffer.new(capacity: number?)
    local cap = math.floor(util.clamp(util.tonumberSafe(capacity) or 200, 1, 10000))
    return setmetatable({ capacity = cap, items = table.create(cap), head = 1, count = 0, _seen = {} }, RingBuffer)
end
function RingBuffer:push(value: any)
    if value == nil then return end
    if self.count < self.capacity then
        self.items[(self.head + self.count - 1) % self.capacity + 1] = value
        self.count += 1
    else
        self.items[self.head] = value
        self.head = self.head % self.capacity + 1
    end
end
function RingBuffer:len(): number return self.count end
function RingBuffer:toArray(): { any }
    local out = table.create(self.count)
    for i = 0, self.count - 1 do out[#out + 1] = self.items[(self.head + i - 1) % self.capacity + 1] end
    return out
end
function RingBuffer:recent(n: number?): { any }
    local want = math.min(self.count, math.max(math.floor(util.tonumberSafe(n) or self.count), 0))
    local out = table.create(want)
    for i = 0, want - 1 do out[#out + 1] = self.items[(self.head + self.count - 2 - i) % self.capacity + 1] end
    return out
end
function RingBuffer:clear()
    table.clear(self.items)
    table.clear(self._seen)
    self.head = 1
    self.count = 0
end
function RingBuffer:pushUnique(key: string, value: any, windowMs: number, now: number): boolean
    if type(key) ~= "string" or #key == 0 or #key > 128 or value == nil
        or not util.isFinite(windowMs) or windowMs < 0 or not util.isFinite(now) then return false end
    local last = self._seen[key]
    if last ~= nil and now - last < windowMs then return false end
    local count, oldestKey, oldest = 0, nil, math.huge
    for item, at in pairs(self._seen) do
        if now - at >= windowMs then
            self._seen[item] = nil
        else
            count += 1
            if at < oldest then oldest, oldestKey = at, item end
        end
    end
    -- Under high cardinality, evict oldest keys rather than leaking memory.
    if self._seen[key] == nil and count >= self.capacity and oldestKey then self._seen[oldestKey] = nil end
    self._seen[key] = now
    self:push(value)
    return true
end
return RingBuffer

end
__M["Marvin.core.log"] = function()
--!nonstrict
-- Bounded logger: only event codes and explicitly safe aggregate fields pass
-- the sink boundary. Never pass raw exceptions or records to this logger.
local ratelimit = __require("Marvin.core.ratelimit")
local util = __require("Marvin.core.util")
local log = {}
log.LEVELS = { debug = 10, info = 20, warn = 30, error = 40 }
local SAFE_FIELDS = { count = true, rejected = true, duplicates = true, durationMs = true }
local SAFE_CODES = {
    scan_complete = true, scan_failed = true, feed_failed = true,
    feed_received = true, share_failed = true, join_requested = true,
    join_failed = true, rate_limited = true, invalid_event = true,
}

function log.new(options: any?)
    local opts = options or {}
    local self = {
        sink = type(opts.sink) == "function" and opts.sink or nil,
        minLevel = log.LEVELS[opts.level or "info"] or log.LEVELS.info,
        limiter = ratelimit.RateLimiter.new(opts.ratePerSecond or 5, opts.burst or 10),
        now = type(opts.now) == "function" and opts.now or function() return 0 end,
        suppressed = 0,
    }
    function self:write(level: string, code: string, fields: any?)
        local severity = log.LEVELS[level]
        if not severity or severity < self.minLevel then return false end
        if type(code) ~= "string" or SAFE_CODES[code] ~= true then
            code = "invalid_event"
        end
        if not self.limiter:allow(self.now(), 1) then
            self.suppressed += 1
            return false
        end
        local safe = {}
        if type(fields) == "table" then
            for name in pairs(SAFE_FIELDS) do
                local value = util.tonumberSafe(fields[name])
                if value ~= nil and math.abs(value) <= 1e12 then safe[name] = value end
            end
        end
        if self.sink then
            local ok = pcall(self.sink, "[" .. string.upper(level) .. "] " .. code, level, safe)
            if not ok then return false end
        end
        return true
    end
    function self:debug(code, fields) return self:write("debug", code, fields) end
    function self:info(code, fields) return self:write("info", code, fields) end
    function self:warn(code, fields) return self:write("warn", code, fields) end
    function self:error(code, fields) return self:write("error", code, fields) end
    function self:drainSuppressed()
        local value = self.suppressed
        self.suppressed = 0
        return value
    end
    return self
end

-- Raw error text can contain URLs, tokens or private data. Report category only.
function log.describeError(_err: any, _limit: number?): string
    return "operation_failed"
end
return log

end
__M["Marvin.product.Scanner"] = function()
--!nonstrict
-- Adapts only records deliberately exposed by the experience owner.
local parse = __require("Marvin.core.parse")
local validate = __require("Marvin.core.validate")
local stats = __require("Marvin.core.stats")
local util = __require("Marvin.core.util")
local Scanner = {}

local function displayed(value)
    if type(value) == "string" then value = string.gsub(value, "/%s*[sS]%s*$", "") end
    return parse.parseValue(value)
end

function Scanner.scan(records: any, now: number): any
    if type(records) ~= "table" or not util.isFinite(now) then
        return { ok = false, entries = {}, scanned = 0, rejected = 0, issues = {},
            quality = validate.accuracyReport({ scanned = 0, usable = 0 }), summary = stats.summary({}) }
    end
    local rawEntries = {}
    local truncated = #records > validate.MAX_ENTRIES
    for i, record in ipairs(records) do
        if i > validate.MAX_ENTRIES then break end
        if type(record) ~= "table" then
            table.insert(rawEntries, false)
        else
            local value = displayed(record.displayedRate)
            local provenance = "display"
            if value == nil or value < 0 or value > validate.MAX_RATE then
                local base = parse.parseValue(record.baseRate)
                local multiplier = parse.parseValue(record.mutationMultiplier)
                value = nil
                if base and base >= 0 and multiplier and multiplier >= 1 and multiplier <= 100 then
                    local estimate = base * multiplier
                    if util.isFinite(estimate) and estimate <= validate.MAX_RATE then value = estimate end
                end
                provenance = value ~= nil and "estimate" or "unknown"
            end
            table.insert(rawEntries, {
                key = record.id, name = record.name, rate = value, provenance = provenance,
                mutation = record.mutation, mutationMultiplier = record.mutationMultiplier,
                rarityTier = record.rarityTier, source = "local", seenAt = now,
            })
        end
    end
    local normalized = validate.normaliseAll(rawEntries)
    local rates = {}
    for _, entry in ipairs(normalized.entries) do
        if entry.rate ~= nil and not entry.unresolved then table.insert(rates, entry.rate) end
    end
    return {
        ok = true, entries = normalized.entries, scanned = normalized.scanned,
        rejected = normalized.rejected, issues = normalized.issues, duplicates = normalized.duplicates,
        truncated = truncated,
        quality = validate.accuracyReport({ scanned = normalized.scanned, usable = #rates,
            anomalies = #normalized.issues, duplicates = normalized.duplicates }),
        summary = stats.summary(rates),
    }
end
return Scanner

end
__M["Marvin.product.Selection"] = function()
--!nonstrict
-- Selection is advisory. Server-side authorization and Roblox teleport checks
-- must still occur immediately before an actual join request.
local util = __require("Marvin.core.util")
local scoring = __require("Marvin.core.scoring")
local smartjoin = __require("Marvin.core.smartjoin")
local Selection = {}
Selection.MAX_AGE = 45
-- Legacy parity (UNKNOWN.lua:3878): the decoded script exposed entries only
-- while `os.clock() - lastScan < 10`. A stale local scan must not suppress a
-- join, so the local baseline uses a 10s window; shared listings keep the
-- longer MemoryStore TTL window.
Selection.LOCAL_MAX_AGE = 10

local function live(entry, now, maxAge)
    if type(entry) ~= "table" or entry.unresolved then return false end
    local rate, seenAt = util.tonumberSafe(entry.rate), util.tonumberSafe(entry.seenAt)
    if not rate or rate <= 0 or not seenAt then return false end
    local age = now - seenAt
    return age >= -2 and age <= (maxAge or Selection.MAX_AGE)
end

function Selection.choose(localEntries: { any }, sharedEntries: { any }, threshold: number, now: number, opts: any?): any
    if not util.isFinite(now) or not util.isFinite(threshold) or threshold < 0 then
        return { action = "none", reason = "invalid_inputs" }
    end
    local options = type(opts) == "table" and opts or {}
    local currentTarget = type(options.currentTarget) == "string" and options.currentTarget or nil
    local isFailed = type(options.isFailed) == "function" and options.isFailed or nil
    local localMax = 0
    for _, entry in ipairs(localEntries or {}) do
        if live(entry, now, Selection.LOCAL_MAX_AGE) then localMax = math.max(localMax, entry.rate) end
    end
    local candidates = {}
    for _, entry in ipairs(sharedEntries or {}) do
        -- Legacy parity (UNKNOWN.lua:2524-2538): the candidate pipeline skips
        -- the caller's own server, recently failed targets, expired reports
        -- and full/taken servers. The release adds its stricter rule: a
        -- candidate must be strictly better than the best live local egg.
        if live(entry, now) and entry.rate > localMax
            and smartjoin.isCandidate(entry, { threshold = threshold, now = now,
                currentTarget = currentTarget, isFailed = isFailed }) then
            local copy = table.clone(entry)
            copy.ageSeconds = math.max(0, now - entry.seenAt)
            table.insert(candidates, copy)
        end
    end
    local ranked = scoring.rank(candidates)
    if #ranked > 0 then
        return { action = "join", reason = "better_public_candidate", target = ranked[1].entry.target,
            entry = ranked[1].entry, score = ranked[1].score, reasons = ranked[1].reasons,
            localRate = localMax, candidates = #candidates }
    end
    if localMax >= threshold then
        return { action = "stay", reason = "local_not_worse", localRate = localMax, candidates = 0 }
    end
    -- Legacy standby/sniper mode: keep listening, a candidate may appear.
    return { action = "none", reason = "no_eligible_candidate", localRate = localMax, candidates = 0 }
end
return Selection

end
__M["Marvin.core.util"] = function()
--!nonstrict
--[[
    marvin/core/util.luau
    Small, dependency-free helpers shared by every MARVIN core module.

    Design rules for everything under dev/src:
      * pure Lua/Luau: no Roblox API, no executor API, no globals, no I/O
      * every function is deterministic unless a clock/transport is injected
      * no module reaches outside its own table (no hidden singletons)
]]

local util = {}

local INF = math.huge

--- Clamp `value` into [lo, hi]. Assumes lo <= hi.
function util.clamp(value: number, lo: number, hi: number): number
    if value < lo then
        return lo
    elseif value > hi then
        return hi
    end
    return value
end

--- Round to `places` decimals (default 0). Places are clamped to 0..10.
function util.round(value: number, places: number?): number
    local p = math.floor(util.clamp(places or 0, 0, 10))
    local scale = 10 ^ p
    if scale == 1 then
        return math.floor(value + 0.5)
    end
    return math.floor(value * scale + 0.5) / scale
end

--- True for real, finite numbers (rejects nil, NaN, +-inf).
function util.isFinite(value: any): boolean
    if type(value) ~= "number" then
        return false
    end
    return value == value and value ~= INF and value ~= -INF
end

--- tonumber that also accepts numeric strings with a leading + and rejects NaN/inf.
function util.tonumberSafe(value: any): number?
    local n: any = value
    if type(n) == "string" then
        n = tonumber(n)
    end
    if util.isFinite(n) then
        return n :: number
    end
    return nil
end

--- Clamp a possibly-invalid number, falling back to `fallback` when unusable.
function util.numberOr(value: any, fallback: number): number
    local n = util.tonumberSafe(value)
    if n == nil then
        return fallback
    end
    return n
end

--- Recursive copy of plain tables (arrays, dictionaries, mixed). Non-tables pass through.
function util.deepCopy(value: any): any
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for k, v in pairs(value) do
        out[util.deepCopy(k)] = util.deepCopy(v)
    end
    return out
end

--- Merge `overlay` onto a copy of `base` (recursive for tables, overlay wins).
--- Never mutates either argument.
function util.deepMerge(base: any, overlay: any): any
    if type(base) ~= "table" or type(overlay) ~= "table" then
        if overlay == nil then
            return util.deepCopy(base)
        end
        return util.deepCopy(overlay)
    end
    local out = util.deepCopy(base)
    for k, v in pairs(overlay) do
        if type(v) == "table" and type(out[k]) == "table" then
            out[k] = util.deepMerge(out[k], v)
        else
            out[k] = util.deepCopy(v)
        end
    end
    return out
end

--- Structural equality for plain data (tables, scalars).
function util.deepEqual(a: any, b: any): boolean
    if a == b then
        return true
    end
    if type(a) ~= "table" or type(b) ~= "table" then
        return false
    end
    for k, v in pairs(a) do
        if not util.deepEqual(v, b[k]) then
            return false
        end
    end
    for k in pairs(b) do
        if a[k] == nil then
            return false
        end
    end
    return true
end

--- Deterministic 32-bit FNV-1a over the tostring() of every argument.
--- Used for dedupe keys and change signatures; stable across runs and platforms.
function util.signature(...): string
    local hash = 2166136261
    local count = select("#", ...)
    for i = 1, count do
        local piece = tostring((select(i, ...)))
        for j = 1, #piece do
            hash = bit32.bxor(hash, string.byte(piece, j))
            hash = bit32.band(hash * 16777619, 0xFFFFFFFF)
        end
        hash = bit32.bxor(hash, 31)
        hash = bit32.band(hash * 16777619, 0xFFFFFFFF)
    end
    return string.format("%08x", hash)
end

--- Sorted array of a table's keys (numbers first ascending, then strings ascending).
function util.sortedKeys(t: { [any]: any }): { any }
    local numbers, strings = {}, {}
    for k in pairs(t) do
        if type(k) == "number" then
            table.insert(numbers, k)
        elseif type(k) == "string" then
            table.insert(strings, k)
        end
    end
    table.sort(numbers)
    table.sort(strings)
    local out = {}
    for _, k in ipairs(numbers) do
        table.insert(out, k)
    end
    for _, k in ipairs(strings) do
        table.insert(out, k)
    end
    return out
end

--- map/filter/reduce over arrays without mutating the input.
function util.map(list: { any }, fn: (any) -> any): { any }
    local out = {}
    for i = 1, #list do
        out[i] = fn(list[i])
    end
    return out
end

function util.filter(list: { any }, fn: (any) -> boolean): { any }
    local out = {}
    for i = 1, #list do
        if fn(list[i]) then
            table.insert(out, list[i])
        end
    end
    return out
end

function util.reduce(list: { any }, fn: (any, any) -> any, initial: any): any
    local acc = initial
    for i = 1, #list do
        acc = fn(acc, list[i])
    end
    return acc
end

--- First element matching `fn`, or nil.
function util.find(list: { any }, fn: (any) -> boolean): any
    for i = 1, #list do
        if fn(list[i]) then
            return list[i], i
        end
    end
    return nil
end

--- Copy of an array sorted by `less` (stable enough for our use: ties keep input order).
function util.sorted(list: { any }, less: (any, any) -> boolean): { any }
    local out = {}
    for i = 1, #list do
        out[i] = list[i]
    end
    table.sort(out, less)
    return out
end

return util

end
__M["Marvin.core.present"] = function()
--!nonstrict
--[[
    marvin/core/present.luau
    Presentation decisions that the decoded script embedded in its renderer,
    rebuilt as pure functions so the UI layer only maps them to Instances.

    Legacy parity:
      * mutationNames      (UNKNOWN.lua:3022-3044): normalise a mutation
        string into canonical display names, golden/silver/rainbow first
      * weightPresentation (UNKNOWN.lua:2998-3020): format a weight (kg) or
        scale (x) value and classify it into a colour band; the band names
        replace the legacy Color3 values so the core stays engine-free
      * joinPresentation   (UNKNOWN.lua:3250-3260): the JOIN button label and
        enabled state (TAKEN / FULL / HERE / JOINING / JOIN)

    Pure module: no Roblox API, no clock.
]]

local util = __require("Marvin.core.util")

local present = {}

-- Rarity menu (legacy rarityOptions, UNKNOWN.lua:1626). Any sorts first.
present.RARITY_ORDER = { 0, 6, 7, 8, 9, 10 }
present.RARITY_NAMES = {
    [0] = "Any",
    [6] = "Mythic",
    [7] = "Cosmic",
    [8] = "Secret",
    [9] = "Eternal",
    [10] = "Divine",
}

-- Trim trailing zeros of a fixed-decimal string: "1.50" -> "1.5".
local function trimZeros(s: string): string
    if string.find(s, ".", 1, true) == nil then
        return s
    end
    local trimmed = string.gsub(s, "0+$", "")
    trimmed = string.gsub(trimmed, "%.$", "")
    if trimmed == "" or trimmed == "-" then
        return "0"
    end
    return trimmed
end

--- Canonical mutation display names. Event eggs report no mutations; entries
--- whose traits are unknown report exactly { "Unknown" }; "none"/"normal"
--- report an empty list. Accepts the legacy field names (mutations,
--- mutationText) plus the release field `mutation`.
function present.mutationNames(entry: any): { string }
    if type(entry) ~= "table" then
        return {}
    end
    if entry.isEvent == true or entry.source == "event" then
        return {}
    end
    local raw = tostring(entry.mutations or entry.mutationText or entry.mutation or "")
    raw = string.gsub(raw, "%s*%[[^%]]*%]", "")
    raw = string.match(raw, "^%s*(.-)%s*$") or ""
    raw = string.gsub(raw, "^[Mm]utation[sS]?%s*:%s*", "")
    local lower = string.lower(raw)
    if entry.traitsKnown == false
        or string.find(lower, "unknown", 1, true)
        or string.find(lower, "unverified", 1, true) then
        return { "Unknown" }
    end
    if raw == "" or lower == "none" or lower == "normal" or lower == "none (explicit data)" then
        return {}
    end
    local result, seen = {}, {}
    for token in string.gmatch(raw, "[^,;|+]+") do
        local name = string.match(token, "^%s*(.-)%s*$") or ""
        local key = string.lower(name)
        if key == "gold" or key == "golden" then
            name, key = "Golden", "golden"
        elseif key == "silver" then
            name = "Silver"
        elseif key == "rainbow" then
            name = "Rainbow"
        end
        if name ~= "" and not seen[key] then
            table.insert(result, name)
            seen[key] = true
        end
    end
    local order = { golden = 1, silver = 2, rainbow = 3 }
    table.sort(result, function(a, b)
        local left = order[string.lower(a)] or 4
        local right = order[string.lower(b)] or 4
        if left ~= right then
            return left < right
        end
        return string.lower(a) < string.lower(b)
    end)
    return result
end

--- Weight/scale text plus a colour band. Bands: "low" (<0.60), "mid"
--- (<0.80), "high" (>2.50), "neutral" (otherwise and for kg and compact
--- values), "none" (unusable value, text is an em dash).
function present.weightBand(entry: any): (string, string)
    if type(entry) ~= "table" then
        return "—", "none"
    end
    local isKg = type(entry.weight) == "number"
    local value = isKg and entry.weight or entry.scale
    if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
        return "—", "none"
    end
    local compact = value >= 1000
    local number
    if value >= 1e15 then
        number = string.format("%.2g", value)
    elseif value >= 1e12 then
        number = trimZeros(string.format("%.2f", value / 1e12)) .. "T"
    elseif value >= 1e9 then
        number = trimZeros(string.format("%.2f", value / 1e9)) .. "B"
    elseif value >= 1e6 then
        number = trimZeros(string.format("%.2f", value / 1e6)) .. "M"
    elseif compact then
        number = trimZeros(string.format("%.2f", value / 1000)) .. "K"
    else
        number = string.format("%.2f", value)
    end
    local band = "neutral"
    if not isKg and not compact then
        if value < 0.60 then
            band = "low"
        elseif value < 0.80 then
            band = "mid"
        elseif value > 2.50 then
            band = "high"
        end
    end
    return (isKg and number .. " KG" or "×" .. number), band
end

--- JOIN button presentation. ctx:
---   currentJob  boolean  entry belongs to the caller's own server
---   myServer    boolean  the panel is in the local-only scope
---   joining     boolean  a join is in flight
---   joiningKey  string?  key of the entry being joined
--- Returns (label, enabled).
function present.joinState(entry: any, ctx: any): (string, boolean)
    local options = type(ctx) == "table" and ctx or {}
    local record = type(entry) == "table" and entry or {}
    local here = options.currentJob == true or record.isLocal == true
    if record.takenConfirmed == true then
        return "TAKEN", false
    end
    if options.myServer == true and here then
        return "HERE", false
    end
    if record.full == true or record.unavailable == true then
        return "FULL", false
    end
    if here then
        return "HERE", false
    end
    if options.joining == true and options.joiningKey ~= nil and record.key == options.joiningKey then
        return "JOINING", false
    end
    return "JOIN", true
end

--- Convenience: compact rate text with the "/s" suffix, or "unknown".
--- Values are never invented; a missing rate stays missing.
function present.rateText(rate: any): string
    local n = util.tonumberSafe(rate)
    if n == nil then
        return "unknown"
    end
    if n == 0 then
        return "0/s"
    end
    local sign = ""
    if n < 0 then
        sign, n = "-", -n
    end
    for _, spec in ipairs({
        { 1e18, "Qi" }, { 1e15, "Qa" }, { 1e12, "T" },
        { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" },
    }) do
        if n >= spec[1] then
            return sign .. trimZeros(string.format("%.2f", n / spec[1])) .. spec[2] .. "/s"
        end
    end
    return sign .. trimZeros(string.format("%.2f", n)) .. "/s"
end

return present

end
__M["Marvin.core.ratelimit"] = function()
--!nonstrict
-- Token bucket and bounded debounce with caller-supplied monotonic clocks.
local util = __require("Marvin.core.util")
local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new(ratePerSecond: number, burst: number?)
    local rate = util.clamp(util.tonumberSafe(ratePerSecond) or 1, 0.0001, 10000)
    local capacity = util.clamp(util.tonumberSafe(burst) or rate, 1, 10000)
    return setmetatable({ rate = rate, capacity = capacity, tokens = capacity, updatedAt = nil }, RateLimiter)
end

function RateLimiter:refill(now: number)
    if not util.isFinite(now) then return end
    if self.updatedAt == nil then self.updatedAt = now; return end
    local elapsed = now - self.updatedAt
    if elapsed <= 0 then return end
    self.tokens = math.min(self.capacity, self.tokens + elapsed * self.rate)
    self.updatedAt = now
end

function RateLimiter:allow(now: number, cost: number?): boolean
    local amount = cost == nil and 1 or cost
    if not util.isFinite(now) or not util.isFinite(amount) or amount <= 0 or amount > self.capacity then
        return false
    end
    self:refill(now)
    if self.tokens < amount then return false end
    self.tokens -= amount
    return true
end

function RateLimiter:retryAfter(now: number, cost: number?): number
    local amount = cost == nil and 1 or cost
    if not util.isFinite(now) or not util.isFinite(amount) or amount <= 0 or amount > self.capacity then
        return math.huge
    end
    self:refill(now)
    return math.max(0, (amount - self.tokens) / self.rate)
end

local Debouncer = {}
Debouncer.__index = Debouncer
function Debouncer.new(windowSeconds: number)
    return setmetatable({ window = util.clamp(util.tonumberSafe(windowSeconds) or 0, 0, 3600), lastRun = {}, maxKeys = 256 }, Debouncer)
end
function Debouncer:shouldRun(now: number, key: string?): boolean
    local k = key or "default"
    if not util.isFinite(now) or type(k) ~= "string" or #k > 128 then return false end
    local last = self.lastRun[k]
    if last ~= nil and now - last < self.window then return false end
    if last == nil then
        local count, oldestKey, oldest = 0, nil, math.huge
        for item, at in pairs(self.lastRun) do
            if now - at >= self.window then
                self.lastRun[item] = nil
            else
                count += 1
                if at < oldest then oldest, oldestKey = at, item end
            end
        end
        if count >= self.maxKeys and oldestKey then self.lastRun[oldestKey] = nil end
    end
    self.lastRun[k] = now
    return true
end
function Debouncer:reset(key: string?) self.lastRun[key or "default"] = nil end
return { RateLimiter = RateLimiter, Debouncer = Debouncer }

end

-- ============================ client entry ============================
--!nonstrict
-- MARVIN first-party client lifecycle. Everything is local-only until the
-- player explicitly opts in through the panel; no background traffic, no
-- persistence, no key gate, no external HTTP.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

-- Standalone bundle: modules are embedded below, so there is nothing to
-- wait for in ReplicatedStorage. If this place ALSO has the first-party
-- install, its server feed is used; otherwise the finder runs local-only.
local installed = ReplicatedStorage:FindFirstChild("Marvin")

local Finder = __require("Marvin.product.Finder")
local ClientSession = __require("Marvin.product.ClientSession")
local FieldSource = __require("Marvin.adapters.FieldSource")
local ClientPrefs = __require("Marvin.adapters.Roblox.ClientPrefs")
local FinderPanel = __require("Marvin.ui.FinderPanel")

-- Absent on private/reserved servers and Studio play-tests: stay local-only.
-- Absent on private/reserved servers, Studio play-tests, and places
-- without the owner install: stay local-only (no feed, no joins).
local remote = installed and installed:WaitForChild("MarvinRemote", 15) or nil
local player = Players.LocalPlayer

local finder = Finder.new({
    now = os.clock,
    source = function() return FieldSource.collect(CollectionService, workspace) end,
    currentTarget = game.JobId ~= "" and game.JobId or nil, -- never join our own server
})

local session = ClientSession.new({
    finder = finder,
    now = os.clock,
    send = function(message)
        if remote == nil then return false end
        remote:FireServer(message)
        return true
    end,
    noteTarget = ClientPrefs.noteTarget, -- hop-safe redirect detection
})

if remote then
    remote.OnClientEvent:Connect(function(message) session:handle(message) end)
end

local panel = FinderPanel.new(player, finder, session)
panel:bindHotkey(UserInputService, Enum.KeyCode.F) -- toggle visibility; panel starts visible

-- Smart Join persistence (documented TeleportService settings): the minimum
-- value is restored after a server hop; consent itself is never persisted.
local savedPrefs = ClientPrefs.load()
if savedPrefs.smartJoinMinValue then
    finder:setThreshold("autoJoinMinValue", savedPrefs.smartJoinMinValue)
end
-- If Roblox redirected the previous join (target full or shut down), that
-- target is skipped for the failure TTL (legacy UNKNOWNLastTargetJobId).
local redirected = ClientPrefs.consumeRedirect(game.JobId)
if redirected then
    finder:noteJoinFailed(redirected)
    panel.flash = "Roblox redirected the last join; that server is skipped for 3 minutes."
end
local lastSavedMin = finder.preferences.autoJoinMinValue
local lastSavedEnabled = finder.smartJoin

local alive = true
task.spawn(function()
    while alive do
        finder:refresh()
        panel:render()
        task.wait(4)
    end
end)
task.spawn(function()
    while alive do
        session:tick()
        panel:renderStatus()
        -- Persist Smart Join preferences when they change (2s cadence check).
        if finder.smartJoin ~= lastSavedEnabled
            or finder.preferences.autoJoinMinValue ~= lastSavedMin then
            lastSavedEnabled = finder.smartJoin
            lastSavedMin = finder.preferences.autoJoinMinValue
            ClientPrefs.saveSmartJoin(lastSavedEnabled, lastSavedMin)
        end
        task.wait(2)
    end
end)

game:BindToClose(function()
    alive = false
    session:stop() -- revocation is best-effort; the server lease expires anyway
end)
