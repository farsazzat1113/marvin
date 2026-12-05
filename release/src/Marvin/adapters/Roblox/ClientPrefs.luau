--!nonstrict
-- Client-side Smart Join persistence over documented TeleportService
-- settings (GetTeleportSetting/SetTeleportSetting). These survive a server
-- hop for the same player and place, which is exactly what Smart Join needs:
-- the minimum value is restored after a hop, and a target Roblox redirected
-- away from is recognised once and skipped for the failure TTL.
--
-- Consent is deliberately NOT persisted: joining the public feed always
-- starts off and is re-acknowledged every session.
--
-- Every call is pcall-guarded: Studio play-tests and some platforms can
-- refuse these APIs, and the finder must work without them.
local TeleportService = game:GetService("TeleportService")

local ClientPrefs = {}

ClientPrefs.KEY_ENABLED = "MarvinSmartJoinEnabledV1"
ClientPrefs.KEY_MIN_VALUE = "MarvinSmartJoinMinValueV1"
ClientPrefs.KEY_LAST_TARGET = "MarvinLastTargetJobIdV1"
ClientPrefs.REDIRECT_WINDOW = 300 -- seconds a last-target note stays valid

function ClientPrefs.load(): any
    local out = {}
    pcall(function()
        local enabled = TeleportService:GetTeleportSetting(ClientPrefs.KEY_ENABLED)
        if type(enabled) == "boolean" then out.smartJoin = enabled end
    end)
    pcall(function()
        local minimum = TeleportService:GetTeleportSetting(ClientPrefs.KEY_MIN_VALUE)
        if type(minimum) == "number" and minimum >= 1e9 and minimum <= 50e9 then
            out.smartJoinMinValue = minimum
        end
    end)
    return out
end

function ClientPrefs.saveSmartJoin(enabled: any, minValue: any)
    pcall(function()
        TeleportService:SetTeleportSetting(ClientPrefs.KEY_ENABLED, enabled == true)
    end)
    if type(minValue) == "number" and minValue >= 1e9 and minValue <= 50e9 then
        pcall(function()
            TeleportService:SetTeleportSetting(ClientPrefs.KEY_MIN_VALUE, minValue)
        end)
    end
end

-- Remember the join target so a redirect is detected on the other side.
-- Stamped with os.time so a stale note expires instead of lying later.
function ClientPrefs.noteTarget(jobId: any)
    if type(jobId) ~= "string" or #jobId == 0 then return end
    pcall(function()
        TeleportService:SetTeleportSetting(ClientPrefs.KEY_LAST_TARGET,
            { jobId = jobId, at = os.time() })
    end)
end

-- If the previous session teleported toward a server that is not this one,
-- Roblox redirected us (full or shutdown). Returns that jobId once.
function ClientPrefs.consumeRedirect(currentJobId: any): string?
    local found = nil
    pcall(function()
        local saved = TeleportService:GetTeleportSetting(ClientPrefs.KEY_LAST_TARGET)
        if type(saved) == "table" and type(saved.jobId) == "string" and saved.jobId ~= ""
            and saved.jobId ~= currentJobId
            and type(saved.at) == "number" and os.time() - saved.at <= ClientPrefs.REDIRECT_WINDOW then
            found = saved.jobId
        end
        TeleportService:SetTeleportSetting(ClientPrefs.KEY_LAST_TARGET, "")
    end)
    return found
end

return ClientPrefs
