--!nonstrict
-- Token bucket and bounded debounce with caller-supplied monotonic clocks.
local util = require(if script then script.Parent.util else "./util")
local RateLimiter = {}
RateLimiter.__index = RateLimiter

function RateLimiter.new(ratePerSecond: number, burst: number?)
    local rate = util.clamp(util.tonumberSafe(ratePerSecond) or 1, 0.0001, 10000)
    local capacity = util.clamp(util.tonumberSafe(burst) or rate, 1, 10000)
    return setmetatable({ rate = rate, capacity = capacity, tokens = capacity, updatedAt = nil }, RateLimiter)
end

function RateLimiter:refill(now: number)
    if not util.isFinite(now) then return end
    if self.updatedAt == nil then self.updatedAt = now; return end
    local elapsed = now - self.updatedAt
    if elapsed <= 0 then return end
    self.tokens = math.min(self.capacity, self.tokens + elapsed * self.rate)
    self.updatedAt = now
end

function RateLimiter:allow(now: number, cost: number?): boolean
    local amount = cost == nil and 1 or cost
    if not util.isFinite(now) or not util.isFinite(amount) or amount <= 0 or amount > self.capacity then
        return false
    end
    self:refill(now)
    if self.tokens < amount then return false end
    self.tokens -= amount
    return true
end

function RateLimiter:retryAfter(now: number, cost: number?): number
    local amount = cost == nil and 1 or cost
    if not util.isFinite(now) or not util.isFinite(amount) or amount <= 0 or amount > self.capacity then
        return math.huge
    end
    self:refill(now)
    return math.max(0, (amount - self.tokens) / self.rate)
end

local Debouncer = {}
Debouncer.__index = Debouncer
function Debouncer.new(windowSeconds: number)
    return setmetatable({ window = util.clamp(util.tonumberSafe(windowSeconds) or 0, 0, 3600), lastRun = {}, maxKeys = 256 }, Debouncer)
end
function Debouncer:shouldRun(now: number, key: string?): boolean
    local k = key or "default"
    if not util.isFinite(now) or type(k) ~= "string" or #k > 128 then return false end
    local last = self.lastRun[k]
    if last ~= nil and now - last < self.window then return false end
    if last == nil then
        local count, oldestKey, oldest = 0, nil, math.huge
        for item, at in pairs(self.lastRun) do
            if now - at >= self.window then
                self.lastRun[item] = nil
            else
                count += 1
                if at < oldest then oldest, oldestKey = at, item end
            end
        end
        if count >= self.maxKeys and oldestKey then self.lastRun[oldestKey] = nil end
    end
    self.lastRun[k] = now
    return true
end
function Debouncer:reset(key: string?) self.lastRun[key or "default"] = nil end
return { RateLimiter = RateLimiter, Debouncer = Debouncer }
