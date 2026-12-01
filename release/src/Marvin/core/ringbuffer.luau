--!nonstrict
-- Fixed capacity for both entries and the optional dedupe index.
local util = require(if script then script.Parent.util else "./util")
local RingBuffer = {}
RingBuffer.__index = RingBuffer

function RingBuffer.new(capacity: number?)
    local cap = math.floor(util.clamp(util.tonumberSafe(capacity) or 200, 1, 10000))
    return setmetatable({ capacity = cap, items = table.create(cap), head = 1, count = 0, _seen = {} }, RingBuffer)
end
function RingBuffer:push(value: any)
    if value == nil then return end
    if self.count < self.capacity then
        self.items[(self.head + self.count - 1) % self.capacity + 1] = value
        self.count += 1
    else
        self.items[self.head] = value
        self.head = self.head % self.capacity + 1
    end
end
function RingBuffer:len(): number return self.count end
function RingBuffer:toArray(): { any }
    local out = table.create(self.count)
    for i = 0, self.count - 1 do out[#out + 1] = self.items[(self.head + i - 1) % self.capacity + 1] end
    return out
end
function RingBuffer:recent(n: number?): { any }
    local want = math.min(self.count, math.max(math.floor(util.tonumberSafe(n) or self.count), 0))
    local out = table.create(want)
    for i = 0, want - 1 do out[#out + 1] = self.items[(self.head + self.count - 2 - i) % self.capacity + 1] end
    return out
end
function RingBuffer:clear()
    table.clear(self.items)
    table.clear(self._seen)
    self.head = 1
    self.count = 0
end
function RingBuffer:pushUnique(key: string, value: any, windowMs: number, now: number): boolean
    if type(key) ~= "string" or #key == 0 or #key > 128 or value == nil
        or not util.isFinite(windowMs) or windowMs < 0 or not util.isFinite(now) then return false end
    local last = self._seen[key]
    if last ~= nil and now - last < windowMs then return false end
    local count, oldestKey, oldest = 0, nil, math.huge
    for item, at in pairs(self._seen) do
        if now - at >= windowMs then
            self._seen[item] = nil
        else
            count += 1
            if at < oldest then oldest, oldestKey = at, item end
        end
    end
    -- Under high cardinality, evict oldest keys rather than leaking memory.
    if self._seen[key] == nil and count >= self.capacity and oldestKey then self._seen[oldestKey] = nil end
    self._seen[key] = now
    self:push(value)
    return true
end
return RingBuffer
