--!nonstrict
--[[
    marvin/core/config.luau
    Versioned settings: defaults, validation, migration, and an injected store.

    The production script writes an unversioned JSON blob
    (`tenshi_beta_ui.json`) with nine loose keys and reads them back with nine
    ad-hoc `if type(x) == ...` checks spread across two functions. There is no way
    to evolve the format, and a single corrupt field silently resets the rest.

    Here:
      * every field is declared once, with type + range + default
      * unknown/invalid fields become warnings, never silent data loss
      * a schema version makes migrations explicit
      * persistence happens through an injected adapter (read/write), so the
        module itself performs no I/O and can be unit tested

    Safety note: `autoExecute` defaults to **false** here on purpose. The
    production build defaults it to true, which makes every installation
    self-replicating across server hops; the dev tree keeps the capability but
    requires an explicit opt-in.
]]

local util = require("./util")

local config = {}

config.SCHEMA_VERSION = 2

config.DEFAULTS = {
    schemaVersion = config.SCHEMA_VERSION,
    autoExecute = false, -- explicit opt-in (production default is true)
    autoJoin = false,
    myServer = false, -- "other servers only"
    minRank = 6,
    rarityMenu = "mythic-up-v1",
    serversMinValue = 1e9,
    autoJoinMinValue = 1e9,
    sizeFactor = 1,
    sizePercent = 100,
    panel = { 0.5, 0, 0.5, 0 },
    icon = { 0.02, 0, 0.1, 0 },
}

local MIN_VALUE = 1e9
local MAX_VALUE = 50e9

local function checkCoords(value, name, warnings)
    if type(value) ~= "table" or #value ~= 4 then
        table.insert(warnings, { field = name, code = "shape" })
        return nil
    end
    local out = {}
    for i = 1, 4 do
        local n = util.tonumberSafe(value[i])
        if n == nil then
            table.insert(warnings, { field = name .. "[" .. i .. "]", code = "type" })
            return nil
        end
        out[i] = util.clamp(n, -2, 3)
    end
    return out
end

--- Validate an arbitrary table against the schema.
--- Returns { config = <complete table>, warnings = { {field, code, value} } }.
function config.validate(raw: any): { config: any, warnings: { any } }
    local warnings = {}
    local out = util.deepCopy(config.DEFAULTS)

    if type(raw) ~= "table" then
        if raw ~= nil then
            table.insert(warnings, { field = "<root>", code = "type", value = typeof(raw) })
        end
        return { config = out, warnings = warnings }
    end

    local function takeBoolean(field)
        local v = raw[field]
        if v == nil then
            return
        end
        if type(v) == "boolean" then
            out[field] = v
        else
            table.insert(warnings, { field = field, code = "type", value = tostring(v) })
        end
    end

    local function takeNumber(field, lo, hi, integer)
        local v = raw[field]
        if v == nil then
            return
        end
        local n = util.tonumberSafe(v)
        if n == nil then
            table.insert(warnings, { field = field, code = "type", value = tostring(v) })
            return
        end
        local clamped = util.clamp(n, lo, hi)
        if clamped ~= n then
            table.insert(warnings, { field = field, code = "range", value = tostring(n) })
        end
        if integer then
            clamped = math.floor(clamped)
        end
        out[field] = clamped
    end

    takeBoolean("autoExecute")
    takeBoolean("autoJoin")
    takeBoolean("myServer")
    takeNumber("minRank", 0, 6, true)
    takeNumber("serversMinValue", MIN_VALUE, MAX_VALUE, false)
    takeNumber("autoJoinMinValue", MIN_VALUE, MAX_VALUE, false)
    takeNumber("sizeFactor", 0.75, 1.25, false)
    takeNumber("sizePercent", 50, 150, false)

    if raw.rarityMenu ~= nil then
        if type(raw.rarityMenu) == "string" then
            out.rarityMenu = raw.rarityMenu
        else
            table.insert(warnings, { field = "rarityMenu", code = "type" })
        end
    end

    if raw.panel ~= nil then
        local panel = checkCoords(raw.panel, "panel", warnings)
        if panel then
            out.panel = panel
        end
    end
    if raw.icon ~= nil then
        local icon = checkCoords(raw.icon, "icon", warnings)
        if icon then
            out.icon = icon
        end
    end

    -- report unknown keys instead of dropping them silently
    for key in pairs(raw) do
        if config.DEFAULTS[key] == nil and key ~= "schemaVersion" then
            table.insert(warnings, { field = tostring(key), code = "unknown" })
        end
    end

    out.schemaVersion = config.SCHEMA_VERSION
    return { config = out, warnings = warnings }
end

--- Upgrade a stored table to the current schema. Version 1 is the production
--- format (no `schemaVersion` field).
function config.migrate(raw: any): any
    if type(raw) ~= "table" then
        return raw
    end
    local copy = util.deepCopy(raw)
    local version = util.tonumberSafe(copy.schemaVersion) or 1
    if version < 2 then
        -- v1 -> v2: boolean flags must be booleans, not truthy strings
        for _, field in ipairs({ "autoExecute", "autoJoin", "myServer" }) do
            local v = copy[field]
            if type(v) == "string" then
                copy[field] = (v == "true" or v == "1")
            end
        end
        copy.schemaVersion = 2
    end
    return copy
end

--- Load: decode text -> migrate -> validate.
--- `codec.decode(text)` must return (table?, err).
function config.load(text: string?, codec: any): { config: any, warnings: { any }, error: string? }
    if text == nil or text == "" then
        return { config = util.deepCopy(config.DEFAULTS), warnings = {} }
    end
    local decoded, err = codec.decode(text)
    if decoded == nil then
        return {
            config = util.deepCopy(config.DEFAULTS),
            warnings = {},
            error = tostring(err or "decode failed"),
        }
    end
    local migrated = config.migrate(decoded)
    return config.validate(migrated)
end

--- Encode: only schema fields, in a stable key order, ready for the JSON codec.
function config.encode(cfg: any): any
    local out = {}
    for _, key in ipairs(util.sortedKeys(config.DEFAULTS)) do
        out[key] = cfg[key]
    end
    out.schemaVersion = config.SCHEMA_VERSION
    return out
end

--- Persist through an injected adapter:
---   io.read(name) -> string?
---   io.write(name, text) -> boolean, string?
---   codec.encode(table) -> string
--- Writes are verified by reading back and decoding, so a truncated write is
--- reported instead of silently losing the user's settings.
function config.store(io: any, name: string, cfg: any, codec: any): (boolean, string?)
    if io == nil or type(io.write) ~= "function" then
        return false, "no storage adapter"
    end
    local payload = codec.encode(config.encode(cfg))
    local ok, err = io.write(name, payload)
    if not ok then
        return false, tostring(err or "write failed")
    end
    if type(io.read) == "function" then
        local readBack = io.read(name)
        if readBack ~= payload then
            return false, "verification failed (read-back mismatch)"
        end
    end
    return true, nil
end

--- Shallow diff of two configs, for change detection / "unsaved changes" UI.
function config.diff(a: any, b: any): { string }
    local changed = {}
    local keys = {}
    for k in pairs(config.DEFAULTS) do
        keys[k] = true
    end
    for k in pairs(a or {}) do
        keys[k] = true
    end
    for k in pairs(b or {}) do
        keys[k] = true
    end
    for _, key in ipairs(util.sortedKeys(keys)) do
        if not util.deepEqual(a and a[key], b and b[key]) then
            table.insert(changed, key)
        end
    end
    return changed
end

return config
