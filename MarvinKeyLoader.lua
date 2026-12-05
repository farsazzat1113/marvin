--=====================================================
-- MARVIN | Key Loader 🗝
-- بوابة المفتاح — بتشتغل قبل ما مارفن فايندر يتحمّل
-- المفتاح: MARVIN- + 40 حرف hex | صالح 3 ساعات من الإصدار | مربوط بجهازك (HWID)
--=====================================================

-- ⚙️ ═══════════════ الإعدادات ═══════════════
local KEY_CHECK_URL = "https://YOUR-KEY-SERVER.example.com/check" -- ⬅️⬅️ ده اللينك اللي هيتغير لما سيرفر فحص المفاتيح يجهز
local USE_MOCK_KEY_SERVER = true -- 🧪 دلوقتي شغال بسيرفر وهمي للتجربة. لما السيرفر الحقيقي يجهز: حط اللينك الصح فوق وخلّي دي false
local FINDER_URL = "https://raw.githubusercontent.com/farsazzat1113/marvin/arena/f7db326c-marvin/MarvinFinderFree.lua" -- السكريبت اللي بيتحمّل بعد ما المفتاح يتأكد
local KEY_TTL_SECONDS = 3 * 60 * 60 -- صلاحية المفتاح: 3 ساعات من وقت إصداره (السيرفر هو اللي بيفرضها، ده للعرض/المحاكاة بس)
local DISCORD_CHANNEL = "#get-key" -- شانل سيرفر الديسكورد اللي البوت بيصدر منه المفاتيح

-- 🌐 شكل الرد المتوقع من السيرفر الحقيقي (JSON):
--    مفتاح صحيح: {"valid":true,"expires_at":1234567890}
--    مفتاح غلط:  {"valid":false,"reason":"invalid"}
--    مفتاح منتهي: {"valid":false,"reason":"expired"}
-- السيرفر بيستلم: GET على KEY_CHECK_URL مع ?key=...&hwid=...
-- ولازم السيرفر نفسه يربط المفتاح بأول HWID اتسجّل بيه ويرفض أي جهاز تاني.

local Players = game:GetService("Players")
local player = Players.LocalPlayer

-- 🔑 HWID بتاع الجهاز — بنجرب كل المصادر المعروفة بالترتيب
local function getHWID()
    local ok, id = pcall(function() return gethwid() end)
    if ok and type(id) == "string" and #id > 0 then return id end
    local ok2, id2 = pcall(function() return game:GetService("RbxAnalyticsService"):GetClientId() end)
    if ok2 and type(id2) == "string" and #id2 > 0 then return id2 end
    local ok3, uid = pcall(function() return tostring(Players.LocalPlayer.UserId) end)
    if ok3 and uid and #uid > 0 then return "uid-" .. uid end
    return "unknown-hwid"
end
local HWID = getHWID()

-- ✅ فحص صيغة المفتاح: MARVIN- وبعدها 40 حرف hex بالظبط
local function keyFormatOk(key)
    if type(key) ~= "string" then return false end
    local hex = key:match("^MARVIN%-(.+)$")
    return hex ~= nil and #hex == 40 and hex:match("^[0-9a-fA-F]+$") ~= nil
end

-- 🧪 ═══════ سيرفر وهمي للتجربة (بيشتغل بس طول ما USE_MOCK_KEY_SERVER = true) ═══════
-- مفاتيح تجريبية:
--   MARVIN- + 40×"0"           → مفتاح غلط (مش موجود)
--   MARVIN- + 40×"e"           → مفتاح منتهي الصلاحية
--   أي مفتاح تاني بالصيغة الصح → صالح لمدة 3 ساعات من دلوقتي
local function checkKeyMock(key, hwid)
    local hex = key:sub(8) -- بعد "MARVIN-"
    if hex == string.rep("0", 40) then
        return { valid = false, reason = "invalid" }
    end
    if hex:lower() == string.rep("e", 40) then
        return { valid = false, reason = "expired", expires_at = os.time() - 1 }
    end
    return { valid = true, expires_at = os.time() + KEY_TTL_SECONDS }
end

-- 🌐 الفحص الحقيقي على السيرفر (بيشتغل لما USE_MOCK_KEY_SERVER = false)
local function checkKeyRemote(key, hwid)
    local Http = game:GetService("HttpService")
    local sep = KEY_CHECK_URL:find("?", 1, true) and "&" or "?"
    local url = KEY_CHECK_URL .. sep .. "key=" .. Http:UrlEncode(key) .. "&hwid=" .. Http:UrlEncode(hwid)
    local ok, body = pcall(function() return game:HttpGet(url) end)
    if not ok or type(body) ~= "string" or #body == 0 then return nil end
    local okj, data = pcall(function() return Http:JSONDecode(body) end)
    if not okj or type(data) ~= "table" then return nil end
    return data
end

-- 🔍 التحقق الموحّد: بيرجع true لو صالح، أو false + السبب ("invalid" / "expired" / "network")
local function validateKey(key, hwid)
    if type(key) ~= "string" then return false, "invalid" end
    key = key:gsub("%s", "")
    if not keyFormatOk(key) then return false, "invalid" end
    local data
    if USE_MOCK_KEY_SERVER then
        data = checkKeyMock(key, hwid)
    else
        data = checkKeyRemote(key, hwid)
        if not data then return false, "network" end
    end
    if not data.valid then
        return false, (data.reason == "expired" and "expired" or "invalid")
    end
    local exp = tonumber(data.expires_at)
    if exp and os.time() > exp then return false, "expired" end
    return true
end

-- 🚀 تحميل مارفن فايندر — مش بيتنفّذ خالص غير بعد مفتاح صحيح
local function startFinder()
    local ok, err = pcall(function()
        local src = game:HttpGet(FINDER_URL .. "?v=" .. os.time())
        local fn = loadstring(src)
        fn()
    end)
    if not ok then warn("[MARVIN KEY] فشل تحميل الفايندر: " .. tostring(err)) end
end

-- 🖥 واجهة إدخال المفتاح
local function getUIParent()
    local ok, hui = pcall(function() return gethui() end)
    if ok and hui then return hui end
    local ok2, core = pcall(function() return game:GetService("CoreGui") end)
    if ok2 and core then return core end
    return player:WaitForChild("PlayerGui", 60)
end

local gui = Instance.new("ScreenGui")
gui.Name = "MARVIN_KEY_GATE"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.DisplayOrder = 9999
gui.Parent = getUIParent()

local win = Instance.new("Frame")
win.Name = "GateWindow"
win.AnchorPoint = Vector2.new(0.5, 0.5)
win.Position = UDim2.new(0.5, 0, 0.5, 0)
win.Size = UDim2.new(0, 360, 0, 226)
win.BackgroundColor3 = Color3.fromRGB(10, 10, 12)
win.BorderSizePixel = 0
win.Parent = gui

local winCorner = Instance.new("UICorner")
winCorner.CornerRadius = UDim.new(0, 10)
winCorner.Parent = win

local winStroke = Instance.new("UIStroke")
winStroke.Color = Color3.fromRGB(212, 175, 55)
winStroke.Thickness = 1.5
winStroke.Transparency = 0.2
winStroke.Parent = win

local title = Instance.new("TextLabel")
title.Name = "GateTitle"
title.BackgroundTransparency = 1
title.Position = UDim2.new(0, 0, 0, 14)
title.Size = UDim2.new(1, 0, 0, 26)
title.Font = Enum.Font.GothamBold
title.TextSize = 20
title.TextColor3 = Color3.fromRGB(212, 175, 55)
title.Text = "🗝 MARVIN"
title.Parent = win

local hint = Instance.new("TextLabel")
hint.Name = "GateHint"
hint.BackgroundTransparency = 1
hint.Position = UDim2.new(0, 16, 0, 46)
hint.Size = UDim2.new(1, -32, 0, 34)
hint.Font = Enum.Font.Gotham
hint.TextSize = 12
hint.TextWrapped = true
hint.TextColor3 = Color3.fromRGB(168, 162, 158)
hint.Text = "اكتب المفتاح اللي وصلك من شانل " .. DISCORD_CHANNEL .. " في الديسكورد — صالح 3 ساعات ومرتبط بجهازك"
hint.Parent = win

local box = Instance.new("TextBox")
box.Name = "MarvinKeyInput"
box.Position = UDim2.new(0, 16, 0, 88)
box.Size = UDim2.new(1, -32, 0, 40)
box.BackgroundColor3 = Color3.fromRGB(20, 20, 24)
box.TextColor3 = Color3.fromRGB(245, 245, 240)
box.PlaceholderText = "MARVIN-xxxxxxxx..."
box.PlaceholderColor3 = Color3.fromRGB(120, 116, 112)
box.Font = Enum.Font.Code
box.TextSize = 14
box.Text = ""
box.ClearTextOnFocus = false
box.BorderSizePixel = 0
box.Parent = win

local boxCorner = Instance.new("UICorner")
boxCorner.CornerRadius = UDim.new(0, 8)
boxCorner.Parent = box

local boxPad = Instance.new("UIPadding")
boxPad.PaddingLeft = UDim.new(0, 10)
boxPad.PaddingRight = UDim.new(0, 10)
boxPad.Parent = box

local btn = Instance.new("TextButton")
btn.Name = "MarvinKeySubmit"
btn.Position = UDim2.new(0, 16, 0, 138)
btn.Size = UDim2.new(1, -32, 0, 40)
btn.BackgroundColor3 = Color3.fromRGB(220, 38, 38)
btn.TextColor3 = Color3.fromRGB(255, 255, 255)
btn.Font = Enum.Font.GothamBold
btn.TextSize = 15
btn.Text = "دخول ✅"
btn.BorderSizePixel = 0
btn.Parent = win

local btnCorner = Instance.new("UICorner")
btnCorner.CornerRadius = UDim.new(0, 8)
btnCorner.Parent = btn

local status = Instance.new("TextLabel")
status.Name = "MarvinKeyStatus"
status.BackgroundTransparency = 1
status.Position = UDim2.new(0, 16, 0, 186)
status.Size = UDim2.new(1, -32, 0, 32)
status.Font = Enum.Font.Gotham
status.TextSize = 12
status.TextWrapped = true
status.TextColor3 = Color3.fromRGB(220, 80, 80)
status.Text = ""
status.Parent = win

-- 🚦 منطق الضغط على دخول
local busy = false
local function submit()
    if busy then return end
    busy = true
    status.TextColor3 = Color3.fromRGB(168, 162, 158)
    status.Text = "⏳ بيتأكد من المفتاح..."
    local ok, reason = validateKey(box.Text, HWID)
    if ok then
        status.TextColor3 = Color3.fromRGB(52, 235, 150)
        status.Text = "✅ المفتاح صح! بيحمّل مارفن..."
        pcall(function() gui:Destroy() end)
        startFinder()
        return
    end
    busy = false
    status.TextColor3 = Color3.fromRGB(220, 80, 80)
    if reason == "expired" then
        status.Text = "❌ وقت المفتاح خلص (صالح 3 ساعات بس). هات مفتاح جديد من شانل " .. DISCORD_CHANNEL .. " في الديسكورد."
    elseif reason == "network" then
        status.Text = "⚠️ مش قادر أوصل لسيرفر المفاتيح دلوقتي. جرب تاني."
    else
        status.Text = "❌ المفتاح غلط. هات مفتاح جديد من شانل " .. DISCORD_CHANNEL .. " في الديسكورد."
    end
end

btn.MouseButton1Click:Connect(submit)
box.FocusLost:Connect(function(enterPressed)
    if enterPressed then submit() end
end)
