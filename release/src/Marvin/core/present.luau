--!nonstrict
--[[
    marvin/core/present.luau
    Presentation decisions that the decoded script embedded in its renderer,
    rebuilt as pure functions so the UI layer only maps them to Instances.

    Legacy parity:
      * mutationNames      (UNKNOWN.lua:3022-3044): normalise a mutation
        string into canonical display names, golden/silver/rainbow first
      * weightPresentation (UNKNOWN.lua:2998-3020): format a weight (kg) or
        scale (x) value and classify it into a colour band; the band names
        replace the legacy Color3 values so the core stays engine-free
      * joinPresentation   (UNKNOWN.lua:3250-3260): the JOIN button label and
        enabled state (TAKEN / FULL / HERE / JOINING / JOIN)

    Pure module: no Roblox API, no clock.
]]

local util = require(if script then script.Parent.util else "./util")

local present = {}

-- Rarity menu (legacy rarityOptions, UNKNOWN.lua:1626). Any sorts first.
present.RARITY_ORDER = { 0, 6, 7, 8, 9, 10 }
present.RARITY_NAMES = {
    [0] = "Any",
    [6] = "Mythic",
    [7] = "Cosmic",
    [8] = "Secret",
    [9] = "Eternal",
    [10] = "Divine",
}

-- Trim trailing zeros of a fixed-decimal string: "1.50" -> "1.5".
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

--- Canonical mutation display names. Event eggs report no mutations; entries
--- whose traits are unknown report exactly { "Unknown" }; "none"/"normal"
--- report an empty list. Accepts the legacy field names (mutations,
--- mutationText) plus the release field `mutation`.
function present.mutationNames(entry: any): { string }
    if type(entry) ~= "table" then
        return {}
    end
    if entry.isEvent == true or entry.source == "event" then
        return {}
    end
    local raw = tostring(entry.mutations or entry.mutationText or entry.mutation or "")
    raw = string.gsub(raw, "%s*%[[^%]]*%]", "")
    raw = string.match(raw, "^%s*(.-)%s*$") or ""
    raw = string.gsub(raw, "^[Mm]utation[sS]?%s*:%s*", "")
    local lower = string.lower(raw)
    if entry.traitsKnown == false
        or string.find(lower, "unknown", 1, true)
        or string.find(lower, "unverified", 1, true) then
        return { "Unknown" }
    end
    if raw == "" or lower == "none" or lower == "normal" or lower == "none (explicit data)" then
        return {}
    end
    local result, seen = {}, {}
    for token in string.gmatch(raw, "[^,;|+]+") do
        local name = string.match(token, "^%s*(.-)%s*$") or ""
        local key = string.lower(name)
        if key == "gold" or key == "golden" then
            name, key = "Golden", "golden"
        elseif key == "silver" then
            name = "Silver"
        elseif key == "rainbow" then
            name = "Rainbow"
        end
        if name ~= "" and not seen[key] then
            table.insert(result, name)
            seen[key] = true
        end
    end
    local order = { golden = 1, silver = 2, rainbow = 3 }
    table.sort(result, function(a, b)
        local left = order[string.lower(a)] or 4
        local right = order[string.lower(b)] or 4
        if left ~= right then
            return left < right
        end
        return string.lower(a) < string.lower(b)
    end)
    return result
end

--- Weight/scale text plus a colour band. Bands: "low" (<0.60), "mid"
--- (<0.80), "high" (>2.50), "neutral" (otherwise and for kg and compact
--- values), "none" (unusable value, text is an em dash).
function present.weightBand(entry: any): (string, string)
    if type(entry) ~= "table" then
        return "—", "none"
    end
    local isKg = type(entry.weight) == "number"
    local value = isKg and entry.weight or entry.scale
    if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
        return "—", "none"
    end
    local compact = value >= 1000
    local number
    if value >= 1e15 then
        number = string.format("%.2g", value)
    elseif value >= 1e12 then
        number = trimZeros(string.format("%.2f", value / 1e12)) .. "T"
    elseif value >= 1e9 then
        number = trimZeros(string.format("%.2f", value / 1e9)) .. "B"
    elseif value >= 1e6 then
        number = trimZeros(string.format("%.2f", value / 1e6)) .. "M"
    elseif compact then
        number = trimZeros(string.format("%.2f", value / 1000)) .. "K"
    else
        number = string.format("%.2f", value)
    end
    local band = "neutral"
    if not isKg and not compact then
        if value < 0.60 then
            band = "low"
        elseif value < 0.80 then
            band = "mid"
        elseif value > 2.50 then
            band = "high"
        end
    end
    return (isKg and number .. " KG" or "×" .. number), band
end

--- JOIN button presentation. ctx:
---   currentJob  boolean  entry belongs to the caller's own server
---   myServer    boolean  the panel is in the local-only scope
---   joining     boolean  a join is in flight
---   joiningKey  string?  key of the entry being joined
--- Returns (label, enabled).
function present.joinState(entry: any, ctx: any): (string, boolean)
    local options = type(ctx) == "table" and ctx or {}
    local record = type(entry) == "table" and entry or {}
    local here = options.currentJob == true or record.isLocal == true
    if record.takenConfirmed == true then
        return "TAKEN", false
    end
    if options.myServer == true and here then
        return "HERE", false
    end
    if record.full == true or record.unavailable == true then
        return "FULL", false
    end
    if here then
        return "HERE", false
    end
    if options.joining == true and options.joiningKey ~= nil and record.key == options.joiningKey then
        return "JOINING", false
    end
    return "JOIN", true
end

--- Convenience: compact rate text with the "/s" suffix, or "unknown".
--- Values are never invented; a missing rate stays missing.
function present.rateText(rate: any): string
    local n = util.tonumberSafe(rate)
    if n == nil then
        return "unknown"
    end
    if n == 0 then
        return "0/s"
    end
    local sign = ""
    if n < 0 then
        sign, n = "-", -n
    end
    for _, spec in ipairs({
        { 1e18, "Qi" }, { 1e15, "Qa" }, { 1e12, "T" },
        { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" },
    }) do
        if n >= spec[1] then
            return sign .. trimZeros(string.format("%.2f", n / spec[1])) .. spec[2] .. "/s"
        end
    end
    return sign .. trimZeros(string.format("%.2f", n)) .. "/s"
end

return present
