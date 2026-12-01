--!nonstrict
-- Versioned, session-only preferences. Consent is deliberately not a preference.
-- Derived from the development foundation at 3a478333; the original is kept
-- under reference/foundation for its unchanged baseline tests.
local util = require(if script then script.Parent.util else "./util")

local config = {}
config.SCHEMA_VERSION = 2
config.DEFAULTS = {
    schemaVersion = 2,
    autoExecute = false, -- retired, cannot be enabled
    autoJoin = false, -- session action only; never restored from a profile
    myServer = true,
    minRank = 0,
    rarityMenu = "mythic-up-v1",
    serversMinValue = 1e9,
    autoJoinMinValue = 1e9,
    sizeFactor = 1,
    sizePercent = 100,
    panel = { 0.5, 0, 0.5, 0 },
    icon = { 0.02, 0, 0.1, 0 },
    highContrast = false,
    reduceMotion = true,
}

local function warning(warnings, field, code)
    -- Never include untrusted values; profiles can contain unexpected secrets.
    table.insert(warnings, { field = field, code = code })
end

local function coordinates(value, field, warnings)
    if type(value) ~= "table" or #value ~= 4 then
        warning(warnings, field, "shape")
        return nil
    end
    local out = {}
    for i = 1, 4 do
        local n = util.tonumberSafe(value[i])
        if n == nil then
            warning(warnings, field, "type")
            return nil
        end
        -- UDim scale and pixel offset have different units.
        local lower, upper = -2, 3
        if i % 2 == 0 then lower, upper = -5000, 5000 end
        out[i] = util.clamp(n, lower, upper)
        if out[i] ~= n then warning(warnings, field, "range") end
    end
    return out
end

function config.validate(raw: any): any
    local out = util.deepCopy(config.DEFAULTS)
    local warnings = {}
    if type(raw) ~= "table" then
        if raw ~= nil then warning(warnings, "root", "type") end
        return { config = out, warnings = warnings }
    end
    local version = raw.schemaVersion
    if version ~= nil then
        version = util.tonumberSafe(version)
        if version == nil or version < 1 or version > config.SCHEMA_VERSION then
            warning(warnings, "schemaVersion", "unsupported")
            return { config = out, warnings = warnings }
        end
    end
    local function bool(field)
        if raw[field] == nil then return end
        if type(raw[field]) == "boolean" then
            out[field] = raw[field]
        else
            warning(warnings, field, "type")
        end
    end
    local function number(field, lo, hi, integer)
        if raw[field] == nil then return end
        local value = util.tonumberSafe(raw[field])
        if value == nil then
            warning(warnings, field, "type")
            return
        end
        local checked = util.clamp(value, lo, hi)
        if integer then checked = math.floor(checked) end
        if checked ~= value then warning(warnings, field, "range") end
        out[field] = checked
    end
    bool("myServer")
    bool("highContrast")
    bool("reduceMotion")
    number("minRank", 0, 10, true)
    number("serversMinValue", 1e9, 50e9, false)
    number("autoJoinMinValue", 1e9, 50e9, false)
    number("sizeFactor", 0.75, 1.25, false)
    number("sizePercent", 75, 125, false)
    if raw.rarityMenu ~= nil and raw.rarityMenu ~= out.rarityMenu then
        warning(warnings, "rarityMenu", "unsupported")
    end
    if raw.panel ~= nil then out.panel = coordinates(raw.panel, "panel", warnings) or out.panel end
    if raw.icon ~= nil then out.icon = coordinates(raw.icon, "icon", warnings) or out.icon end
    for _, field in ipairs({ "autoExecute", "autoJoin", "readFeed", "shareServer", "telemetry" }) do
        if raw[field] ~= nil and raw[field] ~= false then warning(warnings, field, "not-restored") end
    end
    for key in pairs(raw) do
        if type(key) == "string" and config.DEFAULTS[key] == nil
            and key ~= "readFeed" and key ~= "shareServer" and key ~= "telemetry" then
            -- Do not echo unknown key names: they might themselves contain secrets.
            warning(warnings, "unknown", "ignored")
        end
    end
    return { config = out, warnings = warnings }
end

function config.migrate(raw: any): any
    -- Produce only recognized, validated fields; all network and execution flags
    -- remain off, including v1's default-on autoExecute and stale autoJoin.
    return config.validate(raw).config
end

function config.load(text: string?, codec: any): any
    if text == nil or text == "" then return config.validate(nil) end
    if type(text) ~= "string" or #text > 16384 or type(codec) ~= "table"
        or type(codec.decode) ~= "function" then
        local result = config.validate(nil)
        result.error = "invalid profile or codec"
        return result
    end
    local ok, decoded = pcall(codec.decode, text)
    if not ok or type(decoded) ~= "table" then
        local result = config.validate(nil)
        result.error = "profile decode failed"
        return result
    end
    return config.validate(decoded)
end

function config.encode(raw: any): any
    return config.validate(raw).config
end

-- Optional injected storage for hosts that explicitly supply one. The shipped
-- Studio application does not supply a persistence adapter or perform I/O here.
function config.store(io: any, name: string, raw: any, codec: any): (boolean, string?)
    if type(io) ~= "table" or type(io.write) ~= "function" or type(io.read) ~= "function" then
        return false, "storage with read-back unavailable"
    end
    if type(name) ~= "string" or #name > 100 or type(codec) ~= "table" or type(codec.encode) ~= "function" then
        return false, "invalid storage arguments"
    end
    local encoded, payload = pcall(codec.encode, config.encode(raw))
    if not encoded or type(payload) ~= "string" or #payload > 16384 then
        return false, "profile encode failed"
    end
    local called, written = pcall(io.write, name, payload)
    if not called or written ~= true then return false, "profile write failed" end
    local read, back = pcall(io.read, name)
    if not read or back ~= payload then return false, "profile read-back mismatch" end
    return true, nil
end

function config.diff(a: any, b: any): { string }
    local changed = {}
    for _, key in ipairs(util.sortedKeys(config.DEFAULTS)) do
        if not util.deepEqual(a and a[key], b and b[key]) then table.insert(changed, key) end
    end
    return changed
end

return config
