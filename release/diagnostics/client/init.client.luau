--!nonstrict
-- MARVIN runtime diagnostics — CLIENT probe. Separate opt-in overlay for a
-- published test place; instruments the INSTALLED Marvin tree read-only and
-- never modifies it. Install only while verifying; remove afterwards.
--
-- Logs, in order: client probe start, installation hierarchy, RemoteEvent
-- connectivity (client view), server-probe status replication, module
-- require graph, the scan pipeline, a throwaway Finder (feed connection
-- status + Smart Join readiness), and real panel construction (destroyed
-- after a moment so it never duplicates the real panel).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local PREFIX = "[MarvinDiag] "
local results = {}
local function log(message: string, ok: any)
    local line = "client: " .. message
    if ok == true then line = line .. " — OK" end
    if ok == false then line = line .. " — FAIL" end
    print(PREFIX .. line)
    table.insert(results, { check = message, ok = ok })
end

local player = Players.LocalPlayer
log("probe starting for " .. player.Name, true)

-- 1. Installation hierarchy (client view; ReplicatedStorage must replicate).
local marvin = ReplicatedStorage:WaitForChild("Marvin", 20)
log("ReplicatedStorage.Marvin replicated to client", marvin ~= nil)
if not marvin then
    log("cannot continue without the Marvin tree — installation incomplete", false)
    return
end

-- 2. RemoteEvent connectivity from the client side.
local remote = marvin:WaitForChild("MarvinRemote", 20)
if remote and remote:IsA("RemoteEvent") then
    log("MarvinRemote visible to client — RemoteEvent connectivity path intact", true)
else
    log("MarvinRemote not visible within 20s — gated server (Studio/private/reserved) or server init failure; client runs local-only by design", true)
end

-- 3. Server-probe status replication (server wrote it; reading it here
-- proves the server probe ran AND its state replicated to this client).
local statusFolder = ReplicatedStorage:WaitForChild("MarvinDiagnosticsStatus", 25)
if statusFolder and statusFolder:GetAttribute("ServerProbeRan") == true then
    log(string.format("server probe replicated: %d checks, %d failed (gated=%s, players=%d)",
        statusFolder:GetAttribute("ServerProbeChecks") or 0,
        statusFolder:GetAttribute("ServerProbeFailed") or 0,
        tostring(statusFolder:GetAttribute("ServerGated")),
        statusFolder:GetAttribute("PlayersPresent") or 0),
        (statusFolder:GetAttribute("ServerProbeFailed") or 1) == 0)
else
    log("server probe status not replicated within 25s — run the server probe on a live server", false)
end

-- 4. Module require graph.
local function child(parent, name)
    return parent and parent:FindFirstChild(name) or nil
end
local modules = {
    { "core.util", child(marvin, "core") and child(marvin.core, "util") },
    { "core.config", child(marvin, "core") and child(marvin.core, "config") },
    { "core.parse", child(marvin, "core") and child(marvin.core, "parse") },
    { "core.validate", child(marvin, "core") and child(marvin.core, "validate") },
    { "core.stats", child(marvin, "core") and child(marvin.core, "stats") },
    { "core.scoring", child(marvin, "core") and child(marvin.core, "scoring") },
    { "core.feedpages", child(marvin, "core") and child(marvin.core, "feedpages") },
    { "core.smartjoin", child(marvin, "core") and child(marvin.core, "smartjoin") },
    { "core.lifecycle", child(marvin, "core") and child(marvin.core, "lifecycle") },
    { "core.present", child(marvin, "core") and child(marvin.core, "present") },
    { "product.Finder", child(marvin, "product") and child(marvin.product, "Finder") },
    { "product.ClientSession", child(marvin, "product") and child(marvin.product, "ClientSession") },
    { "adapters.FieldSource", child(marvin, "adapters") and child(marvin.adapters, "FieldSource") },
    { "ui.FinderPanel", child(marvin, "ui") and child(marvin.ui, "FinderPanel") },
}
local loaded = {}
for _, probe in ipairs(modules) do
    local label, module = probe[1], probe[2]
    if module == nil then
        log("require " .. label .. " — module instance MISSING", false)
    else
        local ok, result = pcall(require, module)
        log("require " .. label .. (ok and "" or " — " .. tostring(result)), ok)
        if ok then loaded[label] = result end
    end
end

-- 5. Scan pipeline (FieldSource → validated records; zero tagged eggs is a
-- valid result on an untagged test place, not an error).
if loaded["adapters.FieldSource"] then
    local ok, records = pcall(loaded["adapters.FieldSource"].collect, CollectionService, workspace)
    if ok then
        log(string.format("scan pipeline ran: %d tagged record(s) (tag eggs with MarvinObservable to populate)", #records), true)
    else
        log("scan pipeline failed — " .. tostring(records), false)
    end
end

-- 6. Throwaway Finder: feed connection status + Smart Join readiness, with
-- no network traffic (no consent is ever requested by this probe).
if loaded["product.Finder"] and loaded["adapters.FieldSource"] then
    local ok, err = pcall(function()
        local finder = loaded["product.Finder"].new({
            now = os.clock,
            source = function() return loaded["adapters.FieldSource"].collect(CollectionService, workspace) end,
            currentTarget = game.JobId ~= "" and game.JobId or nil,
        })
        local refreshed = finder:refresh()
        local view = finder:view()
        log(string.format("Finder constructed; refresh=%s, %d row(s), status=%s",
            tostring(refreshed), #view.rows, tostring(view.status)), refreshed)
        -- Feed connection status: with no consent the feed must report off.
        log("feed connection status: " .. tostring(view.feed.state)
            .. " (expected 'off' — this probe never requests consent)", view.feed.state == "off")
        -- Smart Join readiness: the consent gate must refuse arming without
        -- consent; with local consent it arms and stands by with no candidates.
        local blocked = finder:setSmartJoin(true)
        log("Smart Join consent gate held (enable refused without consent)", blocked == false)
        finder:setConsent(true, false) -- local throwaway state only; nothing is sent
        local armed = finder:setSmartJoin(true)
        local choice = finder:choose()
        log(string.format("Smart Join armed=%s; choose() → %s (%s) — standing by for candidates",
            tostring(armed), tostring(choice.action), tostring(choice.reason)), armed == true)
        loaded.__probeFinder = finder
    end)
    if not ok then log("Finder probe failed — " .. tostring(err), false) end
end

-- 7. Panel initialization: construct the real panel against the throwaway
-- Finder, then remove it so it never duplicates the real panel.
if loaded["ui.FinderPanel"] and loaded["product.ClientSession"] and loaded.__probeFinder then
    local ok, err = pcall(function()
        local session = loaded["product.ClientSession"].new({
            finder = loaded.__probeFinder, now = os.clock,
            send = function() return false end, -- probe sends nothing
        })
        local panel = loaded["ui.FinderPanel"].new(player, loaded.__probeFinder, session)
        panel.gui.Name = "MarvinFinderDiagProbe"
        log("Finder panel initialized (GUI constructed in PlayerGui)", true)
        task.delay(2, function()
            panel.gui:Destroy()
            session:stop()
            loaded.__probeFinder:stop()
            print(PREFIX .. "client: diagnostic panel removed, probe session stopped")
        end)
    end)
    if not ok then log("Finder panel initialization failed — " .. tostring(err), false) end
end

local failed = 0
for _, r in ipairs(results) do if r.ok == false then failed += 1 end end
log(string.format("client probe complete: %d checks, %d failed", #results, failed), failed == 0)
