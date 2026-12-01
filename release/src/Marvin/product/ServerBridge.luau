--!nonstrict
-- Message protocol around SharedService. No Roblox globals: event delivery and
-- deadline scheduling are injected so the cancellation behavior is testable.
local util = require(if script then script.Parent.Parent.core.util else "../core/util")
local ServerBridge = {}
ServerBridge.__index = ServerBridge

function ServerBridge.new(deps: any)
    assert(type(deps) == "table" and deps.service and type(deps.send) == "function"
        and type(deps.delay) == "function", "bridge dependencies required")
    return setmetatable({ service = deps.service, send = deps.send, delay = deps.delay, alive = true }, ServerBridge)
end

local function sequence(v)
    return util.isFinite(v) and v >= 0 and v <= 9e15 and v == math.floor(v)
end
function ServerBridge:reply(player, message)
    if self.alive then pcall(self.send, player, message) end
end
function ServerBridge:handle(player: any, message: any)
    if not self.alive or player == nil or type(message) ~= "table" or not sequence(message.seq) then return end
    local op, seq = message.op, message.seq
    if op == "consent" then
        local ok, result = self.service:setConsent(player, seq, message.read, message.share)
        if ok then
            self:reply(player, { op = "consent_result", seq = seq, ok = true,
                read = result.read, share = result.share, leaseSeconds = result.leaseSeconds })
        else
            self:reply(player, { op = "consent_result", seq = seq, ok = false, error = result })
        end
    elseif op == "cancel_join" then
        self.service:cancelJoin(player)
    elseif op == "cancel_feed" then
        self.service:cancelRead(player)
    elseif op == "feed" or op == "join" then
        local done, timedOut = false, false
        self.delay(8, function()
            if done or not self.alive then return end
            timedOut = true
            if op == "feed" then self.service:cancelRead(player) else self.service:cancelJoin(player) end
            self:reply(player, { op = op .. "_result", seq = seq, ok = false, error = "timeout_outcome_unknown" })
        end)
        local ok, result
        if op == "feed" then
            ok, result = self.service:readFeed(player)
        else
            ok, result = self.service:join(player, message.target, message.key, message.minimum, message.mode)
        end
        done = true
        if not timedOut then
            if op == "feed" and ok then
                self:reply(player, { op = "feed_result", seq = seq, ok = true, rows = result })
            else
                self:reply(player, { op = op .. "_result", seq = seq, ok = ok, error = result })
            end
        end
    end
end
function ServerBridge:stop() self.alive = false end
return ServerBridge
