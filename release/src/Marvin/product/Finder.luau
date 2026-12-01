--!nonstrict
-- Engine-agnostic controller. Roblox input, UI, clock and communication live
-- in adapters; this module owns only session state and validated observations.
local parent = if script then script.Parent.Parent else nil
local config = require(if parent then parent.core.config else "../core/config")
local parse = require(if parent then parent.core.parse else "../core/parse")
local stats = require(if parent then parent.core.stats else "../core/stats")
local scoring = require(if parent then parent.core.scoring else "../core/scoring")
local validate = require(if parent then parent.core.validate else "../core/validate")
local Ring = require(if parent then parent.core.ringbuffer else "../core/ringbuffer")
local log = require(if parent then parent.core.log else "../core/log")
local Scanner = require(if script then script.Parent.Scanner else "./Scanner")
local Selection = require(if script then script.Parent.Selection else "./Selection")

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
    self.logger:info("feed_received", { count = #checked.entries, rejected = checked.rejected })
    return true, nil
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
    local history = self.history:toArray()
    return {
        rows = scoring.rank(shown), status = self.status, truncated = self.truncated,
        quality = self.quality, summary = self.summary, trend = stats.trend(history),
        historyCount = #history, scope = self.scope, readConsent = self.readConsent,
        shareConsent = self.shareConsent, smartJoin = self.smartJoin,
    }
end
function Finder:choose(): any
    if not self.alive or not self.readConsent then return { action = "none", reason = "feed_disabled" } end
    return Selection.choose(self.localEntries, self.sharedEntries, self.preferences.autoJoinMinValue, self.now())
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
