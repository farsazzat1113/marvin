--!nonstrict
--[[
    marvin/core/ringbuffer.luau
    Fixed-capacity buffer for the live activity feed / event timeline.

    The production script keeps the feed in a plain array that only ever grows
    (`table.insert(feed, ...)` with no eviction), which is a slow memory leak in a
    session that runs for hours. This buffer has a hard memory ceiling by
    construction and O(1) push.
]]

local RingBuffer = {}
RingBuffer.__index = RingBuffer

function RingBuffer.new(capacity: number?)
    local cap = math.floor(math.max(capacity or 200, 1))
    return setmetatable({
        capacity = cap,
        items = table.create(cap),
        head = 1, -- index of the oldest item
        count = 0,
    }, RingBuffer)
end

--- Append a value, evicting the oldest when full.
function RingBuffer:push(value: any): ()
    if self.count < self.capacity then
        self.items[(self.head + self.count - 1) % self.capacity + 1] = value
        self.count += 1
    else
        self.items[self.head] = value
        self.head = self.head % self.capacity + 1
    end
end

function RingBuffer:len(): number
    return self.count
end

--- Oldest -> newest.
function RingBuffer:toArray(): { any }
    local out = table.create(self.count)
    for i = 0, self.count - 1 do
        out[#out + 1] = self.items[(self.head + i - 1) % self.capacity + 1]
    end
    return out
end

--- Newest -> oldest, at most `n` items.
function RingBuffer:recent(n: number?): { any }
    local want = math.min(self.count, math.max(math.floor(n or self.count), 0))
    local out = table.create(want)
    for i = 0, want - 1 do
        out[#out + 1] = self.items[(self.head - 1 + self.count - 1 - i) % self.capacity + 1]
    end
    return out
end

function RingBuffer:clear(): ()
    table.clear(self.items)
    self.head = 1
    self.count = 0
end

--- Push only if `key` has not been accepted within `windowMs`.
--- Used for "the same egg sighted twice in 3 seconds" style de-duplication.
--- `now` is injected (milliseconds) so the behaviour is testable.
function RingBuffer:pushUnique(key: string, value: any, windowMs: number, now: number): boolean
    self._seen = self._seen or {}
    local seenAt = self._seen[key]
    if seenAt ~= nil and now - seenAt < windowMs then
        return false
    end
    self._seen[key] = now
    -- opportunistically drop expired keys so the map cannot grow forever
    if now % 64 < 1 then
        local threshold = now - windowMs
        for seenKey, at in pairs(self._seen) do
            if at < threshold then
                self._seen[seenKey] = nil
            end
        end
    end
    self:push(value)
    return true
end

return RingBuffer
