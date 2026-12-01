--!nonstrict
-- Concrete store adapter over MemoryStoreService hash maps, used by the
-- server only. Contract with SharedService: failures throw (Roblox async
-- APIs do); success returns nothing. Values are plain validated tables, so
-- no custom serialisation is needed. Entries expire under their TTL even if
-- removal fails. Note: ListItemsAsync is unordered and can be unreliable in
-- Studio play-tests; verify directory behaviour on live servers.
local MemoryStoreService = game:GetService("MemoryStoreService")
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
    local out = {}
    local pages = map:ListItemsAsync(math.max(1, math.min(100, limit)))
    for _ = 1, MAX_PAGES do
        for _, entry in ipairs(pages:GetCurrentPage()) do
            if type(entry) == "table" and entry.key ~= nil then
                table.insert(out, { key = entry.key, value = entry.value })
                if #out >= limit then return out end
            end
        end
        if pages.IsFinished then break end
        pages:AdvanceToNextPageAsync()
    end
    return out
end

return MemoryStoreDirectory
