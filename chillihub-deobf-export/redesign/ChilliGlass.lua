--================================================================================================--
--  Chilli Hub — GLASS EDITION (runtime skin + MARVIN Hop Finder card)
--
--  HOW IT WORKS:
--    1. Launches the ORIGINAL Chilli Hub script, 100% untouched — every feature,
--       event handler and contextual button works exactly as shipped.
--    2. A live skin engine re-themes the hub's UI to the glass design
--       (dark navy glass, cyan/purple/pink accents) by remapping the stock
--       palette on real instances, continuously (the library re-paints on
--       state changes; the skin re-applies right after).
--    3. Injects the MARVIN glass Hop Finder card at the top of
--       Auto Hop > Egg Finder, wired to the REAL controls:
--         - ON/OFF drives the hub's own Auto Hop toggle
--         - Rarity / Mode open the hub's own dropdowns
--         - Min value types into the hub's own slider box
--         - status dot + line mirror the hub's live status display
--
--  Nothing is removed or rewritten — this is a layer on top of the original.
--================================================================================================--

local ENV = getgenv and getgenv() or _G;
if ENV.ChilliGlassLoaded then
    return;
end;
ENV.ChilliGlassLoaded = true;

local C3 = Color3.fromRGB;

--  The ORIGINAL Chilli Hub, always the LATEST official build (live loader) so
--  every current event feature ships the moment Chilli Hub releases it.
--  Falls back to our hosted v2422 snapshot if the live loader is unreachable.
local LIVE_URL = "https://api.luarmor.net/files/v4/loaders/130307ddb90b87125e0a381843ee1563.lua";
local ORIGINAL_URL = "https://raw.githubusercontent.com/farsazzat1113/marvin/arena/f7db326c-marvin/chillihub-deobf-export/original/StealAnEggg_v2422.txt";

--================================================================================================--
--  1) Launch the original script (untouched, live-first)
--================================================================================================--
task.spawn(function()
    local started = false;
    local okLive, errLive = pcall(function()
        local src = game:HttpGet(LIVE_URL .. "?v=" .. os.time());
        if type(src) == "string" and # src > 100 then
            local fn = loadstring(src);
            if fn then
                fn();
                started = true;
            end;
        end;
    end);
    if started then
        return;
    end;
    warn("[ChilliGlass] live loader unreachable (" .. tostring(errLive) .. ") - using hosted v2422 snapshot");
    local ok, err = pcall(function()
        loadstring(game:HttpGet(ORIGINAL_URL .. "?v=" .. os.time()))();
    end);
    if not (ok) then
        warn("[ChilliGlass] original script failed to start: " .. tostring(err));
    end;
end);

--================================================================================================--
--  2) Glass theme engine
--================================================================================================--
local function keyOf(c)
    return math.floor(c.R * 255 + 0.5) .. "," .. math.floor(c.G * 255 + 0.5) .. "," .. math.floor(c.B * 255 + 0.5);
end;
local MAP = {};
local function M(r, g, b, r2, g2, b2)
    MAP[r .. "," .. g .. "," .. b] = C3(r2, g2, b2);
end;
-- stock palette -> glass palette
M(0, 0, 0, 12, 14, 21);
M(58, 255, 55, 56, 205, 255);
M(0, 36, 84, 26, 30, 46);
M(0, 31, 54, 13, 15, 23);
M(20, 109, 0, 140, 110, 255);
M(255, 193, 194, 255, 160, 175);
M(255, 132, 123, 245, 90, 115);
M(239, 28, 28, 215, 45, 70);
M(198, 198, 198, 212, 220, 235);
M(175, 0, 0, 160, 32, 48);
M(89, 89, 89, 44, 50, 68);
M(255, 54, 54, 235, 60, 80);
M(126, 0, 0, 140, 28, 44);
M(76, 0, 0, 84, 18, 32);
M(255, 130, 130, 255, 145, 160);
M(255, 72, 72, 255, 95, 115);
M(39, 39, 39, 30, 34, 48);
M(17, 17, 21, 15, 18, 26);
M(70, 70, 78, 54, 60, 80);
M(32, 32, 38, 26, 30, 42);
M(44, 44, 52, 40, 46, 62);
M(190, 190, 190, 178, 188, 205);
M(92, 94, 106, 74, 82, 108);
M(70, 71, 82, 54, 60, 80);
M(38, 39, 46, 30, 35, 50);
M(24, 25, 30, 19, 22, 33);
M(170, 174, 184, 160, 170, 195);
M(111, 0, 2, 16, 19, 29);
M(58, 0, 0, 56, 205, 255);
M(253, 86, 89, 56, 205, 255);
M(255, 11, 15, 140, 110, 255);
M(18, 18, 22, 13, 15, 23);
M(255, 60, 60, 56, 205, 255);
M(255, 120, 90, 140, 110, 255);
M(170, 170, 185, 165, 175, 195);
M(42, 42, 50, 26, 30, 42);
M(255, 50, 50, 56, 205, 255);
M(255, 150, 60, 140, 110, 255);
-- kept on purpose: white, soft whites, gold stars, warning orange, rarity/status colors

local CARD_NAME = "MarvinHopFinder";

local function inCard(inst)
    local ok, a = pcall(inst.FindFirstAncestor, inst, CARD_NAME);
    return ok and a ~= nil;
end;

local function remapColor(c)
    return MAP[keyOf(c)];
end;

local function skinInstance(inst)
    if inCard(inst) then
        return;
    end;
    if inst:IsA("GuiObject") then
        local n = remapColor(inst.BackgroundColor3);
        if n then
            inst.BackgroundColor3 = n;
        end;
    end;
    if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
        local n = remapColor(inst.TextColor3);
        if n then
            inst.TextColor3 = n;
        end;
    end;
    if inst:IsA("TextBox") then
        local n = remapColor(inst.PlaceholderColor3);
        if n then
            inst.PlaceholderColor3 = n;
        end;
    end;
    if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
        local n = remapColor(inst.ImageColor3);
        if n then
            inst.ImageColor3 = n;
        end;
    end;
    if inst:IsA("UIStroke") then
        local n = remapColor(inst.Color);
        if n then
            inst.Color = n;
        end;
    end;
    if inst:IsA("UIGradient") then
        local seq = inst.Color;
        local changed = false;
        local pts = {};
        for _, p in ipairs(seq.Keypoints) do
            local n = remapColor(p.Value);
            if n then
                changed = true;
                pts[# pts + 1] = ColorSequenceKeypoint.new(p.Time, n);
            else
                pts[# pts + 1] = p;
            end;
        end;
        if changed then
            inst.Color = ColorSequence.new(pts);
        end;
    end;
end;

local function guiRoot()
    local ok, h = pcall(gethui);
    if ok and typeof(h) == "Instance" then
        return h;
    end;
    return game:GetService("CoreGui");
end;

local function isChilliGui(g)
    if not (g:IsA("ScreenGui")) then
        return false;
    end;
    if g.Name == "ChilliHubLoading" or g.Name == "ChilliQuickBar" then
        return true;
    end;
    local ok, v = pcall(g.GetAttribute, g, "ChilliRB");
    if ok and v then
        return true;
    end;
    local ok2, v2 = pcall(g.GetAttribute, g, "ChilliLibraryOwned");
    if ok2 and v2 then
        return true;
    end;
    return false;
end;

local Glass = {};
Glass.mapColor = remapColor;

function Glass.skinAll()
    local root = guiRoot();
    for _, g in ipairs(root:GetChildren()) do
        if isChilliGui(g) then
            for _, d in ipairs(g:GetDescendants()) do
                pcall(skinInstance, d);
            end;
        end;
    end;
end;

-- window chrome: rounded corners + gradient stroke on the main window, once
function Glass.upgradeChrome()
    local root = guiRoot();
    for _, g in ipairs(root:GetChildren()) do
        if isChilliGui(g) then
            for _, fr in ipairs(g:GetChildren()) do
                if fr:IsA("Frame") and fr:FindFirstChild("Top") then
                    local done = false;
                    pcall(function()
                        done = fr:GetAttribute("GlassChrome") == true;
                    end);
                    if not (done) then
                        pcall(function()
                            fr:SetAttribute("GlassChrome", true);
                            fr.BackgroundTransparency = 0.12;
                            fr.ClipsDescendants = true;
                            if not (fr:FindFirstChildOfClass("UICorner")) then
                                local c = Instance.new("UICorner");
                                c.CornerRadius = UDim.new(0, 12);
                                c.Parent = fr;
                            end;
                            local s = fr:FindFirstChildOfClass("UIStroke");
                            if s then
                                s.Transparency = 0.35;
                                s.Thickness = 1.4;
                                if not (s:FindFirstChildOfClass("UIGradient")) then
                                    local gr = Instance.new("UIGradient");
                                    gr.Rotation = 30;
                                    gr.Color = ColorSequence.new({
                                        ColorSequenceKeypoint.new(0, C3(56, 205, 255)),
                                        ColorSequenceKeypoint.new(0.5, C3(140, 110, 255)),
                                        ColorSequenceKeypoint.new(1, C3(255, 110, 180))
                                    });
                                    gr.Parent = s;
                                end;
                            end;
                        end);
                    end;
                end;
            end;
        end;
    end;
end;

--================================================================================================--
--  3) MARVIN glass Hop Finder card (wired to the REAL controls)
--================================================================================================--
local STATUS_WORDS = {
    IDLE = true,
    SCANNING = true,
    ["FILTER EGG HERE"] = true,
    NIGHT = true,
    WAITING = true,
    ["AUTO STEAL BUSY"] = true,
    ["JOINING SERVER"] = true,
    ["RACING EVENT"] = true,
    ["SHOOTING STAR"] = true
};
local RARITY_WORDS = {
    Any = true,
    Basic = true,
    Rare = true,
    Epic = true,
    Legendary = true,
    Mythic = true,
    Cosmic = true,
    Secret = true,
    Divine = true,
    Prismatic = true
};
local MODE_WORDS = {
    ["Steal Then Hop"] = true,
    ["Until An Egg Matches"] = true,
    ["After A Rare Spawns"] = true
};

local function findSectionContent()
    local root = guiRoot();
    for _, g in ipairs(root:GetChildren()) do
        if isChilliGui(g) then
            local sec = g:FindFirstChild("Egg FinderSection", true);
            if sec then
                local wrap = sec:FindFirstChild("CollapsibleContent");
                local content = wrap and wrap:FindFirstChild("Content");
                if content then
                    return content, sec;
                end;
            end;
        end;
    end;
    return nil;
end;

local function findRow(sec, rowName)
    return sec:FindFirstChild(rowName .. "CollapsibleContent", true);
end;

local function rowButton(row)
    local best = nil;
    local bestZ = - 1;
    for _, d in ipairs(row:GetDescendants()) do
        if d:IsA("TextButton") or d:IsA("ImageButton") then
            local z = d.ZIndex or 0;
            if z > bestZ then
                best, bestZ = d, z;
            end;
        end;
    end;
    return best;
end;

local function realClick(btn)
    if not (btn) then
        return;
    end;
    if firesignal then
        local ok = pcall(firesignal, btn.MouseButton1Click);
        if ok then
            return;
        end;
    end;
    pcall(function()
        local vim = game:GetService("VirtualInputManager");
        local p, s = btn.AbsolutePosition, btn.AbsoluteSize;
        local x, y = p.X + s.X / 2, p.Y + s.Y / 2;
        vim:SendMouseButtonEvent(x, y, 0, true, game, 1);
        task.wait(0.03);
        vim:SendMouseButtonEvent(x, y, 0, false, game, 1);
    end);
end;

local function rowShowsOn(row)
    -- the hub toggle paints its track with the accent color when ON
    for _, d in ipairs(row:GetDescendants()) do
        if d:IsA("GuiObject") then
            local k = keyOf(d.BackgroundColor3);
            if k == "58,255,55" or k == "56,205,255" then
                return true;
            end;
        end;
    end;
    return false;
end;

local function rowValueText(row, title, vocab)
    for _, d in ipairs(row:GetDescendants()) do
        if d:IsA("TextLabel") or d:IsA("TextButton") then
            local t = d.Text;
            if t and t ~= "" and t ~= title and vocab[t] then
                return t;
            end;
        end;
    end;
    return nil;
end;

local function findStatusLabel(sec)
    for _, d in ipairs(sec:GetDescendants()) do
        if d:IsA("TextLabel") and STATUS_WORDS[d.Text] then
            return d;
        end;
    end;
    return nil;
end;

local function glassCorner(par, rad)
    local c = Instance.new("UICorner");
    c.CornerRadius = UDim.new(0, rad);
    c.Parent = par;
    return c;
end;

Glass.card = nil;

function Glass.ensureCard()
    local content, sec = findSectionContent();
    if not (content) then
        return;
    end;
    local card = content:FindFirstChild(CARD_NAME);
    if not (card) then
        card = Instance.new("Frame");
        card.Name = CARD_NAME;
        card.BackgroundColor3 = C3(15, 17, 23);
        card.BackgroundTransparency = 0.08;
        card.BorderSizePixel = 0;
        card.Size = UDim2.new(1, 0, 0, 190);
        card.LayoutOrder = 0;
        glassCorner(card, 10);
        do
            local s = Instance.new("UIStroke");
            s.Thickness = 1.4;
            s.Color = C3(56, 205, 255);
            s.Transparency = 0.3;
            s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border;
            s.Parent = card;
            local g = Instance.new("UIGradient");
            g.Rotation = 30;
            g.Color = ColorSequence.new({
                ColorSequenceKeypoint.new(0, C3(56, 205, 255)),
                ColorSequenceKeypoint.new(0.5, C3(140, 110, 255)),
                ColorSequenceKeypoint.new(1, C3(255, 110, 180))
            });
            g.Parent = s;
        end;
        local tl = Instance.new("TextLabel");
        tl.Name = "Title";
        tl.BackgroundTransparency = 1;
        tl.Position = UDim2.new(0, 12, 0, 8);
        tl.Size = UDim2.new(0, 104, 0, 18);
        tl.Font = Enum.Font.GothamBlack;
        tl.TextSize = 13;
        tl.TextColor3 = C3(56, 205, 255);
        tl.TextXAlignment = Enum.TextXAlignment.Left;
        tl.Text = "HOP FINDER";
        tl.Parent = card;
        local dot = Instance.new("Frame");
        dot.Name = "StatusDot";
        dot.AnchorPoint = Vector2.new(0, 0.5);
        dot.Position = UDim2.new(0, 122, 0, 17);
        dot.Size = UDim2.new(0, 8, 0, 8);
        dot.BackgroundColor3 = C3(154, 163, 181);
        dot.BorderSizePixel = 0;
        glassCorner(dot, 99);
        dot.Parent = card;
        local st = Instance.new("TextLabel");
        st.Name = "Status";
        st.BackgroundTransparency = 1;
        st.Position = UDim2.new(0, 136, 0, 8);
        st.Size = UDim2.new(1, - 148, 0, 18);
        st.Font = Enum.Font.GothamBold;
        st.TextSize = 11;
        st.TextColor3 = C3(200, 208, 225);
        st.TextXAlignment = Enum.TextXAlignment.Left;
        st.TextTruncate = Enum.TextTruncate.AtEnd;
        st.Text = "Idle";
        st.Parent = card;
        local function mkBtn(x0, x1, txt, nm)
            local b = Instance.new("TextButton");
            b.Name = nm;
            b.BackgroundColor3 = C3(38, 42, 54);
            b.BackgroundTransparency = 0.12;
            b.BorderSizePixel = 0;
            b.Position = UDim2.new(x0, x1, 0, 34);
            b.Size = UDim2.new(0.5, - 18, 0, 26);
            b.Font = Enum.Font.GothamBold;
            b.TextSize = 11;
            b.TextColor3 = C3(235, 238, 245);
            b.TextTruncate = Enum.TextTruncate.AtEnd;
            b.AutoButtonColor = false;
            b.Text = txt;
            glassCorner(b, 7);
            local bs = Instance.new("UIStroke");
            bs.Thickness = 1;
            bs.Color = C3(255, 255, 255);
            bs.Transparency = 0.85;
            bs.Parent = b;
            b.Parent = card;
            return b;
        end;
        local rarBtn = mkBtn(0, 12, "Rarity: Any", "RarityBtn");
        local modeBtn = mkBtn(0.5, 6, "Mode: Steal Then Hop", "ModeBtn");
        local minBox = Instance.new("TextBox");
        minBox.Name = "MinValue";
        minBox.BackgroundColor3 = C3(22, 25, 34);
        minBox.BackgroundTransparency = 0.1;
        minBox.BorderSizePixel = 0;
        minBox.Position = UDim2.new(0, 12, 0, 68);
        minBox.Size = UDim2.new(1, - 24, 0, 26);
        minBox.Font = Enum.Font.GothamBold;
        minBox.TextSize = 11;
        minBox.TextColor3 = C3(235, 238, 245);
        minBox.PlaceholderColor3 = C3(120, 128, 148);
        minBox.PlaceholderText = "Min value (250k, 50m, 1.5b) - writes into the real slider";
        minBox.ClearTextOnFocus = false;
        minBox.Text = "";
        glassCorner(minBox, 7);
        do
            local ms = Instance.new("UIStroke");
            ms.Thickness = 1;
            ms.Color = C3(56, 205, 255);
            ms.Transparency = 0.6;
            ms.Parent = minBox;
        end;
        minBox.Parent = card;
        local tog = Instance.new("TextButton");
        tog.Name = "HopToggle";
        tog.BorderSizePixel = 0;
        tog.Position = UDim2.new(0, 12, 0, 102);
        tog.Size = UDim2.new(1, - 24, 0, 36);
        tog.Font = Enum.Font.GothamBlack;
        tog.TextSize = 13;
        tog.TextColor3 = C3(255, 255, 255);
        tog.AutoButtonColor = false;
        tog.Text = "HOP FINDER: OFF";
        tog.BackgroundColor3 = C3(205, 52, 52);
        glassCorner(tog, 8);
        local togG = Instance.new("UIGradient");
        togG.Rotation = 90;
        togG.Color = ColorSequence.new(C3(205, 52, 52), C3(140, 26, 36));
        togG.Parent = tog;
        tog.Parent = card;
        -- wiring to the REAL controls
        tog.MouseButton1Click:Connect(function()
            local c2, s2 = findSectionContent();
            local row = s2 and findRow(s2, "Auto Hop");
            if row then
                realClick(rowButton(row));
            end;
        end);
        rarBtn.MouseButton1Click:Connect(function()
            local c2, s2 = findSectionContent();
            local row = s2 and findRow(s2, "Min Rarity");
            if row then
                realClick(rowButton(row));
            end;
        end);
        modeBtn.MouseButton1Click:Connect(function()
            local c2, s2 = findSectionContent();
            local row = s2 and findRow(s2, "Hop Mode");
            if row then
                realClick(rowButton(row));
            end;
        end);
        minBox.FocusLost:Connect(function(enter)
            if not (enter) then
                return;
            end;
            local c2, s2 = findSectionContent();
            local row = s2 and findRow(s2, "Min Value To Find");
            if not (row) then
                return;
            end;
            local box;
            for _, d in ipairs(row:GetDescendants()) do
                if d:IsA("TextBox") then
                    box = d;
                    break;
                end;
            end;
            if not (box) then
                return;
            end;
            box.Text = minBox.Text;
            pcall(function()
                if firesignal then
                    firesignal(box.FocusLost, true);
                end;
            end);
        end);
        -- MARVIN free finder launcher: runs OUR own finder engine
        -- (MarvinFinderFree.lua) - no chillihub.pro account, no key, no codes.
        -- Logs every joined egg to marvin_finder_log.json.
        local mf = Instance.new("TextButton");
        mf.Name = "MarvinFinder";
        mf.BorderSizePixel = 0;
        mf.Position = UDim2.new(0, 12, 0, 146);
        mf.Size = UDim2.new(1, - 24, 0, 30);
        mf.Font = Enum.Font.GothamBlack;
        mf.TextSize = 12;
        mf.TextColor3 = C3(255, 255, 255);
        mf.AutoButtonColor = false;
        mf.Text = "MARVIN FINDER - FREE (NO ACCOUNT)";
        mf.BackgroundColor3 = C3(38, 42, 54);
        glassCorner(mf, 8);
        local mfG = Instance.new("UIGradient");
        mfG.Rotation = 0;
        mfG.Color = ColorSequence.new(C3(56, 205, 255), C3(140, 110, 255));
        mfG.Parent = mf;
        mf.Parent = card;
        mf.MouseButton1Click:Connect(function()
            if mf:GetAttribute("Busy") then
                return;
            end;
            mf:SetAttribute("Busy", true);
            mf.Text = "LOADING...";
            task.spawn(function()
                local ok = pcall(function()
                    local src2 = game:HttpGet("https://raw.githubusercontent.com/farsazzat1113/marvin/arena/f7db326c-marvin/MarvinFinderFree.lua?v=" .. os.time());
                    local fn = loadstring(src2);
                    fn();
                end);
                mf:SetAttribute("Busy", nil);
                mf.Text = ok and "MARVIN FINDER RUNNING" or "FAILED - TAP TO RETRY";
            end);
        end);
        card.Parent = content;
        Glass.card = card;
    end;
    -- live mirror: toggle state, dropdown values, status
    local row = findRow(sec, "Auto Hop");
    if row then
        local on = rowShowsOn(row);
        local tog = card:FindFirstChild("HopToggle");
        local togG = tog and tog:FindFirstChildOfClass("UIGradient");
        if tog then
            local want = on and "HOP FINDER: ON" or "HOP FINDER: OFF";
            if tog.Text ~= want then
                tog.Text = want;
            end;
            if togG then
                local seq = on and ColorSequence.new(C3(34, 180, 92), C3(18, 118, 58)) or ColorSequence.new(C3(205, 52, 52), C3(140, 26, 36));
                if keyOf(togG.Color.Keypoints[1].Value) ~= keyOf(seq.Keypoints[1].Value) then
                    togG.Color = seq;
                end;
            end;
        end;
    end;
    local rrow = findRow(sec, "Min Rarity");
    if rrow then
        local v = rowValueText(rrow, "Min Rarity", RARITY_WORDS);
        local b = card:FindFirstChild("RarityBtn");
        if v and b then
            b.Text = "Rarity: " .. v;
        end;
    end;
    local mrow = findRow(sec, "Hop Mode");
    if mrow then
        local v = rowValueText(mrow, "Hop Mode", MODE_WORDS);
        local b = card:FindFirstChild("ModeBtn");
        if v and b then
            b.Text = "Mode: " .. v;
        end;
    end;
    local sl = findStatusLabel(sec);
    local st, dot = card:FindFirstChild("Status"), card:FindFirstChild("StatusDot");
    if sl and st then
        if st.Text ~= sl.Text then
            st.Text = sl.Text;
        end;
        if dot then
            dot.BackgroundColor3 = sl.TextColor3;
        end;
    end;
end;

ENV.ChilliGlass = Glass;

--================================================================================================--
--  Loops
--================================================================================================--
task.spawn(function()
    while true do
        pcall(Glass.skinAll);
        pcall(Glass.upgradeChrome);
        task.wait(0.25);
    end;
end);
task.spawn(function()
    while true do
        pcall(Glass.ensureCard);
        task.wait(0.5);
    end;
end);
