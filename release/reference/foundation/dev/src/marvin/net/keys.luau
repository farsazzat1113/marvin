--!nonstrict
--[[
    marvin/net/keys.luau
    The 24-hour key gate as pure logic + an injected transport.

    Production behaviour this mirrors (UNKNOWN.lua ~line 3956-4100):
      * keys come from a public keys.json
      * a validated key is cached with `expiresAt = os.time() + 86400`
      * the cache is re-checked on start

    Production weaknesses this fixes:
      * the cache record has no version and no integrity check, so a half-written
        file silently logs the user out (or, worse, keeps them in)
      * expiry uses the client clock with no skew allowance: users whose clock is
        ahead are logged out early, users behind never expire
      * `activeKeys` is only ever appended to; there is no reload path
      * validation is inlined into the UI, so it cannot be tested

    This module never performs network I/O itself: callers fetch keys.json via
    marvin/net/http and hand the decoded table to `parseKeys`.
]]

local util = require("../core/util")

local keys = {}

keys.AUTH_VERSION = 1
keys.DEFAULT_TTL = 86400 -- 24 h
keys.DEFAULT_SKEW = 300 -- tolerate 5 min of clock drift
keys.DEFAULT_REVALIDATE = 60 -- seconds between live re-checks

--- Normalise a candidate key: trim, strip zero-width/invisible chars, upper-case.
function keys.normalize(candidate: any): string?
    if type(candidate) ~= "string" then
        return nil
    end
    local cleaned = string.gsub(candidate, "[%z\1-\31\127\194\160]", "")
    cleaned = string.gsub(cleaned, "^%s+", "")
    cleaned = string.gsub(cleaned, "%s+$", "")
    if cleaned == "" then
        return nil
    end
    return string.upper(cleaned)
end

--- Build the lookup set from a decoded keys.json payload.
--- Accepts { keys = { "A", "B" } } and also tolerates a bare array.
--- Returns set, count, warnings.
function keys.parseKeys(payload: any): (any, number, { string })
    local warnings = {}
    local set = {}
    local count = 0

    local list = payload
    if type(payload) == "table" and payload.keys ~= nil then
        list = payload.keys
    end
    if type(list) ~= "table" then
        return set, 0, { "keys payload is not a table" }
    end

    for index, raw in ipairs(list) do
        local normalised = keys.normalize(raw)
        if normalised == nil then
            table.insert(warnings, "key #" .. tostring(index) .. " is not a usable string")
        elseif #normalised < 4 or #normalised > 128 then
            table.insert(warnings, "key #" .. tostring(index) .. " has an implausible length")
        else
            set[normalised] = true
            count += 1
        end
    end
    return set, count, warnings
end

--- True when `candidate` is present in the active set.
function keys.isValid(candidate: any, set: any): boolean
    local normalised = keys.normalize(candidate)
    if normalised == nil or type(set) ~= "table" then
        return false
    end
    return set[normalised] == true
end

--- Build the auth record written to disk.
function keys.makeRecord(candidate: any, now: number, ttlSeconds: number?): (any?, string?)
    local normalised = keys.normalize(candidate)
    if normalised == nil then
        return nil, "empty key"
    end
    local ttl = util.tonumberSafe(ttlSeconds) or keys.DEFAULT_TTL
    return {
        version = keys.AUTH_VERSION,
        key = normalised,
        issuedAt = now,
        expiresAt = now + ttl,
    }, nil
end

--- Validate a decoded auth record.
--- options = { ttlSeconds, skewSeconds, revalidateSeconds }
--- Returns ok, reason.
function keys.recordValid(record: any, now: number, set: any, options: any?): (boolean, string?)
    local opts = options or {}
    local skew = util.tonumberSafe(opts.skewSeconds) or keys.DEFAULT_SKEW
    if type(record) ~= "table" then
        return false, "no record"
    end
    if util.tonumberSafe(record.version) ~= keys.AUTH_VERSION then
        return false, "unknown record version"
    end
    local expiresAt = util.tonumberSafe(record.expiresAt)
    if expiresAt == nil then
        return false, "record has no expiry"
    end
    if type(record.key) ~= "string" then
        return false, "record has no key"
    end
    if now > expiresAt + skew then
        return false, "expired"
    end
    -- a key can be revoked server-side at any time: the record is not enough
    if set ~= nil and not keys.isValid(record.key, set) then
        return false, "key no longer active"
    end
    return true, nil
end

--- Should the live key list be re-fetched?
function keys.needsRevalidation(record: any, now: number, options: any?): boolean
    local opts = options or {}
    local interval = util.tonumberSafe(opts.revalidateSeconds) or keys.DEFAULT_REVALIDATE
    if type(record) ~= "table" then
        return true
    end
    local checkedAt = util.tonumberSafe(record.checkedAt) or util.tonumberSafe(record.issuedAt)
    if checkedAt == nil then
        return true
    end
    return now - checkedAt >= interval
end

--- Mark a record as re-checked now (returns a copy; never mutates the input).
function keys.refresh(record: any, now: number): any
    local copy = util.deepCopy(record)
    copy.checkedAt = now
    return copy
end

--- Seconds left on a record (0 when expired or invalid).
function keys.remaining(record: any, now: number): number
    local expiresAt = type(record) == "table" and util.tonumberSafe(record.expiresAt) or nil
    if expiresAt == nil then
        return 0
    end
    return math.max(expiresAt - now, 0)
end

return keys
