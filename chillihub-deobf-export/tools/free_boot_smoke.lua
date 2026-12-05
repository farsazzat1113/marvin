-- Universal permissive Roblox mock v2: memoized signals (fireable), child
-- tracking, absolute geometry, instance registry. Runs a MARVIN build
-- top-to-bottom and supports post-run UI assertions.
local function C3(r, g, b) return { R = (r or 0) / 255, G = (g or 0) / 255, B = (b or 0) / 255 } end
Color3 = { fromRGB = C3, new = C3, fromHex = function() return C3(0, 0, 0) end }
local function __udim2(xs, xo, ys, yo) return { X = { Scale = xs or 0, Offset = xo or 0 }, Y = { Scale = ys or 0, Offset = yo or 0 } } end
UDim2 = {
    new = function(a, b, c, d) return __udim2(a, b, c, d) end,
    fromScale = function(x, y) return __udim2(x or 0, 0, y or 0, 0) end,
    fromOffset = function(x, y) return __udim2(0, x or 0, 0, y or 0) end,
}
UDim = { new = function() return {} end }
Vector2 = { new = function(x, y) return { X = x or 0, Y = y or 0 } end }
Vector3 = { new = function(x, y, z) return { X = x or 0, Y = y or 0, Z = z or 0, Magnitude = 0 } end }
CFrame = { new = function() return {} end }
ColorSequenceKeypoint = { new = function(t, v) return { Time = t, Value = v } end }
ColorSequence = { new = function(a) return { Keypoints = {} } end }
TweenInfo = { new = function(...) return { Duration = select(1, ...) or 0 } end }
Random = { new = function(seed)
    local s = seed or 1
    return {
        NextInteger = function(_, a, b) return a end,
        NextNumber = function(_, a, b) return a or 0 end,
    }
end }
local function tweenHandle() return { Play = function() end, Cancel = function() end, Pause = function() end, Completed = { Wait = function() end, Connect = function(_, f) return { Disconnect = function() end } end } } end
Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, k2) return k .. "." .. k2 end, __call = function() return k end, __newindex = function() end }) end })

local SIGNAL_NAMES = {
    MouseButton1Click = true, Activated = true, FocusLost = true, Destroying = true,
    MouseEnter = true, MouseLeave = true, Loaded = true, CharacterAdded = true,
    Heartbeat = true, RenderStepped = true, InputBegan = true, InputEnded = true, InputChanged = true, DescendantAdded = true, ChildAdded = true,
}
local function newSignal()
    local s = { __h = {} }
    s.Connect = function(self, f) table.insert(self.__h, f) return { Disconnect = function() end } end
    s.Wait = function() end
    s.fire = function(self, ...) for _, f in ipairs(self.__h) do f(...) end end
    return s
end

__REGISTRY = {}
__ALL = {}
_GT = {}  -- sandbox _G is readonly; test builds transform _G. -> _GT.

local instMT
local function NI(class, name)
    local t = setmetatable({ __class = class, __signals = {}, __children = {} }, instMT)
    t.Name = name or class
    t.Visible = true
    t.AbsolutePosition = Vector2.new(100, 100)
    t.AbsoluteSize = Vector2.new(400, 300)
    if name then __REGISTRY[name] = t end
    table.insert(__ALL, t)
    return t
end
instMT = {
    __index = function(t, k)
        if k == "Parent" then return rawget(t, "__parent") end
        if k == "GetChildren" then return function() return rawget(t, "__children") or {} end end
        if k == "GetDescendants" then return function()
            local out = {}
            local function rec(o) for _, c in ipairs(rawget(o, "__children") or {}) do out[#out + 1] = c; rec(c) end end
            rec(t)
            return out
        end end
        if k == "FindFirstChild" then return function(_, n, r)
            for _, c in ipairs(t.__children) do if c.Name == n then return c end end
            if r then for _, c in ipairs(t.__children) do local x = c:FindFirstChild(n, true); if x then return x end end end
            return nil
        end end
        if k == "FindFirstChildWhichIsA" or k == "FindFirstChildOfClass" then return function() return nil end end
        if k == "FindFirstAncestor" then return function(_, n) local p = rawget(t, "__parent"); while p do if p.Name == n then return p end; p = rawget(p, "__parent") end return nil end end
        if k == "IsA" then return function(_, cl) return t.__class == cl end end
        if k == "IsDescendantOf" then return function(_, a) local p = rawget(t, "__parent"); while p do if p == a then return true end; p = rawget(p, "__parent") end return false end end
        if k == "GetAttribute" then return function(_, n) local a = rawget(t, "__attrs"); return a and a[n] end end
        if k == "SetAttribute" then return function(_, n, v) local a = rawget(t, "__attrs"); if not a then a = {}; rawset(t, "__attrs", a) end; a[n] = v end end
        if k == "GetAttributes" then return function() return rawget(t, "__attrs") or {} end end
        if k == "Destroy" then return function() rawset(t, "__dead", true); local s = rawget(t, "__signals"); if s and s.Destroying then s.Destroying:fire() end end end
        if k == "GetPropertyChangedSignal" then return function(_, prop) return newSignal() end end
        if k == "GetPivot" then return function() return { Position = Vector3.new() } end end
        if k == "WaitForChild" then return function(_, n)
            local wc = rawget(t, "__waitcache")
            if not wc then wc = {}; rawset(t, "__waitcache", wc) end
            if not wc[n] then
                local c = NI("Folder"); rawset(c, "Name", n)
                rawset(c, "__parent", t)
                table.insert(rawget(t, "__children"), c)
                wc[n] = c
            end
            return wc[n]
        end end
        if SIGNAL_NAMES[k] then
            local s = rawget(t, "__signals")
            if not s then s = {}; rawset(t, "__signals", s) end
            if not s[k] then s[k] = newSignal() end
            return s[k]
        end
        -- property defaults so arithmetic/index on unset UI props doesn't crash (sandbox only)
        if k == "ZIndex" or k == "TextSize" or k == "FontSize" or k == "LineHeight" or k == "Rotation"
            or k == "TextStrokeTransparency" or k == "TextTransparency" or k == "BackgroundTransparency"
            or k == "ImageTransparency" or k == "Transparency" or k == "BorderSizePixel"
            or k == "ScrollBarThickness" or k == "CornerRadius" then
            return 0
        end
        if k == "AbsoluteSize" then return { X = 800, Y = 420 } end
        if k == "AbsolutePosition" then return { X = 120, Y = 60 } end
        if k == "Size" then return UDim2.new() end
        if k == "Position" then return UDim2.new() end
        if k == "AnchorPoint" then return Vector2.new() end
        if k == "Text" then return "" end
        return function() return nil end
    end,
    __newindex = function(t, k, v)
        if k == "Parent" then
            rawset(t, "__parent", v)
            if type(v) == "table" then
                local ch = rawget(v, "__children")
                if not ch then ch = {}; rawset(v, "__children", ch) end
                table.insert(ch, t)
            end
        else rawset(t, k, v) end
    end,
}

Instance = { new = function(class) return NI(class) end }

local LocalPlayer = setmetatable({ UserId = 1, Name = "Tester", RespawnLocation = nil, __children = {}, __signals = {} }, {
    __index = function(t, k)
        if k == "Character" then return nil end
        if k == "CharacterAdded" then if not rawget(t, "__ca") then rawset(t, "__ca", newSignal()) end; return rawget(t, "__ca") end
        return instMT.__index(t, k)
    end,
    __newindex = function(t, k, v) rawset(t, k, v) end,
})

local services = {}
local function svc(name)
    if name == "TweenService" then
        if not services["TweenService"] then
            local tsi = NI("TweenService")
            rawset(tsi, "Create", function() return { Play = function() end, Cancel = function() end, Pause = function() end, Completed = { Wait = function() end, Connect = function(_, f) return { Disconnect = function() end } end } } end)
            services["TweenService"] = tsi
        end
        return services["TweenService"]
    end
    if not services[name] then services[name] = NI(name) end
    return services[name]
end

__HTTP_GETS = {}
__EXECUTED_SRCS = {}
game = setmetatable({ JobId = "job-test", PlaceId = 12345 }, {
    __index = function(t, k)
        if k == "GetService" then return function(_, n) return svc(n) end end
        if k == "IsLoaded" then return function() return true end end
        if k == "Loaded" then return newSignal() end
        if k == "HttpGet" then return function(_, url)
            table.insert(__HTTP_GETS, tostring(url))
            if type(url) == "string" and url:find("MarvinFinderFree.lua", 1, true) then return "--MARVIN-FINDER-SRC" end
            return ""
        end end
        return instMT.__index(t, k)
    end,
    __newindex = function(t, k, v) rawset(t, k, v) end,
})
services["Players"] = NI("Players")
rawset(services["Players"], "LocalPlayer", LocalPlayer)
services["Players"].__index = nil
local playersMT = getmetatable(services["Players"])

workspace = setmetatable({ CurrentCamera = NI("Camera") }, {
    __index = function(t, k)
        if k == "GetServerTimeNow" then return function() return 0 end end
        return instMT.__index(t, k)
    end,
    __newindex = function(t, k, v) rawset(t, k, v) end,
})

services["RbxAnalyticsService"] = setmetatable({
    GetClientId = function() return "CLIENT-ID-TEST" end,
}, { __index = function(t, k) return instMT.__index(t, k) end, __newindex = function(t, k, v) rawset(t, k, v) end })

services["HttpService"] = setmetatable({
    JSONEncode = function(_, v) return tostring(v) end,
    JSONDecode = function(_, s) return {} end,
    UrlEncode = function(_, s) return tostring(s) end,
    GenerateGUID = function() return "guid" end,
}, { __index = function(t, k) return instMT.__index(t, k) end, __newindex = function(t, k, v) rawset(t, k, v) end })

-- Players service needs LocalPlayer reachable through property access
__MODULES = {
    EggState = { ReadFieldEggs = function() return {} end },
    Assets = { Directory = {} },
    AreaEggs = { States = { Slot = "Slot", Pending = "Pending", Ready = "Ready" } },
    Mutations = { EarningsFor = function() return 1 end },
    EggRecords = {},
    AreaEggCycle = {},
}
require = function(obj)
    local n = rawget(obj, "Name") or ""
    return __MODULES[n] or {}
end
getgenv = function() return _GG end
gethwid = function() return "HWID-TEST-0001" end
_GG = {}
readfile = function() return "{}" end
writefile = function() end
isfile = function() return false end
loadstring = function(src) return function() table.insert(__EXECUTED_SRCS, src) end end
fireproximityprompt = nil
queue_on_teleport = nil
request = nil
local __w = 0
task = {
    spawn = function(f) local ok, e = pcall(f); if not ok and not tostring(e):find("WAIT FUSE") then print("SPAWN ERR:", e) end end,
    defer = function(f) pcall(f) end,
    delay = function() end,
    wait = function() __w = __w + 1; if __w > 300 then error("WAIT FUSE") end return 0 end,
}
local __errSeen = {}
warn = function(...)
    local parts = {}
    for _, a in ipairs({...}) do parts[#parts+1] = tostring(a) end
    local s = table.concat(parts, " ")
    local key = s:gsub("attempt %d+", "N"):sub(1, 110)
    if not __errSeen[key] then __errSeen[key] = true; print("WARN>", s) end
end
typeof = function(v) if type(v) == "table" then return "Instance" end return type(v) end
