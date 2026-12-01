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

local util = require(if script then script.Parent.util else "./util")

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
