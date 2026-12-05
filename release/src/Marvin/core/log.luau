--!nonstrict
-- Bounded logger: only event codes and explicitly safe aggregate fields pass
-- the sink boundary. Never pass raw exceptions or records to this logger.
local ratelimit = require(if script then script.Parent.ratelimit else "./ratelimit")
local util = require(if script then script.Parent.util else "./util")
local log = {}
log.LEVELS = { debug = 10, info = 20, warn = 30, error = 40 }
local SAFE_FIELDS = { count = true, rejected = true, duplicates = true, durationMs = true }
local SAFE_CODES = {
    scan_complete = true, scan_failed = true, feed_failed = true,
    feed_received = true, share_failed = true, join_requested = true,
    join_failed = true, rate_limited = true, invalid_event = true,
}

function log.new(options: any?)
    local opts = options or {}
    local self = {
        sink = type(opts.sink) == "function" and opts.sink or nil,
        minLevel = log.LEVELS[opts.level or "info"] or log.LEVELS.info,
        limiter = ratelimit.RateLimiter.new(opts.ratePerSecond or 5, opts.burst or 10),
        now = type(opts.now) == "function" and opts.now or function() return 0 end,
        suppressed = 0,
    }
    function self:write(level: string, code: string, fields: any?)
        local severity = log.LEVELS[level]
        if not severity or severity < self.minLevel then return false end
        if type(code) ~= "string" or SAFE_CODES[code] ~= true then
            code = "invalid_event"
        end
        if not self.limiter:allow(self.now(), 1) then
            self.suppressed += 1
            return false
        end
        local safe = {}
        if type(fields) == "table" then
            for name in pairs(SAFE_FIELDS) do
                local value = util.tonumberSafe(fields[name])
                if value ~= nil and math.abs(value) <= 1e12 then safe[name] = value end
            end
        end
        if self.sink then
            local ok = pcall(self.sink, "[" .. string.upper(level) .. "] " .. code, level, safe)
            if not ok then return false end
        end
        return true
    end
    function self:debug(code, fields) return self:write("debug", code, fields) end
    function self:info(code, fields) return self:write("info", code, fields) end
    function self:warn(code, fields) return self:write("warn", code, fields) end
    function self:error(code, fields) return self:write("error", code, fields) end
    function self:drainSuppressed()
        local value = self.suppressed
        self.suppressed = 0
        return value
    end
    return self
end

-- Raw error text can contain URLs, tokens or private data. Report category only.
function log.describeError(_err: any, _limit: number?): string
    return "operation_failed"
end
return log
