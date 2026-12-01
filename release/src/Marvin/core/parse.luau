--!nonstrict
--[[
    marvin/core/parse.luau
    One canonical parser/formatter for in-game value strings.

    Why this exists: the production script currently contains four divergent
    implementations of "read a number out of a text field" --
        parseValue        (line ~3869, suffixes k/m/b/t/qa/qi, accepts "$" and commas)
        parseServersMinValue (line ~2217, only "1..50" + "B")
        parseAutoJoinMinValue (line ~2245, only "1..50" + "B")
        money/displayedRate/computedRate (line ~188..213, display only)
    They disagree on commas, whitespace, "$", upper/lower case and on what
    "1e9" means. This module is the single source of truth.

    Contract:
        parseValue("1.5B")      -> 1500000000
        parseValue("$1,200")    -> 1200
        parseValue("2.5 t")     -> 2500000000000
        parseValue("1e9")       -> 1000000000
        parseValue("abc")       -> nil, "not a number"
        formatCompact(1.5e9)    -> "1.5B"
        formatMoney(1.5e9)      -> "$1.5B"
]]

local util = require(if script then script.Parent.util else "./util")

local parse = {}

-- Suffix multipliers, in the order the game prints them.
local SUFFIXES = {
    k = 1e3,
    m = 1e6,
    b = 1e9,
    t = 1e12,
    qa = 1e15,
    qi = 1e18,
}

-- Display order, largest first.
local DISPLAY = {
    { suffix = "Qi", factor = 1e18 },
    { suffix = "Qa", factor = 1e15 },
    { suffix = "T", factor = 1e12 },
    { suffix = "B", factor = 1e9 },
    { suffix = "M", factor = 1e6 },
    { suffix = "K", factor = 1e3 },
}

parse.SUFFIXES = SUFFIXES
parse.MAX_VALUE = 9e18 -- operational display limit, not a claim of integer precision

--- Strip decoration that is never part of the number: currency signs,
--- thousands separators, surrounding whitespace and non-breaking spaces.
function parse.clean(text: string): string
    local s = string.gsub(text, "\194\160", " ") -- NBSP
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    s = string.gsub(s, "^%$", "")
    s = string.gsub(s, ",", "")
    s = string.gsub(s, "%s+", "") -- "1.5 B" and "1.5B" are the same value
    return s
end

--- Parse a value string into a number.
--- Returns (value, nil) on success, or (nil, reason) on failure.
function parse.parseValue(text: any): (number?, string?)
    if type(text) == "number" then
        if not util.isFinite(text) then return nil, "not finite" end
        if math.abs(text) > parse.MAX_VALUE then return nil, "value too large" end
        return text, nil
    end
    if type(text) ~= "string" then
        return nil, "not a string"
    end
    if #text > 128 or string.match(text, "%d%s+%d") then
        return nil, "invalid number"
    end

    local cleaned = parse.clean(text)
    if cleaned == "" then
        return nil, "empty"
    end

    -- Plain numbers and exponents first: "10", "1.5", "1e9", "-2.25E+10".
    local plain = util.tonumberSafe(cleaned)
    if plain ~= nil then
        if math.abs(plain) > parse.MAX_VALUE then
            return nil, "value too large"
        end
        return plain, nil
    end

    -- "<number><suffix>", suffix being k/m/b/t/qa/qi in any case.
    local numberPart, suffixPart = string.match(cleaned, "^([+-]?%d*%.?%d+)(%a+)$")
    if numberPart == nil then
        return nil, "not a number"
    end

    local factor = SUFFIXES[string.lower(suffixPart)]
    if factor == nil then
        return nil, "unknown suffix '" .. suffixPart .. "'"
    end

    local base = tonumber(numberPart)
    if base == nil or not util.isFinite(base) then
        return nil, "not a number"
    end

    local value = base * factor
    if math.abs(value) > parse.MAX_VALUE then
        return nil, "value too large"
    end
    return value, nil
end

--- Parse a value that the UI constrains to a range (the "1B .. 50B" inputs).
--- Returns (value, nil) or (nil, reason). Reasons are user-presentable.
function parse.parseBounded(text: any, minValue: number, maxValue: number): (number?, string?)
    local value, reason = parse.parseValue(text)
    if value == nil then
        return nil, reason
    end
    if value < minValue or value > maxValue then
        return nil, "out of range"
    end
    return value, nil
end

-- Trim trailing zeros of a fixed-decimal string: "1.50" -> "1.5", "2.00" -> "2".
local function trimZeros(s: string): string
    if string.find(s, ".", 1, true) == nil then
        return s
    end
    local trimmed = string.gsub(s, "0+$", "")
    trimmed = string.gsub(trimmed, "%.$", "")
    if trimmed == "" or trimmed == "-" then
        return "0"
    end
    return trimmed
end

--- Compact display: 1500000000 -> "1.5B", 999 -> "999", 0 -> "0".
--- Values below 1000 are printed as integers; above, at most 2 decimals.
function parse.formatCompact(value: any): string
    local n = util.tonumberSafe(value)
    if n == nil then
        return "0"
    end
    if n == 0 then
        return "0"
    end
    local sign = ""
    if n < 0 then
        sign = "-"
        n = -n
    end
    for _, entry in ipairs(DISPLAY) do
        if n >= entry.factor then
            local scaled = n / entry.factor
            local text = trimZeros(string.format("%.2f", scaled))
            return sign .. text .. entry.suffix
        end
    end
    return sign .. trimZeros(string.format("%.2f", n))
end

--- Currency display: 1500000000 -> "$1.5B"; 12 -> "$12"; 1234 -> "$1.23K".
function parse.formatMoney(value: any): string
    return "$" .. parse.formatCompact(value)
end

--- Percentage display with a maximum of 2 decimals: 0.1234 -> "12.34%".
function parse.formatPercent(ratio: any): string
    local n = util.tonumberSafe(ratio)
    if n == nil then
        return "0%"
    end
    return trimZeros(string.format("%.2f", n * 100)) .. "%"
end

--- Signed delta display used by the ticker: 1.5e9 -> "+1.5B", -2e6 -> "-2M".
function parse.formatDelta(delta: any): string
    local n = util.tonumberSafe(delta)
    if n == nil or n == 0 then
        return "0"
    end
    local text = parse.formatCompact(n)
    if n > 0 then
        return "+" .. text
    end
    return text
end

return parse
