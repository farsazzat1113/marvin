--!nonstrict
--[[
    marvin/core/lifecycle.luau
    Sighting lifecycle: per-key deadlines, retirement tombstones, rank-one
    quarantine and a save-throttle decision.

    Legacy parity:
      * publicEntryAllowed   (UNKNOWN.lua:1314-1332): track the earliest
        expiry deadline per report key; once a deadline passes the sighting
        is retired and never shown again
      * publicPriorityVisible (UNKNOWN.lua:1290-1296): the rank-one report is
        hidden for five seconds after its first sighting so a brand-new top
        report cannot be acted on before it has survived one refresh cycle
      * savePublicSightings  (UNKNOWN.lua:1333-1340): persist at most every
        two seconds and only when dirty
      * the readfile restore loop (UNKNOWN.lua:1296-1312): version, key
        length and value shape validation with a hard entry cap

    The release has no client filesystem (the legacy JSON files were an
    executor feature), so state is session-scoped; export/restore exist for
    any future legitimate persistence and for tests.

    Pure module: the clock is injected.
]]

local util = require(if script then script.Parent.util else "./util")

local lifecycle = {}

lifecycle.SCHEMA_VERSION = 1
lifecycle.DEFAULT_MAX_ENTRIES = 60000
lifecycle.DEFAULT_QUARANTINE = 5 -- seconds a rank-one sighting stays hidden
lifecycle.DEFAULT_SAVE_INTERVAL = 2 -- seconds between persisted writes
lifecycle.KEY_MAX = 512

local State = {}
State.__index = State

--- opts: now (required clock), maxEntries?, quarantineSeconds?, saveInterval?
function lifecycle.new(opts: any): any
    assert(type(opts) == "table" and type(opts.now) == "function", "lifecycle requires a clock")
    local maxEntries = util.tonumberSafe(opts.maxEntries) or lifecycle.DEFAULT_MAX_ENTRIES
    local quarantine = util.tonumberSafe(opts.quarantineSeconds) or lifecycle.DEFAULT_QUARANTINE
    local saveInterval = util.tonumberSafe(opts.saveInterval) or lifecycle.DEFAULT_SAVE_INTERVAL
    return setmetatable({
        now = opts.now,
        maxEntries = math.floor(util.clamp(maxEntries, 1, 1e7)),
        quarantine = math.max(0, quarantine),
        saveInterval = math.max(0, saveInterval),
        sightings = {}, -- key -> { deadline = number?, retired = true? }
        seen = {}, -- key -> first sighting time (shared by allowed/visible)
        lastWrite = -math.huge,
        dirtyFlag = false,
    }, State)
end

--- Display/join quarantine only. Mirrors publicEntryAllowed: reports without
--- a string key are always allowed; retired reports are never allowed;
--- reports carrying resetEstimated == false plus an expiresAt deadline are
--- tracked and retire once the deadline passes. Tracking the earliest known
--- deadline marks the state dirty.
function State:allowed(entry: any): boolean
    if type(entry) ~= "table" then
        return false
    end
    local key = entry.key
    if type(key) ~= "string" then
        return true
    end
    local now = self.now()
    if not self.seen[key] then
        self.seen[key] = now
    end
    local prior = self.sightings[key]
    if prior and prior.retired then
        return false
    end
    if prior and prior.deadline and prior.deadline <= now then
        prior.retired = true
        self.dirtyFlag = true
        return false
    end
    if entry.resetEstimated == false and type(entry.expiresAt) == "number" then
        if not prior then
            prior = { deadline = entry.expiresAt }
            self.sightings[key] = prior
            self.dirtyFlag = true
        elseif entry.expiresAt < (prior.deadline or math.huge) then
            prior.deadline = entry.expiresAt
            self.dirtyFlag = true
        end
        if prior.deadline and prior.deadline <= now then
            prior.retired = true
            self.dirtyFlag = true
            return false
        end
    end
    return true
end

--- Rank-one reports stay hidden for the quarantine window after their first
--- sighting (any other rank is always visible).
function State:visible(entry: any, rank: any): boolean
    if rank ~= 1 then
        return true
    end
    local key = type(entry) == "table" and entry.key or nil
    if type(key) ~= "string" then
        return true
    end
    local now = self.now()
    local first = self.seen[key]
    if not first then
        first = now
        self.seen[key] = first
    end
    return now - first >= self.quarantine
end

--- True when state changed since the last successful save.
function State:dirty(): boolean
    return self.dirtyFlag
end

--- Save-throttle decision (legacy: at most one write per saveInterval and
--- only when dirty).
function State:shouldSave(): boolean
    return self.dirtyFlag and self.now() - self.lastWrite >= self.saveInterval
end

--- Record a save attempt outcome. Only a successful write clears dirty and
--- starts the throttle window.
function State:noteSaved(ok: any)
    if ok == true then
        self.lastWrite = self.now()
        self.dirtyFlag = false
    end
end

--- Serializable snapshot: { version = 1, items = sightings }.
function State:export(): any
    return { version = lifecycle.SCHEMA_VERSION, items = util.deepCopy(self.sightings) }
end

--- Restore exported state, validating exactly like the legacy readfile
--- restore: version must be 1, items a table, keys strings of at most
--- KEY_MAX bytes, values either { retired = true } or carrying a finite
--- numeric deadline. At most state.maxEntries items are restored.
--- Returns the number of restored sightings.
function lifecycle.restore(state: any, saved: any): number
    if type(state) ~= "table" or getmetatable(state) ~= State then
        return 0
    end
    if type(saved) ~= "table" or saved.version ~= lifecycle.SCHEMA_VERSION or type(saved.items) ~= "table" then
        return 0
    end
    local count = 0
    for key, value in pairs(saved.items) do
        if count >= state.maxEntries then
            break
        end
        local validValue = type(value) == "table"
            and (value.retired == true
                or (util.isFinite(value.deadline) and math.abs(value.deadline) < math.huge))
        if type(key) == "string" and #key <= lifecycle.KEY_MAX and validValue then
            state.sightings[key] = { deadline = util.tonumberSafe(value.deadline), retired = value.retired == true or nil }
            count += 1
        end
    end
    return count
end

return lifecycle
