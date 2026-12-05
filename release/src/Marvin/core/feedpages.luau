--!nonstrict
--[[
    marvin/core/feedpages.luau
    Cursor-paginated feed accumulator with duplicate protection.

    Legacy parity: this is the decoded script's refresh() pagination loop
    (UNKNOWN.lua:2400-2482) as an independently testable unit. The legacy
    loop paged a third-party HTTP feed; here the fetch function is injected,
    so the same guards protect any paged source (the first-party adapter is
    MemoryStoreDirectory, which pages MemoryStore hash-map listings).

    Guards preserved from the legacy loop:
      * hard page cap (legacy maxPages = 30)
      * per-item dedupe by identity across all pages
      * duplicate-page signature detection (a repeated page stops the walk)
      * non-advancing or missing cursor stops the walk
      * an empty page stops the walk
      * malformed page on the FIRST page fails the run; a malformed page
        mid-stream keeps the partial result (legacy queryStatus behaviour)
      * localStates tables are merged by key across pages
      * serverTime is captured for clock-offset computation

    Pure module: no Roblox API, no clock, no scheduler. The caller drives
    time and I/O.
]]

local util = require(if script then script.Parent.util else "./util")

local feedpages = {}

feedpages.DEFAULT_MAX_PAGES = 30

--- Identity used for cross-page dedupe (UNKNOWN.lua:2446-2452).
--- Prefer the entry key; fall back to placeId:jobId:uid; entries without
--- any identity ("::") are skipped by the pager.
function feedpages.identity(entry: any): string?
    if type(entry) ~= "table" then
        return nil
    end
    if type(entry.key) == "string" and entry.key ~= "" then
        return entry.key
    end
    local synthetic = tostring(entry.placeId or "")
        .. ":" .. tostring(entry.jobId or "")
        .. ":" .. tostring(entry.uid or "")
    if synthetic == "::" then
        return nil
    end
    return synthetic
end

--- Clock offset from a feed serverTime (milliseconds) so that
--- (localNow + offset) * 1000 approximates server milliseconds
--- (UNKNOWN.lua:2484). Returns 0 when either input is unusable.
function feedpages.clockOffset(serverTimeMs: any, localNowSeconds: any): number
    local server = util.tonumberSafe(serverTimeMs)
    local now = util.tonumberSafe(localNowSeconds)
    if not server or not now then
        return 0
    end
    return server / 1000 - now
end

local Pager = {}
Pager.__index = Pager

--- Create a pager. opts.maxPages clamps to 1..1000, default 30.
function feedpages.newPager(opts: any): any
    local options = type(opts) == "table" and opts or {}
    local maxPages = util.tonumberSafe(options.maxPages) or feedpages.DEFAULT_MAX_PAGES
    maxPages = math.floor(util.clamp(maxPages, 1, 1000))
    return setmetatable({
        maxPages = maxPages,
        pageCount = 0,
        limitReached = false,
        items = {},
        localStates = {},
        serverTime = nil,
        nextOffset = nil,
        stopReason = nil,
        _seen = {},
        _lastSignature = nil,
    }, Pager)
end

--- Accept one decoded page fetched with cursor `offset`.
--- Returns (true, nil) to continue with pager.nextOffset, or
--- (false, reason) to stop. Reasons: "invalid_page", "completed",
--- "page_limit".
function Pager:accept(page: any, offset: any): (boolean, string?)
    if type(page) ~= "table" or type(page.items) ~= "table" then
        self.stopReason = "invalid_page"
        return false, "invalid_page"
    end
    self.pageCount += 1
    local serverTime = util.tonumberSafe(page.serverTime)
    if serverTime then
        self.serverTime = serverTime
    end
    if type(page.localStates) == "table" then
        for _, entry in ipairs(page.localStates) do
            if type(entry) == "table" and entry.key ~= nil then
                self.localStates[entry.key] = entry
            end
        end
    end
    local signatureParts = {}
    for _, entry in ipairs(page.items) do
        local id = feedpages.identity(entry)
        if id then
            table.insert(signatureParts, id)
            if not self._seen[id] then
                self._seen[id] = true
                table.insert(self.items, entry)
            end
        end
    end
    local signature = table.concat(signatureParts, "|")
    if #page.items == 0 or signature == "" or signature == self._lastSignature then
        -- Empty page, or the same page again: a malformed cursor must not loop.
        self.nextOffset = nil
        self.stopReason = "completed"
        return false, "completed"
    end
    self._lastSignature = signature
    local following = util.tonumberSafe(page.nextOffset)
    local cursor = util.tonumberSafe(offset) or 0
    if not following or following <= cursor then
        self.nextOffset = following
        self.stopReason = "completed"
        return false, "completed"
    end
    self.nextOffset = following
    if self.pageCount >= self.maxPages then
        self.limitReached = true
        self.stopReason = "page_limit"
        return false, "page_limit"
    end
    return true, nil
end

--- Drive a pager over an injected fetch function until a stop guard fires.
--- fetch(offset) must return (pageTable, nil) or (nil, reason).
--- Returns (pager, nil) on a completed or partial walk, or (nil, reason)
--- when the FIRST page could not be read. A fetch failure mid-stream keeps
--- the partial pager and reports the reason as the second return value.
function feedpages.run(fetch: any, opts: any): (any?, string?)
    assert(type(fetch) == "function", "fetch function required")
    local pager = feedpages.newPager(opts)
    local offset = 0
    while true do
        local page, err = fetch(offset)
        if type(page) ~= "table" then
            if pager.pageCount == 0 then
                return nil, err or "invalid_page"
            end
            pager.stopReason = "fetch_failed"
            return pager, err or "fetch_failed"
        end
        local keepGoing, reason = pager:accept(page, offset)
        if not keepGoing then
            -- A malformed FIRST page fails the run; mid-stream keeps the partials.
            if reason == "invalid_page" and pager.pageCount == 0 then
                return nil, "invalid_page"
            end
            break
        end
        offset = pager.nextOffset
    end
    return pager, nil
end

return feedpages
