--!nonstrict
-- MARVIN runtime diagnostics — SERVER probe. Separate opt-in overlay for a
-- published test place; it instruments the INSTALLED Marvin tree read-only
-- and never modifies it. Install only while verifying; remove afterwards.
--
-- Logs, in order: server probe start, installation hierarchy, environment
-- gate, RemoteEvent presence (created by the real MarvinServer init), module
-- require graph, MemoryStore liveness, and publishes a status folder under
-- ReplicatedStorage so the client probe can verify server→client replication.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local PREFIX = "[MarvinDiag] "
local results = {}
local function log(message: string, ok: any)
    local line = "server: " .. message
    if ok == true then line = line .. " — OK" end
    if ok == false then line = line .. " — FAIL" end
    print(PREFIX .. line)
    table.insert(results, { check = message, ok = ok })
end

log("probe starting (server lifecycle reached)", true)

-- 1. Installation hierarchy.
local marvin = ReplicatedStorage:FindFirstChild("Marvin")
local server = ServerScriptService:FindFirstChild("MarvinServer")
log("ReplicatedStorage.Marvin installed", marvin ~= nil)
log("ServerScriptService.MarvinServer installed", server ~= nil and server:IsA("Script"))
if marvin then
    local layers = {}
    for _, child in ipairs(marvin:GetChildren()) do table.insert(layers, child.Name) end
    table.sort(layers)
    log("Marvin containers present: " .. table.concat(layers, ", "))
end

-- 2. Environment gate: the real server init deliberately creates nothing on
-- Studio (empty JobId), private or reserved servers. Interpret accordingly.
local gated = game.JobId == "" or game.PrivateServerId ~= "" or game.PrivateServerOwnerId ~= 0
if gated then
    log("environment gate active (Studio/private/reserved): MarvinServer correctly creates no remote here")
else
    log("public live server detected: MarvinServer init expected", true)
end

-- 3. RemoteEvent connectivity: MarvinServer creates Marvin/MarvinRemote.
local remote = nil
if marvin then remote = marvin:WaitForChild("MarvinRemote", 20) end
if remote and remote:IsA("RemoteEvent") then
    log("MarvinRemote present — MarvinServer init completed and created the RemoteEvent", true)
elseif gated then
    log("MarvinRemote absent as expected on a gated server", true)
else
    log("MarvinRemote NOT found within 20s on a live server — MarvinServer init did not complete", false)
end

-- 4. Module require graph (construct-time proof the tree is intact).
if marvin then
    local modules = {
        { "product.SharedService", marvin:FindFirstChild("product") and marvin.product:FindFirstChild("SharedService") },
        { "product.ServerBridge", marvin:FindFirstChild("product") and marvin.product:FindFirstChild("ServerBridge") },
        { "adapters.FieldSource", marvin:FindFirstChild("adapters") and marvin.adapters:FindFirstChild("FieldSource") },
        { "adapters.Roblox.OwnerConfig", marvin:FindFirstChild("adapters") and marvin.adapters:FindFirstChild("Roblox") and marvin.adapters.Roblox:FindFirstChild("OwnerConfig") },
        { "adapters.Roblox.MemoryStoreDirectory", marvin:FindFirstChild("adapters") and marvin.adapters:FindFirstChild("Roblox") and marvin.adapters.Roblox:FindFirstChild("MemoryStoreDirectory") },
        { "adapters.Roblox.TeleportAdapter", marvin:FindFirstChild("adapters") and marvin.adapters:FindFirstChild("Roblox") and marvin.adapters.Roblox:FindFirstChild("TeleportAdapter") },
    }
    for _, probe in ipairs(modules) do
        local label, module = probe[1], probe[2]
        if module == nil then
            log("require " .. label .. " — module instance MISSING", false)
        else
            local ok, err = pcall(require, module)
            log("require " .. label .. (ok and "" or " — " .. tostring(err)), ok)
        end
    end

    -- 5. MemoryStore liveness (meaningful on live servers only; Studio may refuse).
    if not gated then
        local ok, err = pcall(function()
            local store = require(marvin.adapters.Roblox.MemoryStoreDirectory)
            store.set("MarvinDiagProbe", { probe = true }, 30)
            store.remove("MarvinDiagProbe")
        end)
        log("MemoryStore directory write/remove probe" .. (ok and "" or " — " .. tostring(err)), ok)
    end
end

-- 6. Publish results for the client probe (also proves server→client replication).
local status = ReplicatedStorage:FindFirstChild("MarvinDiagnosticsStatus")
if not status then
    status = Instance.new("Folder")
    status.Name = "MarvinDiagnosticsStatus"
    status.Parent = ReplicatedStorage
end
local failed = 0
for _, r in ipairs(results) do if r.ok == false then failed += 1 end end
status:SetAttribute("ServerProbeRan", true)
status:SetAttribute("ServerProbeChecks", #results)
status:SetAttribute("ServerProbeFailed", failed)
status:SetAttribute("ServerProbeAt", os.time())
status:SetAttribute("ServerGated", gated)
status:SetAttribute("PlayersPresent", #Players:GetPlayers())
log(string.format("server probe complete: %d checks, %d failed; status published to ReplicatedStorage.MarvinDiagnosticsStatus", #results, failed), failed == 0)
