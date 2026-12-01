--!nonstrict
--[[
    marvin/core/ratelimit.luau
    Token bucket + debounce, with the clock injected.

    The production script rate-limits by deleting/keeping flags (`joinBusy`,
    `networkBusy`, `errorLimited`) in several different places, which is both
    duplicated and easy to get wrong (a timed-out request can leave the flag set
    forever). A single auditable primitive removes that class of bug.
]]

local RateLimiter = {}
RateLimiter.__index = RateLimiter

--- @param ratePerSecond  tokens replenished per second
--- @param burst          bucket size (defaults to ratePerSecond, min 1)
function RateLimiter.new(ratePerSecond: number, burst: number?)
    local rate = math.max(ratePerSecond or 1, 0.0001)
    local capacity = math.max(burst or ratePerSecond or 1, 1)
    return setmetatable({
        rate = rate,
        capacity = capacity,
        tokens = capacity,
        updatedAt = nil, -- set on first use so we never need a clock at construction
    }, RateLimiter)
end

--- Replenish based on elapsed `now` (seconds, monotonic).
function RateLimiter:refill(now: number): ()
    if self.updatedAt == nil then
        self.updatedAt = now
        return
    end
    local elapsed = now - self.updatedAt
    if elapsed <= 0 then
        return
    end
    self.tokens = math.min(self.capacity, self.tokens + elapsed * self.rate)
    self.updatedAt = now
end

--- Try to spend `cost` tokens. Returns true when the action may proceed.
function RateLimiter:allow(now: number, cost: number?): boolean
    local amount = cost or 1
    self:refill(now)
    if self.tokens >= amount then
        self.tokens -= amount
        return true
    end
    return false
end

--- Seconds until `cost` tokens are available (0 when allowed right now).
function RateLimiter:retryAfter(now: number, cost: number?): number
    local amount = cost or 1
    self:refill(now)
    if self.tokens >= amount then
        return 0
    end
    return (amount - self.tokens) / self.rate
end

local Debouncer = {}
Debouncer.__index = Debouncer

--- Collapse bursts: `shouldRun(now, key)` returns true at most once per window.
function Debouncer.new(windowSeconds: number)
    return setmetatable({
        window = math.max(windowSeconds or 0, 0),
        lastRun = {},
    }, Debouncer)
end

function Debouncer:shouldRun(now: number, key: string?): boolean
    local k = key or "default"
    local last = self.lastRun[k]
    if last ~= nil and now - last < self.window then
        return false
    end
    self.lastRun[k] = now
    return true
end

function Debouncer:reset(key: string?): ()
    self.lastRun[key or "default"] = nil
end

return {
    RateLimiter = RateLimiter,
    Debouncer = Debouncer,
}
