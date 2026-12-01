--!nonstrict
-- Owner-provided observations only. Missing is distinct from zero. Identity
-- does not include mutable rate or traits, and dedupe uses newest observation.
local util = require(if script then script.Parent.util else "./util")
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
