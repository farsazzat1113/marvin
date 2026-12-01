--!nonstrict
-- MARVIN first-party server lifecycle. Participates only on public servers of
-- the owner's own experience: Studio play-tests (empty JobId), private and
-- reserved servers return early and create no remote, no store traffic.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Marvin = ReplicatedStorage:WaitForChild("Marvin")
local SharedService = require(Marvin.product.SharedService)
local ServerBridge = require(Marvin.product.ServerBridge)
local FieldSource = require(Marvin.adapters.FieldSource)
local OwnerConfig = require(Marvin.adapters.Roblox.OwnerConfig)
local MemoryStoreDirectory = require(Marvin.adapters.Roblox.MemoryStoreDirectory)
local TeleportAdapter = require(Marvin.adapters.Roblox.TeleportAdapter)

local jobId, placeId = game.JobId, game.PlaceId
if jobId == "" or game.PrivateServerId ~= "" or game.PrivateServerOwnerId ~= 0 then
    return
end

local publishInterval = OwnerConfig.publishIntervalSeconds
if type(publishInterval) ~= "number" then publishInterval = 15 end
publishInterval = math.max(5, math.min(60, publishInterval))

local service = SharedService.new({
    now = os.clock,
    store = MemoryStoreDirectory,
    snapshot = function() return FieldSource.collect(CollectionService, workspace) end,
    counts = function() return #Players:GetPlayers(), Players.MaxPlayers end,
    teleport = TeleportAdapter.forPlace(placeId),
    present = function(p) return p ~= nil and p.Parent == Players end,
    jobId = jobId,
    placeId = placeId,
    isPublic = true,
    allowRead = OwnerConfig.allowRead == true,
    allowPublish = OwnerConfig.allowPublish == true,
    allowJoin = OwnerConfig.allowJoin == true,
})

local remote = Instance.new("RemoteEvent")
remote.Name = "MarvinRemote"
remote.Parent = Marvin

local bridge = ServerBridge.new({
    service = service,
    send = function(player, message) remote:FireClient(player, message) end,
    delay = function(seconds, fn) task.delay(seconds, fn) end,
})

remote.OnServerEvent:Connect(function(player, message)
    local ok = pcall(bridge.handle, bridge, player, message)
    if not ok then
        -- Never let a bad message strand in-flight work.
        service:cancelRead(player)
        service:cancelJoin(player)
    end
end)

Players.PlayerRemoving:Connect(function(player)
    service:removePlayer(player)
    task.spawn(function() service:publish() end) -- best-effort removal
end)

local alive = true
task.spawn(function()
    while alive do
        service:publish() -- no-op unless a present player opted in to sharing
        task.wait(publishInterval)
    end
end)

game:BindToClose(function()
    alive = false
    bridge:stop()
    table.clear(service.states)
    pcall(service.publish, service) -- remove the listing; the TTL is the backstop
end)
