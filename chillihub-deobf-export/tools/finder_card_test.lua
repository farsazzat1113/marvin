-- Harness: mock Roblox API + hub state, run the injected card block, simulate interaction.
local created = {}
local connections = { Heartbeat = {} }

-- Enum mock: any access returns a unique token
Enum = setmetatable({}, {__index = function(_, k)
    return setmetatable({}, {__index = function(_, k2) return k .. "." .. k2 end})
end})

Color3 = {
    fromRGB = function(r, g, b) return {r = r, g = g, b = b, __c3 = true} end,
    fromHex = function(h) return {hex = h, __c3 = true} end,
    new = function(r, g, b) return {r = r, g = g, b = b, __c3 = true} end,
}
local function dim(a, b, c, d) return {a or 0, b or 0, c or 0, d or 0} end
UDim2 = { new = dim, fromScale = function(a,b) return dim(a,0,b,0) end, fromOffset = function(a,b) return dim(0,a,0,b) end }
UDim = { new = function(a,b) return {a,b} end }
Vector2 = { new = function(a,b) return {a,b} end }
ColorSequenceKeypoint = { new = function(t, c) return {t = t, c = c} end }
ColorSequence = { new = function(a) return {__cs = a} end }

local function mkSignal()
    local sig = { __handlers = {} }
    sig.Connect = function(_, f) table.insert(sig.__handlers, f) return { Disconnect = function() end } end
    sig.fire = function(_, ...) for _, f in ipairs(sig.__handlers) do f(...) end end
    return sig
end

Instance = {}
Instance.new = function(class)
    local obj = { __class = class, __children = {}, __props = {} }
    obj.Name = class
    obj.MouseButton1Click = mkSignal()
    obj.FocusLost = mkSignal()
    obj.__signals = { MouseButton1Click = obj.MouseButton1Click, FocusLost = obj.FocusLost }
    return setmetatable(obj, {
        __index = function(t, k)
            local raw = rawget(t, k)
            if raw ~= nil then return raw end
            return t.__props[k]
        end,
        __newindex = function(t, k, v)
            if k == "Parent" and v then
                table.insert(v.__children or {}, t)
            end
            rawset(t, k, v)
        end,
    })
end
table.insert(created, Instance)

-- hub state mocks
local settings = { autoHop = false, hopWhen = "After stealing a match" }
W = {
    [20] = {
        RANY = { "Any", "Basic", "Rare", "Epic", "Legendary", "Mythic", "Cosmic" },
        minRar = function(name)
            if name == "Any" then return nil end
            return { [name] = true }
        end,
    },
    [25] = settings,
    [61] = { Heartbeat = mkSignal() },
}
local pokes = 0
function A() pokes = pokes + 1 end
local heartbeats = {}
function L(sig, fn) table.insert(heartbeats, fn) return { Disconnect = function() end } end

My = { b = Instance.new("Frame") }
local toggleSets = {}
Fy = { Value = false, Set = function(self, v) settings.autoHop = (v == true); table.insert(toggleSets, v) end }
By = {}
ly = "Idle"
ny = "idle"
cy = { idle = { "IDLE", "#9AA3B5" }, scan = { "SCANNING", "#7FD8FF" }, found = { "FILTER EGG HERE", "#4DFF7A" } }
fy = "No egg matches here"
Py = "After stealing a match"

-- run the card block (inlined)
    do
        local HFc, HFu = Color3.fromRGB, UDim2.new;
        local HF_MODES = {
            {
                "After stealing a match",
                "Steal Then Hop"
            },
            {
                "No egg matches here",
                "Until Egg Matches"
            },
            {
                "A rare egg spawned",
                "After Rare Spawns"
            }
        };
        local HF_STATUS = {
            idle = "#9AA3B5",
            scan = "#7FD8FF",
            found = "#4DFF7A",
            night = "#9C8CFF",
            rare = "#FF7AE0",
            steal = "#FFC24D",
            joining = "#FF9A3D",
            race = "#FFD452",
            star = "#FFEE8C"
        };
        local function HFglass(par, rad)
            local c = Instance.new("UICorner");
            c.CornerRadius = UDim.new(0, rad);
            c.Parent = par;
            return c;
        end;
        local card = Instance.new("Frame");
        card.Name = "MarvinHopFinder";
        card.BackgroundColor3 = HFc(15, 17, 23);
        card.BackgroundTransparency = 0.08;
        card.BorderSizePixel = 0;
        card.Size = HFu(1, 0, 0, 152);
        card.LayoutOrder = 0;
        HFglass(card, 10);
        do
            local s = Instance.new("UIStroke");
            s.Thickness = 1.4;
            s.Color = HFc(56, 205, 255);
            s.Transparency = 0.3;
            s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border;
            s.Parent = card;
            local g = Instance.new("UIGradient");
            g.Rotation = 30;
            g.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, HFc(56, 205, 255)),
                ColorSequenceKeypoint.new(0.5, HFc(140, 110, 255)),
                ColorSequenceKeypoint.new(1, HFc(255, 110, 180))
            });
            g.Parent = s;
        end;
        local tl = Instance.new("TextLabel");
        tl.Name = "Title";
        tl.BackgroundTransparency = 1;
        tl.Position = HFu(0, 12, 0, 8);
        tl.Size = HFu(0, 104, 0, 18);
        tl.Font = Enum.Font.GothamBlack;
        tl.TextSize = 13;
        tl.TextColor3 = HFc(56, 205, 255);
        tl.TextXAlignment = Enum.TextXAlignment.Left;
        tl.Text = "HOP FINDER";
        tl.Parent = card;
        local dot = Instance.new("Frame");
        dot.Name = "StatusDot";
        dot.AnchorPoint = Vector2.new(0, 0.5);
        dot.Position = HFu(0, 122, 0, 17);
        dot.Size = HFu(0, 8, 0, 8);
        dot.BackgroundColor3 = HFc(154, 163, 181);
        dot.BorderSizePixel = 0;
        HFglass(dot, 99);
        dot.Parent = card;
        local st = Instance.new("TextLabel");
        st.Name = "Status";
        st.BackgroundTransparency = 1;
        st.Position = HFu(0, 136, 0, 8);
        st.Size = HFu(1, -148, 0, 18);
        st.Font = Enum.Font.GothamBold;
        st.TextSize = 11;
        st.TextColor3 = HFc(200, 208, 225);
        st.TextXAlignment = Enum.TextXAlignment.Left;
        st.TextTruncate = Enum.TextTruncate.AtEnd;
        st.Text = "Idle";
        st.Parent = card;
        local function HFbtn(x0, x1, txt)
            local b = Instance.new("TextButton");
            b.BackgroundColor3 = HFc(38, 42, 54);
            b.BackgroundTransparency = 0.12;
            b.BorderSizePixel = 0;
            b.Position = HFu(x0, x1, 0, 34);
            b.Size = HFu(0.5, -18, 0, 26);
            b.Font = Enum.Font.GothamBold;
            b.TextSize = 11;
            b.TextColor3 = HFc(235, 238, 245);
            b.TextTruncate = Enum.TextTruncate.AtEnd;
            b.AutoButtonColor = false;
            b.Text = txt;
            HFglass(b, 7);
            local bs = Instance.new("UIStroke");
            bs.Thickness = 1;
            bs.Color = HFc(255, 255, 255);
            bs.Transparency = 0.85;
            bs.Parent = b;
            b.Parent = card;
            return b;
        end;
        local rarBtn = HFbtn(0, 12, "Rarity: Any");
        local modeBtn = HFbtn(0.5, 6, "Mode: Steal Then Hop");
        local minBox = Instance.new("TextBox");
        minBox.Name = "MinValue";
        minBox.BackgroundColor3 = HFc(22, 25, 34);
        minBox.BackgroundTransparency = 0.1;
        minBox.BorderSizePixel = 0;
        minBox.Position = HFu(0, 12, 0, 68);
        minBox.Size = HFu(1, -24, 0, 26);
        minBox.Font = Enum.Font.GothamBold;
        minBox.TextSize = 11;
        minBox.TextColor3 = HFc(235, 238, 245);
        minBox.PlaceholderColor3 = HFc(120, 128, 148);
        minBox.PlaceholderText = "Min value to find  (250k, 50m, 1.5b - empty = any)";
        minBox.ClearTextOnFocus = false;
        minBox.Text = "";
        HFglass(minBox, 7);
        do
            local ms = Instance.new("UIStroke");
            ms.Thickness = 1;
            ms.Color = HFc(56, 205, 255);
            ms.Transparency = 0.6;
            ms.Parent = minBox;
        end;
        minBox.Parent = card;
        local tog = Instance.new("TextButton");
        tog.Name = "HopToggle";
        tog.BorderSizePixel = 0;
        tog.Position = HFu(0, 12, 0, 102);
        tog.Size = HFu(1, -24, 0, 36);
        tog.Font = Enum.Font.GothamBlack;
        tog.TextSize = 13;
        tog.TextColor3 = HFc(255, 255, 255);
        tog.AutoButtonColor = false;
        tog.Text = "HOP FINDER: OFF";
        tog.BackgroundColor3 = HFc(205, 52, 52);
        HFglass(tog, 8);
        local togG = Instance.new("UIGradient");
        togG.Rotation = 90;
        togG.Color = ColorSequence.new(HFc(205, 52, 52), HFc(140, 26, 36));
        togG.Parent = tog;
        tog.Parent = card;
        local HFstate = {
            rarI = 1
        };
        rarBtn.MouseButton1Click:Connect(function()
            local list = W[20].RANY;
            if type(list) ~= "table" or # list == 0 then
                return;
            end;
            HFstate.rarI = HFstate.rarI % # list + 1;
            local nm = list[HFstate.rarI];
            rarBtn.Text = "Rarity: " .. tostring(nm);
            By.rar = W[20].minRar(nm);
            A();
        end);
        modeBtn.MouseButton1Click:Connect(function()
            local cur = W[25].hopWhen;
            local ix = 1;
            for i2, m2 in ipairs(HF_MODES) do
                if m2[1] == cur then
                    ix = i2;
                end;
            end;
            ix = ix % # HF_MODES + 1;
            W[25].hopWhen = HF_MODES[ix][1];
            modeBtn.Text = "Mode: " .. HF_MODES[ix][2];
            A();
        end);
        minBox.FocusLost:Connect(function(enter)
            if not (enter) then
                return;
            end;
            local txt = tostring(minBox.Text or ""):gsub("[%s,/]", ""):lower();
            if txt == "" or txt == "off" then
                By.minV = nil;
                minBox.Text = "";
                A();
                return;
            end;
            local num, sfx = txt:match("^([%d%.]+)([kmbt]?)$");
            num = tonumber(num);
            if not (num) then
                minBox.Text = "";
                return;
            end;
            num = num * (({
                k = 1000,
                m = 1000000,
                b = 1000000000,
                t = 1000000000000
            })[sfx] or 1);
            By.minV = num > 0 and num or nil;
            A();
        end);
        tog.MouseButton1Click:Connect(function()
            Fy:Set(not (W[25].autoHop == true));
        end);
        local lastOn, lastMode, lastTxt = nil, nil, nil;
        L(W[61].Heartbeat, function()
            local on = W[25].autoHop == true;
            if on ~= lastOn then
                lastOn = on;
                tog.Text = on and "HOP FINDER: ON" or "HOP FINDER: OFF";
                togG.Color = on and ColorSequence.new(HFc(34, 180, 92), HFc(18, 118, 58)) or ColorSequence.new(HFc(205, 52, 52), HFc(140, 26, 36));
            end;
            local hw = W[25].hopWhen;
            if hw ~= lastMode then
                lastMode = hw;
                for i2, m2 in ipairs(HF_MODES) do
                    if m2[1] == hw then
                        modeBtn.Text = "Mode: " .. m2[2];
                    end;
                end;
            end;
            if ly ~= lastTxt then
                lastTxt = ly;
                st.Text = tostring(ly);
            end;
            local hex = HF_STATUS[ny] or HF_STATUS.idle;
            local ok, col = pcall(Color3.fromHex, hex);
            if ok and dot.BackgroundColor3 ~= col then
                dot.BackgroundColor3 = col;
            end;
        end);
        card.Parent = My.b;
    end;

-- find the card
local card
for _, ch in ipairs(My.b.__children) do
    if ch.Name == "MarvinHopFinder" then card = ch end
end
assert(card, "card not parented into section content")
print("CARD OK: parented, size h =", card.Size[4])

local function findChild(root, name)
    for _, ch in ipairs(root.__children) do
        if ch.Name == name then return ch end
    end
end
local dot = findChild(card, "StatusDot")
local status = findChild(card, "Status")
local minBox = findChild(card, "MinValue")
local tog = findChild(card, "HopToggle")
assert(dot and status and minBox and tog, "missing child")
local btns = {}
for _, ch in ipairs(card.__children) do
    if ch.__class == "TextButton" and ch ~= tog then table.insert(btns, ch) end
end
assert(#btns == 2, "expected 2 cycle buttons, got " .. #btns)
local rarBtn = btns[1]
local modeBtn = btns[2]
print("CHILDREN OK: dot, status, minBox, toggle, rarity, mode")

-- simulate: toggle on
tog.__signals.MouseButton1Click:fire()
assert(settings.autoHop == true, "toggle did not set autoHop")
-- heartbeat paint
for _, f in ipairs(heartbeats) do f() end
assert(tog.Text == "HOP FINDER: ON", "toggle text not ON: " .. tostring(tog.Text))
print("TOGGLE OK: ON state painted, text =", tog.Text)

-- simulate: cycle rarity twice (Any -> Basic -> Rare)
rarBtn.__signals.MouseButton1Click:fire()
rarBtn.__signals.MouseButton1Click:fire()
assert(rarBtn.Text == "Rarity: Rare", rarBtn.Text)
assert(By.rar and By.rar.Rare, "By.rar not set")
print("RARITY OK:", rarBtn.Text)

-- simulate: cycle mode (Steal Then Hop -> Until Egg Matches)
modeBtn.__signals.MouseButton1Click:fire()
assert(settings.hopWhen == "No egg matches here", tostring(settings.hopWhen))
for _, f in ipairs(heartbeats) do f() end
print("MODE OK:", modeBtn.Text)

-- simulate: type min value
minBox.Text = "50m"
minBox.__signals.FocusLost:fire(true)
assert(By.minV == 50000000, tostring(By.minV))
minBox.Text = ""
minBox.__signals.FocusLost:fire(true)
assert(By.minV == nil, "minV not cleared")
print("MINVALUE OK: 50m parsed + cleared")

-- status propagation
ly = "Looking around this server"
ny = "scan"
for _, f in ipairs(heartbeats) do f() end
assert(status.Text == "Looking around this server", status.Text)
assert(dot.BackgroundColor3.hex == "#7FD8FF")
print("STATUS OK: text + dot color follow hub status")

print("settings pokes (A calls):", pokes)
print("ALL CARD TESTS PASSED")
