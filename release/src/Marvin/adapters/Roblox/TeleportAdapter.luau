--!nonstrict
-- TeleportService adapter. ServerInstanceId targets a specific PUBLIC server
-- instance of the owner's own place. If that server has shut down or is full,
-- Roblox may send the player to a different/new public server instead, and a
-- nonthrowing TeleportAsync only means the request was accepted -- callers
-- must keep reporting "issued, not arrived".
local TeleportService = game:GetService("TeleportService")

local TeleportAdapter = {}

function TeleportAdapter.forPlace(placeId: number)
    assert(type(placeId) == "number" and placeId > 0, "placeId required")
    return function(player: any, jobId: string)
        assert(player ~= nil and player:IsA("Player"), "player required")
        assert(type(jobId) == "string" and #jobId == 36, "jobId required")
        local options = Instance.new("TeleportOptions")
        options.ServerInstanceId = jobId
        TeleportService:TeleportAsync(placeId, { player }, options)
    end
end

return TeleportAdapter
