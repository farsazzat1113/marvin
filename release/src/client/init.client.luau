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
local FinderPanel = require(Marvin.ui.FinderPanel)

-- Absent on private/reserved servers and Studio play-tests: stay local-only.
local remote = Marvin:WaitForChild("MarvinRemote", 15)
local player = Players.LocalPlayer

local finder = Finder.new({
    now = os.clock,
    source = function() return FieldSource.collect(CollectionService, workspace) end,
})

local session = ClientSession.new({
    finder = finder,
    now = os.clock,
    send = function(message)
        if remote == nil then return false end
        remote:FireServer(message)
        return true
    end,
})

if remote then
    remote.OnClientEvent:Connect(function(message) session:handle(message) end)
end

local panel = FinderPanel.new(player, finder, session)
panel:bindHotkey(UserInputService, Enum.KeyCode.F) -- toggle visibility; panel starts visible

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
        task.wait(1)
    end
end)

game:BindToClose(function()
    alive = false
    session:stop() -- revocation is best-effort; the server lease expires anyway
end)
