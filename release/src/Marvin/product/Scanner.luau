--!nonstrict
-- Adapts only records deliberately exposed by the experience owner.
local parse = require(if script then script.Parent.Parent.core.parse else "../core/parse")
local validate = require(if script then script.Parent.Parent.core.validate else "../core/validate")
local stats = require(if script then script.Parent.Parent.core.stats else "../core/stats")
local util = require(if script then script.Parent.Parent.core.util else "../core/util")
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
