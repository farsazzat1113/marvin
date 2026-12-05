-- Deep Roblox mock smoke test for the combined glass build.
-- Goal: get through Part 1 (loading), Part 2 (lib load), Part 3 top-level
-- (Window creation + 7 tabs + sections + 61 feature registrations).
local log = {}
local function note(s) table.insert(log, s) end

-- ---------- value types ----------
Color3 = {
    fromRGB = function(r,g,b) return {__c3=true,r=r,g=g,b=b} end,
    fromHex = function(h) return {__c3=true,hex=h} end,
    new = function(r,g,b) return {__c3=true,r=r or 1,g=g or 1,b=b or 1} end,
    fromHSV = function() return {__c3=true} end,
}
local function dim(a,b,c,d)
    return {X = {Scale = a or 0, Offset = b or 0}, Y = {Scale = c or 0, Offset = d or 0}}
end
UDim2 = { new=dim, fromScale=function(a,b) return dim(a,0,b,0) end, fromOffset=function(a,b) return dim(0,a,0,b) end }
UDim = { new=function(a,b) return {Scale = a or 0, Offset = b or 0} end }
Vector2 = { new=function(a,b) return {X=a or 0,Y=b or 0} end }
Vector3 = { new=function(x,y,z) return {X=x or 0,Y=y or 0,Z=z or 0} end }
CFrame = { new=function() return {} end, Angles=function() return {} end }
Rect = { new=function() return {} end }
ColorSequenceKeypoint = { new=function(t,c) return {t=t,c=c} end }
ColorSequence = { new=function(a) return {__cs=a} end }
NumberSequenceKeypoint = { new=function(t,v) return {t=t,v=v} end }
NumberSequence = { new=function(a) return {__ns=a} end }
TweenInfo = { new=function() return {} end }
Font = { new=function() return {__font=true} end, fromEnum=function() return {__font=true} end }
BrickColor = { new=function() return {} end, Random=function() return {} end }
DateTime = { now=function() return {UnixTimestamp=0} end }
Random = { new=function() return {NextInteger=function() return 1 end, NextNumber=function() return 0.5 end} end }
RaycastParams = { new=function() return {} end }

Enum = setmetatable({}, {__index=function(_,k)
    return setmetatable({}, {__index=function(_,k2) return k.."."..k2 end})
end})

-- ---------- signals / instances ----------
local function mkSignal()
    local sig = { __h = {} }
    sig.Connect = function(_, f) table.insert(sig.__h, f); return { Disconnect=function() end, Connected=true } end
    sig.Wait = function() return nil end
    sig.Fire = function(_, ...) for _,f in ipairs(sig.__h) do f(...) end end
    return sig
end

local allInstances = {}
Instance = {}
function Instance.new(class)
    local obj = { __class = class, __children = {}, __signals = {} }
    allInstances[#allInstances+1] = obj
    obj.Name = class
    obj.AbsoluteSize = Vector2.new(800, 600)
    obj.AbsolutePosition = Vector2.new(0, 0)
    obj.AbsoluteRotation = 0
    obj.AbsoluteContentSize = Vector2.new(100, 400)
    obj.CanvasSize = {0,0,0,0}
    obj.TextBounds = Vector2.new(40, 10)
    obj.TextFits = true
    obj.ContentText = ""
    obj.LayoutOrder = 0
    obj.Visible = true
    obj.BackgroundTransparency = 0
    obj.Size = dim(0,100,0,30)
    obj.Position = dim(0,0,0,0)
    local mt
    mt = {
        __index = function(t,k)
            local v = rawget(t,k)
            if v ~= nil then return v end
            if k == "Parent" then return rawget(t,"__parent") end
            -- common methods
            if k == "FindFirstChild" then return function(_,n) for _,c in ipairs(t.__children) do if c.Name==n then return c end end return nil end end
            if k == "FindFirstChildOfClass" then return function(_,cl) for _,c in ipairs(t.__children) do if c.__class==cl then return c end end return nil end end
            if k == "FindFirstChildWhichIsA" then return function(_,cl) for _,c in ipairs(t.__children) do if c.__class==cl then return c end end return nil end end
            if k == "IsA" then return function(_,cl) return t.__class==cl end end
            if k == "GetChildren" then return function() return t.__children end end
            if k == "Destroy" then return function() t.__dead=true end end
            if k == "GetPropertyChangedSignal" then return function() return mkSignal() end end
            if k == "GetAttribute" then return function() return nil end end
            if k == "SetAttribute" then return function() end end
            if k == "WaitForChild" then return function(_,n) local c=t:FindFirstChild(n); if c then return c end; local nc=Instance.new("Folder"); nc.Name=n; nc.Parent=t; return nc end end
            if k == "TweenSize" or k=="TweenPosition" then return function() end end
            -- name-based property defaults (layout engine values)
            if k:find("Position$") or k:find("Size$") or k:find("Bounds$") or k:find("Inset$") then
                local v = Vector2.new(100, 30); rawset(t,k,v); return v
            end
            if k:find("Transparency$") or k:find("Thickness$") or k:find("Rotation$") or k:find("ZIndex$")
               or k:find("Order$") or k:find("Offset$") or k:find("Scale$") or k:find("TextSize$") then
                rawset(t,k,0); return 0
            end
            if k:find("Color3$") then local v = Color3.new(1,1,1); rawset(t,k,v); return v end
            if k == "Text" or k == "PlaceholderText" or k == "ContentText" then rawset(t,k,""); return "" end
            if k:find("Font") then local v = {__font=true}; rawset(t,k,v); return v end
            if k == "AbsoluteCanvasPosition" then local v = Vector2.new(0,0); rawset(t,k,v); return v end
            -- signals on demand
            local sig = mkSignal()
            rawset(t,k,sig)
            return sig
        end,
        __newindex = function(t,k,v)
            if k == "Parent" then
                rawset(t,"__parent",v)
                if type(v)=="table" and v.__children then table.insert(v.__children,t) end
            else
                rawset(t,k,v)
            end
        end,
    }
    return setmetatable(obj,mt)
end

-- ---------- services ----------
local players = Instance.new("Players")
players.LocalPlayer = Instance.new("Player")
players.LocalPlayer.Name = "Tester"
players.LocalPlayer.UserId = 1
players.LocalPlayer.DisplayName = "Tester"
players.MaxPlayers = 12
function players.GetPlayers() return {players.LocalPlayer} end

local rs = Instance.new("ReplicatedStorage")
local packages = Instance.new("Folder"); packages.Name = "Packages"; packages.Parent = rs
local net = Instance.new("Folder"); net.Name = "Networking"; net.Parent = packages
net.InvokeServer = function() return nil end
net.FireServer = function() end

local http = Instance.new("HttpService")
http.JSONEncode = function(_,v) return "{}" end
http.JSONDecode = function() return {} end
http.GenerateGUID = function() return "xxxxxxxx-xxxx-xxxx" end

local runService = Instance.new("RunService")
runService.Heartbeat = mkSignal()
runService.RenderStepped = mkSignal()
runService.Stepped = mkSignal()

local guiService = Instance.new("GuiService")
guiService.GetGuiInset = function() return Vector2.new(0,58), Vector2.new(0,0) end

local tweenService = Instance.new("TweenService")
tweenService.Create = function() return { Play=function() end, Cancel=function() end, Completed=mkSignal() } end

local coreGui = Instance.new("CoreGui")

local svcMap = { Players=players, ReplicatedStorage=rs, HttpService=http, RunService=runService,
    GuiService=guiService, TweenService=tweenService, CoreGui=coreGui,
    UserInputService=Instance.new("UserInputService"), TeleportService=Instance.new("TeleportService"),
    TweenService=tweenService, Lighting=Instance.new("Lighting"), SoundService=Instance.new("SoundService"),
    MarketplaceService=Instance.new("MarketplaceService"), TextService=Instance.new("TextService"),
    StarterGui=Instance.new("StarterGui"), Workspace=Instance.new("Workspace"), Stats=Instance.new("Stats") }
svcMap.TextService.GetTextSize = function() return Vector2.new(50,10) end

game = Instance.new("DataModel")
game.GetService = function(_,n) return svcMap[n] or Instance.new(n) end
game.FindService = function(_,n) return svcMap[n] end
game.GameId = 12345
game.PlaceId = 67890
game.JobId = "job-1"
game.HttpGet = function() return "" end
game.GetObjects = function() return {} end
workspace = svcMap.Workspace
workspace.GetServerTimeNow = function() return os.clock() end
workspace.CurrentCamera = Instance.new("Camera")
local char = Instance.new("Model")
char.Name = "Tester"
char.GetChildren = function() return {} end
char.FindFirstChild = function() return nil end
players.LocalPlayer.Character = char
players.LocalPlayer.CharacterAdded = mkSignal()
players.LocalPlayer.GetNetworkPing = function() return 0.05 end
script = nil

-- ---------- executor env ----------
local __genv = {}
getgenv = function() return __genv end
gethui = function() return coreGui end
writefile = function() end
readfile = function() return "" end
makefolder = function() end
isfolder = function() return true end
isfile = function() return false end
delfile = function() end
appendfile = function() end
listfiles = function() return {} end
setclipboard = function() end
getcustomasset = function() return "" end
queue_on_teleport = function() end
fireproximityprompt = function() end
firesignal = function() end
getconnections = function() return {} end
getgc = function() return {} end
gethwid = function() return "hw" end
crypt = { base64encode=function(s) return s end, base64decode=function(s) return s end }
http = { request = function() return {StatusCode=200, Body="{}"} end }
WebSocket = { connect = function() return nil end }

local __waitN = 0
task = { spawn=function(f,...) if type(f)=="function" then pcall(f,...) end end,
         defer=function(f,...) if type(f)=="function" then pcall(f,...) end end,
         delay=function() end,
         wait=function() __waitN = __waitN + 1 if __waitN > 200000 then error("WAIT_FUSE") end return 0 end }
spawn = task.spawn

