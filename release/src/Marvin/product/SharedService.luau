--!nonstrict
-- Server-side, owner-authorized public-server directory. All I/O, clock,
-- player presence and teleport operations are injected. The real adapter uses
-- Roblox MemoryStore and TeleportService, not external HTTP.
-- Adapter contract: signal failure by throwing or returning exactly `false`.
-- A nil return counts as success because Roblox async APIs return nothing.
local parent = if script then script.Parent.Parent else nil
local util = require(if parent then parent.core.util else "../core/util")
local validate = require(if parent then parent.core.validate else "../core/validate")
local RateLimiter = require(if parent then parent.core.ratelimit else "../core/ratelimit").RateLimiter
local Scanner = require(if script then script.Parent.Scanner else "./Scanner")
local SharedService = {}
SharedService.__index = SharedService
SharedService.TTL = 45
SharedService.LEASE = 30
SharedService.MAX_SERVERS = 20
SharedService.MAX_PER_SERVER = 10

local function jobId(value)
    if type(value) ~= "string" or #value ~= 36 then return false end
    return string.match(value, "^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end
SharedService.validJobId = jobId

local function validRow(self, key, row, now)
    if not jobId(key) or key == self.jobId or type(row) ~= "table"
        or row.version ~= 1 or row.public ~= true or row.placeId ~= self.placeId
        or type(row.entries) ~= "table" or #row.entries > SharedService.MAX_PER_SERVER then return nil end
    local observedAt = util.tonumberSafe(row.observedAt)
    local players = util.tonumberSafe(row.players)
    local capacity = util.tonumberSafe(row.capacity)
    if not observedAt or observedAt > now + 5 or now - observedAt > SharedService.TTL
        or not players or players < 0 or players ~= math.floor(players)
        or not capacity or capacity < 1 or capacity > 700 or capacity ~= math.floor(capacity)
        or players >= capacity then return nil end
    local cleaned = {}
    for _, raw in ipairs(row.entries) do
        if type(raw) == "table" then
            local safe, _ = validate.normaliseEntry({ key = raw.key, name = raw.name, rate = raw.rate,
                provenance = raw.provenance, mutation = raw.mutation, mutationMultiplier = raw.mutationMultiplier,
                rarityTier = raw.rarityTier })
            if safe and safe.rate and safe.rate > 0 and not safe.unresolved then table.insert(cleaned, safe) end
        end
    end
    if #cleaned == 0 then return nil end
    return { key = key, observedAt = observedAt, entries = cleaned }
end

function SharedService.new(deps: any)
    assert(type(deps) == "table" and type(deps.now) == "function", "clock required")
    local public = deps.isPublic == true and jobId(deps.jobId)
        and type(deps.placeId) == "number" and deps.placeId > 0 and deps.placeId == math.floor(deps.placeId)
    return setmetatable({
        now = deps.now, store = deps.store, snapshot = deps.snapshot, counts = deps.counts,
        teleport = deps.teleport, present = deps.present or function() return true end,
        jobId = deps.jobId, placeId = deps.placeId, isPublic = public == true,
        allowRead = public == true and deps.allowRead == true,
        allowPublish = public == true and deps.allowPublish == true,
        allowJoin = public == true and deps.allowJoin == true,
        states = {}, published = false, publishing = false,
    }, SharedService)
end

local function liveConsent(self, state, purpose)
    return state ~= nil and state[purpose] == true and self.now() < state.expiresAt
end
function SharedService:_state(player)
    if player == nil then return nil end
    local state = self.states[player]
    if not state then
        state = { sequence = -1, generation = 0, read = false, share = false, expiresAt = 0,
            feedLimiter = RateLimiter.new(0.1, 1), joinLimiter = RateLimiter.new(1/12, 1),
            consentLimiter = RateLimiter.new(1, 4), targets = {}, feedEpoch = 0, readVersion = 0, joinVersion = 0,
            reading = false, joining = false }
        self.states[player] = state
    end
    return state
end

-- Latest sequence wins, including during asynchronous read/join operations.
function SharedService:setConsent(player: any, seq: any, read: any, share: any): (boolean, any)
    local state = self:_state(player)
    if not state or not util.isFinite(seq) or seq < 0 or seq > 9e15 or seq ~= math.floor(seq) or seq <= state.sequence
        or type(read) ~= "boolean" or type(share) ~= "boolean" then return false, "invalid_consent" end
    local nextRead = self.allowRead and read or false
    local nextShare = self.allowPublish and share or false
    -- Revocation must never be delayed by an exhausted consent limiter.
    local revoking = (state.read and not nextRead) or (state.share and not nextShare) or (not read and not share)
    if not revoking and not state.consentLimiter:allow(self.now()) then return false, "rate_limited" end
    state.sequence = seq
    if state.read ~= nextRead or state.share ~= nextShare then state.generation += 1 end
    state.read, state.share = nextRead, nextShare
    state.expiresAt = self.now() + SharedService.LEASE
    if not nextRead then
        table.clear(state.targets)
        state.readVersion += 1
        state.joinVersion += 1
    end
    return true, { read = nextRead, share = nextShare, sequence = seq, leaseSeconds = SharedService.LEASE }
end
function SharedService:removePlayer(player: any)
    self.states[player] = nil
end
function SharedService:_sharing(): boolean
    if not self.allowPublish then return false end
    for player, state in pairs(self.states) do
        if self.present(player) and liveConsent(self, state, "share") then return true end
    end
    return false
end

local function removePublished(self)
    if type(self.store) ~= "table" or type(self.store.remove) ~= "function" then return false end
    local ok, refused = pcall(self.store.remove, self.jobId)
    -- Do not repeatedly send after revocation. A failed removal has a TTL bound.
    self.published = false
    return ok and refused ~= false
end

-- Called periodically by the server only while sharing, or once for revocation.
-- At most one operation is in flight. A late write after revocation is removed
-- best-effort; a failed deletion still expires under the MemoryStore TTL.
function SharedService:publish(): (boolean, string)
    if self.publishing then return false, "in_flight" end
    if not self:_sharing() then
        if self.published then
            self.publishing = true
            local removed = removePublished(self)
            self.publishing = false
            return removed, removed and "removed" or "remove_failed_ttl"
        end
        return false, "disabled"
    end
    if type(self.store) ~= "table" or type(self.store.set) ~= "function"
        or type(self.snapshot) ~= "function" or type(self.counts) ~= "function" then return false, "unavailable" end
    self.publishing = true
    local okSnapshot, raw = pcall(self.snapshot)
    local okCounts, players, capacity = pcall(self.counts)
    if not okSnapshot or type(raw) ~= "table" or not okCounts then
        self.publishing = false
        return false, "snapshot_failed"
    end
    local scan = Scanner.scan(raw, self.now())
    local entries = {}
    for _, e in ipairs(scan.entries) do
        if e.rate and e.rate > 0 and not e.unresolved then
            table.insert(entries, { key = e.key, name = e.name, rate = e.rate, provenance = e.provenance,
                mutation = e.mutation, mutationMultiplier = e.mutationMultiplier, rarityTier = e.rarityTier })
        end
    end
    table.sort(entries, function(a, b) return a.rate > b.rate end)
    while #entries > SharedService.MAX_PER_SERVER do table.remove(entries) end
    players, capacity = util.tonumberSafe(players), util.tonumberSafe(capacity)
    if not players or players < 0 or players ~= math.floor(players) or not capacity or capacity < 1
        or capacity > 700 or capacity ~= math.floor(capacity) or players >= capacity or #entries == 0 then
        if self.published then removePublished(self) end
        self.publishing = false
        return false, "nothing_shareable"
    end
    if not self:_sharing() then self.publishing = false; return false, "cancelled" end
    local row = { version = 1, public = true, placeId = self.placeId, observedAt = self.now(),
        players = players, capacity = capacity, entries = entries }
    local okSet, refused = pcall(self.store.set, self.jobId, row, SharedService.TTL)
    local written = okSet and refused ~= false
    if written then self.published = true end
    if not self:_sharing() then
        -- The write may have completed after revocation or thrown after a side effect.
        removePublished(self)
        self.publishing = false
        return false, "cancelled"
    end
    self.publishing = false
    return written, written and "published" or "publish_failed"
end

function SharedService:cancelRead(player: any)
    local state = self.states[player]
    if state then state.readVersion += 1 end
end
function SharedService:readFeed(player: any): (boolean, any)
    local state = self.states[player]
    if not self.allowRead or not liveConsent(self, state, "read") or not self.present(player) then return false, "disabled" end
    if state.reading then return false, "in_flight" end
    if not state.feedLimiter:allow(self.now()) then return false, "rate_limited" end
    if type(self.store) ~= "table" or type(self.store.list) ~= "function" then return false, "unavailable" end
    state.reading = true
    local generation, version = state.generation, state.readVersion
    local ok, rows = pcall(self.store.list, SharedService.MAX_SERVERS)
    state.reading = false
    if self.states[player] ~= state or state.generation ~= generation or state.readVersion ~= version
        or not liveConsent(self, state, "read") or not self.present(player) then return false, "cancelled" end
    if not ok or type(rows) ~= "table" or #rows > SharedService.MAX_SERVERS then return false, "feed_failed" end
    local now, result, targets = self.now(), {}, {}
    state.feedEpoch = state.feedEpoch % 1000000 + 1
    for index, raw in ipairs(rows) do
        local row = type(raw) == "table" and validRow(self, raw.key, raw.value, now) or nil
        if row then
            local handle = "f" .. tostring(state.feedEpoch) .. ":" .. tostring(index)
            local allowedKeys = {}
            for _, entry in ipairs(row.entries) do
                allowedKeys[entry.key] = true
                table.insert(result, { key = entry.key, name = entry.name, rate = entry.rate,
                    provenance = entry.provenance, mutation = entry.mutation, mutationMultiplier = entry.mutationMultiplier,
                    rarityTier = entry.rarityTier, ageSeconds = math.max(0, now - row.observedAt), target = handle })
            end
            targets[handle] = { jobId = row.key, observedAt = row.observedAt, keys = allowedKeys }
        end
    end
    state.targets = targets
    return true, result
end

function SharedService:cancelJoin(player: any)
    local state = self.states[player]
    if state then state.joinVersion += 1 end
end
function SharedService:join(player: any, handle: any, key: any, minimum: any, mode: any): (boolean, string)
    local state = self.states[player]
    if not self.allowJoin or not self.allowRead or not liveConsent(self, state, "read")
        or not self.present(player) then return false, "disabled" end
    if state.joining then return false, "in_flight" end
    if not state.joinLimiter:allow(self.now()) then return false, "rate_limited" end
    if type(handle) ~= "string" or #handle > 64 or not validate.id(key)
        or not util.isFinite(minimum) or minimum < 1e9 or minimum > 50e9
        or (mode ~= "manual" and mode ~= "smart") then return false, "invalid_request" end
    local target = state.targets[handle]
    if not target or not target.keys[key] or self.now() - target.observedAt > SharedService.TTL then
        return false, "unlisted_or_stale"
    end
    if type(self.store) ~= "table" or type(self.store.get) ~= "function" or type(self.teleport) ~= "function" then
        return false, "unavailable"
    end
    state.joining = true
    local generation, version = state.generation, state.joinVersion
    local ok, value = pcall(self.store.get, target.jobId)
    if self.states[player] ~= state or state.generation ~= generation or state.joinVersion ~= version
        or not liveConsent(self, state, "read") or not self.present(player) then
        state.joining = false; return false, "cancelled"
    end
    local row = ok and validRow(self, target.jobId, value, self.now()) or nil
    local chosen = nil
    if row then
        for _, entry in ipairs(row.entries) do if entry.key == key then chosen = entry; break end end
    end
    if not chosen or chosen.rate < minimum then state.joining = false; return false, "target_changed" end
    if mode == "smart" then
        local scanOk, raw = pcall(self.snapshot)
        if not scanOk or type(raw) ~= "table" then state.joining = false; return false, "local_scan_failed" end
        local scan = Scanner.scan(raw, self.now())
        for _, entry in ipairs(scan.entries) do
            if entry.rate and not entry.unresolved and entry.rate >= chosen.rate then
                state.joining = false; return false, "local_not_worse"
            end
        end
    end
    if self.states[player] ~= state or state.generation ~= generation or state.joinVersion ~= version
        or not liveConsent(self, state, "read") or not self.present(player) then
        state.joining = false; return false, "cancelled"
    end
    -- A successful call means only that Roblox accepted a request, not arrival.
    local okTeleport, refused = pcall(self.teleport, player, target.jobId)
    local issued = okTeleport and refused ~= false
    state.joining = false
    return issued, issued and "issued_not_arrived" or "teleport_failed"
end
return SharedService
