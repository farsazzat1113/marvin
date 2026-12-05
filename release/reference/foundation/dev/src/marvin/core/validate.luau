--!nonstrict
--[[
    marvin/core/validate.luau
    Schema validation, sanitisation and de-duplication for egg entries.

    Backs advertised features #15 (missing data), #16 (invalid data),
    #17 (duplicate intelligence) and #20 (scan accuracy report) with real,
    testable behaviour instead of a description.

    Rules:
      * a numeric field that is NaN/inf/negative is treated as *missing*, not as 0
      * an entry without a usable rate is rejected (it can never be ranked)
      * duplicates are detected on a caller-supplied identity signature
      * every rejection/repair is reported, never silently swallowed
]]

local util = require("./util")

local validate = {}

validate.REQUIRED = { "key", "rate" }

--- Build the dedupe signature for an entry.
--- Only identity fields matter; rate/latency changes must not create a new key.
function validate.signature(entry: any): string
    local parts = {
        entry.key or entry.name or "?",
        entry.mutation or "",
        entry.uid or "",
        entry.serverId or entry.jobId or "",
    }
    return util.signature(table.unpack(parts))
end

--- Sanitise a raw entry.
--- Returns (entry, issues): entry is nil when the record is unusable.
--- `issues` is an array of { code, field, detail }.
function validate.normaliseEntry(raw: any): (any?, { { code: string, field: string, detail: string? } })
    local issues = {}
    if type(raw) ~= "table" then
        return nil, { { code = "not-a-table", field = "-", detail = typeof(raw) } }
    end

    local entry = {}

    -- identity ------------------------------------------------------------
    local key = raw.key or raw.name or raw.id
    if type(key) ~= "string" or key == "" then
        table.insert(issues, { code = "missing", field = "key" })
        return nil, issues
    end
    entry.key = key
    entry.name = type(raw.name) == "string" and raw.name or key

    -- numbers -------------------------------------------------------------
    local rate = util.tonumberSafe(raw.rate)
    if rate == nil or rate <= 0 then
        table.insert(issues, {
            code = rate == nil and "invalid-number" or "non-positive",
            field = "rate",
            detail = tostring(raw.rate),
        })
        return nil, issues
    end
    entry.rate = rate

    local multiplier = util.tonumberSafe(raw.mutationMultiplier)
    if multiplier == nil or multiplier < 1 then
        if raw.mutationMultiplier ~= nil then
            table.insert(issues, { code = "invalid-number", field = "mutationMultiplier" })
        end
        multiplier = 1
    end
    entry.mutationMultiplier = multiplier

    local tier = util.tonumberSafe(raw.rarityTier)
    if tier == nil or tier < 1 or tier > 5 then
        if raw.rarityTier ~= nil then
            table.insert(issues, { code = "out-of-range", field = "rarityTier" })
        end
        tier = 1
    end
    entry.rarityTier = math.floor(tier)

    local latency = util.tonumberSafe(raw.latencyMs)
    if latency == nil or latency < 0 then
        if raw.latencyMs ~= nil then
            table.insert(issues, { code = "negative", field = "latencyMs" })
        end
        latency = 0
    end
    entry.latencyMs = latency

    -- pass-through identity fields ---------------------------------------
    entry.uid = type(raw.uid) == "string" and raw.uid or nil
    entry.mutation = type(raw.mutation) == "string" and raw.mutation or nil
    entry.serverId = type(raw.serverId) == "string" and raw.serverId
        or (type(raw.jobId) == "string" and raw.jobId or nil)
    entry.unresolved = raw.unresolved == true
    entry.seenAt = util.tonumberSafe(raw.seenAt)

    return entry, issues
end

--- Normalise a whole list.
--- Returns { entries, rejected, issues, duplicates }
function validate.normaliseAll(raws: { any }): {
    entries: { any },
    rejected: number,
    issues: { any },
    duplicates: number,
}
    local entries, issues = {}, {}
    local seen = {}
    local rejected, duplicates = 0, 0

    for index, raw in ipairs(raws or {}) do
        local entry, entryIssues = validate.normaliseEntry(raw)
        if entry == nil then
            rejected += 1
            for _, issue in ipairs(entryIssues) do
                issue.index = index
                table.insert(issues, issue)
            end
        else
            local signature = validate.signature(entry)
            if seen[signature] then
                duplicates += 1
                -- keep the fresher record: newer seenAt wins, otherwise the better rate
                local previous = seen[signature]
                local previousSeen = util.tonumberSafe(previous.seenAt) or 0
                local newSeen = util.tonumberSafe(entry.seenAt) or 0
                if newSeen >= previousSeen and entry.rate >= previous.rate then
                    seen[signature] = entry
                end
            else
                seen[signature] = entry
                table.insert(entries, entry)
            end
        end
    end

    -- resolve the dedupe wins back into the output array
    local resolved, emitted = {}, {}
    for _, entry in ipairs(entries) do
        local signature = validate.signature(entry)
        local winner = seen[signature]
        if winner and not emitted[signature] then
            emitted[signature] = true
            table.insert(resolved, winner)
        end
    end

    return {
        entries = resolved,
        rejected = rejected,
        issues = issues,
        duplicates = duplicates,
    }
end

--- Accuracy report for one scan pass (feature #20).
--- coverage = share of scanned models that produced a usable entry.
function validate.accuracyReport(input: {
    scanned: number,
    usable: number,
    anomalies: number?,
    duplicates: number?,
    latencyMs: number?,
}): {
    coverage: number,
    anomalies: number,
    duplicates: number,
    latencyMs: number,
    grade: string,
}
    local scanned = math.max(util.tonumberSafe(input.scanned) or 0, 0)
    local usable = math.max(util.tonumberSafe(input.usable) or 0, 0)
    local coverage = scanned > 0 and util.clamp(usable / scanned, 0, 1) or 0
    local anomalies = math.max(util.tonumberSafe(input.anomalies) or 0, 0)
    local duplicates = math.max(util.tonumberSafe(input.duplicates) or 0, 0)
    local latencyMs = math.max(util.tonumberSafe(input.latencyMs) or 0, 0)

    local grade = "poor"
    if coverage >= 0.95 and anomalies == 0 then
        grade = "excellent"
    elseif coverage >= 0.8 then
        grade = "good"
    elseif coverage >= 0.5 then
        grade = "fair"
    end

    return {
        coverage = util.round(coverage * 100, 1),
        anomalies = anomalies,
        duplicates = duplicates,
        latencyMs = latencyMs,
        grade = grade,
    }
end

return validate
