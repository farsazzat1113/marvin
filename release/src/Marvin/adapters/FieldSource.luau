--!nonstrict
-- Only objects intentionally tagged by the experience owner and already
-- replicated to the caller are considered. No game-private modules are read.
local FieldSource = {}
FieldSource.TAG = "MarvinObservable"
FieldSource.LIMIT = 500

function FieldSource.collect(collection: any, world: any): { any }
    local ok, tagged = pcall(function() return collection:GetTagged(FieldSource.TAG) end)
    if not ok or type(tagged) ~= "table" or world == nil then error("scan_source_unavailable", 0) end
    local records = {}
    for index, object in ipairs(tagged) do
        if index > FieldSource.LIMIT + 1 then break end
        local success, result = pcall(function()
            if not object:IsDescendantOf(world) then return false end
            return {
                id = object:GetAttribute("MarvinId"),
                name = object:GetAttribute("MarvinName") or object.Name,
                displayedRate = object:GetAttribute("MarvinDisplayedRate"),
                baseRate = object:GetAttribute("MarvinBaseRate"),
                mutationMultiplier = object:GetAttribute("MarvinMultiplier"),
                mutation = object:GetAttribute("MarvinMutation"),
                rarityTier = object:GetAttribute("MarvinRarity"),
            }
        end)
        table.insert(records, success and result or false)
    end
    return records
end
return FieldSource
