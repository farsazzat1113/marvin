-- Targeted test for ChilliGlass.lua: fake Chilli UI tree + assert skin/card/wiring.
local C3vals = {}
local function C3(r, g, b)
    -- real Roblox Color3: float components 0..1 exposed as .R/.G/.B
    return { R = r / 255, G = g / 255, B = b / 255, __c3 = true }
end
Color3 = { fromRGB = C3, new = C3, fromHex = function(h) return { hex = h, __c3 = true } end }
local function ckey(c)
    if type(c) ~= "table" then return "?" end
    if c.hex then return c.hex end
    return math.floor((c.R or 0) * 255 + 0.5) .. "," .. math.floor((c.G or 0) * 255 + 0.5) .. "," .. math.floor((c.B or 0) * 255 + 0.5)
end
UDim2 = { new = function(a, b, c, d) return { a, b, c, d } end }
UDim = { new = function(a, b) return { a, b } end }
Vector2 = { new = function(a, b) return { X = a, Y = b } end }
ColorSequenceKeypoint = { new = function(t, v) return { Time = t, Value = v } end }
ColorSequence = { new = function(a, b) if type(a) == "table" and #a > 0 and a[1].Time then return { Keypoints = a } end; return { Keypoints = { { Time = 0, Value = a }, { Time = 1, Value = b or a } } } end }
Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, k2) return k .. "." .. k2 end }) end })

local function mkSignal()
    local sig = { __h = {} }
    sig.Connect = function(_, f) table.insert(sig.__h, f) return { Disconnect = function() end } end
    sig.fire = function(_, ...) for _, f in ipairs(sig.__h) do f(...) end end
    return sig
end

local CLASS_PARENT = {
    Frame = "GuiObject", TextLabel = "GuiObject", TextButton = "GuiObject", TextBox = "GuiObject",
    ImageLabel = "GuiObject", ImageButton = "GuiObject", ScrollingFrame = "GuiObject",
    GuiObject = "Instance", LayerCollector = "Instance", UIComponent = "Instance",
    ScreenGui = "LayerCollector", UIStroke = "UIComponent", UICorner = "UIComponent",
    UIGradient = "UIComponent", Folder = "Instance",
}
local function classIsA(cls, want)
    while cls do
        if cls == want then return true end
        cls = CLASS_PARENT[cls]
    end
    return false
end

local instMT
instMT = {
    __index = function(t, k)
        if k == "Parent" then return rawget(t, "__parent") end
        if k == "GetChildren" then return function() return t.__children end end
        if k == "GetDescendants" then return function()
            local out = {}
            local function rec(o) for _, c in ipairs(o.__children) do out[#out + 1] = c; rec(c) end end
            rec(t)
            return out
        end end
        if k == "FindFirstChild" then return function(_, n, rec)
            for _, c in ipairs(t.__children) do if c.Name == n then return c end end
            if rec then for _, c in ipairs(t.__children) do local r = c:FindFirstChild(n, true); if r then return r end end end
            return nil
        end end
        if k == "FindFirstChildOfClass" then return function(_, cl) for _, c in ipairs(t.__children) do if c.__class == cl then return c end end return nil end end
        if k == "FindFirstAncestor" then return function(_, n) local p = rawget(t, "__parent"); while p do if p.Name == n then return p end; p = rawget(p, "__parent") end return nil end end
        if k == "IsA" then return function(_, cl) return classIsA(t.__class, cl) end end
        if k == "GetAttribute" then return function(_, n) return t.__attrs[n] end end
        if k == "SetAttribute" then return function(_, n, v) t.__attrs[n] = v end end
        if k == "Destroy" then return function() t.__dead = true end end
        local v = rawget(t, k)
        if v ~= nil then return v end
        return nil
    end,
    __newindex = function(t, k, v)
        if k == "Parent" then
            rawset(t, "__parent", v)
            if type(v) == "table" and v.__children then table.insert(v.__children, t) end
        else rawset(t, k, v) end
    end,
}
local function NI(class, name)
    local o = setmetatable({ __class = class, __children = {}, __attrs = {}, __signals = {} }, instMT)
    o.Name = name or class
    o.BackgroundColor3 = C3(255, 255, 255)
    o.BackgroundTransparency = 0
    o.TextColor3 = C3(255, 255, 255)
    o.PlaceholderColor3 = C3(160, 160, 160)
    o.ImageColor3 = C3(255, 255, 255)
    o.Color = C3(0, 0, 0)
    o.Text = ""
    o.ZIndex = 1
    o.LayoutOrder = 0
    o.AbsolutePosition = Vector2.new(0, 0)
    o.AbsoluteSize = Vector2.new(100, 30)
    o.MouseButton1Click = mkSignal()
    o.FocusLost = mkSignal()
    return o
end

Instance = { new = function(class) return NI(class) end }

-- executor env
local fired = {}
firesignal = function(sig, ...) table.insert(fired, sig); sig:fire(...) end
gethui = nil
local coregui = NI("Folder", "CoreGui")
game = NI("DataModel", "game")
game.GetService = function(_, n) if n == "CoreGui" then return coregui end; return NI(n) end
game.HttpGet = function() return "" end
game.JobId = "x"
loadstring = function(src) return function() end end
os = os or {}
local __w = 0
task = {
    spawn = function(f) pcall(f) end,
    defer = function(f) pcall(f) end,
    delay = function() end,
    wait = function() __w = __w + 1; error("STOP_LOOP") end,
}
warn = print
typeof = function(v) if type(v) == "table" and v.__class then return "Instance" end return type(v) end

-- ===== build fake Chilli UI =====
local gui = NI("ScreenGui", "ChilliMain")
gui:SetAttribute("ChilliRB", true)
gui.Parent = coregui

local main = NI("Frame", "Frame")
main.BackgroundColor3 = C3(0, 0, 0)         -- stock black window
main.BackgroundTransparency = 0.4
main.Parent = gui
local top = NI("Frame", "Top"); top.BackgroundColor3 = C3(111, 0, 2); top.Parent = main
local mainStroke = NI("UIStroke", "UIStroke"); mainStroke.Color = C3(0, 0, 0); mainStroke.Parent = main

local greenThing = NI("Frame", "AccentBar")
greenThing.BackgroundColor3 = C3(58, 255, 55)   -- stock green accent
greenThing.Parent = main

local sec = NI("Frame", "Egg FinderSection"); sec.Parent = main
local wrap = NI("Frame", "CollapsibleContent"); wrap.Parent = sec
local content = NI("Frame", "Content"); content.Parent = wrap

local rowToggle = NI("Frame", "Auto HopCollapsibleContent"); rowToggle.Parent = content
local togBtn = NI("TextButton", "Button"); togBtn.ZIndex = 99; togBtn.Parent = rowToggle
local track = NI("Frame", "Track"); track.BackgroundColor3 = C3(175, 0, 0); track.Parent = rowToggle  -- OFF (stock dark red)

local rowRar = NI("Frame", "Min RarityCollapsibleContent"); rowRar.Parent = content
local rarTitle = NI("TextLabel", "T"); rarTitle.Text = "Min Rarity"; rarTitle.Parent = rowRar
local rarVal = NI("TextLabel", "V"); rarVal.Text = "Rare"; rarVal.Parent = rowRar
local rarBtn = NI("TextButton", "Btn"); rarBtn.Parent = rowRar

local rowMode = NI("Frame", "Hop ModeCollapsibleContent"); rowMode.Parent = content
local modeTitle = NI("TextLabel", "T"); modeTitle.Text = "Hop Mode"; modeTitle.Parent = rowMode
local modeVal = NI("TextLabel", "V"); modeVal.Text = "Until An Egg Matches"; modeVal.Parent = rowMode
local modeBtn2 = NI("TextButton", "Btn"); modeBtn2.Parent = rowMode

local rowMin = NI("Frame", "Min Value To FindCollapsibleContent"); rowMin.Parent = content
local minReal = NI("TextBox", "Val"); minReal.Text = ""; minReal.Parent = rowMin
local minFired = { false }
minReal.FocusLost:Connect(function(enter) minFired[1] = enter end)

local statusLbl = NI("TextLabel", "StatusLbl"); statusLbl.Text = "SCANNING"; statusLbl.TextColor3 = C3(127, 216, 255); statusLbl.Parent = content

local loading = NI("ScreenGui", "ChilliHubLoading"); loading.Parent = coregui
local loadBar = NI("Frame", "Bar"); loadBar.BackgroundColor3 = C3(42, 42, 50); loadBar.Parent = loading

-- ===== run the skin script =====
-- (harness builder concatenates the ChilliGlass file right after this marker)
--__CHILLI_GLASS_BODY__

-- loops died after first pass (STOP_LOOP); now drive manually
local Glass = getgenv().ChilliGlass
assert(Glass, "Glass API missing")

-- 1) skin applied
assert(ckey(greenThing.BackgroundColor3) == "56,205,255", "green->cyan failed: " .. ckey(greenThing.BackgroundColor3))
assert(ckey(main.BackgroundColor3) == "12,14,21", "window bg failed")
assert(ckey(top.BackgroundColor3) == "16,19,29", "top bar failed")
assert(ckey(loadBar.BackgroundColor3) == "26,30,42", "loading bar failed")
print("SKIN OK: colors remapped")

-- 2) chrome upgrade
local hasCorner = main:FindFirstChildOfClass("UICorner") ~= nil
local strokeGrad = mainStroke:FindFirstChildOfClass("UIGradient") ~= nil
assert(hasCorner, "window corner missing")
assert(strokeGrad, "stroke gradient missing")
assert(main.ClipsDescendants == true, "clips missing")
assert(main.BackgroundTransparency == 0.12, "window transparency not glassed")
print("CHROME OK: corner + gradient stroke + clips")

-- 3) card injected
Glass.ensureCard()
local card = content:FindFirstChild("MarvinHopFinder")
assert(card, "card not injected")
assert(card:FindFirstChild("HopToggle") and card:FindFirstChild("MinValue") and card:FindFirstChild("StatusDot"), "card children missing")
print("CARD OK: injected into Egg Finder content")

-- 3b) skin must NOT touch the card subtree
Glass.skinAll()
assert(ckey(card.BackgroundColor3) == "15,17,23", "skin touched card bg: " .. ckey(card.BackgroundColor3))
print("CARD PROTECTED OK")

-- 4) toggle wiring: our button fires the real one
local realClicked = { 0 }
togBtn.MouseButton1Click:Connect(function() realClicked[1] = realClicked[1] + 1 end)
card:FindFirstChild("HopToggle").MouseButton1Click:fire()
assert(realClicked[1] == 1, "real toggle not fired")
print("TOGGLE WIRING OK: real Auto Hop button fired")

-- 5) mirror ON state
track.BackgroundColor3 = C3(56, 205, 255)   -- post-skin ON color
Glass.ensureCard()
assert(card:FindFirstChild("HopToggle").Text == "HOP FINDER: ON", "toggle mirror failed: " .. card:FindFirstChild("HopToggle").Text)
print("MIRROR OK: ON state reflected")

-- 6) status mirror
Glass.ensureCard()
assert(card:FindFirstChild("Status").Text == "SCANNING", "status mirror failed")
print("STATUS OK: SCANNING mirrored")

-- 7) rarity + mode value mirror
assert(card:FindFirstChild("RarityBtn").Text == "Rarity: Rare", card:FindFirstChild("RarityBtn").Text)
assert(card:FindFirstChild("ModeBtn").Text == "Mode: Until An Egg Matches", card:FindFirstChild("ModeBtn").Text)
print("VALUES OK: rarity + mode mirrored")

-- 8) min value drives the real slider box
local ourBox = card:FindFirstChild("MinValue")
ourBox.Text = "50m"
ourBox.FocusLost:fire(true)
assert(minReal.Text == "50m", "real slider box not written: " .. tostring(minReal.Text))
assert(minFired[1] == true, "real slider FocusLost not fired")
print("MINVALUE OK: written into real slider + FocusLost fired")

-- 9) rarity button opens real dropdown
local rarClicked = { 0 }
rarBtn.MouseButton1Click:Connect(function() rarClicked[1] = rarClicked[1] + 1 end)
card:FindFirstChild("RarityBtn").MouseButton1Click:fire()
assert(rarClicked[1] == 1, "real rarity dropdown not fired")
print("DROPDOWN OK: real Min Rarity opened")

-- 10) free finder launcher button
local mfBtn = card:FindFirstChild("MarvinFinder")
assert(mfBtn, "launcher button missing")
mfBtn.MouseButton1Click:fire()
assert(mfBtn.Text == "MARVIN FINDER RUNNING", "launcher failed: " .. mfBtn.Text)
mfBtn.MouseButton1Click:fire()  -- second click still allowed (Busy cleared)
print("LAUNCHER OK: free finder loadstring executed")

print("ALL GLASS SKIN TESTS PASSED")
