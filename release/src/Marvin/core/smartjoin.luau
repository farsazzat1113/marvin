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

local util = require(if script then script.Parent.util else "./util")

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
