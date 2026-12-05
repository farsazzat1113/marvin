--!nonstrict
-- Selection is advisory. Server-side authorization and Roblox teleport checks
-- must still occur immediately before an actual join request.
local util = require(if script then script.Parent.Parent.core.util else "../core/util")
local scoring = require(if script then script.Parent.Parent.core.scoring else "../core/scoring")
local smartjoin = require(if script then script.Parent.Parent.core.smartjoin else "../core/smartjoin")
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
