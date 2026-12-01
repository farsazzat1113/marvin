--!nonstrict
-- Concrete store adapter over MemoryStoreService hash maps, used by the
-- server only. Contract with SharedService: failures throw (Roblox async
-- APIs do); success returns nothing. Values are plain validated tables, so
-- no custom serialisation is needed. Entries expire under their TTL even if
-- removal fails. Note: ListItemsAsync is unordered and can be unreliable in
-- Studio play-tests; verify directory behaviour on live servers.
--
-- Listing walks pages through core.feedpages: the same dedupe, page-cap and
-- cursor guards the legacy feed pager had (UNKNOWN.lua:2400-2482), applied
-- to the owner's own MemoryStore directory instead of a third-party feed.
local MemoryStoreService = game:GetService("MemoryStoreService")
local feedpages = require(if script then script.Parent.Parent.Parent.core.feedpages else "../../core/feedpages")
local map = MemoryStoreService:GetHashMap("MarvinPublicDirectory_v1")
local MAX_PAGES = 4

local MemoryStoreDirectory = {}

function MemoryStoreDirectory.set(key: string, row: any, ttl: number)
    map:SetAsync(key, row, ttl)
end

function MemoryStoreDirectory.get(key: string): any
    return map:GetAsync(key)
end

function MemoryStoreDirectory.remove(key: string)
    map:RemoveAsync(key)
end

function MemoryStoreDirectory.list(limit: number): { any }
    local pages = nil
    local collected = 0
    -- fetch failures throw (adapter contract); feedpages.run only sees pages.
    local pager = assert(feedpages.run(function(offset)
        if offset == 0 then
            pages = map:ListItemsAsync(math.max(1, math.min(100, limit)))
        else
            pages:AdvanceToNextPageAsync()
        end
        local items = {}
        for _, entry in ipairs(pages:GetCurrentPage()) do
            if type(entry) == "table" and entry.key ~= nil then
                table.insert(items, { key = tostring(entry.key), value = entry.value })
            end
        end
        -- Stop when the map is exhausted or the listing cap is reached.
        local following = nil
        if not (pages.IsFinished or (collected + #items) >= limit) then
            following = offset + 1
        end
        collected += #items
        return { items = items, nextOffset = following }
    end, { maxPages = MAX_PAGES }))
    local out = {}
    for _, item in ipairs(pager.items) do
        if #out >= limit then break end
        table.insert(out, item)
    end
    return out
end

return MemoryStoreDirectory
