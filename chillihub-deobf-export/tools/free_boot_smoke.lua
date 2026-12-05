-- Universal permissive Roblox mock: runs MarvinFinderFree.lua top-to-bottom,
-- catches any UNCAUGHT chunk-level error (script-internal pcalls are its own).
local function C3(r, g, b) return { R = (r or 0) / 255, G = (g or 0) / 255, B = (b or 0) / 255 } end
Color3 = { fromRGB = C3, new = C3, fromHex = function() return C3(0, 0, 0) end }
UDim2 = { new = function() return {} end, fromScale = function() return {} end, fromOffset = function() return {} end }
UDim = { new = function() return {} end }
Vector2 = { new = function() return { X = 0, Y = 0 } end }
Vector3 = { new = function(x, y, z) return { X = x or 0, Y = y or 0, Z = z or 0, Magnitude = 0 } end }
CFrame = { new = function() return {} end }
ColorSequenceKeypoint = { new = function(t, v) return { Time = t, Value = v } end }
ColorSequence = { new = function(a) return { Keypoints = {} } end }
Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, k2) return k .. "." .. k2 end, __call = function() return k end }) end })

local signalMT = { __index = { Connect = function() return { Disconnect = function() end } end, Wait = function() end } }
local function newSignal() return setmetatable({}, signalMT) end

local instMT
local function NI(class, name)
    local t = { __class = class, __signals = {} }
    t = setmetatable(t, instMT)
    return t
end
instMT = {
    __index = function(t, k)
        if k == "Parent" then return nil end
        if k == "Name" then return t.__class end
        if k == "GetChildren" then return function() return {} end end
        if k == "GetDescendants" then return function() return {} end end
        if k == "FindFirstChild" then return function() return nil end end
        if k == "FindFirstChildWhichIsA" then return function() return nil end end
        if k == "FindFirstChildOfClass" then return function() return nil end end
        if k == "FindFirstAncestor" then return function() return nil end end
        if k == "WaitForChild" then return function(_, n) return NI("Folder", n) end end
        if k == "IsA" then return function() return false end end
        if k == "IsDescendantOf" then return function() return false end end
        if k == "GetAttribute" then return function() return nil end end
        if k == "SetAttribute" then return function() end end
        if k == "GetAttributes" then return function() return {} end end
        if k == "Destroy" then return function() end end
        if k == "GetPropertyChangedSignal" then return function() return newSignal() end end
        if k == "GetPivot" then return function() return { Position = Vector3.new() } end end
        -- signals commonly accessed
        if k == "MouseButton1Click" or k == "Activated" or k == "FocusLost" or k == "Destroying" or k == "MouseEnter" or k == "MouseLeave" or k == "Loaded" or k == "CharacterAdded" or k == "Heartbeat" or k == "RenderStepped" or k == "InputBegan" then return newSignal() end
        -- anything else: permissive callable stub
        return function() return nil end
    end,
    __newindex = function(t, k, v) rawset(t, k, v) end,
}

Instance = { new = function(class) return NI(class) end }

local LocalPlayer = NI("Player", "LocalPlayer")
LocalPlayer = setmetatable({ UserId = 1, Name = "Tester", Character = NI("Model", "Char"), RespawnLocation = nil }, {
    __index = function(t, k)
        if k == "Character" then return rawget(t, "Character") end
        if k == "CharacterAdded" then return newSignal() end
        return instMT.__index(t, k)
    end,
    __newindex = function(t, k, v) rawset(t, k, v) end,
})

local services = {}
local function svc(name)
    if not services[name] then
        local s = NI(name)
        services[name] = s
    end
    return services[name]
end

game = NI("DataModel", "game")
game = setmetatable({ JobId = "job-test", PlaceId = 12345 }, {
    __index = function(t, k)
        if k == "GetService" then return function(_, n) return svc(n) end end
        if k == "IsLoaded" then return function() return true end end
        if k == "Loaded" then return newSignal() end
        if k == "HttpGet" then return function() return "" end end
        return instMT.__index(t, k)
    end,
    __newindex = function(t, k, v) rawset(t, k, v) end,
})
svc("Players").LocalPlayer = LocalPlayer
rawset(svc("Players"), "LocalPlayer", LocalPlayer)

-- make Players.LocalPlayer reachable: service stub uses instMT; override via rawset + custom index path
services["Players"] = setmetatable({ LocalPlayer = LocalPlayer }, {
    __index = function(t, k) return instMT.__index(t, k) end,
    __newindex = function(t, k, v) rawset(t, k, v) end,
})

workspace = setmetatable({ CurrentCamera = NI("Camera") }, {
    __index = function(t, k)
        if k == "GetServerTimeNow" then return function() return 0 end end
        return instMT.__index(t, k)
    end,
    __newindex = function(t, k, v) rawset(t, k, v) end,
})

-- HttpService needs working JSON for settings round-trip
services["HttpService"] = setmetatable({
    JSONEncode = function(_, v) return tostring(v) end,
    JSONDecode = function(_, s) return {} end,
    UrlEncode = function(_, s) return tostring(s) end,
    GenerateGUID = function() return "guid" end,
}, { __index = function(t, k) return instMT.__index(t, k) end, __newindex = function(t, k, v) rawset(t, k, v) end })

-- executor env
getgenv = function() return _GG end
_GG = {}
readfile = function() return "{}" end
writefile = function() end
isfile = function() return false end
loadstring = function(src) return function() end end
fireproximityprompt = nil
queue_on_teleport = nil
request = nil
local __w = 0
task = {
    spawn = function(f) local ok, e = pcall(f); if not ok then print("SPAWN ERR:", e) end end,
    defer = function(f) pcall(f) end,
    delay = function() end,
    wait = function() __w = __w + 1; if __w > 500000 then error("WAIT FUSE") end return 0 end,
}
warn = print
typeof = function(v) if type(v) == "table" then return "Instance" end return type(v) end

-- run the target
local path = arg and arg[1] or "MarvinFinderFree.lua"
local f = io.open(path, "r")
local src = f:read("*a")
f:close()
local chunk, cerr = loadstring(src)
if not chunk then print("LOAD ERROR:", cerr) os.exit(1) end
local ok, err = pcall(chunk)
if not ok then
    print("CHUNK ERROR:", err)
    os.exit(1)
end
print("CHUNK RAN TO END — no uncaught errors")
