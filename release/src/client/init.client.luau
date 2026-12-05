--!nonstrict
-- MARVIN first-party client lifecycle. Everything is local-only until the
-- player explicitly opts in through the panel; no background traffic, no
-- persistence, no key gate, no external HTTP.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local UserInputService = game:GetService("UserInputService")

local Marvin = ReplicatedStorage:WaitForChild("Marvin", 10)
if not Marvin then return end

local Finder = require(Marvin.product.Finder)
local ClientSession = require(Marvin.product.ClientSession)
local FieldSource = require(Marvin.adapters.FieldSource)
local ClientPrefs = require(Marvin.adapters.Roblox.ClientPrefs)
local FinderPanel = require(Marvin.ui.FinderPanel)

-- Absent on private/reserved servers and Studio play-tests: stay local-only.
local remote = Marvin:WaitForChild("MarvinRemote", 15)
local player = Players.LocalPlayer

local finder = Finder.new({
    now = os.clock,
    source = function() return FieldSource.collect(CollectionService, workspace) end,
    currentTarget = game.JobId ~= "" and game.JobId or nil, -- never join our own server
})

local session = ClientSession.new({
    finder = finder,
    now = os.clock,
    send = function(message)
        if remote == nil then return false end
        remote:FireServer(message)
        return true
    end,
    noteTarget = ClientPrefs.noteTarget, -- hop-safe redirect detection
})

if remote then
    remote.OnClientEvent:Connect(function(message) session:handle(message) end)
end

local panel = FinderPanel.new(player, finder, session)
panel:bindHotkey(UserInputService, Enum.KeyCode.F) -- toggle visibility; panel starts visible

-- Smart Join persistence (documented TeleportService settings): the minimum
-- value is restored after a server hop; consent itself is never persisted.
local savedPrefs = ClientPrefs.load()
if savedPrefs.smartJoinMinValue then
    finder:setThreshold("autoJoinMinValue", savedPrefs.smartJoinMinValue)
end
-- If Roblox redirected the previous join (target full or shut down), that
-- target is skipped for the failure TTL (legacy UNKNOWNLastTargetJobId).
local redirected = ClientPrefs.consumeRedirect(game.JobId)
if redirected then
    finder:noteJoinFailed(redirected)
    panel.flash = "Roblox redirected the last join; that server is skipped for 3 minutes."
end
local lastSavedMin = finder.preferences.autoJoinMinValue
local lastSavedEnabled = finder.smartJoin

local alive = true
task.spawn(function()
    while alive do
        finder:refresh()
        panel:render()
        task.wait(4)
    end
end)
task.spawn(function()
    while alive do
        session:tick()
        panel:renderStatus()
        -- Persist Smart Join preferences when they change (2s cadence check).
        if finder.smartJoin ~= lastSavedEnabled
            or finder.preferences.autoJoinMinValue ~= lastSavedMin then
            lastSavedEnabled = finder.smartJoin
            lastSavedMin = finder.preferences.autoJoinMinValue
            ClientPrefs.saveSmartJoin(lastSavedEnabled, lastSavedMin)
        end
        task.wait(2)
    end
end)

game:BindToClose(function()
    alive = false
    session:stop() -- revocation is best-effort; the server lease expires anyway
end)
