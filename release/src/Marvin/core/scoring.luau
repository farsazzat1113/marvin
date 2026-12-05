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

local util = require(if script then script.Parent.util else "./util")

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
