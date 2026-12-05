--================================================================================================--
--  StealAnEggg / Chilli Hub - DEOBFUSCATED - Part 1/3: Loading screen
--  Source: StealAnEggg.txt (Luraph v15.2) -> stage-2 VM table entry [27]
--  Innermost function body, beautified. VM wrapper removed.
--================================================================================================--
local q = getgenv and getgenv() or _G;
local U = Color3.fromRGB;
local w = UDim2.fromOffset;
local u = UDim2.new;
q.ChilliCanvasHold = true;
local W = game:GetService("CoreGui");
pcall(function()
    local I = gethui();
    if typeof(I) == "Instance" then
        W = I;
    end;
end);
local I = W:FindFirstChild("ChilliHubLoading");
if I then
    I:Destroy();
end;
local function I(p, J, x)
    local V = Instance.new(p);
    for p, Z in next, x, nil do
        V[p] = Z;
    end;
    V.Parent = J;
    return V;
end;
local function p(J, x)
    I("UICorner", J, {
        CornerRadius = UDim.new(x, x == 1 and 0 or 10)
    });
end;
local J = I("ScreenGui", nil, {
    Name = "ChilliHubLoading",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 1000,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling
});
local x = I("Frame", J, {
    AnchorPoint = Vector2.new(0.5, 0),
    Position = u(0.5, 0, 0, 24),
    Size = w(260, 64),
    BackgroundColor3 = U(13, 15, 23),
    BackgroundTransparency = 0.05
});
p(x, 0);
I("UIStroke", x, {
    Color = U(56, 205, 255),
    Thickness = 1.4,
    Transparency = 0.35
});
local function V(Z, Y, r, t, M, L, y)
    return I("TextLabel", x, {
        BackgroundTransparency = 1,
        Position = w(12, Z),
        Size = u(1, - 24, 0, Y),
        Font = r,
        TextSize = t,
        TextColor3 = M,
        TextXAlignment = L,
        Text = y
    });
end;
local Z, Y = Enum.Font.GothamBold, Enum.TextXAlignment.Left;
V(8, 18, Z, 15, U(255, 255, 255), Y, "Chilli Hub");
local r = V(8, 18, Z, 15, U(140, 110, 255), Enum.TextXAlignment.Right, "0%");
local Z = V(27, 14, Enum.Font.GothamMedium, 12, U(165, 175, 195), Y, "Loading part 1 / 10");
Y = I("Frame", x, {
    Position = w(12, 46),
    Size = u(1, - 24, 0, 8),
    BackgroundColor3 = U(26, 30, 42)
});
p(Y, 1);
local w = I("Frame", Y, {
    Size = u(0, 0, 1, 0),
    BackgroundColor3 = U(255, 255, 255)
});
p(w, 1);
I("UIGradient", w, {
    Color = ColorSequence.new(U(56, 205, 255), U(140, 110, 255))
});
J.Parent = W;
local W, I = "ChilliLibrary/SAE_LoadProgress.txt";
pcall(function()
    if isfile(W) then
        I = tonumber(readfile(W):match("^(%d+)"));
    end;
end);
local function p(x)
    pcall(function()
        if not (isfolder("ChilliLibrary")) then
            makefolder("ChilliLibrary");
        end;
        writefile(W, x .. " " .. os.time());
    end);
end;
p(0);
q.ChilliHubLoading = os.clock() + 30;
q.ChilliHubLoadStep = function(W)
    local x = math.clamp(math.floor(tonumber(W) or 0), 0, 10);
    p(x);
    pcall(function()
        w.Size, r.Text = u(x / 10, 0, 1, 0), x * 10 .. "%";
        Z.Text = x >= 10 and "Loaded" or "Loading part " .. x + 1 .. " / 10";
    end);
    task.wait();
    if x < 10 then
        return;
    end;
    q.ChilliHubLoadStep = nil;
    q.ChilliCanvasHold = nil;
    q.ChilliHubLoading = nil;
    if I and I < 10 then
        pcall(function()
            Z.Text, Z.TextColor3 = "Last load stopped at " .. I * 10 .. "% (part " .. I + 1 .. " / 10)", U(255, 170, 90);
        end);
        task.delay(8, pcall, J.Destroy, J);
    else
        pcall(J.Destroy, J);
    end;
end;