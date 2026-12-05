--!nonstrict
--[[
    marvin/core/util.luau
    Small, dependency-free helpers shared by every MARVIN core module.

    Design rules for everything under dev/src:
      * pure Lua/Luau: no Roblox API, no executor API, no globals, no I/O
      * every function is deterministic unless a clock/transport is injected
      * no module reaches outside its own table (no hidden singletons)
]]

local util = {}

local INF = math.huge

--- Clamp `value` into [lo, hi]. Assumes lo <= hi.
function util.clamp(value: number, lo: number, hi: number): number
    if value < lo then
        return lo
    elseif value > hi then
        return hi
    end
    return value
end

--- Round to `places` decimals (default 0). Places are clamped to 0..10.
function util.round(value: number, places: number?): number
    local p = math.floor(util.clamp(places or 0, 0, 10))
    local scale = 10 ^ p
    if scale == 1 then
        return math.floor(value + 0.5)
    end
    return math.floor(value * scale + 0.5) / scale
end

--- True for real, finite numbers (rejects nil, NaN, +-inf).
function util.isFinite(value: any): boolean
    if type(value) ~= "number" then
        return false
    end
    return value == value and value ~= INF and value ~= -INF
end

--- tonumber that also accepts numeric strings with a leading + and rejects NaN/inf.
function util.tonumberSafe(value: any): number?
    local n: any = value
    if type(n) == "string" then
        n = tonumber(n)
    end
    if util.isFinite(n) then
        return n :: number
    end
    return nil
end

--- Clamp a possibly-invalid number, falling back to `fallback` when unusable.
function util.numberOr(value: any, fallback: number): number
    local n = util.tonumberSafe(value)
    if n == nil then
        return fallback
    end
    return n
end

--- Recursive copy of plain tables (arrays, dictionaries, mixed). Non-tables pass through.
function util.deepCopy(value: any): any
    if type(value) ~= "table" then
        return value
    end
    local out = {}
    for k, v in pairs(value) do
        out[util.deepCopy(k)] = util.deepCopy(v)
    end
    return out
end

--- Merge `overlay` onto a copy of `base` (recursive for tables, overlay wins).
--- Never mutates either argument.
function util.deepMerge(base: any, overlay: any): any
    if type(base) ~= "table" or type(overlay) ~= "table" then
        if overlay == nil then
            return util.deepCopy(base)
        end
        return util.deepCopy(overlay)
    end
    local out = util.deepCopy(base)
    for k, v in pairs(overlay) do
        if type(v) == "table" and type(out[k]) == "table" then
            out[k] = util.deepMerge(out[k], v)
        else
            out[k] = util.deepCopy(v)
        end
    end
    return out
end

--- Structural equality for plain data (tables, scalars).
function util.deepEqual(a: any, b: any): boolean
    if a == b then
        return true
    end
    if type(a) ~= "table" or type(b) ~= "table" then
        return false
    end
    for k, v in pairs(a) do
        if not util.deepEqual(v, b[k]) then
            return false
        end
    end
    for k in pairs(b) do
        if a[k] == nil then
            return false
        end
    end
    return true
end

--- Deterministic 32-bit FNV-1a over the tostring() of every argument.
--- Used for dedupe keys and change signatures; stable across runs and platforms.
function util.signature(...): string
    local hash = 2166136261
    local count = select("#", ...)
    for i = 1, count do
        local piece = tostring((select(i, ...)))
        for j = 1, #piece do
            hash = bit32.bxor(hash, string.byte(piece, j))
            hash = bit32.band(hash * 16777619, 0xFFFFFFFF)
        end
        hash = bit32.bxor(hash, 31)
        hash = bit32.band(hash * 16777619, 0xFFFFFFFF)
    end
    return string.format("%08x", hash)
end

--- Sorted array of a table's keys (numbers first ascending, then strings ascending).
function util.sortedKeys(t: { [any]: any }): { any }
    local numbers, strings = {}, {}
    for k in pairs(t) do
        if type(k) == "number" then
            table.insert(numbers, k)
        elseif type(k) == "string" then
            table.insert(strings, k)
        end
    end
    table.sort(numbers)
    table.sort(strings)
    local out = {}
    for _, k in ipairs(numbers) do
        table.insert(out, k)
    end
    for _, k in ipairs(strings) do
        table.insert(out, k)
    end
    return out
end

--- map/filter/reduce over arrays without mutating the input.
function util.map(list: { any }, fn: (any) -> any): { any }
    local out = {}
    for i = 1, #list do
        out[i] = fn(list[i])
    end
    return out
end

function util.filter(list: { any }, fn: (any) -> boolean): { any }
    local out = {}
    for i = 1, #list do
        if fn(list[i]) then
            table.insert(out, list[i])
        end
    end
    return out
end

function util.reduce(list: { any }, fn: (any, any) -> any, initial: any): any
    local acc = initial
    for i = 1, #list do
        acc = fn(acc, list[i])
    end
    return acc
end

--- First element matching `fn`, or nil.
function util.find(list: { any }, fn: (any) -> boolean): any
    for i = 1, #list do
        if fn(list[i]) then
            return list[i], i
        end
    end
    return nil
end

--- Copy of an array sorted by `less` (stable enough for our use: ties keep input order).
function util.sorted(list: { any }, less: (any, any) -> boolean): { any }
    local out = {}
    for i = 1, #list do
        out[i] = list[i]
    end
    table.sort(out, less)
    return out
end

return util
