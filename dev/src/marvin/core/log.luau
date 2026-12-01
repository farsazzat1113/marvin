--!nonstrict
--[[
    marvin/core/log.luau
    Structured, rate-limited logger with an injectable sink.

    Replaces the scattered `warn("NYX Finder startup attempt ".. ...)` /
    `pcall(...)` patterns: one place decides severity, formatting, and how often
    the same message may escape. The sink defaults to nothing so the module stays
    pure - the caller wires it to `warn`, `print`, or the UI status line.
]]

local util = require("./util")
local ratelimit = require("./ratelimit")

local log = {}

log.LEVELS = { debug = 10, info = 20, warn = 30, error = 40 }

--- Create a logger.
--- opts = { sink = function(line: string, level: string, fields: table), level = "info",
---          burst = number, ratePerSecond = number, now = function(): number }
function log.new(opts: any?)
    local options = opts or {}
    local self = {
        sink = options.sink,
        minLevel = log.LEVELS[options.level or "info"] or log.LEVELS.info,
        now = options.now or function()
            return 0
        end,
        limiter = ratelimit.RateLimiter.new(options.ratePerSecond or 5, options.burst or 10),
        suppressed = 0,
    }

    function self:write(level: string, message: string, fields: any?)
        local numeric = log.LEVELS[level] or log.LEVELS.info
        if numeric < self.minLevel then
            return false
        end
        -- identical messages are throttled, not dropped silently forever
        local key = level .. ":" .. util.signature(message)
        if not self.limiter:allow(self.now(), 1) then
            self.suppressed += 1
            return false
        end
        local prefix = "[" .. string.upper(level) .. "] " .. message
        if fields ~= nil then
            local parts = {}
            for _, k in ipairs(util.sortedKeys(fields)) do
                table.insert(parts, tostring(k) .. "=" .. tostring(fields[k]))
            end
            if #parts > 0 then
                prefix = prefix .. " {" .. table.concat(parts, " ") .. "}"
            end
        end
        if self.sink then
            self.sink(prefix, level, fields, key)
        end
        return true
    end

    function self:debug(message, fields)
        return self:write("debug", message, fields)
    end

    function self:info(message, fields)
        return self:write("info", message, fields)
    end

    function self:warn(message, fields)
        return self:write("warn", message, fields)
    end

    function self:error(message, fields)
        return self:write("error", message, fields)
    end

    --- How many messages were throttled since the last call.
    function self:drainSuppressed(): number
        local count = self.suppressed
        self.suppressed = 0
        return count
    end

    return self
end

--- Normalise an error value (string/table/instance) into a short description.
--- Keeps the first line only, so a 40-line Roblox traceback cannot blow up the UI.
function log.describeError(err: any, limit: number?): string
    local text
    if type(err) == "string" then
        text = err
    elseif type(err) == "table" and type(err.message) == "string" then
        text = err.message
    else
        text = tostring(err)
    end
    text = string.gsub(text, "\n.*$", "")
    local max = limit or 140
    if #text > max then
        text = string.sub(text, 1, max - 1) .. "…"
    end
    return text
end

return log
