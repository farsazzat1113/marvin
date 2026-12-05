--================================================================================================--
--  StealAnEggg / Chilli Hub - DEOBFUSCATED - Part 2/3: UI Library
--  Source: StealAnEggg.txt (Luraph v15.2) -> stage-2 VM table entry [62]
--  Innermost function body, beautified. VM wrapper removed.
--  This chunk ends with `return w;` where w is the UI library table
--  (fields: Window, Notify, errs, q, N, tw, dec, enc, rd, wr, s2v, ...).
--================================================================================================--
local w = {};
do
    local function u(W)
        return game:GetService(W);
    end;
    local W = u("TweenService");
    local I = u("UserInputService");
    local p = u("RunService");
    local J = u("HttpService");
    local x, V = u("GuiService"), Enum;
    local Z = Color3.fromRGB;
    local Y = UDim2.new;
    local r = UDim2.fromScale;
    local t = UDim2.fromOffset;
    local M = Vector2.new;
    local L = UDim.new;
    local y = Z(255, 255, 255);
    local l = Z(12, 14, 21);
    local n = Z(56, 205, 255);
    local B = M(0.5, 0.5);
    local s = M(0, 0.5);
    local e = M(1, 0.5);
    local G = M(0.5, 0);
    local F = r(0.5, 0.5);
    local _ = r(0.5, 0);
    local g = r(1, 1);
    local H = M(1280, 720);
    local C = math.floor;
    local R = math.clamp;
    local E = math.max;
    local Q = math.min;
    local b = math.abs;
    local f, P = math.ceil, tostring;
    local c, O = V.SortOrder.LayoutOrder, "rbxasset://fonts/families/GothamSSm.json";
    local X = Font.new(O, V.FontWeight.ExtraBold, V.FontStyle.Normal);
    local D = Font.new(O, V.FontWeight.ExtraBold, V.FontStyle.Italic);
    local h = Font.fromEnum(V.Font.FredokaOne);
    local function T(...)
        local z, k = {}, {
            ...
        };
        for i, m in ipairs(k) do
            z[i] = ColorSequenceKeypoint.new(m[1], m[2]);
        end;
        return ColorSequence.new(z);
    end;
    local z = T({
        0,
        y
    }, {
        0.486159176,
        y
    }, {
        0.519031167,
        Z(221, 221, 221)
    }, {
        1,
        Z(236, 236, 236)
    });
    local k = T({
        0,
        Z(26, 30, 46)
    }, {
        1,
        Z(13, 15, 23)
    });
    local i = T({
        0,
        n
    }, {
        1,
        Z(140, 110, 255)
    });
    local m = T({
        0,
        Z(255, 160, 175)
    }, {
        0.0570934266,
        Z(245, 90, 115)
    }, {
        1,
        Z(215, 45, 70)
    });
    local v = T({
        0,
        Z(255, 160, 175)
    }, {
        0.0155709349,
        Z(245, 90, 115)
    }, {
        1,
        Z(215, 45, 70)
    });
    local a = I.TouchEnabled and not I.KeyboardEnabled and not I.MouseEnabled;
    local j = V.TextXAlignment.Left;
    local A = V.HorizontalAlignment.Center;
    local S = V.TextXAlignment.Right;
    local o = V.EasingStyle.Quart;
    local N = V.EasingStyle.Quint;
    local d = V.ApplyStrokeMode.Contextual;
    local K = V.ApplyStrokeMode.Border;
    local qy, Uy = V.UserInputType, V.UserInputState.Begin;
    local wy = qy.MouseButton1;
    local uy = qy.MouseMovement;
    local Wy, Iy = qy.Touch, {};
    local function py(Jy, xy)
        local Vy = Jy:Connect(xy);
        Iy[# Iy + 1] = Vy;
        return Vy;
    end;
    local function Jy(xy, Vy, Zy)
        return py(xy:GetPropertyChangedSignal(Vy), Zy);
    end;
    local xy, Vy, Zy = Z(212, 220, 235), {
        TextLabel = 1,
        TextButton = 1,
        TextBox = 1
    }, {
        n = "Name",
        A = "AnchorPoint",
        P = "Position",
        S = "Size",
        B = "BackgroundColor3",
        T = "BackgroundTransparency",
        Z = "ZIndex",
        O = "LayoutOrder",
        X = "TextXAlignment",
        W = "TextWrapped",
        V = "Visible",
        C = "ClipsDescendants",
        R = "Rotation",
        H = "HorizontalAlignment",
        Y = "SortOrder",
        a = "Active",
        t = "TextTransparency",
        y = "TextYAlignment",
        PH = "PlaceholderText",
        PC3 = "PlaceholderColor3",
        G = "Padding",
        x = "Text"
    };
    local function Yy(ry, ty)
        local My = Instance.new(ry);
        if Vy[ry] then
            My.BackgroundTransparency = 1;
            My.Text = "";
        end;
        if ry == "TextButton" then
            My.AutoButtonColor = false;
        elseif ry == "ImageButton" then
            My.AutoButtonColor = false;
        end;
        if ry == "TextBox" then
            My.ClearTextOnFocus = false;
        end;
        if My:IsA("GuiObject") then
            My.BorderSizePixel = 0;
        end;
        for Vy, ry in next, ty, nil do
            if type(Vy) == "number" then
                ry.Parent = My;
            elseif Vy ~= "p" then
                if Vy ~= "Parent" then
                    My[Zy[Vy] or Vy] = ry;
                end;
            end;
        end;
        My.Parent = ty.p or ty.Parent;
        return My;
    end;
    local function Vy(Zy)
        return Yy("Frame", Zy);
    end;
    local function Zy(ry)
        return Y(1, 0, 0, ry);
    end;
    local function ry(ty)
        return Yy("TextButton", ty);
    end;
    local function ty(My, Ly, yy, ly)
        local ny = Yy("UIStroke", {
            Thickness = My,
            Color = Ly or l,
            ApplyStrokeMode = yy and d or K,
            LineJoinMode = V.LineJoinMode.Round,
            Transparency = ly or 0
        });
        pcall(function()
            ny.BorderOffset = L(0, 0);
            ny.BorderStrokePosition = V.BorderStrokePosition.Outer;
            ny.StrokeSizingMode = V.StrokeSizingMode.ScaledSize;
        end);
        return ny;
    end;
    local function My(Ly, yy)
        return Yy("UIGradient", {
            Color = Ly,
            R = 90,
            n = yy
        });
    end;
    local function Ly(yy)
        return Yy("UIAspectRatioConstraint", {
            DominantAxis = yy and V.DominantAxis.Height or V.DominantAxis.Width
        });
    end;
    local function yy(ly)
        ly.FontFace = X;
        ly.TextColor3 = y;
        ly.TextScaled = true;
        ly.LineHeight = 1;
        ty(0.08, l, true).Parent = ly;
        return ly;
    end;
    local function ly(ny, By)
        ny.FontFace = By;
        ny.TextColor3 = y;
        ny.TextScaled = true;
        ny.LineHeight = 1;
        My(z, "TextStyleGradient").Parent = ny;
        By = ty(0.065, y, true);
        My(k, "StrokeStyleGradient").Parent = By;
        By.Parent = ny;
        return ny;
    end;
    local function ny(By, sy)
        local ey = Yy("TextLabel", By);
        if sy then
            return ly(ey, sy == true and X or sy);
        end;
        return yy(ey);
    end;
    local function ly(By)
        By.TextTransparency = 0.32;
        local sy = By:FindFirstChildOfClass("UIStroke");
        sy.Thickness = 0.06;
        sy.Transparency = 0.2;
        return By;
    end;
    local function By(sy, ey, Gy, Fy, _y)
        local gy = W:Create(sy, TweenInfo.new(Gy or 0.15, Fy or V.EasingStyle.Quad, _y or V.EasingDirection.Out), ey);
        gy:Play();
        return gy;
    end;
    local function W(sy, ey, Gy)
        return By(sy, {
            BackgroundTransparency = ey
        }, Gy);
    end;
    local function sy(ey)
        local Gy = ey.UserInputType;
        return Gy == wy or Gy == Wy;
    end;
    local function ey(Gy)
        return M(Gy.Position.X, Gy.Position.Y);
    end;
    local function Gy(Fy, _y, gy, Hy)
        local Cy, Ry;
        for Ey, Ey in ipairs(Fy) do
            py(Ey.InputBegan, function(Fy)
                if not (Cy) then
                    if Fy.UserInputState == Uy then
                        if sy(Fy) then
                            if _y(Fy) ~= false then
                                local _y;
                                _y, Cy = Fy.UserInputType == Wy and Fy or nil, true;
                                Ry = _y;
                            end;
                        end;
                    end;
                end;
            end);
        end;
        local function Fy()
            Cy = false;
        end;
        local _y, Ey = py(I.InputChanged, function(Qy)
            if Cy then
                if Ry and Qy == Ry then
                    gy(Qy);
                elseif not (Ry) then
                    if Qy.UserInputType == uy then
                        gy(Qy);
                    end;
                end;
            end;
        end), I.InputEnded;
        local function gy(Qy)
            local by = Cy and (Qy.UserInputType == wy or Qy == Ry);
            if by then
                Cy, Ry = false, nil;
                if Hy then
                    Hy();
                end;
            end;
        end;
        return Fy, _y, py(Ey, gy);
    end;
    w.errs = {};
    local function Fy(_y, ...)
        if _y then
            local gy, Hy = pcall(_y, ...);
            if not (gy) then
                if # w.errs < 50 then
                    w.errs[# w.errs + 1] = P(Hy);
                end;
            end;
        end;
    end;
    local function _y(gy, Hy, Cy)
        local Ry, Ey, Qy = Yy("UIScale", {
            p = gy,
            n = "InteractionScale"
        }), false;
        local function by(fy, Py)
            if Qy then
                Qy:Cancel();
            end;
            Qy = By(Ry, {
                Scale = fy
            }, Py);
        end;
        py(gy.MouseEnter, function()
            Ey = true;
            by(Hy, 0.1);
        end);
        py(gy.MouseLeave, function()
            Ey = false;
            by(1, 0.1);
        end);
        py(gy.MouseButton1Down, function()
            by(Cy, 0.055);
        end);
        py(gy.MouseButton1Up, function()
            by(Ey and Hy or 1, 0.08);
        end);
    end;
    qy, O = setmetatable, {
        __mode = "k"
    };
    local gy = qy({}, O);
    local function Hy(Cy, Ry)
        local Ey, Qy = Cy.AbsolutePosition, Cy.AbsoluteSize;
        return Cy.Parent and Cy.Visible and Ry.X >= Ey.X and Ry.X <= Ey.X + Qy.X and Ry.Y >= Ey.Y and Ry.Y <= Ey.Y + Qy.Y;
    end;
    py(I.InputChanged, function(Cy)
        local Ry = gy[Cy];
        if Ry then
            Ry.p = ey(Cy);
            if (Ry.p - Ry.s).Magnitude > 10 then
                Ry.x = true;
            end;
        end;
    end);
    local function Cy(Ry, Ey)
        Ry.Active = true;
        py(Ry.InputBegan, function(Qy)
            if Qy.UserInputType == Wy then
                if Qy.UserInputState == Uy then
                    local by = ey(Qy);
                    gy[Qy] = {
                        b = Ry,
                        s = by,
                        p = by
                    };
                end;
            end;
        end);
        py(Ry.Activated, function(Qy)
            if Qy then
                if Qy.UserInputType == Wy then
                    local by = gy[Qy];
                    if by then
                        if by.b ~= Ry then
                            return;
                        elseif by.x then
                            return;
                        elseif not (Hy(Ry, by.p)) then
                            return;
                        end;
                    else
                        return;
                    end;
                end;
            end;
            Fy(Ey);
        end);
    end;
    local gy = {};
    py(p.Heartbeat, function()
        if # gy > 0 then
            local Ry = gy;
            gy = {};
            for Ey, Ey in ipairs(Ry) do
                Fy(Ey);
            end;
        end;
    end);
    w.q = function(Ry)
        local Ey = gy;
        Ey[# Ey + 1] = Ry;
    end;
    local function gy(Ry, Ey, Qy, by, fy, Py)
        local cy, Oy = Vy({
            p = Ry,
            n = "Caret",
            A = B,
            P = Qy,
            S = by,
            T = 1,
            Z = fy,
            Ly(true)
        }), {
            {
                0.335355,
                45
            },
            {
                0.664645,
                - 45
            }
        };
        for Ry, Ry in ipairs(Oy) do
            Vy({
                p = cy,
                n = "Arm",
                A = B,
                P = r(Ry[1], 0.535355),
                R = Ry[2],
                S = r(0.6657, Py or 0.2),
                B = Ey,
                Z = fy + 1
            });
        end;
        return cy;
    end;
    local function Ry(Ey)
        local Qy = ry({
            p = Ey.p,
            n = Ey.n,
            A = B,
            P = Ey.P or F,
            S = Ey.S,
            O = Ey.O or 0,
            Z = Ey.Z or 99
        });
        local by = Vy({
            p = Qy,
            n = "Main",
            A = B,
            P = F,
            S = r(1, Ey.full and 1 or 0.92),
            B = Z(160, 32, 48),
            ty(Ey.full and 0.07 or 0.06)
        });
        local fy = Vy({
            p = by,
            n = "ColorFrame",
            A = G,
            P = _,
            S = r(1, 0.9),
            B = y,
            My(m, "RedGradient")
        });
        local Py, cy = Vy({
            p = fy,
            n = "Transparent",
            A = B,
            P = F,
            S = r(0.965, 0.88),
            B = y,
            Z = 2,
            My(v, "RedGradient")
        }), ny({
            p = fy,
            n = "Label",
            A = B,
            P = F,
            S = Ey.LSize or r(0.94, 0.72),
            x = Ey.Text,
            W = Ey.wrap == true,
            Z = 6
        }, true);
        _y(Qy, Ey.h or 1.035, 0.96);
        return Qy, by, cy, fy, Py;
    end;
    local function Ey(Qy, by, fy, Py, cy, Oy)
        local Xy = Vy({
            p = Qy,
            n = "Switch",
            A = M(by, 0.5),
            P = r(fy, 0.5),
            S = r(Py, cy),
            B = y,
            Z = Oy,
            ty(0.06)
        });
        local Qy = Yy("UIGradient", {
            p = Xy,
            n = "OFF",
            Color = ColorSequence.new(l),
            R = 90,
            Transparency = NumberSequence.new(0.6)
        });
        local by = My(i, "ON");
        by.Parent = Xy;
        local fy = Vy({
            p = Xy,
            n = "Hold",
            A = B,
            S = r(0.72, 0.72),
            B = Z(44, 50, 68),
            Z = Oy + 2,
            ty(0.09),
            Ly(),
            Vy({
                n = "Color",
                A = G,
                P = _,
                S = r(1, 0.9),
                B = y,
                Z = Oy + 3
            })
        });
        return Xy, function(Py, cy)
            Qy.Enabled = not Py;
            by.Enabled = Py;
            local Qy = r(Py and 0.72 or 0.28, 0.5);
            if cy == false then
                fy.Position = Qy;
            else
                By(fy, {
                    Position = Qy
                }, 0.12);
            end;
        end;
    end;
    w.N = Yy;
    w.tw = By;
    local function Qy(by)
        return type(by) == "table" and table.clone(by) or by;
    end;
    local function by(fy, Py, cy, Oy)
        local function Xy(Dy)
            W(Py, Dy and 0.42 or 0.6, 0.16);
            By(cy, {
                Size = r(Dy and 1 or 0, 0.11)
            }, 0.2, N);
        end;
        py(fy.Focused, function()
            Xy(true);
        end);
        py(fy.FocusLost, function()
            Xy(false);
            if Oy then
                Oy();
            end;
        end);
    end;
    local function fy(Py)
        local cy, Oy = pcall(readfile, Py);
        return cy and Oy or nil;
    end;
    local function Py(cy, Oy)
        pcall(writefile, cy, Oy);
    end;
    local function cy(Oy)
        if isfolder then
            if not (isfolder(Oy)) then
                pcall(makefolder, Oy);
            end;
        end;
    end;
    local function Oy(Xy)
        if not (Xy) then
            return;
        end;
        local Dy, hy = pcall(J.JSONDecode, J, Xy);
        return Dy and hy or nil;
    end;
    local function Xy(Dy)
        local hy, Ty = pcall(J.JSONEncode, J, Dy);
        return hy and Ty or nil;
    end;
    w.dec = Oy;
    w.enc = Xy;
    w.rd = fy;
    w.wr = Py;
    local Dy, hy, Ty = 1000, 3, 12;
    local function zy(ky)
        if ky <= 0 then
            return 0;
        end;
        local iy = 10 ^ (C(math.log10(ky)) - 2);
        return C(ky / iy + 0.5) * iy;
    end;
    local function ky(iy)
        iy = R(tonumber(iy) or 0, 0, Dy);
        return iy <= 0 and 0 or zy(10 ^ (hy + (Ty - hy) * iy / Dy));
    end;
    local function zy(iy)
        iy = tonumber(iy) or 0;
        if iy <= 0 then
            return 0;
        end;
        return R(C((math.log10(iy) - hy) / (Ty - hy) * Dy * 100 + 0.5) / 100, 0, Dy);
    end;
    local function hy(Ty)
        local iy, my = string.format, Ty >= 100 and "%.0f" or Ty >= 10 and "%.1f";
        local vy = iy(my or "%.2f", Ty);
        return if vy:find(".", 1, true) then vy:gsub("0+$", ""):gsub("%.$", "") else vy;
    end;
    local function Ty(iy)
        local my = ky(iy);
        if my <= 0 then
            return "Off";
        elseif my < 1000000 then
            return hy(my / 1000) .. " K/s";
        elseif my < 1000000000 then
            return hy(my / 1000000) .. " M/s";
        end;
        return hy(my / 1000000000) .. " B/s";
    end;
    local function iy(my)
        local vy = ky(my);
        if vy <= 0 then
            return "0";
        elseif vy < 1000000 then
            return hy(vy / 1000) .. "k";
        end;
        return (string.format("%.3f", vy / 1000000):gsub("0+$", ""):gsub("%.$", ""));
    end;
    local hy = {
        k = 1000,
        m = 1000000,
        b = 1000000000,
        t = 1000000000000
    };
    local function my(vy)
        vy = P(vy or ""):gsub("[%s,/]", ""):lower():gsub("s$", "");
        if vy == "" then
            return 0;
        elseif vy == "off" then
            return 0;
        end;
        local ay, jy = vy:match("^([%d%.]+)([kmbt]?)$");
        ay = tonumber(ay);
        return ay and zy(ay * (hy[jy] or 1000000)) or nil;
    end;
    w.s2v = ky;
    local function hy(zy, vy)
        local ay, jy, Ay, Sy = C(zy.R * 255 + 0.5), C(zy.G * 255 + 0.5), C(zy.B * 255 + 0.5), P(vy):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;");
        return ("<font color=\"rgb(%d,%d,%d)\">%s</font>"):format(ay, jy, Ay, Sy);
    end;
    local zy, vy, ay = {}, {}, {};
    zy.__index = zy;
    vy.__index = vy;
    ay.__index = ay;
    local jy, Ay, Sy = 1, 1, {};
    local function oy(Ny)
        Sy[# Sy + 1] = Ny;
        Ny();
    end;
    local function Ny(dy)
        local Ky = Yy("ScreenGui", dy);
        Ky.Name, Ky.ResetOnSpawn, Ky.IgnoreGuiInset, Ky.ZIndexBehavior = J:GenerateGUID(false):gsub("-", ""):sub(1, 12), false, true, V.ZIndexBehavior.Sibling;
        Ky:SetAttribute("ChilliRB", true);
        return Ky;
    end;
    local function J()
        local dy = workspace.CurrentCamera;
        local Ky = dy and dy.ViewportSize or H;
        return (Ky.X < 1 or Ky.Y < 1) and H or Ky;
    end;
    local H;
    local function dy()
        if H then
            if H.closeDD then
                H.closeDD();
            end;
        end;
    end;
    w.Window = function(Ky)
        local q6 = setmetatable({
            Tabs = {},
            Opts = {},
            ByPath = {},
            St = {},
            open = false,
            cols = {},
            rest = r(0.5, 0.475)
        }, zy);
        H = q6;
        local U6 = gethui and gethui() or u("CoreGui");
        q6.par = U6;
        for u, u in ipairs(U6:GetChildren()) do
            if u:IsA("ScreenGui") then
                if u:GetAttribute("ChilliRB") then
                    u:Destroy();
                elseif u:GetAttribute("ChilliLibraryOwned") or u.Name == "Settings" or u.Name == "ChilliQuickBar" then
                    if u:GetAttribute("ChilliScriptOwner") ~= "Joiner" then
                        u:Destroy();
                    end;
                end;
            end;
        end;
        q6.dirP = "ChilliLibrary/Games/" .. Ky.Game;
        cy("ChilliLibrary");
        cy("ChilliLibrary/Games");
        cy(q6.dirP);
        cy(q6.dirP .. "/configs");
        local u, cy = J(), M();
        local w6 = M();
        pcall(function()
            cy, w6 = x:GetGuiInset();
        end);
        local x, u6 = E(u.X - cy.X - w6.X, 1), E(u.Y - cy.Y - w6.Y, 1);
        local cy, w6 = 0.45 * x, 0.55 * u6;
        if cy / w6 > 1.34 then
            cy = w6 * 1.34;
        else
            w6 = cy / 1.34;
        end;
        if a then
            u = Q(1.3, x * 0.98 / E(cy, 1), u6 * 0.98 / E(w6, 1));
            cy, w6 = cy * u, w6 * u;
        else
        end;
        q6.base = r(cy / x, w6 / u6);
        q6.size = q6.base;
        local cy = Ny({
            DisplayOrder = 6,
            Enabled = false
        });
        q6.gui = cy;
        local w6 = Vy({
            p = cy,
            n = "Frame",
            A = B,
            P = Y(0.5, 0, 1.55, 0),
            S = q6.size,
            B = l,
            T = 0.12,
            ty(0.008)
        });
        q6.main = w6;
        Yy("UICorner", {
            p = w6,
            CornerRadius = L(0, 12)
        });
        w6.ClipsDescendants = true;
        local gls = w6:FindFirstChildOfClass("UIStroke");
        if gls then
            gls.Color = Z(56, 205, 255);
            gls.Transparency = 0.35;
            gls.Thickness = 1.4;
            Yy("UIGradient", {
                p = gls,
                R = 30,
                Color = T({
                    0,
                    Z(56, 205, 255)
                }, {
                    0.5,
                    Z(140, 110, 255)
                }, {
                    1,
                    Z(255, 110, 180)
                })
            });
        end;
        local u6 = Vy({
            p = w6,
            n = "Top",
            A = G,
            P = _,
            S = r(1, 0.125),
            B = Z(16, 19, 29),
            ty(0.06, Z(56, 205, 255))
        });
        x = Vy({
            p = u6,
            n = "Color",
            A = G,
            P = _,
            S = r(1, 0.88),
            B = y,
            My(T({
                0,
                Z(56, 205, 255)
            }, {
                1,
                Z(140, 110, 255)
            }))
        });
        Vy({
            p = x,
            n = "Transparent",
            A = B,
            P = F,
            S = r(0.988, 0.87),
            B = l,
            T = 0.9
        });
        local W6 = ny({
            p = x,
            n = "Label",
            A = B,
            x = Ky.Title,
            W = true,
            X = j,
            Z = 6
        }, D);
        q6.tl, q6.t0 = W6, Ky.Title;
        local I6 = ry({
            p = u6,
            n = "Close",
            A = B,
            O = 1,
            Z = 99,
            Ly()
        });
        u = Vy({
            p = Vy({
                p = I6,
                n = "Main",
                A = B,
                P = F,
                S = g,
                B = Z(140, 28, 44),
                ty(0.09, Z(84, 18, 32))
            }),
            n = "Color",
            A = G,
            P = _,
            S = r(1, 0.9),
            B = y,
            My(T({
                0,
                Z(255, 145, 160)
            }, {
                1,
                Z(215, 45, 70)
            }))
        });
        Vy({
            p = u,
            n = "Transparent",
            A = B,
            P = F,
            S = r(0.96, 0.88),
            B = l,
            T = 0.9
        });
        ny({
            p = u,
            n = "Label",
            A = B,
            P = F,
            S = r(1.14, 0.98),
            x = "X",
            W = true,
            Z = 6
        }, h);
        do
            local h, p6;
            local function J6()
                local x6 = 0.06637302041053772 / jy;
                return Y(x6, 0, 0.6588137149810791, 0);
            end;
            local function x6(V6, Z6)
                local Y6 = J6();
                if p6 then
                    p6:Cancel();
                end;
                p6 = By(I6, {
                    Size = Y(Y6.X.Scale * V6, 0, Y6.Y.Scale * V6, 0)
                }, Z6);
            end;
            py(I6.MouseEnter, function()
                h = true;
                x6(1.04, 0.12);
            end);
            py(I6.MouseLeave, function()
                h = false;
                x6(1, 0.12);
            end);
            py(I6.MouseButton1Down, function()
                x6(0.96, 0.06);
            end);
            py(I6.MouseButton1Up, function()
                x6(h and 1.04 or 1, 0.09);
            end);
        end;
        Cy(I6, function()
            q6:Show(false);
        end);
        x = {
            {
                "SideButtons",
                1,
                - 1
            },
            {
                "SideButtonsRight",
                0,
                1
            }
        };
        for h, p6 in ipairs(x) do
            Ky = Vy({
                p = w6,
                n = p6[1],
                A = M(p6[2], 0.5),
                T = 1,
                Z = 99
            });
            q6.cols[h] = {
                f = Ky,
                e = p6[3],
                ly = Yy("UIListLayout", {
                    p = Ky,
                    n = "TabLayout",
                    H = A,
                    Y = c
                }),
                pd = Yy("UIPadding", {
                    p = Ky,
                    n = "TabPadding"
                })
            };
        end;
        local x, h, Ky = ry({
            p = w6,
            n = "ResizeGrip",
            A = M(1, 1),
            Selectable = false,
            Z = 120,
            Ly()
        }), {}, {
            {
                0.5,
                0.9
            },
            {
                0.68,
                0.54
            },
            {
                0.84,
                0.22
            }
        };
        for p6, p6 in ipairs(Ky) do
            h[# h + 1] = Vy({
                p = x,
                n = "GripBar",
                A = B,
                P = r(p6[1], p6[1]),
                S = r(p6[2], 0.13),
                R = - 45,
                B = y,
                T = 0.35,
                Z = 121
            });
        end;
        local Ky, p6, J6;
        local function x6(V6)
            for Z6, Z6 in ipairs(h) do
                W(Z6, V6 and 0.05 or 0.35, 0.1);
            end;
        end;
        py(x.MouseEnter, function()
            x6(true);
        end);
        py(x.MouseLeave, function()
            if not (Ky) then
                x6(false);
            end;
        end);
        Gy({
            x
        }, function(h)
            local V6, Z6;
            V6, Z6, Ky = ey(h), w6.AbsoluteSize, true;
            p6, J6 = V6, Z6;
            x6(true);
        end, function(h)
            local V6 = ey(h) - p6;
            q6:Resize(J6.X + V6.X * 2, J6.Y + V6.Y * 2);
        end, function()
            Ky = false;
            x6(false);
        end);
        do
            local h, Ky;
            q6.dragStop = Gy({
                u6
            }, function(p6)
                local J6 = ey(p6);
                if q6.open then
                    if q6.anim then
                        return false;
                    elseif Hy(u6, J6) then
                        if Hy(I6, J6) then
                            return false;
                        end;
                    else
                        return false;
                    end;
                else
                    return false;
                end;
                local p6, x6, V6 = cy.AbsoluteSize, w6.Position;
                V6, h = M(x6.X.Scale + x6.X.Offset / p6.X, x6.Y.Scale + x6.Y.Offset / p6.Y), J6;
                Ky = V6;
            end, function(p6)
                local J6, x6 = cy.AbsoluteSize, ey(p6) - h;
                local h, p6 = w6.AbsoluteSize.X / J6.X, w6.AbsoluteSize.Y / J6.Y;
                local V6, Z6, Y6, r6 = h * 0.5, 0.998 - h * 0.5, p6 * 0.5, 0.98 + p6 * 0.5;
                w6.Position = r(R(Ky.X + x6.X / J6.X, Q(V6, Z6), E(V6, Z6)), R(Ky.Y + x6.Y / J6.Y, Q(Y6, r6), E(Y6, r6)));
                q6.rest = w6.Position;
            end);
        end;
        local h = Vy({
            p = w6,
            n = "SearchBar",
            A = G,
            P = r(0.5, 1.022),
            S = r(1, 0.0749),
            B = l,
            T = 0.4,
            Z = 6,
            ty(0.05)
        });
        ny({
            p = h,
            n = "Caption",
            A = s,
            P = r(0.02, 0.5),
            S = r(0.13, 0.5),
            x = "Search",
            X = j,
            Z = 7
        });
        u = Vy({
            p = h,
            n = "Field",
            A = e,
            P = r(0.982, 0.5),
            S = r(0.82, 0.6),
            B = l,
            T = 0.6,
            Z = 7,
            ty(0.1)
        });
        local Ky, p6 = Vy({
            p = u,
            n = "Underline",
            A = M(0.5, 1),
            P = r(0.5, 1),
            S = r(0, 0.11),
            B = y,
            Z = 9
        }), Yy("TextBox", {
            p = u,
            n = "Input",
            A = s,
            P = r(0.025, 0.5),
            S = r(0.9, 0.62),
            PH = "Filter features...",
            PC3 = xy,
            X = j,
            Z = 8
        });
        yy(p6);
        local J6, x6 = ry({
            p = u,
            n = "Clear",
            A = e,
            P = r(0.985, 0.5),
            S = r(0.075, 0.74),
            V = false,
            Z = 9,
            Ly(true)
        }), {
            45,
            - 45
        };
        for V6, V6 in ipairs(x6) do
            Vy({
                p = J6,
                n = "Arm",
                A = B,
                P = F,
                S = r(0.82, 0.2),
                R = V6,
                B = Z(255, 95, 115),
                Z = 10
            });
        end;
        _y(J6, 1.12, 0.9);
        Cy(J6, function()
            if p6:IsFocused() then
                p6:ReleaseFocus();
            end;
            p6.Text = "";
        end);
        by(p6, u, Ky);
        Jy(p6, "Text", function()
            J6.Visible = p6.Text ~= "";
            if not (q6.sbQuiet) then
                if q6.Cur then
                    q6.Cur.q = p6.Text;
                    q6:Search(p6.Text);
                end;
            end;
        end);
        q6.sbox = p6;
        local u;
        local function Ky()
            local p6, J6 = 0.0749 / Ay, 0.022 / Ay;
            h.Size = r(1, p6);
            local x6 = w6.AbsoluteSize.Y;
            local V6 = w6.AbsolutePosition.Y + x6 + (p6 + J6) * x6 <= cy.AbsoluteSize.Y;
            if V6 == u then
                return;
            end;
            u = V6;
            if V6 then
                h.AnchorPoint, h.Position = G, r(0.5, 1 + J6);
            else
                h.AnchorPoint, h.Position = M(0.5, 1), r(0.5, - J6);
            end;
        end;
        Jy(w6, "AbsolutePosition", Ky);
        Jy(w6, "AbsoluteSize", Ky);
        oy(function()
            u6.Size = Y(1, 0, 0.125 / Ay, 0);
            W6.Position, W6.Size = Y(0.5687711238861084 / jy, 0, 0.5, 0), Y(0.8620089292526245 / jy, 0, 0.7499999403953552, 0);
            I6.Position, I6.Size = Y(1 - 0.04500001668930054 / jy, 0, 0.4339999854564667, 0), Y(0.06637302041053772 / jy, 0, 0.6588137149810791, 0);
            x.Position, x.Size = r(1 - 0.002 / jy, 1 - 0.005 / Ay), r(0.05 / jy, 0.05 / Ay);
            local x, h = ipairs, q6.cols;
            for w6, w6 in x(h) do
                w6.f.Position = Y(w6.e < 0 and - 0.025 / jy or 1 + 0.025 / jy, 0, 0.558, 0);
                w6.f.Size = Y(0.2612044513 / jy, 0, 1, 0);
                w6.pd.PaddingTop = L(0.067 / Ay, 0);
            end;
            u = nil;
            Ky();
            q6:Reflow();
        end);
        cy.Parent = U6;
        q6:Mgr();
        return q6;
    end;
    zy.Resize = function(u, x, h)
        local cy = u.gui.AbsoluteSize;
        if cy.X <= 0 then
            return;
        elseif cy.Y <= 0 then
            return;
        end;
        u.size = r(R(x / cy.X, 0.2, 0.98), R(h / cy.Y, 0.22, 0.98));
        u.main.Size = u.size;
        h, cy = E(1, u.size.X.Scale / u.base.X.Scale), E(1, u.size.Y.Scale / u.base.Y.Scale);
        if b(h - jy) < 1.0E-4 then
            if b(cy - Ay) < 1.0E-4 then
                return;
            end;
        end;
        jy, Ay = h, cy;
        for u, u in ipairs(Sy) do
            Fy(u);
        end;
    end;
    zy.Scale = function(u, x)
        local h = u.gui.AbsoluteSize;
        u:Resize(u.base.X.Scale * h.X * x, u.base.Y.Scale * h.Y * x);
    end;
    zy.Show = function(u, x)
        x = if x == nil then not u.open else x;
        if u.open == x then
            return;
        end;
        u.open = x;
        local h, cy, Sy = u.main, u.rest, u.wt ~= nil;
        if u.wt then
            u.wt:Cancel();
        end;
        u.anim = true;
        if x then
            if not (Sy) then
                h.Position = Y(cy.X.Scale, cy.X.Offset, cy.Y.Scale + 0.245, cy.Y.Offset);
            end;
            h.Size = u.size;
            u.wt = By(h, {
                Position = cy
            }, 0.34, o);
        else
            dy();
            u.dragStop();
            h.Size = u.size;
            u.wt = By(h, {
                Position = Y(cy.X.Scale, cy.X.Offset, 1.55, 0)
            }, 0.26, o, V.EasingDirection.In);
        end;
        local x = u.wt;
        local function h(o)
            if u.wt == x then
                u.wt = nil;
                if o == V.PlaybackState.Completed then
                    u.anim = false;
                end;
            end;
        end;
        x.Completed:Connect(h);
    end;
    zy.Reflow = function(u)
        local x, h = ipairs, u.cols;
        for o, cy in x(h) do
            local x = {};
            for h, h in ipairs(u.Tabs) do
                if h.ci == o then
                    x[# x + 1] = h;
                end;
            end;
            o = # x;
            if o > 0 then
                local u = 0.1769230769230769;
                local h = Q(0.13, 0.895 * Ay / (o + (o - 1) * u)) / Ay;
                cy.ly.Padding = L(h * u, 0);
                for u, o in ipairs(x) do
                    o.btn.LayoutOrder, o.btn.Size = u, Y(1, 0, h, 0);
                end;
            end;
        end;
    end;
    zy.Tab = function(u, x, h, o)
        local cy = u;
        local u = setmetatable({
            W = cy,
            Name = x,
            Disp = o or x,
            Sections = {},
            q = "",
            ci = h == "Right" and 2 or 1
        }, vy);
        u.btn, u.base = Ry({
            p = cy.cols[u.ci].f,
            n = o or x,
            S = Y(1, 0, 0.13, 0),
            O = # cy.Tabs + 1,
            Text = o or x
        });
        local h = Yy("ScrollingFrame", {
            p = cy.main,
            n = x .. "Page",
            a = true,
            A = B,
            T = 1,
            C = true,
            Z = 5,
            CanvasSize = t(0, 0),
            ScrollBarImageColor3 = y,
            ScrollingDirection = V.ScrollingDirection.Y,
            VerticalScrollBarInset = V.ScrollBarInset.None,
            V = false
        });
        u.page = h;
        u.ly = Yy("UIListLayout", {
            p = h,
            n = "ContentLayout",
            H = A,
            Y = c,
            G = L(0, 2)
        });
        Yy("UIPadding", {
            p = h,
            n = "ContentPadding",
            PaddingLeft = L(0.014000000432133675, 0),
            PaddingRight = L(0.014000000432133675, 0)
        });
        local x = - 1;
        u.canvas = function()
            local o = f(u.ly.AbsoluteContentSize.Y);
            local Sy = o > 0 and f(o + E(8, h.AbsoluteSize.Y * 0.06 / Ay)) or 0;
            if b(Sy - x) >= 1 then
                x = Sy;
                h.CanvasSize = t(0, Sy);
            end;
            o = E(0, Sy - h.AbsoluteSize.Y);
            if h.CanvasPosition.Y > o then
                h.CanvasPosition = M(h.CanvasPosition.X, o);
            end;
        end;
        Jy(u.ly, "AbsoluteContentSize", u.canvas);
        Jy(h, "AbsoluteSize", function()
            h.ScrollBarThickness = E(2, C(h.AbsoluteSize.X * 0.006 / jy + 0.5));
            u.canvas();
        end);
        oy(function()
            local x, o = 0.1454 / Ay, 1 - 0.01500005 / Ay;
            h.Position, h.Size = Y(0.5000000596046448, 0, (x + o) / 2, 0), Y(0.9900000095367432, 0, o - x, 0);
        end);
        Cy(u.btn, function()
            cy:Select(u);
        end);
        cy.Tabs[# cy.Tabs + 1] = u;
        cy:Reflow();
        if not (cy.Cur) then
            cy:Select(u);
        end;
        return u;
    end;
    zy.Select = function(u, x)
        if type(x) == "string" then
            local h, o = ipairs, u.Tabs;
            for cy, cy in h(o) do
                if cy.Name == x then
                    x = cy;
                else
                end;
            end;
        else
        end;
        if type(x) ~= "table" then
            return;
        end;
        dy();
        for h, h in ipairs(u.Tabs) do
            h.page.Visible = h == x;
            local o, cy = h.base, {};
            cy.BackgroundColor3 = h == x and Z(235, 60, 80) or Z(160, 32, 48);
            By(o, cy, 0.14);
        end;
        u.Cur = x;
        u.sbQuiet = true;
        u.sbox.Text = x.q;
        u.sbQuiet = false;
        task.defer(function()
            for u, u in ipairs(x.Sections) do
                u:Fit();
            end;
            x.canvas();
        end);
        Fy(x.onOpen);
    end;
    local u = 0.97;
    local function x(h)
        return Y(u, 0, 0, h);
    end;
    local h, o, cy, Ay, Sy, Ky = 0.22, 0.09999999633202186, 0.67569, 0.3388905, 0.5388904999999999, 0.6192006943127453;
    vy.Section = function(vy, q6, U6, w6)
        local u6, W6 = vy.W, vy;
        local I6 = setmetatable({
            W = u6,
            t = vy,
            Name = q6,
            Disp = w6 or q6,
            open = U6 ~= false,
            rows = {},
            n = 0
        }, ay);
        I6.f = Vy({
            p = vy.page,
            n = q6 .. "Section",
            T = 1,
            S = Zy(0),
            AutomaticSize = V.AutomaticSize.Y,
            O = # vy.Sections + 1,
            Z = 3,
            Yy("UIListLayout", {
                n = "SectionLayout",
                H = A,
                Y = c,
                G = L(0, 2)
            })
        });
        local U6 = ny({
            p = I6.f,
            n = w6 or q6,
            A = B,
            O = 1,
            S = Y(0.97, 0, 0, 36),
            x = w6 or q6,
            W = true,
            Z = 4
        }, true);
        local p6 = Vy({
            p = U6,
            n = "ArrowClip",
            A = B,
            P = r(0.4, 0.5),
            S = t(1, 1),
            T = 1,
            C = true,
            Z = 6
        });
        local J6, x6 = Vy({
            p = p6,
            n = "Arrow",
            A = B,
            P = F,
            S = t(1, 1),
            T = 1,
            Z = 6
        }), ipairs;
        w6 = {
            {
                h + o * 2,
                cy + o * 2,
                k
            },
            {
                h,
                cy,
                z
            }
        };
        for h, o in x6(w6) do
            u6, q6 = ipairs, {
                {
                    Ay,
                    45
                },
                {
                    1 - Ay,
                    - 45
                }
            };
            for cy, cy in u6(q6) do
                Vy({
                    p = J6,
                    n = "Arm",
                    A = B,
                    P = r(cy[1], Sy),
                    R = cy[2],
                    S = r(o[2], o[1]),
                    B = y,
                    Z = 5 + h,
                    My(o[3])
                });
            end;
        end;
        local function h()
            local o, cy = U6.AbsoluteSize.X, U6.AbsoluteSize.Y;
            if o <= 0 then
                return;
            elseif cy <= 0 then
                return;
            end;
            local Ay, Sy = cy * 0.65, cy * 0.15;
            cy = Ay * Ky;
            p6.Size = t(Ay * 1.35, Ay * 1.35);
            p6.Position = Y(0, E((o - Q(U6.TextBounds.X, o)) / 2 - Sy - cy, cy), 0.5, 0);
            J6.Size = t(Ay, Ay);
        end;
        local function o()
            local cy, Ay, Sy = W6.page, p6.AbsolutePosition.Y, p6.AbsolutePosition.Y + p6.AbsoluteSize.Y;
            p6.Visible = Ay >= cy.AbsolutePosition.Y and Sy <= cy.AbsolutePosition.Y + cy.AbsoluteSize.Y;
        end;
        Jy(U6, "TextBounds", h);
        Jy(U6, "AbsoluteSize", h);
        Jy(U6, "AbsolutePosition", o);
        Jy(W6.page, "CanvasPosition", o);
        Cy(ry({
            p = U6,
            n = "SectionButton",
            S = g,
            Z = 8
        }), function()
            I6:Expand(not I6.open);
        end);
        I6.hd = U6;
        I6.ar = J6;
        I6.g = Vy({
            p = I6.f,
            n = "CollapsibleContent",
            T = 1,
            C = true,
            O = 2,
            S = Zy(0),
            Z = 3
        });
        I6.b = Vy({
            p = I6.g,
            n = "Content",
            T = 1,
            S = Zy(0),
            AutomaticSize = V.AutomaticSize.Y,
            Z = 3,
            Yy("UIListLayout", {
                n = "OptionLayout",
                H = A,
                Y = c
            })
        });
        Jy(I6.b, "AbsoluteSize", function()
            if not (I6.tw) then
                I6.g.Size = Y(1, 0, 0, I6.open and I6.b.AbsoluteSize.Y or 0);
            end;
            if b(I6.b.AbsoluteSize.X - (I6.lw or 0)) > 0.5 then
                I6.lw = I6.b.AbsoluteSize.X;
                I6:Fit();
            end;
        end);
        oy(function()
            I6:Fit();
        end);
        vy.Sections[# vy.Sections + 1] = I6;
        I6:Expand(I6.open, false);
        task.defer(function()
            I6:Fit();
            h();
            o();
        end);
        return I6;
    end;
    ay.Fit = function(h)
        local o = h.f.AbsoluteSize.X;
        o = if o <= 0 then h.t.page.AbsoluteSize.X else o;
        if o > 0 then
            h.hd.Size = Y(0.97, 0, 0, E(1, C(o / jy * 0.97 / 16 + 0.5)));
        end;
        for o, o in ipairs(h.rows) do
            if o.fit then
                o.fit();
            end;
        end;
    end;
    ay.Expand = function(h, o, cy)
        dy();
        h.open = o;
        if h.tw then
            h.tw:Cancel();
            h.tw = nil;
        end;
        local vy = h.g;
        local Ay = o and h.b.AbsoluteSize.Y or 0;
        vy.ClipsDescendants = true;
        if o then
            vy.Visible = true;
        end;
        if cy == false then
            vy.Size, vy.Visible, vy.ClipsDescendants, h.ar.Rotation = Zy(Ay), o, not o, o and 0 or - 90;
            return;
        end;
        local cy, Sy = h.ar, {};
        Sy.Rotation = o and 0 or - 90;
        By(cy, Sy, 0.24);
        local o = By(vy, {
            Size = Zy(Ay)
        }, 0.28, N);
        h.tw = o;
        local function cy()
            if h.tw == o then
                h.tw = nil;
                vy.Visible, vy.ClipsDescendants = h.open, not h.open;
                vy.Size = Y(1, 0, 0, h.open and h.b.AbsoluteSize.Y or 0);
            end;
        end;
        o.Completed:Connect(cy);
    end;
    local function h(o, cy, vy)
        o.nt = ly(ny({
            p = o.m,
            n = "Note",
            A = s,
            P = r(0.025, 0.755),
            S = r(cy, 0.3),
            x = vy,
            X = j,
            V = vy ~= "",
            Z = 5
        }));
    end;
    local function o(ly, cy, vy)
        ly.lb.Position, ly.lb.Size = r(0.025, vy and 0.34 or 0.5), r(cy, vy and 0.432 or 0.64);
        ly.ratio = vy and 7.5 or 10;
    end;
    ay.Row = function(ly, cy, vy, Ay, Sy)
        ly.n = ly.n + 1;
        local Ky = {
            name = cy,
            sub = vy
        };
        Ky.ratio = Sy or 10;
        Ky.hw = vy and 0.9 or 1;
        local q6 = Vy({
            p = ly.b,
            n = cy .. "CollapsibleContent",
            T = 1,
            C = true,
            O = ly.n,
            S = Y(Ky.hw, 0, 0, 1),
            Z = 3
        });
        local U6 = Vy({
            p = q6,
            n = cy,
            A = G,
            P = _,
            S = x(1),
            T = 1,
            Z = 3
        });
        vy = nil;
        if Ay then
            Ky.head = Vy({
                p = U6,
                n = "Head",
                A = G,
                P = _,
                S = Zy(1),
                T = 1,
                Z = 3
            });
            vy = Ky.head;
        else
            vy = U6;
        end;
        if not (Sy) then
            Ky.m = Vy({
                p = vy,
                n = "Main",
                A = B,
                P = F,
                S = r(1, 0.85),
                B = l,
                T = 0.5,
                Z = 3,
                ty(0.05)
            });
            Ky.lb = ny({
                p = Ky.m,
                n = "Label",
                A = s,
                P = r(0.025, 0.5),
                S = r(0.65, 0.64),
                x = cy,
                W = true,
                X = j,
                Z = 5
            });
        end;
        Ky.h = q6;
        Ky.r = U6;
        Ky.fit = function()
            local cy = ly.b.AbsoluteSize.X;
            cy = if cy <= 0 then ly.t.page.AbsoluteSize.X else cy;
            if cy <= 0 then
                return;
            end;
            if Ky.dd then
                return Ky.dd();
            end;
            if not (Ky.ratio) then
                return;
            end;
            U6.Size = Y(u, 0, 0, E(1, C(cy * u / jy / Ky.ratio * (Ky.lines or 1) + 0.5)));
        end;
        Jy(U6, "AbsoluteSize", function()
            if Ky.shown ~= false then
                if not (Ky.ht) then
                    q6.Size = Y(Ky.hw, 0, 0, U6.AbsoluteSize.Y);
                end;
            end;
        end);
        Ky.apply = function(cy)
            local vy = Ky.hide;
            local Ay, Sy = not vy;
            if vy then
                Sy = Ay;
            else
                local Ay = Ky.when;
                local w6 = not Ay;
                if Ay then
                    local Ay, u6 = Ky.wf and Ky.wf(Ky.when.Value);
                    if Ay then
                        u6 = Ay;
                    else
                        local Ay = Ky.wf;
                        u6 = if Ay then not Ay else Ky.when.Value == true;
                    end;
                    Sy = u6 and Ky.when.row.shown ~= false;
                else
                    Sy = w6;
                end;
            end;
            if Ky.q ~= nil then
                Ky.qv = Sy;
                q6.Visible = Ky.q and Sy;
                return;
            end;
            if Ky.shown == Sy then
                return;
            end;
            Ky.shown = Sy;
            if not (Sy) then
                if Ky.close then
                    Ky.close();
                end;
            end;
            if Ky.ht then
                Ky.ht:Cancel();
                Ky.ht = nil;
            end;
            vy = Y(Ky.hw, 0, 0, Sy and U6.AbsoluteSize.Y or 0);
            if Sy then
                q6.Visible = true;
            end;
            if cy == false then
                q6.Size = vy;
                q6.Visible = Sy;
            else
                local Ay = By(q6, {
                    Size = vy
                }, 0.28, N);
                Ky.ht = Ay;
                local function vy()
                    if Ky.ht == Ay then
                        Ky.ht = nil;
                        q6.Visible = Ky.shown;
                        if Ky.shown then
                            q6.Size = Y(Ky.hw, 0, 0, U6.AbsoluteSize.Y);
                        end;
                    end;
                end;
                Ay.Completed:Connect(vy);
            end;
            if Ky.o and Ky.o.kids then
                for vy, vy in ipairs(Ky.o.kids) do
                    vy.apply(cy);
                end;
            end;
        end;
        ly.rows[# ly.rows + 1] = Ky;
        task.defer(Ky.fit);
        return Ky;
    end;
    ay.Reg = function(ly, cy, vy, Ay)
        local Sy = ly.W;
        vy.Name, vy.Type, vy.row, vy.Tab, vy.Sec = cy.name, Ay, cy, ly.t.Name, ly.Name;
        vy.Section = ly;
        vy.Path = ly.t.Name .. " > " .. ly.Name .. " > " .. cy.name;
        vy.ls = {};
        cy.o = vy;
        if not (ly.noReg) then
            Sy.Opts[# Sy.Opts + 1] = vy;
            Sy.ByPath[vy.Path] = vy;
        end;
        local ly = vy.Set;
        vy.Set = function(Ay, Ky, q6)
            ly(Ay, Ky, q6);
            for ly, ly in ipairs(Ay.ls) do
                Fy(ly, Ay.Value);
            end;
            if Ay.kids then
                for ly, ly in ipairs(Ay.kids) do
                    ly.apply();
                end;
            end;
            if not (Ay.Skip) then
                if not (Sy.busy) then
                    Sy:Dirty();
                end;
            end;
            Fy(Sy.qRefresh, Ay);
        end;
        vy.Visible = function(ly, ly)
            cy.hide = not ly;
            cy.apply();
        end;
        vy.When = function(ly, Ay, Sy)
            cy.when = Ay;
            cy.wf = Sy;
            Ay.kids = Ay.kids or {};
            table.insert(Ay.kids, cy);
            if not (cy.sub) then
                cy.hw = 0.96;
                cy.h.Size = Y(0.96, 0, 0, cy.h.Size.Y.Offset);
            end;
            cy.apply(false);
            return ly;
        end;
        vy.Note = function(ly, ly)
            if cy.setNote then
                cy.setNote(ly);
            elseif cy.nt then
                cy.nt.Text = P(ly or "");
            end;
        end;
        vy.Title = function(ly, Ay)
            cy.lb.Text = P(Ay);
            ly.Disp = P(Ay);
        end;
        if vy.Def == nil then
            vy.Def = Qy(vy.Value);
        end;
        cy.apply(false);
        return vy;
    end;
    ay.Toggle = function(ly, cy, vy, Ay, Sy, Ky)
        local q6 = ly:Row(cy, Ky);
        o(q6, Sy and 0.62 or 0.72, Sy ~= nil);
        if Sy then
            h(q6, 0.799, Sy);
        end;
        local cy, Ky = Ey(q6.m, 0.5, 0.915, 0.142, Sy and 0.5625 or 0.75, 3);
        local Sy = {};
        Sy.Value = vy == true;
        Sy.Set = function(vy, U6, w6)
            U6 = U6 == true;
            vy = U6 ~= Sy.Value;
            Sy.Value = U6;
            Ky(U6);
            if w6 then
            elseif vy then
                Fy(Ay, U6);
            elseif w6 == false then
                Fy(Ay, U6);
            end;
        end;
        Cy(ry({
            p = cy,
            n = "Button",
            A = B,
            P = F,
            S = g,
            Z = 99
        }), function()
            Sy:Set(not Sy.Value);
        end);
        Ky(Sy.Value, false);
        ly:Reg(q6, Sy, "toggle");
        if Sy.Value then
            Fy(Ay, true);
        end;
        return Sy;
    end;
    local function ly(cy)
        cy = tonumber(cy);
        if not (cy) then
            return 0;
        end;
        for vy = 0, 6, 1 do
            local Ay = 10 ^ vy;
            if b(cy * Ay - math.round(cy * Ay)) < 1.0E-6 then
                return vy;
            end;
        end;
        return 6;
    end;
    ay.Slider = function(cy, vy, Ay, Sy, Ky, q6, U6, w6, u6, W6)
        local I6, p6 = U6 == "log";
        if I6 then
            w6, U6 = 0.01, nil;
            Ay, Sy, p6 = 0, Dy, U6;
        else
            p6 = U6;
        end;
        local Dy = cy:Row(vy, W6);
        local vy = E(ly(w6), ly(Ay), ly(Sy), ly(Ky));
        local ly = I6 or vy > 0;
        local U6 = ly and R(E(1, vy), 1, 6) or 0;
        local function vy(W6)
            W6 = tonumber(W6) or 0;
            if not (ly) then
                return math.round(W6);
            end;
            local J6 = 10 ^ U6;
            return math.round(W6 * J6) / J6;
        end;
        Ay, Sy = vy(Ay), vy(Sy);
        local W6 = ly and E(10 ^ (- U6), vy(b(tonumber(w6) or 10 ^ (- U6)))) or E(1, math.round(b(tonumber(w6) or 1)));
        local w6, J6 = Dy.m, P(u6 or "");
        h(Dy, 0.48, J6);
        local u6 = Yy("TextBox", {
            p = w6,
            n = "Value",
            A = s,
            P = r(0.525, 0.5),
            S = r(0.095, 0.56),
            B = l,
            T = 0.6,
            Z = 5,
            Yy("UIPadding", {
                n = "ValuePadding"
            })
        });
        yy(u6);
        ty(0.1).Parent = u6;
        local x6 = Vy({
            p = w6,
            n = "Slider",
            a = true,
            A = B,
            P = r(0.8075, 0.5),
            S = r(0.345, 0.45),
            B = l,
            T = 0.6,
            Z = 3,
            ty(0.1)
        });
        local w6 = Vy({
            p = x6,
            n = "Bar",
            a = true,
            A = s,
            P = r(0, 0.5),
            S = r(0.5, 1),
            B = y,
            Z = 4,
            My(i, "AccentGradient")
        });
        local V6, Z6 = Vy({
            p = x6,
            n = "Hold",
            a = true,
            A = B,
            P = F,
            S = r(0.115, 1.2),
            B = Z(44, 50, 68),
            T = 1,
            Z = 5,
            ty(0.09, Z(30, 34, 48)),
            Vy({
                n = "Color",
                A = G,
                P = _,
                S = g,
                B = y,
                Z = 6
            })
        }), {
            Value = Ay,
            Unit = p6,
            Min = Ay,
            Max = Sy
        };
        local function Y6(r6)
            if I6 then
                return Ty(r6);
            end;
            return ly and string.format("%." .. U6 .. "f", r6) or P(math.round(r6));
        end;
        local function Ty(r6)
            local t6, M6 = # r6:gsub("<.->", ""), p6 ~= nil;
            r6 = R((M6 and 0.125 or 0.095) + E(0, t6 - (M6 and 7 or 5)) * 0.0095, M6 and 0.125 or 0.095, M6 and 0.195 or 0.175);
            local L6, y6 = 0.62 - r6, J6 ~= "";
            t6 = y6 and 0.75 or 1;
            u6.Position, u6.Size, x6.Size = r(L6, 0.5), r(r6, 0.56 * t6), r(0.345, 0.45 * t6);
            o(Dy, Q(M6 and 0.43 or 0.45, E(0.28, L6 - 0.045)), y6);
            Dy.nt.Size = r(E(0.2, L6 - 0.045), 0.3);
        end;
        local function J6()
            local r6 = R(Z6.Max > Z6.Min and (Z6.Value - Z6.Min) / (Z6.Max - Z6.Min) or 0, 0.0575, 0.9425);
            w6.Size, V6.Position = r(r6, 1), r(r6, 0.5);
            if u6:IsFocused() then
                return;
            end;
            local r6 = hy(y, Y6(Z6.Value)) .. (p6 and hy(n, p6) or "");
            u6.RichText = true;
            u6.Text = r6;
            Ty(r6);
        end;
        Z6.Set = function(hy, p6, r6)
            p6 = R(tonumber(p6) or Z6.Value, Z6.Min, Z6.Max);
            p6 = if p6 > Z6.Min then if p6 < Z6.Max then R(vy(Z6.Min + C((p6 - Z6.Min) / W6 + 0.5) * W6), Z6.Min, Z6.Max) else p6 else p6;
            hy = p6 ~= Z6.Value;
            Z6.Value = p6;
            J6();
            if r6 then
            elseif hy then
                Fy(q6, I6 and ky(p6) or p6);
            end;
        end;
        Z6.Places = function(hy)
            return ly, U6;
        end;
        local function ly(hy)
            Z6:Set(Z6.Min + (Z6.Max - Z6.Min) * R((hy.Position.X - x6.AbsolutePosition.X) / E(x6.AbsoluteSize.X, 1), 0, 1));
        end;
        Gy({
            x6,
            w6,
            V6
        }, ly, ly);
        py(u6.Focused, function()
            W(u6, 0.42, 0.16);
            u6.RichText, u6.Text = false, I6 and iy(Z6.Value) or Y6(Z6.Value);
            Ty(u6.Text);
            task.defer(function()
                if u6:IsFocused() then
                    u6.SelectionStart, u6.CursorPosition = 1, # u6.Text + 1;
                end;
            end);
        end);
        Jy(u6, "Text", function()
            if u6:IsFocused() then
                Ty(u6.Text);
            end;
        end);
        py(u6.FocusLost, function()
            W(u6, 0.6, 0.16);
            local ly = I6 and my(u6.Text) or tonumber((u6.Text:gsub(",", "."):gsub("[^%d%.%-]", "")));
            if ly then
                Z6:Set(ly);
            end;
            J6();
        end);
        Z6.Value = R(tonumber(Ky) or Ay, Ay, Sy);
        J6();
        Dy.vb = u6;
        Dy.tr = x6;
        cy:Reg(Dy, Z6, "slider");
        return Z6;
    end;
    local function ly(cy, Dy, hy, Ty, ky, iy)
        local my, vy = cy.main, ky();
        local Ay = Vy({
            p = my,
            n = "Picker",
            A = M(0.5, 1),
            P = r(0.5, 2),
            S = r(0.985, 0.865),
            B = Z(15, 18, 26),
            T = 0,
            Z = 150,
            C = true,
            ty(0.006)
        });
        By(Ay, {
            Position = r(0.5, 0.99)
        }, 0.3, N);
        local Sy, Ky = my.AbsoluteSize.Y * 0.865, my.AbsoluteSize.X * 0.985;
        local my, q6, U6 = Sy / 100, Z(255, 214, 90), Z(54, 60, 80);
        local function w6(u6, W6)
            Yy("UITextSizeConstraint", {
                p = u6,
                MaxTextSize = C(W6)
            });
            return u6;
        end;
        w6(ny({
            p = Ay,
            n = "Title",
            A = s,
            P = Y(0, my * 3, 0, my * 5.5),
            S = Y(0.6, 0, 0, my * 7),
            x = hy,
            Z = 152
        }, D), my * 6).TextXAlignment = j;
        local u6 = w6(ny({
            p = Ay,
            n = "Count",
            A = e,
            P = Y(1, - my * 13, 0, my * 5.5),
            S = Y(0.3, 0, 0, my * 4.5),
            x = "",
            Z = 152
        }), my * 4);
        u6.TextXAlignment = V.TextXAlignment.Right;
        u6.TextColor3 = xy;
        local W6, I6, p6, J6, x6 = Ry({
            p = Ay,
            n = "Close",
            P = Y(1, - my * 6, 0, my * 5.5),
            S = t(my * 7, my * 7),
            Text = "X",
            Z = 153
        }), my * 11, Ty and my * 12 or my * 2;
        if # vy >= 5 then
            J6 = yy(Yy("TextBox", {
                p = Vy({
                    p = Ay,
                    n = "Search",
                    P = t(my * 3, I6),
                    S = Y(1, - my * 6, 0, my * 7),
                    B = l,
                    T = 0.45,
                    Z = 152,
                    ty(0.04)
                }),
                n = "Input",
                A = B,
                P = F,
                S = r(0.95, 0.62),
                PH = "Search...",
                PC3 = xy,
                Z = 153
            }));
            J6.TextXAlignment = j;
            I6, x6 = I6 + my * 9, J6;
        else
            x6 = J6;
        end;
        local J6, V6, Z6, Y6 = Yy("ScrollingFrame", {
            p = Ay,
            n = "Rows",
            P = t(my * 3, I6),
            S = Y(1, - my * 4.5, 0, Sy - I6 - p6),
            T = 1,
            Z = 151,
            ScrollBarThickness = C(my * 0.9),
            ScrollBarImageColor3 = y,
            CanvasSize = t(0, 0),
            AutomaticCanvasSize = V.AutomaticSize.Y,
            ScrollingDirection = V.ScrollingDirection.Y
        }), Ky > my * 120 and 2 or 1, my * 14, my * 1.8;
        Yy("UIGridLayout", {
            p = J6,
            CellSize = Y(1 / V6, - Y6 * (V6 - 1) / V6 - my * 1.5 / V6, 0, Z6),
            CellPadding = t(Y6, Y6),
            SortOrder = c
        });
        Yy("UIPadding", {
            p = J6,
            PaddingTop = L(0, 2),
            PaddingLeft = L(0, 2),
            PaddingBottom = L(0, my)
        });
        local I6, r6 = {}, false;
        local function t6(M6)
            for L6, y6 in next, I6, nil do
                local l6 = iy(L6);
                if l6 ~= y6.on then
                    y6.on = l6;
                    L6 = l6 and 0.78 or 0;
                    if M6 then
                        By(y6.fill, {
                            Size = r(L6, L6)
                        }, 0.12);
                        local iy, M6 = y6.s, {};
                        M6.Color = l6 and n or U6;
                        By(iy, M6, 0.12);
                        iy, M6 = y6.acc, {};
                        M6.Size = r(l6 and 0.012 or 0, 1);
                        By(iy, M6, 0.12);
                        if l6 then
                            y6.is.Scale = 0.85;
                            By(y6.is, {
                                Scale = 1
                            }, 0.25, V.EasingStyle.Back);
                        end;
                    else
                        y6.fill.Size, y6.s.Color, y6.acc.Size = r(L6, L6), l6 and n or U6, r(l6 and 0.012 or 0, 1);
                    end;
                end;
            end;
            u6.Text = Ty and # Dy.Value .. " / " .. # vy .. " selected" or "";
        end;
        local function iy()
            if r6 then
                return;
            end;
            r6 = true;
            if cy.closeDD == iy then
                cy.closeDD = nil;
            end;
            By(Ay, {
                Position = r(0.5, 2)
            }, 0.22, N);
            task.delay(0.23, function()
                Ay:Destroy();
            end);
        end;
        cy.closeDD = iy;
        for u6, r6 in ipairs(vy) do
            local M6 = ry({
                p = J6,
                n = "Row",
                O = u6,
                B = Z(26, 30, 42),
                T = 0,
                Z = 152
            });
            ky, Ky = {
                b = M6,
                s = Yy("UIStroke", {
                    p = M6,
                    Thickness = math.max(1, my * 0.25),
                    Color = U6,
                    ApplyStrokeMode = K
                }),
                acc = Vy({
                    p = M6,
                    n = "Accent",
                    S = r(0, 1),
                    B = y,
                    Z = 153,
                    My(i)
                })
            }, Yy("ImageLabel", {
                p = M6,
                n = "Icon",
                A = s,
                P = Y(0, my * 1.6, 0.5, 0),
                S = t(Z6 * 0.82, Z6 * 0.82),
                T = 1,
                Z = 153
            });
            Ky.Image, Ky.ScaleType = Dy.Icons[r6] or "", V.ScaleType.Fit;
            ky.is = Yy("UIScale", {
                p = Ky
            });
            p6, V6 = P(r6):match("^(.-)%s*(%b())$");
            p6 = p6 and p6 ~= "" and p6 or P(r6);
            u6, Sy = Dy.Notes and Dy.Notes[r6] or V6 and V6:sub(2, - 2), my * 2.6 + Z6 * 0.82;
            local U6 = w6(ny({
                p = M6,
                n = "Label",
                A = s,
                P = Y(0, Sy, u6 and 0.34 or 0.5, 0),
                S = Y(1, - Sy - Z6 * 0.75, u6 and 0.42 or 0.5, 0),
                x = p6,
                Z = 153
            }), my * 4.4);
            U6.TextXAlignment = j;
            pcall(function()
                local p6 = cy.OptStyle and cy.OptStyle(r6, hy);
                if p6 then
                    if p6.col then
                        U6.TextColor3 = p6.col;
                    end;
                end;
            end);
            if u6 then
                Y6 = w6(ny({
                    p = M6,
                    n = "Price",
                    A = s,
                    P = Y(0, Sy, 0.74, 0),
                    S = Y(1, - Sy - Z6 * 0.75, 0.3, 0),
                    x = u6,
                    Z = 153
                }), my * 3.3);
                Y6.TextXAlignment = j;
                Y6.TextColor3 = q6;
            end;
            ky.fill = Vy({
                p = Vy({
                    p = M6,
                    n = "Tick",
                    A = e,
                    P = Y(1, - my * 2, 0.5, 0),
                    S = t(Z6 * 0.42, Z6 * 0.42),
                    B = l,
                    T = 0.3,
                    Z = 153,
                    ty(0.12)
                }),
                n = "Fill",
                A = B,
                P = F,
                S = r(0, 0),
                B = y,
                Z = 154,
                My(i, "AccentGradient")
            });
            py(M6.MouseEnter, function()
                By(M6, {
                    BackgroundColor3 = Z(40, 46, 62)
                }, 0.1);
            end);
            py(M6.MouseLeave, function()
                By(M6, {
                    BackgroundColor3 = Z(26, 30, 42)
                }, 0.1);
            end);
            Cy(M6, function()
                if Ty then
                    local cy = table.clone(Dy.Value);
                    local hy = table.find(cy, r6);
                    if hy then
                        table.remove(cy, hy);
                    else
                        cy[# cy + 1] = r6;
                    end;
                    Dy:Set(cy);
                    t6(true);
                else
                    Dy:Set(r6);
                    t6(true);
                    task.delay(0.12, iy);
                end;
            end);
            I6[r6] = ky;
        end;
        if x6 then
            Jy(x6, "Text", function()
                local cy = (x6.Text:match("^%s*(.-)%s*$") or ""):lower();
                for hy, ky in next, I6, nil do
                    ky.b.Visible = cy == "" or hy:lower():find(cy, 1, true) ~= nil;
                end;
            end);
        end;
        if Ty then
            Ky, Sy = my * 24, {
                {
                    "All",
                    function()
                        Dy:Set(table.clone(vy));
                        t6(true);
                    end
                },
                {
                    "None",
                    function()
                        Dy:Set({});
                        t6(true);
                    end
                },
                {
                    "Done",
                    iy
                }
            };
            for cy, Dy in ipairs(Sy) do
                Cy(Ry({
                    p = Ay,
                    n = Dy[1],
                    P = Y(1, - my * 3 - Ky / 2 - (3 - cy) * (Ky + my * 2), 1, - my * 6),
                    S = t(Ky, my * 8),
                    Text = Dy[1],
                    Z = 153
                }), Dy[2]);
            end;
        end;
        Cy(W6, iy);
        t6(false);
    end;
    ay.Dropdown = function(cy, Dy, hy, Ty, ky, iy, my, vy, Ay)
        local Sy = cy.W;
        local Ky = cy:Row(Dy, vy, true);
        local q6 = ry({
            p = Ky.m,
            n = "Dropdown",
            A = B,
            P = r(0.845, 0.5),
            S = r(0.28, 0.62),
            B = l,
            T = 0.6,
            Z = 6,
            ty(0.1)
        });
        _y(q6, 1.025, 0.975);
        local U6 = P(my or "");
        h(Ky, 0.66, U6);
        o(Ky, 0.65, U6 ~= "");
        if U6 ~= "" then
            q6.Size = r(0.28, 0.465);
        end;
        local w6 = ny({
            p = q6,
            n = "Value",
            A = B,
            P = r(0.405, 0.5),
            S = r(0.7, 0.58),
            W = true,
            Z = 7
        });
        Vy({
            p = q6,
            n = "Divider",
            A = B,
            P = r(0.8, 0.5),
            S = r(0.014, 0.66),
            B = l,
            T = 0.3,
            Z = 7
        });
        local u6 = gy(q6, n, r(0.888, 0.5), r(0.16, 0.56), 7);
        local W6, I6, p6, J6, x6, V6, Z6, Y6, r6, t6, M6 = Vy({
            p = Ky.r,
            n = "Menu",
            A = G,
            P = Y(0.5, 0, 0, 0),
            S = Zy(0),
            T = 1,
            C = true,
            V = false,
            Z = 6
        }), {
            Multi = iy,
            Options = hy,
            Empty = "None"
        }, false, {}, "";
        local L6, y6, l6, n6 = 0, 0, 0, 0;
        local function B6()
            local s6 = {};
            for e6, G6 in ipairs(type(I6.Options) == "function" and I6.Options() or I6.Options) do
                s6[e6] = P(G6);
            end;
            return s6;
        end;
        local function s6(e6)
            if iy then
                return table.find(I6.Value, e6) ~= nil;
            end;
            return I6.Value == e6;
        end;
        local function e6()
            return iy and # I6.Value or (I6.Value ~= nil and 1 or 0);
        end;
        local function G6(F6)
            if iy then
                local _6 = # I6.Value;
                w6.Text = _6 == 0 and I6.Empty or _6 == 1 and P(I6.Value[1]) or _6 .. " selected";
            else
                w6.Text = P(I6.Value or "");
            end;
            local w6 = J6;
            for _6, _6 in next, w6, nil do
                _6.paint(F6);
            end;
            if r6 then
                w6 = e6();
                t6.Text = iy and w6 > 0 and Ay[2] .. " (" .. w6 .. ")" or Ay[2];
                F6 = w6 > 0 and 0 or 0.45;
                t6.TextTransparency = F6;
                t6:FindFirstChildOfClass("UIStroke").Transparency = F6;
                for w6, w6 in ipairs(M6) do
                    w6.BackgroundTransparency = F6;
                end;
            end;
        end;
        local function w6()
            local F6, _6, g6 = {}, ipairs, q[92](B6());
            for H6, C6 in _6(q:Wl(g6)) do
                H6 = J6[C6];
                if H6 then
                    H6.b.Visible = x6 == "" or C6:lower():find(x6, 1, true) ~= nil;
                    if H6.b.Visible then
                        F6[# F6 + 1] = H6;
                    end;
                end;
            end;
            if I6.empty then
                I6.empty.Visible = # F6 == 0;
            end;
            return F6;
        end;
        local function F6(_6)
            local g6 = L6;
            local H6, C6, R6, E6 = Y(1, 0, 0, g6 + (p6 and l6 + y6 or 0)), n6 * 2, p6;
            if R6 then
                g6 = y6;
                E6 = g6 + n6 * 2;
            else
                E6 = R6;
            end;
            R6 = Y(1, C6, 0, E6 or 0);
            if Ky.rt then
                Ky.rt:Cancel();
                Ky.mt:Cancel();
            end;
            if p6 then
                W6.Visible = true;
            end;
            if _6 then
                Ky.rt, Ky.mt = By(Ky.r, {
                    Size = x(H6.Y.Offset)
                }, 0.26, N), By(W6, {
                    Size = R6
                }, 0.26, N);
                if not (p6) then
                    Ky.mt.Completed:Connect(function(_6)
                        if _6 == V.PlaybackState.Completed then
                            if not (p6) then
                                W6.Visible = false;
                            end;
                        end;
                    end);
                end;
            else
                C6, g6, E6 = Ky.r, x(H6.Y.Offset), p6;
                C6.Size = g6;
                W6.Size = R6;
                W6.Visible = E6;
            end;
        end;
        local function x(_6)
            local g6 = Ky.r.AbsoluteSize.X;
            if g6 <= 0 then
                return;
            end;
            local H6 = g6 / jy;
            local C6 = H6 / 10;
            L6 = U6 ~= "" and H6 / 7.5 or C6;
            H6 = C6 * 0.62;
            local U6, R6 = H6 * 0.12, C6 * 0.15;
            n6, l6 = U6, R6;
            Ky.head.Size = Zy(L6);
            U6 = L6;
            W6.Position = Y(0.5, 0, 0, U6 - L6 * 0.075 + l6 - n6);
            if p6 then
            elseif _6 then
            else
                return F6(false);
            end;
            U6 = J6;
            for L6, L6 in next, U6, nil do
                L6.aw = H6 * 0.17;
            end;
            U6, C6 = 0, 0;
            if Y6 then
                U6 = H6 * 0.8 + l6;
                Y6.Position, Y6.Size = t(n6, n6), t(g6, H6 * 0.8);
            else
            end;
            if V6 then
                C6 = H6 + l6;
                local L6, E6, Q6, b6 = V6, V6, t(n6, n6 + U6), t(g6, H6);
                L6.Position = Q6;
                E6.Size = b6;
            else
            end;
            local L6, E6 = n6 + U6 + C6, w6();
            if # E6 == 0 then
                if I6.empty then
                    I6.empty.Position, I6.empty.Size = t(n6, L6), t(g6, H6);
                end;
                y6 = U6 + C6 + H6;
            else
                R6 = R(Q(4, C((g6 + l6) / (H6 * 2.2 + l6))), 1, # E6);
                local w6, Q6 = f(# E6 / R6), (g6 - (R6 - 1) * l6) / R6;
                y6 = U6 + C6 + w6 * H6 + E(w6 - 1, 0) * l6;
                for U6, C6 in ipairs(E6) do
                    local b6, f6 = (U6 - 1) // R6, (U6 - 1) % R6;
                    local U6, P6, c6, O6 = Q(R6, # E6 - b6 * R6), C6.b, C6.b, n6;
                    C6, w6 = t(O6 + (g6 - (U6 * Q6 + (U6 - 1) * l6)) / 2 + f6 * (Q6 + l6), L6 + b6 * (H6 + l6)), t(Q6, H6);
                    P6.Position = C6;
                    c6.Size = w6;
                end;
            end;
            if r6 then
                R6 = n6;
                r6.Position, r6.Size = t(R6 + g6 / 2, n6 + y6 + l6 + H6 / 2), t(Q(g6, E(H6 * 3.6, g6 * 0.42)), H6);
                L6 = y6;
                y6 = L6 + (l6 + H6);
            end;
            G6(false);
            F6(_6);
        end;
        Ky.dd = function()
            x(false);
        end;
        local U6 = 0;
        Jy(Ky.r, "AbsoluteSize", function()
            local w6 = Ky.r.AbsoluteSize.X;
            if b(w6 - U6) >= 0.5 then
                U6 = w6;
                x(false);
            end;
        end);
        local function U6()
            local w6 = J6;
            for L6, L6 in next, w6, nil do
                L6.b:Destroy();
            end;
            J6 = {};
            w6 = B6();
            if # w6 >= 5 then
                if not (V6) then
                    V6 = Vy({
                        p = W6,
                        n = "Search",
                        B = l,
                        T = 0.6,
                        Z = 7,
                        ty(0.07)
                    });
                    Z6 = yy(Yy("TextBox", {
                        p = V6,
                        n = "Input",
                        A = B,
                        P = F,
                        S = r(0.94, 0.56),
                        PH = "Search...",
                        PC3 = xy,
                        Z = 9
                    }));
                    Jy(Z6, "Text", function()
                        x6 = (Z6.Text:match("^%s*(.-)%s*$") or ""):lower();
                        x(true);
                    end);
                end;
            end;
            if not (I6.empty) then
                I6.empty = ny({
                    p = W6,
                    n = "Empty",
                    x = "No match",
                    t = 0.4,
                    V = false,
                    Z = 9
                });
            end;
            for V6, L6 in ipairs(w6) do
                local w6 = ry({
                    p = W6,
                    n = "Option" .. V6,
                    O = V6,
                    B = l,
                    T = 0.45,
                    Z = 7,
                    ty(0.07)
                });
                local y6, l6, n6, F6 = {
                    b = w6,
                    aw = 0
                }, false;
                if iy then
                    F6 = Vy({
                        p = Vy({
                            p = w6,
                            n = "Tick",
                            A = s,
                            P = r(0.055, 0.5),
                            S = r(0.16, 0.44),
                            B = l,
                            T = 0.3,
                            Z = 8,
                            ty(0.12),
                            Ly(1, true)
                        }),
                        n = "Fill",
                        A = B,
                        P = F,
                        S = r(0, 0),
                        B = y,
                        Z = 9,
                        My(i, "AccentGradient")
                    });
                else
                    n6 = Vy({
                        p = w6,
                        n = "Accent",
                        A = s,
                        P = r(0, 0.5),
                        S = r(0, 1),
                        B = y,
                        Z = 8,
                        My(i, "AccentGradient")
                    });
                end;
                local i = ny({
                    p = w6,
                    n = "Label",
                    A = B,
                    P = r(iy and 0.56 or 0.5, 0.5),
                    S = r(iy and 0.62 or 0.78, 0.56),
                    x = L6,
                    W = true,
                    Z = 9
                });
                local Ly, _6 = pcall(function()
                    return Sy.OptStyle and Sy.OptStyle(L6, I6.Title or I6.Name);
                end);
                if Ly then
                    if _6 then
                        if _6.grad then
                            i.TextColor3, i.FontFace = Color3.new(1, 1, 1), Font.new("rbxassetid://12187365977", Enum.FontWeight.Bold);
                            if not (i.TextScaled) then
                                i.TextSize = i.TextSize + 3;
                            end;
                            _6.grad:Clone().Parent = i;
                            V6 = i:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke");
                            V6.Color = Color3.new(0, 0, 0);
                            V6.Transparency = 0;
                            V6.Parent = i;
                            if not (i.TextScaled) then
                                V6.Thickness = 1.8;
                            end;
                        else
                            local Ly = _6.img;
                        end;
                    end;
                end;
                y6.paint = function(Ly)
                    local V6 = s6(L6);
                    local _6, g6 = V6 and 0.85 or 0, V6 and 0.2 or (l6 and 0.3 or 0.45);
                    local H6 = F6 and r(_6, _6) or Y(0, V6 and y6.aw or 0, 1, 0);
                    if Ly then
                        W(w6, g6, 0.12);
                        By(n6 or F6, {
                            Size = H6
                        }, 0.12);
                    else
                        w6.BackgroundTransparency, (n6 or F6).Size = g6, H6;
                    end;
                    i.TextTransparency = V6 and 0 or 0.15;
                end;
                py(w6.MouseEnter, function()
                    l6 = true;
                    y6.paint(true);
                end);
                py(w6.MouseLeave, function()
                    l6 = false;
                    y6.paint(true);
                end);
                Cy(w6, function()
                    if iy then
                        local i = table.clone(I6.Value);
                        local Ly = table.find(i, L6);
                        if Ly then
                            table.remove(i, Ly);
                        else
                            i[# i + 1] = L6;
                        end;
                        if Ay then
                            I6.Value = i;
                            G6(true);
                        else
                            I6:Set(i);
                        end;
                    elseif Ay then
                        I6.Value = L6;
                        G6(true);
                    else
                        I6:Set(L6);
                        Sy.closeDD();
                    end;
                end);
                J6[L6] = y6;
            end;
        end;
        if Ay then
            Y6 = ny({
                p = W6,
                n = "Hint",
                x = Ay[1],
                W = true,
                t = 0.28,
                Z = 9
            });
            my, vy, hy = nil;
            r6, my, t6, vy, hy = Ry({
                p = W6,
                n = "Apply",
                S = t(0, 0),
                Z = 9,
                full = true,
                Text = Ay[2],
                LSize = r(0.88, 0.56),
                wrap = true,
                h = 1.03
            });
            M6 = {
                vy,
                hy
            };
            Cy(r6, function()
                if e6() == 0 then
                    if iy then
                        return;
                    end;
                end;
                Sy.closeDD();
                Fy(ky, I6.Value);
            end);
        else
        end;
        local function i(Ly)
            if p6 == Ly then
                return;
            end;
            if Ly then
                dy();
                U6();
                x6 = "";
                if Z6 then
                    Z6.Text = "";
                end;
                function Sy.closeDD()
                    i(false);
                end;
            else
                if Z6 then
                    Z6:ReleaseFocus();
                end;
                Sy.closeDD = nil;
            end;
            p6 = Ly;
            By(u6, {
                Rotation = Ly and 180 or 0
            }, 0.22);
            W(q6, Ly and 0.42 or 0.6, 0.16);
            x(true);
        end;
        Ky.close = function()
            i(false);
        end;
        Cy(q6, function()
            if I6.Icons then
                dy();
                return ly(Sy, I6, Dy, iy, B6, s6);
            end;
            i(not p6);
        end);
        I6.Set = function(i, Ly, ly)
            i = I6.Value;
            if iy then
                local Dy, hy = {}, {};
                for my, my in ipairs(B6()) do
                    hy[my] = true;
                end;
                for my, Sy in next, type(Ly) == "table" and Ly or Ly ~= nil and {
                    Ly
                } or {}, nil do
                    local q6 = type(my) == "string" and Sy == true and my or P(Sy);
                    if hy[q6] or type(I6.Options) == "function" then
                        if not (table.find(Dy, q6)) then
                            Dy[# Dy + 1] = q6;
                        end;
                    end;
                end;
                I6.Value = Dy;
            else
                local Dy, hy = B6(), Ly ~= nil and P(Ly) or nil;
                I6.Value = hy and (table.find(Dy, hy) or type(I6.Options) == "function") and hy or I6.Value or I6.Def or Dy[1];
            end;
            G6(false);
            if (if ly then not ly else not Ay) and (iy and Xy(i) ~= Xy(I6.Value) or (if iy then not iy else i ~= I6.Value)) then
                Fy(ky, I6.Value);
            end;
        end;
        I6.Refresh = function(i, i)
            I6.Options = i;
            if p6 then
                U6();
                x(false);
            end;
        end;
        if iy then
            vy = {};
            for x, x in ipairs(type(Ty) == "table" and Ty or {}) do
                vy[# vy + 1] = P(x);
            end;
            I6.Value = vy;
        else
            I6.Value = Ty ~= nil and P(Ty) or B6()[1];
        end;
        G6(false);
        cy:Reg(Ky, I6, iy and "multidropdown" or "dropdown");
        return I6;
    end;
    ay.Input = function(x, i, Ly, ly, cy, Dy)
        local hy = x:Row(i, Dy);
        Dy = Vy({
            p = hy.m,
            n = "Field",
            A = B,
            P = r(0.845, 0.5),
            S = r(0.28, 0.62),
            B = l,
            T = 0.6,
            Z = 4,
            ty(0.1)
        });
        local i, Ty = Vy({
            p = Dy,
            n = "Underline",
            A = M(0.5, 1),
            P = r(0.5, 1),
            S = r(0, 0.11),
            B = y,
            Z = 6
        }), yy(Yy("TextBox", {
            p = Dy,
            n = "Input",
            A = B,
            P = F,
            S = r(0.9, 0.56),
            PH = Ly or "Type...",
            PC3 = xy,
            Z = 5
        }));
        Ly = P(cy or "");
        h(hy, 0.66, Ly);
        o(hy, 0.65, Ly ~= "");
        if Ly ~= "" then
            Dy.Size = r(0.28, 0.465);
        end;
        local Ly = {
            Value = ""
        };
        Ly.Set = function(cy, ky, iy)
            ky = P(ky or ""):match("^%s*(.-)%s*$");
            cy = ky ~= Ly.Value;
            Ly.Value = ky;
            Ty.Text = ky;
            if iy then
            elseif cy then
                Fy(ly, ky);
            end;
        end;
        by(Ty, Dy, i, function()
            Ly:Set(Ty.Text);
        end);
        hy.fd = Dy;
        x:Reg(hy, Ly, "input");
        return Ly;
    end;
    ay.Button = function(x, i, Ly, ly, cy, Dy, hy)
        local Ty, ky = x:Row(i, hy), Ly or "Click";
        local i = Dy or "Clicked!";
        local Ly, Dy, Dy = Ry({
            p = Ty.m,
            n = "Action",
            P = r(0.8846889218690012, 0.5),
            S = r(0.20062215626239777, cy and 0.51 or 0.68),
            Z = 6,
            Text = ky,
            LSize = r(0.9, 0.62),
            wrap = true
        });
        if cy then
            o(Ty, 0.62, true);
            h(Ty, 0.7393778, cy);
        end;
        local cy, hy = {
            Skip = true
        }, false;
        cy.Set = function(iy)
        end;
        cy.Press = function(iy)
            local iy = Ly:FindFirstChildOfClass("UIScale");
            By(iy, {
                Scale = 0.96
            }, 0.055);
            task.delay(0.07, function()
                if iy.Parent then
                    By(iy, {
                        Scale = 1
                    }, 0.09);
                end;
            end);
            if not (hy) then
                if i ~= "" then
                    hy = true;
                    Dy.Text = i;
                    task.delay(0.9, function()
                        Dy.Text = ky;
                        hy = false;
                    end);
                end;
            end;
            Fy(ly);
        end;
        Cy(Ly, function()
            cy:Press();
        end);
        x:Reg(Ty, cy, "button");
        return cy;
    end;
    ay.Text = function(x, i, Ly, ly)
        local cy = x:Row(i, ly);
        cy.lb.Size = r(0.94, 0.64);
        h(cy, 0.94, "");
        cy.setNote = function(h)
            local ly = h ~= "";
            cy.nt.Text, cy.nt.Visible = h, ly;
            o(cy, 0.94, ly);
            cy.fit();
        end;
        local h = {};
        h.Value = Ly or i;
        h.Skip = true;
        h.Set = function(i, o)
            o = P(o or "");
            if o == h.Value then
                if cy.lb.Text == o then
                    return;
                end;
            end;
            h.Value, cy.lb.Text = o, o;
            i = select(2, o:gsub("\10", "")) + 1;
            if i ~= (cy.lines or 1) then
                cy.lines = i;
                cy.lb.Size = r(0.94, i > 1 and 0.9 or 0.64);
                cy.fit();
            end;
        end;
        h:Set(h.Value);
        x:Reg(cy, h, "text");
        return h;
    end;
    local x = {
        Toggle = {
            3,
            5
        },
        Slider = {
            5,
            9
        },
        Dropdown = {
            4,
            7
        },
        Input = {
            3,
            5
        },
        Button = {
            3,
            6
        },
        Text = {
            nil,
            3
        }
    };
    for h in next, x, nil do
        local i = ay[h];
        ay[h] = function(o, ...)
            local Ly = i(o, ...);
            Ly.mk, Ly.args = h, table.pack(...);
            return Ly;
        end;
    end;
    ay.Label = function(h, i, o, Ly)
        local ly = h:Text(i, o or i, Ly);
        ly.Type = "label";
        return ly;
    end;
    O, qy = setmetatable, {
        __mode = "k"
    };
    local h = O({}, qy);
    local function O(i, o)
        if not (i) then
            return;
        end;
        local qy = h[i];
        if qy then
            if i.Text ~= qy.p then
                h[i] = nil;
                qy = nil;
            else
            end;
        else
        end;
        if qy then
        else
            if o == "" then
                return;
            elseif i.RichText then
                return;
            end;
            qy = {
                t = i.Text
            };
            h[i] = qy;
        end;
        local Ly, ly;
        if o ~= "" then
            Ly, ly = qy.t:lower():find(o, 1, true);
        else
        end;
        if not (Ly) then
            i.RichText, i.Text = false, qy.t;
            h[i] = nil;
            return;
        end;
        local function h(o)
            return (o:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"));
        end;
        i.RichText = true;
        i.Text = h(qy.t:sub(1, Ly - 1)) .. "<font color=\"rgb(58,255,55)\">" .. h(qy.t:sub(Ly, ly)) .. "</font>" .. h(qy.t:sub(ly + 1));
        qy.p = i.Text;
    end;
    local function h(i)
        local o = P(i.Disp or i.Name);
        if o:lower():sub(- 4) == " tab" then
            return o;
        elseif o:lower() == "tab" then
            return o;
        end;
        return o .. " Tab";
    end;
    zy.Search = function(i, o)
        local qy = i.Cur;
        if not (qy) then
            return;
        end;
        local Ly = o:match("^%s*(.-)%s*$"):lower();
        for ly, cy in ipairs(qy.Sections) do
            if not (cy.res) then
                o = Ly == "" or cy.Disp:lower():find(Ly, 1, true) ~= nil;
                ly = if cy.extra then cy.extra(Ly) == true or o else o;
                O(cy.hd, Ly);
                for Dy, hy in ipairs(cy.rows) do
                    Dy = hy.o;
                    if Dy or hy.canvas then
                        local Ty = Ly == "" or o or P(Dy and (Dy.Disp or Dy.Name) or hy.name):lower():find(Ly, 1, true) ~= nil;
                        if Ly == "" then
                            if hy.q ~= nil then
                                hy.q = nil;
                                hy.shown = nil;
                                hy.apply(false);
                            end;
                        else
                            if hy.q == nil then
                                hy.qv = hy.shown ~= false;
                            end;
                            hy.q = Ty;
                            hy.h.Visible = Ty and hy.qv;
                        end;
                        if hy.lb then
                            O(hy.lb, Ly);
                        end;
                        ly = if Ty then true else ly;
                    else
                    end;
                end;
                if Ly == "" then
                    cy.f.Visible = true;
                    if cy.pre ~= nil then
                        cy:Expand(cy.pre, false);
                        cy.pre = nil;
                    end;
                else
                    if cy.pre == nil then
                        cy.pre = cy.open;
                    end;
                    cy.f.Visible = ly;
                    if ly then
                        if not (cy.open) then
                            cy:Expand(true, false);
                        end;
                    end;
                end;
            end;
        end;
        i:Cross(qy, Ly);
        task.defer(qy.canvas);
    end;
    zy.Cross = function(i, o, qy)
        local Ly = o.res;
        if qy == "" then
            if Ly then
                Ly.f.Visible = false;
            end;
            return;
        end;
        local ly, cy = {}, 0;
        for Dy, hy in ipairs(i.Tabs) do
            if hy ~= o then
                if hy.btn.Visible then
                    Dy = cy;
                    for Ty, Ty in ipairs(hy.Sections) do
                        if Ty.res then
                        else
                            local ky, iy = {}, Ty.Disp:lower():find(qy, 1, true) ~= nil;
                            for my, vy in ipairs(Ty.rows) do
                                my = vy.o;
                                if my then
                                    if my.mk then
                                        if Dy < 30 then
                                            if iy then
                                                ky[# ky + 1] = my;
                                                Dy += 1;
                                            else
                                                if P(my.Disp or my.Name):lower():find(qy, 1, true) then
                                                    ky[# ky + 1] = my;
                                                    Dy += 1;
                                                else
                                                end;
                                            end;
                                        else
                                        end;
                                    else
                                    end;
                                else
                                end;
                            end;
                            if # ky > 0 then
                                ly[# ly + 1] = {
                                    t = hy,
                                    s = Ty,
                                    l = ky
                                };
                            end;
                        end;
                    end;
                    cy = Dy;
                else
                end;
            else
            end;
        end;
        if cy == 0 then
            if Ly then
                Ly.f.Visible = false;
            end;
            return;
        end;
        if Ly then
        else
            Ly = o:Section("__ChilliSearchResults", true, "Other Tabs");
            Ly.res = true;
            Ly.noReg = true;
            Ly.hdr = {};
            Ly.mir = {};
            Ly.f.LayoutOrder = 1000000;
            o.res = Ly;
        end;
        local cy, Dy, hy = {}, {}, 0;
        for Ty, ky in ipairs(ly) do
            qy = ky.t.Name .. "\0" .. ky.s.Name;
            local ly = Ly.hdr[qy];
            if not ly then
                o = Ly:Row("ResultGroup", nil, nil, 22);
                local iy = o.r;
                iy.BackgroundColor3 = l;
                iy.BackgroundTransparency = 0.58;
                local my = ty(0.045, n, false, 0.62);
                my.Parent = iy;
                Ty = ny({
                    p = iy,
                    n = "Label",
                    A = s,
                    P = r(0.025, 0.5),
                    S = r(0.73, 0.8),
                    TextTruncate = V.TextTruncate.AtEnd,
                    X = j,
                    Z = 5
                });
                Ty.TextColor3 = n;
                Vy({
                    p = iy,
                    n = "Line",
                    A = e,
                    P = r(0.79, 0.5),
                    S = r(0.055, 0.08),
                    B = y,
                    T = 0.75,
                    Z = 4
                });
                ny({
                    p = iy,
                    n = "OpenHint",
                    A = e,
                    P = r(0.975, 0.5),
                    S = r(0.16, 0.72),
                    x = "OPEN  >",
                    X = S,
                    Z = 5
                }).TextColor3 = n;
                local vy = ry({
                    p = iy,
                    n = "OpenTab",
                    S = g,
                    Z = 6
                });
                py(vy.MouseEnter, function()
                    W(iy, 0.38, 0.12);
                    By(my, {
                        Transparency = 0.22
                    }, 0.12);
                end);
                py(vy.MouseLeave, function()
                    W(iy, 0.58, 0.12);
                    By(my, {
                        Transparency = 0.62
                    }, 0.12);
                end);
                ly = {
                    x = o,
                    lb = Ty
                };
                Cy(vy, function()
                    if ly.go then
                        i:Goto(ly.go);
                    end;
                end);
                Ly.hdr[qy] = ly;
            else
            end;
            hy += 1;
            ly.x.h.LayoutOrder, ly.x.h.Visible, ly.go = hy, true, ky.l[1];
            ly.lb.Text = "GO TO  " .. h(ky.t) .. "  >  " .. ky.s.Disp;
            cy[qy] = true;
            local o, qy = ipairs, ky.l;
            for ly, Ty in o(qy) do
                local o = Ly.mir[Ty.Path];
                if not o then
                    local qy, iy, my = table.clone(Ty.args), x[Ty.mk], false;
                    if iy[1] then
                        qy[iy[1]] = Ty.Type == "button" and function()
                            Ty:Press();
                        end or nil;
                    end;
                    qy[iy[2]] = nil;
                    qy[1] = Ty.Disp or Ty.Name;
                    ly, ky = pcall(Ly[Ty.mk], Ly, table.unpack(qy, 1, E(qy.n, iy[2])));
                    if ly and ky then
                        o = ky;
                        o.mirrorOf = Ty;
                        o.Skip = true;
                        if Ty.Type ~= "button" and Ty.Type ~= "text" then
                            o.ls[# o.ls + 1] = function(x)
                                if not (my) then
                                    Ty:Set(Qy(x));
                                end;
                            end;
                            Ty.ls[# Ty.ls + 1] = function(x)
                                if o.row.h.Parent then
                                    my = true;
                                    o:Set(Qy(x), true);
                                    my = false;
                                end;
                            end;
                            my = true;
                            o:Set(Qy(Ty.Value), true);
                            my = false;
                        else
                            if Ty.Type == "text" then
                                Ty.ls[# Ty.ls + 1] = function(x)
                                    o:Set(x);
                                end;
                            end;
                        end;
                        Ly.mir[Ty.Path] = o;
                    else
                    end;
                else
                end;
                if o then
                    hy += 1;
                    o.row.h.LayoutOrder = hy;
                    o.row.h.Visible = true;
                    Dy[Ty.Path] = true;
                else
                end;
            end;
        end;
        for x, o in next, Ly.hdr, nil do
            if not (cy[x]) then
                o.x.h.Visible = false;
            end;
        end;
        for x, o in next, Ly.mir, nil do
            if not (Dy[x]) then
                o.row.h.Visible = false;
            end;
        end;
        Ly.f.Visible = true;
        if not (Ly.open) then
            Ly:Expand(true, false);
        end;
        Fy(i.qChips);
    end;
    zy.Goto = function(x, i)
        local o = i.Section;
        local qy = i.Section.t;
        x.nav = (x.nav or 0) + 1;
        local Ly = x.nav;
        x:Select(qy);
        if not (o.open) then
            o:Expand(true);
        end;
        task.spawn(function()
            if o.tw then
                pcall(function()
                    o.tw.Completed:Wait();
                end);
            else
                p.Heartbeat:Wait();
            end;
            p.Heartbeat:Wait();
            if Ly ~= x.nav then
                return;
            elseif x.Cur ~= qy then
                return;
            end;
            qy.canvas();
            p.Heartbeat:Wait();
            local ly, cy = qy.page, i.row.h;
            cy = if cy.Visible then cy else o.hd;
            local i = ly.CanvasPosition;
            local o = R(cy.AbsolutePosition.Y - ly.AbsolutePosition.Y + i.Y - ly.AbsoluteSize.Y * 0.28, 0, E(0, ly.AbsoluteCanvasSize.Y - ly.AbsoluteSize.Y));
            local qy = By(ly, {
                CanvasPosition = M(i.X, o)
            }, 0.46, N);
            pcall(function()
                qy.Completed:Wait();
            end);
            if Ly ~= x.nav then
                return;
            elseif cy.Parent then
                if not (cy.Visible) then
                    return;
                end;
            else
                return;
            end;
            ly = cy:FindFirstChild("ChilliSearchNavigationHighlight");
            if ly then
                ly:Destroy();
            end;
            local x = ty(0.065, n, false, 1);
            x.Name = "ChilliSearchNavigationHighlight";
            x.Parent = cy;
            By(x, {
                Transparency = 0.04
            }, 0.16);
            task.delay(0.5, function()
                if x.Parent then
                    local i, o = By(x, {
                        Transparency = 1
                    }, 0.28), function()
                        x:Destroy();
                    end;
                    i.Completed:Connect(o);
                end;
            end);
        end);
    end;
    local x, i = true;
    local o, qy = {}, 0;
    local function Ly(ly, cy)
        if ly.d then
            return;
        end;
        ly.d = true;
        local Dy = table.find(o, ly);
        if Dy then
            table.remove(o, Dy);
        end;
        if ly.t then
            pcall(task.cancel, ly.t);
        end;
        if cy then
            ly.slot:Destroy();
            return;
        end;
        By(ly.card, {
            Position = r(2.1, 0.5)
        }, 0.22, N, V.EasingDirection.In);
        task.delay(0.08, function()
            if ly.slot.Parent then
                By(ly.slot, {
                    Size = r(1, 0)
                }, 0.22, N, V.EasingDirection.In);
            end;
        end);
        task.delay(0.32, function()
            ly.slot:Destroy();
        end);
    end;
    local function ly(cy, Dy, hy)
        if x then
            if H then
                if H.gui then
                    if not (H.gui.Parent) then
                        return;
                    end;
                else
                    return;
                end;
            else
                return;
            end;
        else
            return;
        end;
        if not (i and i.Parent) then
            i = Vy({
                p = H.gui,
                n = "ChilliNotifyHolder",
                A = M(1, 1),
                P = r(0.988, 0.975),
                S = r(0.163, 0.74),
                T = 1,
                Z = 100,
                Yy("UIListLayout", {
                    n = "Layout",
                    H = V.HorizontalAlignment.Right,
                    VerticalAlignment = V.VerticalAlignment.Bottom,
                    Y = c,
                    G = L(0.015, 0)
                })
            });
        end;
        while # o >= 6 do
            Ly(o[1], true);
        end;
        qy += 1;
        hy = E(0, tonumber(hy) or 3);
        local H = Vy({
            p = i,
            n = "NotificationSlot",
            O = qy,
            S = r(1, 0),
            T = 1,
            Z = 100
        });
        local i = Vy({
            p = H,
            n = "ChilliNotify",
            A = e,
            P = r(2.1, 0.5),
            S = g,
            B = l,
            T = 0.35,
            C = true,
            Z = 101,
            ty(0.045),
            Vy({
                n = "Accent",
                S = r(0.026, 1),
                B = y,
                Z = 102,
                My(m, "RedGradient")
            })
        });
        ny({
            p = i,
            n = "Title",
            P = r(0.07, 0.14),
            S = r(0.88, 0.28),
            x = P(cy or "Notification"),
            X = j,
            Z = 103
        }, true);
        ny({
            p = i,
            n = "Body",
            P = r(0.07, 0.48),
            S = r(0.86, 0.3),
            x = P(Dy or ""),
            W = true,
            X = j,
            y = V.TextYAlignment.Top,
            t = 0.28,
            Z = 103
        });
        local qy, cy = Vy({
            p = Vy({
                p = i,
                n = "Track",
                A = M(0.5, 1),
                P = r(0.5, 1),
                S = r(1, 0.055),
                B = l,
                T = 0.45,
                V = hy > 0,
                Z = 102
            }),
            n = "Fill",
            A = s,
            P = r(0, 0.5),
            S = g,
            B = Z(215, 45, 70),
            Z = 103
        }), {
            slot = H,
            card = i
        };
        o[# o + 1] = cy;
        By(H, {
            Size = r(1, 0.115)
        }, 0.3, N);
        By(i, {
            Position = r(1, 0.5)
        }, 0.3, N);
        if hy > 0 then
            By(qy, {
                Size = r(0, 1)
            }, hy, V.EasingStyle.Linear);
            cy.t = task.delay(hy, function()
                cy.t = nil;
                Ly(cy);
            end);
        end;
    end;
    w.Notify = function(H, i, qy)
        w.q(function()
            ly(H, i, qy);
        end);
    end;
    local function H(i)
        x = i;
        if not (i) then
            for x = # o, 1, - 1 do
                Ly(o[x], true);
            end;
        end;
    end;
    zy.State = function(x, i, o)
        local qy = x.St[i];
        if qy then
            return qy;
        end;
        local qy, Ly = {
            Name = i,
            Value = o,
            Def = o,
            ls = {}
        }, x;
        qy.Set = function(o, o)
            qy.Value = o;
            Ly:Dirty();
            for Ly, Ly in ipairs(qy.ls) do
                Fy(Ly, o);
            end;
        end;
        qy.Get = function(o)
            return qy.Value;
        end;
        x.St[i] = qy;
        return qy;
    end;
    local x = "Default";
    local function i(o, qy)
        return o.dirP .. "/configs/" .. qy .. ".json";
    end;
    zy.Collect = function(o)
        local qy, Ly = {}, {};
        for ly, cy in ipairs(o.Opts) do
            ly = cy.NoSave;
            local Dy, hy = not ly;
            if ly then
                hy = Dy;
            else
                local ly = cy.Type == "text" or cy.Type == "label";
                if ly then
                    hy = ly;
                else
                    local ly = cy.Skip;
                    hy = if ly then not ly else cy.Type ~= "button";
                end;
            end;
            if hy then
                qy[cy.Tab] = qy[cy.Tab] or {};
                qy[cy.Tab][cy.Sec] = qy[cy.Tab][cy.Sec] or {};
                qy[cy.Tab][cy.Sec][cy.Name] = {
                    Type = cy.Type,
                    Value = cy.Value,
                    Unit = cy.Unit
                };
            end;
        end;
        for ly, cy in next, o.St, nil do
            Ly[ly] = {
                Value = cy.Value
            };
        end;
        return {
            Version = 2,
            Profile = o.Active,
            SavedAt = os.time(),
            States = Ly,
            Values = qy
        };
    end;
    zy.Save = function(o, qy, Ly)
        if o.ready then
        elseif Ly then
        else
            return false;
        end;
        qy = qy or o.Active;
        local ly = Xy(Ly or o:Collect());
        if not (ly) then
            return false, "encode failed";
        end;
        Py(i(o, qy), ly);
        Py(i(o, qy) .. ".bak", ly);
        return true;
    end;
    zy.Dirty = function(o)
        if o.AutoSave then
            if o.busy then
                return;
            elseif not (o.ready) then
                return;
            end;
        else
            return;
        end;
        o.saveN = (o.saveN or 0) + 1;
        local qy = o.saveN;
        task.delay(0.35, function()
            if o.saveN == qy then
                if o.AutoSave then
                    o:Save();
                end;
            end;
        end);
    end;
    local function o(qy, Ly, ly)
        for cy, Dy in next, qy, nil do
            cy = type(Dy) == "table" and Dy[Ly];
            if type(cy) == "table" then
                if cy[ly] ~= nil then
                    return cy[ly];
                end;
            end;
        end;
    end;
    zy.Apply = function(qy, Ly)
        if type(Ly) ~= "table" then
            return false;
        end;
        qy.busy = true;
        local ly = type(Ly.Values) == "table" and Ly.Values or {};
        if qy.pre then
            Fy(qy.pre, ly);
        end;
        for cy, Dy in ipairs(qy.Opts) do
            if not (Dy.Skip) then
                if Dy.Type ~= "button" then
                    if Dy.Type ~= "text" then
                        cy = ly[Dy.Tab] and ly[Dy.Tab][Dy.Sec] and ly[Dy.Tab][Dy.Sec][Dy.Name] or o(ly, Dy.Sec, Dy.Name);
                        local o = if type(cy) == "table" then cy.Value else nil;
                        o = if o == nil then Qy(Dy.Def) else o;
                        if o ~= nil then
                            pcall(Dy.Set, Dy, o);
                        end;
                    end;
                end;
            end;
        end;
        for o, cy in next, type(Ly.States) == "table" and Ly.States or {}, nil do
            ly = qy.St[o];
            if ly and type(cy) == "table" and cy.Value ~= nil then
                ly.Value = cy.Value;
                for Ly, Ly in ipairs(ly.ls) do
                    Fy(Ly, cy.Value);
                end;
            elseif type(cy) == "table" then
                qy:State(o, cy.Value);
            end;
        end;
        qy.busy = false;
        return true;
    end;
    zy.Find = function(o, qy)
        for Ly, Ly in ipairs(o:List()) do
            if Ly:lower() == P(qy):lower() then
                return Ly;
            end;
        end;
    end;
    zy.Load = function(o, qy)
        local Ly = o:Find(qy);
        if not (Ly) then
            return false, "Config does not exist: " .. P(qy);
        end;
        local function ly(cy)
            return type(cy) == "table" and (type(cy.Values) == "table" or type(cy.States) == "table");
        end;
        qy = Oy(fy(i(o, Ly)));
        if ly(qy) then
        else
            qy = Oy(fy(i(o, Ly) .. ".bak"));
            if ly(qy) then
                Py(i(o, Ly), Xy(qy) or "");
            end;
        end;
        if not (ly(qy)) then
            return false, "Config file is empty or invalid.";
        end;
        o.Active = Ly;
        o:Apply(qy);
        if o.AutoSave then
            if o.ready then
                o:Save();
            end;
        end;
        Fy(o.cfgNotes);
        return true;
    end;
    zy.List = function(o)
        local qy, Ly, ly, cy = {
            [x:lower()] = x
        }, {}, pcall(listfiles, o.dirP .. "/configs");
        for o, Dy in ipairs(ly and cy or {}) do
            o = P(Dy):gsub("\\", "/"):match("([^/]+)%.json$");
            if o then
                if o ~= "" then
                    qy[o:lower()] = o;
                end;
            end;
        end;
        for o, ly in next, qy, nil do
            if o ~= x:lower() then
                Ly[# Ly + 1] = ly;
            end;
        end;
        table.sort(Ly, function(o, qy)
            return o:lower() < qy:lower();
        end);
        table.insert(Ly, 1, x);
        return Ly;
    end;
    zy.Mgr = function(o, qy)
        local Ly = o.dirP .. "/config_state.json";
        if qy then
            Py(Ly, Xy({
                Version = 2,
                AutoLoad = o.AutoLoad,
                AutoSave = o.AutoSave,
                StartupConfig = o.Startup
            }) or "{}");
            return;
        end;
        local ly, cy = fy("ChilliLibrary/config_state.json"), fy(Ly);
        if (if cy then not cy else ly) and ly ~= "" then
            local cy, Dy = pcall(listfiles, "ChilliLibrary/configs");
            for hy, Ty in ipairs(cy and Dy or {}) do
                hy = P(Ty):gsub("\\", "/"):match("([^/]+)$");
                qy = hy and hy:sub(- 5) == ".json" and fy(Ty);
                if qy then
                    Py(o.dirP .. "/configs/" .. hy, qy);
                end;
            end;
            Py(Ly, ly);
        end;
        qy = Oy(fy(Ly)) or {};
        o.AutoLoad, o.AutoSave, o.Startup = qy.AutoLoad ~= false, qy.AutoSave ~= false, P(qy.StartupConfig or x);
        o.Active = o.Startup;
    end;
    zy.Default = function(x)
        x.busy = true;
        for o, o in ipairs(x.Opts) do
            if not (o.Skip) then
                if o.Def ~= nil then
                    if o.Tab ~= "Config" then
                        pcall(o.Set, o, Qy(o.Def));
                    end;
                end;
            end;
        end;
        for o, o in next, x.St, nil do
            if o.Def ~= nil then
                o:Set(Qy(o.Def));
            end;
        end;
        x.busy = false;
        x:Dirty();
    end;
    zy.Float = function(x)
        local o = x;
        local qy = Ny({
            DisplayOrder = 59
        });
        o.fgui = qy;
        local Ly = Vy({
            p = qy,
            A = s,
            P = Y(0, 16, 0.3, 0),
            S = t(56, 56),
            T = 1
        });
        local ly = Yy("UIScale", {
            p = Ly
        });
        x = Yy("ImageButton", {
            p = Ly,
            A = B,
            P = F,
            S = g,
            T = 1,
            Image = U[1]("logo"),
            ScaleType = V.ScaleType.Fit,
            Yy("UICorner", {
                CornerRadius = L(0.28, 0)
            })
        });
        local Qy = Yy("UIScale", {
            p = x
        });
        local function Py()
            ly.Scale = R(J().X * 0.035 / 56, 0.7, 1.4);
        end;
        Py();
        if workspace.CurrentCamera then
            Jy(workspace.CurrentCamera, "ViewportSize", Py);
        end;
        local ly, Py, cy, Dy, hy;
        local function Ty(ky, iy)
            if ly == "mouse" then
                return ky.UserInputType == (iy and uy or wy);
            end;
            iy = ly;
            return ky == iy;
        end;
        local function wy()
            By(Qy, {
                Scale = 1
            }, 0.14, V.EasingStyle.Back);
        end;
        py(x.InputBegan, function(uy)
            if sy(uy) then
                if uy.UserInputState ~= Uy then
                    return;
                elseif ly then
                    return;
                end;
            else
                return;
            end;
            local Uy, sy, ky = uy.UserInputType == Wy and uy or "mouse", ey(uy), Ly.Position;
            ly, Py, cy, Dy, hy = Uy, sy, ky, false, false;
            By(Qy, {
                Scale = 0.9
            }, 0.08);
        end);
        py(I.InputChanged, function(Uy)
            if ly then
                if not (Ty(Uy, true)) then
                    return;
                end;
            else
                return;
            end;
            local uy = ey(Uy) - Py;
            if not (Dy) then
                if uy.Magnitude < 8 then
                    return;
                end;
                Dy, hy = true, true;
                wy();
            end;
            local Uy, Wy = qy.AbsoluteSize, Ly.AbsoluteSize;
            local sy, Qy = cy.X.Offset + cy.X.Scale * Uy.X + uy.X, cy.Y.Offset + cy.Y.Scale * Uy.Y + uy.Y;
            Ly.Position = t(R(sy, 0, E(0, Uy.X - Wy.X)), R(Qy, Wy.Y * 0.5, E(Wy.Y * 0.5, Uy.Y - Wy.Y * 0.5)));
        end);
        py(I.InputEnded, function(Uy)
            if ly then
                if Ty(Uy, false) then
                    ly, Dy = nil, false;
                    wy();
                end;
            end;
        end);
        py(x.Activated, function()
            if hy then
                hy = false;
                return;
            end;
            o:Show(not o.open);
        end);
        qy.Parent = o.par;
    end;
    local x, o = {
        Zero = "0",
        One = "1",
        Two = "2",
        Three = "3",
        Four = "4",
        Five = "5",
        Six = "6",
        Seven = "7",
        Eight = "8",
        Nine = "9",
        LeftControl = "LCtrl",
        RightControl = "RCtrl",
        LeftShift = "LShift",
        RightShift = "RShift",
        LeftAlt = "LAlt",
        RightAlt = "RAlt",
        Return = "Enter",
        Space = "Space",
        Backspace = "Back"
    }, {
        "Zero",
        "One",
        "Two",
        "Three",
        "Four",
        "Five",
        "Six",
        "Seven",
        "Eight",
        "Nine"
    };
    for qy, Uy in ipairs(o) do
        x["Keypad" .. Uy] = "Num" .. qy - 1;
    end;
    local function o(qy)
        return qy and (x[qy] or P(qy)) or nil;
    end;
    local x, qy = {
        toggle = true,
        button = true,
        slider = true,
        input = true
    }, {
        toggle = true,
        button = true
    };
    local function Uy(wy)
        return x[wy.Type] and wy.Quick ~= false and not wy.mirrorOf;
    end;
    local function x(wy)
        return type(wy) == "table" and table.clone(wy) or {};
    end;
    zy.Quick = function(wy)
        local uy = wy;
        local Wy = uy.QuickDefaults;
        local Ly = uy:State("Quick Pinned Features", x(Wy.pins));
        local ly = uy:State("Quick Pin Groups", x(Wy.groups));
        local sy = uy:State("Quick Keybinds", x(Wy.keys));
        local Qy = uy:State("Quick Panel Position", {});
        local Py = uy:State("Quick Panel Collapsed", {});
        local cy = uy:State("Quick Open Key", "LeftControl");
        uy:State("Quick LeftCenter Hidden", Wy.hud == true);
        local function Dy()
            return type(sy.Value) == "table" and sy.Value or {};
        end;
        local function hy()
            return type(Ly.Value) == "table" and Ly.Value or {};
        end;
        local function Ty(ky)
            return R(C(tonumber(type(ly.Value) == "table" and ly.Value[ky]) or 1), 1, 5);
        end;
        local function ky(iy)
            return table.find(hy(), iy) ~= nil;
        end;
        local iy = Ny({
            p = uy.par,
            DisplayOrder = 5,
            Enabled = false
        });
        uy.qgui = iy;
        local my, vy = (a and 150 or 120) / 100, {
            true,
            true,
            true,
            true,
            true
        };
        local function Ay(Sy)
            local Ny = 0.078 * my * 0.97;
            return R(Sy, 0, E(0, 0.998 - Ny));
        end;
        local function Sy(Ny)
            local Ky, q6 = (a and {
                0.023,
                0.023,
                0.42
            } or {
                0.023,
                0.303,
                0.7
            })[Ny], 0.078 * my;
            if Ny == 2 then
                if a then
                    return 1 - q6 * 0.97 + q6 * 0.03 - q6 * 0.1 - q6 * 0.97, Ky;
                end;
            end;
            if Ny <= 3 then
                return 1, Ky;
            end;
            if Ny == 4 then
                return 0.11, 0.5;
            end;
            if a then
                return 0.11 + q6 * 0.97 + q6 * 0.1 - q6 * 0.03, 0.5;
            end;
            return 0.11, 0.74;
        end;
        local function Ny(Ky)
            local q6, U6 = Sy(Ky);
            local Sy = type(Qy.Value) == "table" and Qy.Value[P(Ky)];
            if type(Sy) == "table" then
                q6, U6 = tonumber(Sy.X or Sy[1]) or q6, tonumber(Sy.Y or Sy[2]) or U6;
            else
            end;
            return Ay(q6), R(U6, 0, 0.98);
        end;
        local Sy, Ky = {}, {};
        local function q6(U6)
            return type(Py.Value) == "table" and Py.Value[P(U6)] == true;
        end;
        local function U6()
            for w6, u6 in ipairs(Ky) do
                u6.col = q6(w6);
            end;
        end;
        for w6 = 1, 5, 1 do
            local u6 = Vy({
                p = iy,
                n = "QuickBar" .. w6,
                T = 1,
                S = r(0.078, 0.032),
                V = false,
                Z = 2
            });
            local W6 = ry({
                p = u6,
                n = "Handle",
                a = true,
                A = G,
                P = _,
                S = r(0.94, 1),
                B = l,
                T = 0.35,
                Z = 3,
                ty(0.06),
                Vy({
                    n = "HeaderAccent",
                    A = M(0.5, 1),
                    P = r(0.5, 1),
                    S = r(1, 0.07),
                    B = y,
                    T = 0.08,
                    Z = 4
                })
            });
            ny({
                p = W6,
                n = "Title",
                A = s,
                P = r(0.07, 0.5),
                S = r(0.62, 0.55),
                x = "Quick Bar " .. w6,
                X = j,
                Z = 4
            }, true);
            local I6 = Vy({
                p = u6,
                n = "Body",
                A = G,
                P = r(0.5, 1),
                S = r(1.32, 0),
                T = 1,
                C = true,
                Z = 2,
                Yy("UIPadding", {
                    n = "BodyPadding",
                    PaddingLeft = L(0.03, 0),
                    PaddingRight = L(0.03, 0)
                })
            });
            local p6, J6 = Yy("UIListLayout", {
                p = I6,
                n = "BodyLayout",
                H = A,
                Y = c
            }), ry({
                p = W6,
                n = "Collapse",
                a = true,
                A = e,
                P = r(0.955, 0.5),
                S = r(0.17, 0.6),
                Z = 4
            });
            local A = gy(J6, y, F, r(0.85, 0.85), 4);
            local x6 = {
                pn = u6,
                hd = W6,
                body = I6,
                bl = p6,
                car = A,
                items = {},
                cons = {},
                frac = 0
            };
            x6.col = q6(w6);
            local function q6()
                x6.col = not x6.col;
                local p6 = x(Py.Value);
                p6[P(w6)] = x6.col;
                Py:Set(p6);
                if x6.tw then
                    x6.tw:Cancel();
                end;
                x6.tw = By(I6, {
                    Size = r(1.32, x6.col and 0 or x6.frac)
                }, 0.26, N);
                By(A, {
                    Rotation = x6.col and 180 or 0
                }, 0.26, N);
            end;
            Cy(J6, q6);
            local A, I6, p6;
            Gy({
                W6
            }, function(V6)
                local Z6 = ey(V6);
                if Hy(W6, Z6) then
                    if Hy(J6, Z6) then
                        return false;
                    end;
                else
                    return false;
                end;
                V6 = nil;
                V6, A = M(u6.Position.X.Scale, u6.Position.Y.Scale), Z6;
                I6, p6 = V6, false;
            end, function(Hy)
                local W6 = iy.AbsoluteSize;
                if W6.X <= 0 then
                    return;
                end;
                local J6 = ey(Hy) - A;
                if not (p6) then
                    if J6.Magnitude < 6 then
                        return;
                    end;
                end;
                p6 = true;
                u6.Position = r(Ay(I6.X + J6.X / W6.X), R(I6.Y + J6.Y / W6.Y, 0, 0.98));
            end, function()
                if p6 then
                    local A = x(Qy.Value);
                    for ey, Hy in next, A, nil do
                        if type(Hy) ~= "table" then
                            A[ey] = nil;
                        end;
                    end;
                    A[P(w6)] = {
                        X = u6.Position.X.Scale,
                        Y = u6.Position.Y.Scale
                    };
                    Qy:Set(A);
                else
                    q6();
                end;
            end);
            Ky[w6] = x6;
        end;
        local function A(ey, Hy, Ay, q6)
            local w6 = Yy(q6 and "TextButton" or "Frame", {
                p = ey.body,
                n = "Item" .. Hy,
                a = q6 == true,
                O = Hy,
                S = r(0.7121, Ay),
                B = l,
                T = 0.4,
                Z = 3,
                ty(0.05)
            });
            ey.items[# ey.items + 1] = w6;
            return w6;
        end;
        local function ey(Hy, Ay)
            if Ay then
                ny({
                    p = Hy,
                    n = "BarKeyChip",
                    A = s,
                    P = r(0.025, 0.485),
                    S = r(0.153, 0.612),
                    x = "[" .. Ay .. "]",
                    X = j,
                    Z = 6
                }).TextColor3 = Z(178, 188, 205);
            end;
        end;
        local Hy, Ay = setmetatable, {
            __mode = "k"
        };
        local q6 = Hy({}, Ay);
        local function w6(u6, W6, I6)
            q6[W6] = q6[W6] or {};
            q6[W6][I6] = true;
            u6.cons[# u6.cons + 1] = {
                Disconnect = function()
                    if q6[W6] then
                        q6[W6][I6] = nil;
                    end;
                end
            };
        end;
        local function u6(W6, I6, p6, J6, x6)
            local V6 = I6.Type;
            if V6 == "toggle" then
                local Z6 = A(W6, J6, x6, true);
                ny({
                    p = Z6,
                    n = "Label",
                    A = s,
                    P = r(p6 and 0.19 or 0.03, 0.5),
                    S = r(p6 and 0.52 or 0.68, 0.72),
                    x = I6.Disp or I6.Name,
                    Z = 4
                });
                ey(Z6, p6);
                local Y6, Y6 = Ey(Z6, 1, 0.955, 0.23, 0.56, 6);
                Y6(I6.Value == true, false);
                w6(W6, I6, function()
                    Y6(I6.Value == true);
                end);
                Cy(Z6, function()
                    I6:Set(not I6.Value);
                end);
                Sy[I6.Path] = Z6;
            elseif V6 == "button" then
                local Z6, Y6, Y6 = Ry({
                    p = W6.body,
                    n = "Item" .. J6,
                    O = J6,
                    S = r(0.7121, x6),
                    Z = 3,
                    Text = I6.Disp or I6.Name
                });
                Y6.Position, Y6.Size = r(p6 and 0.58 or 0.5, 0.5), r(p6 and 0.78 or 0.94, 0.68);
                ey(Z6, p6);
                W6.items[# W6.items + 1] = Z6;
                Cy(Z6, function()
                    I6:Press();
                end);
                Sy[I6.Path] = Z6;
            elseif V6 == "slider" then
                local ey = A(W6, J6, x6);
                ny({
                    p = ey,
                    n = "Label",
                    A = s,
                    P = r(0.035, 0.255),
                    S = r(0.67, 0.34),
                    x = I6.Disp or I6.Name,
                    X = j,
                    y = V.TextYAlignment.Center,
                    Z = 4
                });
                local Ry = I6.row.vb:Clone();
                local p6 = I6.row.tr:Clone();
                Ry.AnchorPoint, Ry.Position, Ry.Size = B, r(0.84, 0.255), r(0.25, 0.34);
                Ry.ZIndex = 5;
                Ry.Parent = ey;
                p6.Position, p6.Size = r(0.5, 0.735), r(0.92, 0.24);
                p6.ZIndex = 4;
                p6.Parent = ey;
                local ey = p6.Bar;
                local Z6 = p6.Hold;
                local function Y6()
                    Z6.Size = t(E(1, p6.AbsoluteSize.Y * 1.38), E(1, p6.AbsoluteSize.Y * 1.38));
                end;
                Y6();
                W6.cons[# W6.cons + 1] = Jy(p6, "AbsoluteSize", Y6);
                local Y6, r6 = I6:Places();
                local function t6()
                    local M6 = R(I6.Max > I6.Min and R((I6.Value - I6.Min) / (I6.Max - I6.Min), 0, 1) or 0, 0.0575, 0.9425);
                    ey.Size, Z6.Position = r(M6, 1), r(M6, 0.5);
                    if not (Ry:IsFocused()) then
                        Ry.RichText, Ry.Text = false, Y6 and string.format("%." .. r6 .. "f", I6.Value) or P(math.round(I6.Value));
                    end;
                end;
                t6();
                w6(W6, I6, t6);
                py(Ry.FocusLost, function()
                    local Y6 = tonumber(Ry.Text);
                    if Y6 then
                        I6:Set(Y6);
                    end;
                    t6();
                end);
                local function Ry(Y6)
                    I6:Set(I6.Min + (I6.Max - I6.Min) * R((Y6.Position.X - p6.AbsolutePosition.X) / E(p6.AbsoluteSize.X, 1), 0, 1));
                    t6();
                end;
                local Y6, Y6, r6 = Gy({
                    p6,
                    ey,
                    Z6
                }, Ry, Ry);
                W6.cons[# W6.cons + 1] = Y6;
                W6.cons[# W6.cons + 1] = r6;
            elseif V6 == "input" then
                local ey = A(W6, J6, x6);
                ny({
                    p = ey,
                    n = "Label",
                    A = s,
                    P = r(0.035, 0.5),
                    S = r(0.43, 0.7),
                    x = I6.Disp or I6.Name,
                    X = j,
                    Z = 4
                });
                local A = I6.row.fd:Clone();
                A.AnchorPoint, A.Position, A.Size = B, r(0.72, 0.5), r(0.48, 0.62);
                A.ZIndex = 4;
                A.Parent = ey;
                local Gy = A.Input;
                ey = A.Underline;
                Gy.Text = P(I6.Value or "");
                by(Gy, A, ey, function()
                    I6:Set(Gy.Text);
                    Gy.Text = P(I6.Value or "");
                end);
                w6(W6, I6, function()
                    if not (Gy:IsFocused()) then
                        Gy.Text = P(I6.Value or "");
                    end;
                end);
            end;
        end;
        local function A()
            table.clear(Sy);
            local ey, Gy = Dy(), {};
            for Ry = 1, 5, 1 do
                Gy[Ry] = {};
            end;
            for Ry, by in ipairs(hy()) do
                Ry = uy.ByPath[by];
                if Ry then
                    if Uy(Ry) then
                        local hy, w6, W6 = table.insert, Gy[Ty(by)], {
                            o = Ry
                        };
                        W6.k = I.KeyboardEnabled and o(ey[by]) or nil;
                        hy(w6, W6);
                    end;
                end;
            end;
            for Ry, by in ipairs(Ky) do
                for hy, hy in ipairs(by.cons) do
                    hy:Disconnect();
                end;
                for hy, hy in ipairs(by.items) do
                    hy:Destroy();
                end;
                table.clear(by.cons);
                table.clear(by.items);
                local hy, w6 = Gy[Ry], vy[Ry];
                if if w6 then # hy == 0 else not w6 then
                    by.pn.Visible = false;
                else
                    local Gy, w6, W6 = 0.032 * my, 0.022 * my, 0.005 * my;
                    ey = (# hy - 1) * W6 + # hy * Gy;
                    local I6 = w6 + W6 + ey;
                    by.frac = ey / I6;
                    if by.tw then
                        by.tw:Cancel();
                        by.tw = nil;
                    end;
                    by.pn.Size = r(0.078 * my, I6);
                    by.hd.Size = r(0.94, w6 / I6);
                    by.body.Position, by.body.Size = r(0.5, (w6 + W6) / I6), r(1.32, by.col and 0 or by.frac);
                    by.bl.Padding = L(W6 / ey, 0);
                    by.car.Rotation = by.col and 180 or 0;
                    for w6, W6 in ipairs(hy) do
                        u6(by, W6.o, W6.k, w6, Gy / ey);
                    end;
                    by.pn.Position = r(Ny(Ry));
                    by.pn.Visible = true;
                end;
            end;
        end;
        uy.qRefresh = function(ey)
            local Gy = q6[ey];
            if Gy then
                for ey in next, Gy, nil do
                    Fy(ey);
                end;
            end;
        end;
        local function ey(Gy)
            local Ry = Sy[Gy];
            local Gy = Ry and (Ry:FindFirstChildOfClass("UIScale") or Yy("UIScale", {
                p = Ry
            }));
            if not Gy then
                return;
            end;
            By(Gy, {
                Scale = 0.94
            }, 0.055);
            task.delay(0.07, function()
                if Gy.Parent then
                    By(Gy, {
                        Scale = 1
                    }, 0.09);
                end;
            end);
        end;
        Ay, wy = uy:Tab("Quick", "Right", "Quick & Keys"), uy:Tab("Settings", "Right");
        uy.setTab = wy;
        Hy = wy:Section("Interface", true);
        uy.sizeOpt = Hy:Slider("UI Size", 60, 160, 100, function(Gy)
            uy:Scale(Gy / 100);
        end, "%", 1, "Scales the main window; the corner grip does the same by hand");
        uy.sizeOpt.Quick = false;
        local Gy, Ry = Ay:Section("Pin Pad", true, "Quick Access"), Ay:Section("Pin & Key List", true, "Quick Bar & Keybinds");
        local function by()
            Ly:Set(x(Wy.pins));
            ly:Set(x(Wy.groups));
            Qy:Set({});
        end;
        wy = Ry:Button("Reset Pins", "Reset", by, "Restore default items, bars and positions", "Done!");
        wy:Title("Reset Quick Access");
        wy.Quick = false;
        Ry:Button("Reset Keybinds", "Reset", function()
            sy:Set(x(Wy.keys));
        end, "Restore the defaults set in code", "Done!").Quick = false;
        local Wy = Gy:Toggle("Enable Keybinds", true, nil, "Turn off to disable every feature hotkey");
        wy = Gy:Toggle("Show Pin Pads", true, function(by)
            iy.Enabled = by;
        end, "Floating quick bars; drag a header to move one");
        wy:Title("Show Quick Bars");
        local by, hy = Gy:Dropdown("Visible Quick Bars", {
            "Quick Bar 1",
            "Quick Bar 2",
            "Quick Bar 3",
            "Quick Bar 4",
            "Quick Bar 5"
        }, {
            "Quick Bar 1",
            "Quick Bar 2",
            "Quick Bar 3",
            "Quick Bar 4",
            "Quick Bar 5"
        }, function(Sy)
            vy = {};
            for q6, w6 in ipairs(Sy) do
                q6 = tonumber(P(w6):match("(%d+)$"));
                if q6 then
                    vy[q6] = true;
                end;
            end;
            A();
        end, true, nil, wy), Gy:Slider("Pad Size", 60, 200, a and 150 or 120, function(a)
            my = a / 100;
            A();
        end, "%", 1);
        hy:Title("Quick Bar Size");
        Gy = {
            Wy,
            wy,
            by,
            hy
        };
        for a, a in ipairs(Gy) do
            a.Quick = false;
        end;
        iy.Enabled = wy.Value;
        local a = uy:State("Notifications", true);
        local wy = uy:State("Open On Launch", true);
        local Gy = Hy:Toggle("Notifications", true, function(by)
            a:Set(by);
        end, "Show notification cards; turning this off hides every notify");
        local by = Hy:Toggle("Open On Launch", true, function(hy)
            wy:Set(hy);
        end, "Open the UI automatically when the script starts");
        Gy.Skip = true;
        by.Skip = true;
        Gy.Quick = false;
        by.Quick = false;
        a.ls[# a.ls + 1] = function(a)
            Gy:Set(a ~= false, true);
            H(a ~= false);
        end;
        wy.ls[# wy.ls + 1] = function(H)
            by:Set(H ~= false, true);
        end;
        local H;
        H = Hy:Button("UI Toggle Key", "Rebind", function()
            uy.cap = "__OPEN__";
            H:Note("Press any key...");
        end, "Current: " .. P(o(cy.Value)), "");
        H.Quick = false;
        local function a()
            H:Note("Current: " .. P(o(cy.Value)));
        end;
        cy.ls[# cy.ls + 1] = a;
        if not (I.KeyboardEnabled) then
            Wy:Visible(false);
            H:Visible(false);
        end;
        local H, wy = {}, false;
        local function Gy(Hy)
            local by = ry({
                p = Hy,
                n = "QuickAccessToggle",
                A = e,
                P = r(0.985, 0.5),
                S = r(0.115, 0.74),
                Z = 6
            });
            local Hy, Hy = Ey(by, 0.5, 0.5, 0.95, 0.78, 6);
            return by, Hy;
        end;
        local Hy;
        local function Ey()
            for by, by in ipairs(H) do
                if by.pt then
                    by.pt();
                end;
            end;
        end;
        local function by(hy, iy)
            local my = hy.Path;
            local vy, Sy = I.KeyboardEnabled and qy[hy.Type], Ry:Row("QuickRow", nil);
            Sy.lb.Text = hy.Disp or hy.Name;
            Sy.lb.Size = r(vy and 0.47 or 0.63, 0.64);
            local q6 = Sy.m;
            local w6 = ry({
                p = q6,
                n = "BarPicker",
                A = e,
                P = r(0.858, 0.5),
                S = r(0.062, 0.55),
                B = l,
                T = 0.5,
                Z = 6,
                ty(0.1)
            });
            yy(w6);
            _y(w6, 1.04, 0.96);
            local u6 = gy(w6, y, r(0.99, 0.01), r(0.44, 0.44), 8, 0.22);
            u6.AnchorPoint = M(1, 0);
            local gy, W6;
            if vy then
                gy = ry({
                    p = q6,
                    n = "KeyChip",
                    A = e,
                    P = r(0.775, 0.5),
                    S = r(0.125, 0.5),
                    B = l,
                    T = 0.35,
                    Z = 6,
                    ty(0.1)
                });
                yy(gy);
                _y(gy, 1.04, 0.96);
                W6 = gy;
            else
                W6 = gy;
            end;
            local gy, I6 = Gy(q6);
            local Gy, p6 = Vy({
                p = Sy.r,
                n = "BarMenu",
                A = e,
                P = r(0.985, 0.755),
                S = r(0.4, 0),
                T = 1,
                V = false,
                Z = 5,
                Yy("UIListLayout", {
                    n = "MenuLayout",
                    FillDirection = V.FillDirection.Horizontal,
                    H = V.HorizontalAlignment.Right,
                    VerticalAlignment = V.VerticalAlignment.Center,
                    Y = c,
                    G = L(0.024, 0)
                })
            }), {};
            for c = 1, 5, 1 do
                vy = ry({
                    p = Gy,
                    n = "Bar" .. c,
                    O = c,
                    S = r(0.176, 1),
                    x = P(c),
                    B = l,
                    T = 0.4,
                    Z = 6,
                    ty(0.09)
                });
                yy(vy);
                _y(vy, 1.06, 0.94);
                p6[c] = vy;
            end;
            local function c()
                local vy = ky(my);
                I6(vy, false);
                w6.Text, w6.TextTransparency = P(Ty(my)), vy and 0 or 0.5;
                for ky, vy in ipairs(p6) do
                    vy.BackgroundTransparency, vy.TextTransparency = ky == Ty(my) and 0.15 or 0.4, ky == Ty(my) and 0 or 0.2;
                end;
                if W6 then
                    W6.Text = uy.cap == my and "?" or o(Dy()[my]) or "-";
                end;
            end;
            local Ty, ky, vy = Yy("NumberValue", {
                p = Sy.r,
                n = "BarMenuAlpha"
            }), false;
            local function I6(J6)
                local x6 = 10 + - 3.8 * J6;
                local V6 = 10 / x6;
                Sy.ratio = x6;
                q6.Size, q6.Position = r(1, 0.85 / V6), r(0.5, 0.5 / V6);
                x6 = 0.925 / V6;
                V6 = E(0, 1 - x6);
                Gy.Size, Gy.Position, Gy.Visible = r(0.4, V6 * 0.66), r(0.985, x6 + V6 * 0.5), J6 > 0.01;
                u6.Rotation = 180 * J6;
                Sy.fit();
            end;
            py(Ty.Changed, I6);
            local function Gy(q6)
                if ky == q6 then
                    return;
                end;
                ky = q6;
                if q6 then
                    dy();
                    if Hy then
                        Hy();
                    end;
                    function Hy()
                        Gy(false);
                    end;
                    uy.closeDD = Hy;
                else
                    if uy.closeDD == Hy then
                        uy.closeDD = nil;
                    end;
                    Hy = nil;
                end;
                if vy then
                    vy:Cancel();
                end;
                vy = By(Ty, {
                    Value = q6 and 1 or 0
                }, 0.26, N);
            end;
            for N, By in ipairs(p6) do
                Cy(By, function()
                    local By = x(ly.Value);
                    By[my] = N;
                    ly:Set(By);
                    Gy(false);
                    c();
                end);
            end;
            Cy(w6, function()
                Gy(not ky);
            end);
            Cy(gy, function()
                local N = x(Ly.Value);
                local By = table.find(N, my);
                if By then
                    table.remove(N, By);
                else
                    N[# N + 1] = my;
                end;
                Ly:Set(N);
                c();
            end);
            if W6 then
                Cy(W6, function()
                    uy.cap = my;
                    Ey();
                end);
            end;
            Sy.pt, Sy.s = c, ((hy.Disp or hy.Name) .. " " .. iy):lower();
            c();
            return Sy;
        end;
        local function c(N)
            local By = Ry:Row("QuickGroup", nil, nil, 22);
            local Gy = ny({
                p = By.r,
                n = "Label",
                A = s,
                P = r(0.025, 0.5),
                S = r(0.6, 0.8),
                x = N,
                X = j,
                Z = 5
            });
            Gy.TextColor3 = n;
            Vy({
                p = By.r,
                n = "Line",
                A = e,
                P = r(0.985, 0.5),
                S = r(0.34, 0.08),
                B = y,
                T = 0.75,
                Z = 4
            });
            By.lb2 = Gy;
            By.hdr = true;
            return By;
        end;
        local function N()
            if wy then
                return;
            end;
            wy = true;
            local wy, By;
            for Gy, gy in ipairs(uy.Tabs) do
                for Hy, hy in ipairs(gy.Sections) do
                    for gy, Ty in ipairs(hy.rows) do
                        gy = Ty.o;
                        if gy then
                            if hy.noReg then
                            else
                                if Uy(gy) then
                                    Ty, Gy = h(gy.Section.t) .. "  >  " .. gy.Section.Disp;
                                    if Ty ~= wy then
                                        Gy = c(Ty);
                                        H[# H + 1] = Gy;
                                        wy = Ty;
                                    else
                                        Gy = By;
                                    end;
                                    Hy = by(gy, Ty);
                                    Hy.hx = Gy;
                                    H[# H + 1] = Hy;
                                    By = Gy;
                                else
                                end;
                            end;
                        else
                        end;
                    end;
                end;
            end;
        end;
        Ay.onOpen = N;
        Ry.extra = function(c)
            local h, N = {}, false;
            for Uy, wy in ipairs(H) do
                if wy.hdr then
                else
                    Uy = c == "" or wy.s:find(c, 1, true) ~= nil;
                    wy.h.Visible = Uy;
                    O(wy.lb, c);
                    if Uy then
                        h[wy.hx] = true;
                        N = true;
                    else
                    end;
                end;
            end;
            for Uy, Uy in ipairs(H) do
                if Uy.hdr then
                    Uy.h.Visible = c == "" or h[Uy] == true;
                    O(Uy.lb2, c);
                end;
            end;
            return N;
        end;
        local function H()
            local c = Dy();
            for O, h in ipairs(uy.Opts) do
                local N = h.mirrorOf or h;
                O = h.row;
                if qy[N.Type] and O and O.m and h.Quick ~= false and N.Quick ~= false then
                    local h, Uy = I.KeyboardEnabled and o(c[N.Path]) or nil, O.m:FindFirstChild("OptionKeyChip");
                    if h then
                        local c, o = N.Type == "button" and 0.772 or 0.822, O.nt and O.nt.Visible;
                        if not Uy then
                            Uy = ry({
                                p = O.m,
                                n = "OptionKeyChip",
                                a = true,
                                A = e,
                                B = l,
                                T = 0.35,
                                Z = 7,
                                ty(0.1)
                            });
                            yy(Uy);
                            _y(Uy, 1.06, 0.94);
                            Cy(Uy, function()
                                uy.cap = N.Path;
                                Uy.Text = "?";
                            end);
                        else
                        end;
                        Uy.Position, Uy.Size = r(c, 0.5), r(0.082, o and 0.315 or 0.42);
                        Uy.Text = h;
                        o = c - 0.082 - 0.015;
                        O.lbS = O.lbS or O.lb.Size;
                        O.lb.Size = Y(Q(O.lbS.X.Scale, E(0.12, o - O.lb.Position.X.Scale)), 0, O.lbS.Y.Scale, 0);
                        if O.nt then
                            O.ntS = O.ntS or O.nt.Size;
                            O.nt.Size = Y(Q(O.ntS.X.Scale, E(0.12, o - O.nt.Position.X.Scale)), 0, O.ntS.Y.Scale, 0);
                        end;
                    else
                        if Uy then
                            Uy:Destroy();
                        end;
                        if O.lbS then
                            O.lb.Size = O.lbS;
                            O.lbS = nil;
                        end;
                        if O.ntS then
                            if O.nt then
                                O.nt.Size = O.ntS;
                                O.ntS = nil;
                            end;
                        end;
                    end;
                end;
            end;
        end;
        uy.qChips = H;
        py(I.InputBegan, function(e, c)
            if e.UserInputType ~= V.UserInputType.Keyboard then
                return;
            elseif I:GetFocusedTextBox() then
                return;
            end;
            if uy.cap then
                local I = uy.cap;
                uy.cap = nil;
                if I == "__OPEN__" then
                    if e.KeyCode ~= V.KeyCode.Escape then
                        cy:Set(e.KeyCode.Name);
                    else
                        a();
                    end;
                else
                    local O = x(sy.Value);
                    O[I] = e.KeyCode ~= V.KeyCode.Escape and e.KeyCode.Name or nil;
                    sy:Set(O);
                    Ey();
                end;
                return;
            end;
            if c then
                return;
            end;
            if e.KeyCode.Name == P(cy.Value) then
                c = not uy.open;
                return uy:Show(c);
            end;
            if not (Wy.Value) then
                return;
            end;
            local I, x, O = next, Dy();
            for h, o in I, x, O do
                if o == e.KeyCode.Name then
                    c = uy.ByPath[h];
                    if c then
                        if qy[c.Type] then
                            if c.Type == "toggle" then
                                c:Set(not c.Value);
                            else
                                c:Press();
                            end;
                            ey(h);
                        end;
                    end;
                end;
            end;
        end);
        Ly.ls[# Ly.ls + 1] = function()
            A();
            Ey();
        end;
        ly.ls[# ly.ls + 1] = function()
            A();
            Ey();
        end;
        sy.ls[# sy.ls + 1] = function()
            A();
            H();
            Ey();
        end;
        Qy.ls[# Qy.ls + 1] = function()
            for I, x in ipairs(Ky) do
                x.pn.Position = r(Ny(I));
            end;
        end;
        Py.ls[# Py.ls + 1] = U6;
        uy.qSync = function()
            U6();
            A();
            H();
            Ey();
            a();
        end;
        return Ay;
    end;
    zy.ConfigTab = function(I)
        local x = I;
        I = x.setTab:Section("Defaults", true);
        I:Button("Reset to Defaults", "Reset", function()
            x:Default();
        end, "Reset every feature to its built-in default", "Done!").Quick = false;
        I:Button("Turn Off All Toggles", "Turn Off", function()
            for I, I in ipairs(x.Opts) do
                if I.Type == "toggle" then
                    if I.Value then
                        if I.Tab ~= "Settings" then
                            if I.Tab ~= "Config" then
                                if I.Tab ~= "Quick" then
                                    I:Set(false);
                                end;
                            end;
                        end;
                    end;
                end;
            end;
        end, "Switch off every enabled toggle in the feature tabs", "Done!");
        local I, e = x:Tab("Config", "Right"), x:List();
        local H, c = I:Section("Config", true), "This config loads next time; use Load Config to load now";
        local O = H:Text("Startup Config", "Startup Config: " .. x.Startup);
        O.NoSave = true;
        local h = H:Toggle("Auto Save Config", x.AutoSave, function(a)
            if not (x.ready) then
                return;
            end;
            x.AutoSave = a;
            x:Mgr(true);
            if a then
                x:Save();
            end;
        end, "Auto save: " .. x.Active);
        local a = H:Toggle("Auto Load Config", x.AutoLoad, function(A)
            if not (x.ready) then
                return;
            end;
            x.AutoLoad = A;
            x:Mgr(true);
            if A then
                x:Load(x.Startup);
            end;
        end, "Auto load: " .. x.Startup);
        h.Skip = true;
        a.Skip = true;
        H = I:Section("Profiles", true);
        local A = H:Input("New Config Name", "New config name...");
        A.Skip = true;
        local o, N = {};
        local function qy()
            O:Set("Startup Config: " .. x.Startup);
            O:Note(x.Startup:lower() ~= x.Active:lower() and c or "");
            h:Note("Auto save: " .. x.Active);
            a:Note("Auto load: " .. x.Startup);
            if N then
                N:Note("Save: " .. x.Active);
            end;
        end;
        x.cfgNotes = qy;
        local function c()
            for O, O in ipairs(o) do
                O:Refresh(x:List());
            end;
            qy();
        end;
        local function O(h)
            for a = 2, # o, 1 do
                o[a]:Set(h, true);
            end;
        end;
        local function h(a)
            a = a:match("^%s*(.-)%s*$");
            if a == "" then
                return;
            elseif # a > 48 then
                return;
            elseif a:find("[<>:\"/\\|%?%*%c]") then
                return;
            elseif a:find("[%. ]$") then
                return;
            end;
            local Uy = a:upper():gsub("%..*$", "");
            if Uy == "CON" then
                return;
            elseif Uy == "PRN" then
                return;
            elseif Uy == "AUX" then
                return;
            elseif Uy == "NUL" then
                return;
            elseif Uy == "CLOCK$" then
                return;
            elseif Uy:match("^COM%d$") then
                return;
            elseif Uy:match("^LPT%d$") then
                return;
            end;
            return a;
        end;
        H:Button("Create New Config", "Create New", function()
            local a, Uy = A.Value;
            if a:match("^%s*$") then
                local wy = 1;
                Uy = "Default " .. wy;
                while x:Find(Uy) do
                    wy += 1;
                    Uy = "Default " .. wy;
                end;
            else
                Uy = h(a);
                if Uy then
                    if x:Find(Uy) then
                        return;
                    end;
                else
                    return;
                end;
            end;
            a = q[92](x:Collect());
            if x:Save(Uy, q:Wl(a)) then
                A:Set("", true);
                c();
                O(Uy);
            end;
        end, "New config copies current settings", "");
        local a, A = function(Uy)
            local wy = false;
            for uy, Wy in ipairs(Uy) do
                uy = x:Find(Wy);
                if uy then
                    if uy:lower() ~= "default" then
                        pcall(delfile, x.dirP .. "/configs/" .. uy .. ".json");
                        pcall(delfile, x.dirP .. "/configs/" .. uy .. ".json.bak");
                        wy = if uy:lower() == x.Active:lower() then true else wy;
                        if uy:lower() == x.Startup:lower() then
                            x.Startup = "Default";
                        end;
                    else
                    end;
                else
                end;
            end;
            if wy then
                if not (x:Load("Default")) then
                    x.Active = "Default";
                    x:Save("Default", x:Collect());
                end;
            end;
            x:Mgr(true);
            c();
            o[1]:Set({}, true);
        end, {
            "Tick the configs to remove, then press Delete",
            "Delete"
        };
        o[2] = H:Dropdown("Delete Config", e, {}, a, true, nil, nil, A);
        o[3] = H:Dropdown("Set Startup Config", e, x.Startup, function(a)
            local Uy = x:Find(a);
            if not (Uy) then
                return c();
            end;
            x.Startup = Uy;
            x:Mgr(true);
            qy();
        end, false, nil, nil, {
            "Pick a config to auto load next time, then press Set",
            "Set Startup"
        });
        o[4] = H:Dropdown("Load Config", e, x.Active, function(a)
            x:Load(a);
        end, false, nil, nil, {
            "Pick a config, then press Load to apply it now",
            "Load"
        });
        N = H:Button("Save Config", "Save", function()
            x:Save();
        end, "Save: " .. x.Active, "");
        A = I:Section("Import / Export", true);
        o[5] = A:Dropdown("Export Config", e, x:Find(x.Active) or "Default", function(e)
            e = x:Find(e) or x:Find(x.Active) or "Default";
            local a = Oy(fy(i(x, e)));
            if type(a) ~= "table" then
                return w.Notify("Export Failed", "Selected config does not exist.");
            end;
            a.Profile = e;
            local N = Xy({
                Format = "ChilliLibraryConfig",
                ExportVersion = 1,
                Name = e,
                Config = a
            });
            if N and pcall(setclipboard, N) then
                w.Notify("Config Exported", e .. " was copied to the clipboard.");
            else
                w.Notify("Export Failed", "Clipboard is not available in this executor.");
            end;
        end, false, nil, nil, {
            "Pick a config, then press Export to copy its text",
            "Export"
        });
        local e = A:Input("Import Config Text", "Paste exported config JSON...");
        e.Skip = true;
        A:Button("Import Config", "Import", function()
            local a = e.Value:match("^%s*(.-)%s*$");
            local A = # a < 1048576 and Oy(a);
            if type(A) ~= "table" or A.Format ~= "ChilliLibraryConfig" or type(A.Config) ~= "table" then
                return w.Notify("Import Failed", "Paste exported config JSON first.");
            end;
            a = h(P(A.Name or "Imported"):sub(1, 40)) or "Imported";
            local h, N = a, 1;
            while x:Find(h) do
                N += 1;
                h = a .. " " .. N;
            end;
            A.Config.Profile = h;
            x:Save(h, A.Config);
            e:Set("", true);
            c();
            O(h);
            w.Notify("Config Imported", "Imported: " .. h .. ". Open Load Config to apply, or Set Startup Config for Auto Load.", 5);
        end, "Creates a config only; use Load Config or Set Startup after", "").Quick = false;
        H = o;
        o = {};
        q:al(o, 0, H[2], H[3], H[4], H[5]);
        for q, q in ipairs(o) do
            q.Skip = true;
        end;
        qy();
        return I;
    end;
    zy.Finish = function(q)
        local I = q;
        I.ready = true;
        Fy(function()
            if not (isfile and isfile(i(I, "Default"))) then
                I:Save("Default", I:Collect());
            end;
            local q = I.Startup;
            if not (I:Find(q)) then
                I.Startup = "Default";
            end;
            I.Active = I.Startup;
        end);
        if I.AutoLoad then
            Fy(function()
                for q = 1, 6, 1 do
                    q = I.Startup;
                    if I:Load(q) then
                        break;
                    end;
                    task.wait(0.4);
                end;
            end);
        end;
        I.busy = false;
        Fy(I.qSync);
        Fy(I.cfgNotes);
        Fy(function()
            if I.sizeOpt.Value ~= 100 then
                I:Scale(I.sizeOpt.Value / 100);
            end;
        end);
        Fy(function()
            I:Select(I.Tabs[1]);
        end);
        I.gui.Enabled = true;
        task.spawn(function()
            for q = 1, 5, 1 do
                p.Heartbeat:Wait();
            end;
            local q = I.St["Open On Launch"];
            if q then
                if q.Value ~= false then
                    I:Show(true);
                end;
            else
                I:Show(true);
            end;
        end);
    end;
    zy.Destroy = function(q)
        for I, I in ipairs(Iy) do
            pcall(I.Disconnect, I);
        end;
        table.clear(Iy);
        local I, x = ipairs, {
            q.gui,
            q.qgui,
            q.fgui,
            q.dlg
        };
        for q, q in I(x) do
            if q then
                pcall(q.Destroy, q);
            end;
        end;
    end;
    zy.Dialog = function(q, I)
        local x = q;
        local e = T({
            0,
            Z(74, 82, 108)
        }, {
            0.057,
            Z(54, 60, 80)
        }, {
            1,
            Z(30, 35, 50)
        });
        if x.dlg then
            x.dlg:Destroy();
        end;
        local function H(c, O, h)
            return Yy("UIStroke", {
                p = c,
                ApplyStrokeMode = h and d or K,
                Color = l,
                LineJoinMode = V.LineJoinMode.Round,
                Thickness = O
            });
        end;
        local function c(O, h)
            return Yy("UIGradient", {
                p = O,
                Color = h,
                R = 90
            });
        end;
        local function O(h, i, a, A, o, N, qy, Uy, wy)
            local uy = Yy("TextLabel", {
                p = h,
                P = t(a, A),
                S = t(o, N),
                FontFace = X,
                TextColor3 = y,
                TextSize = i,
                X = j,
                Text = qy or "",
                Z = 12
            });
            for h, a in next, wy or {}, nil do
                uy[h] = a;
            end;
            qy = H(uy, E(1, i * (Uy and 0.065 or 0.08)), true);
            if Uy then
                c(qy, k);
                c(uy, z);
            end;
            return uy;
        end;
        local h = Yy("ScreenGui", {
            p = x.par,
            DisplayOrder = 2000000000,
            IgnoreGuiInset = true,
            ResetOnSpawn = false,
            ZIndexBehavior = V.ZIndexBehavior.Sibling
        });
        x.dlg = h;
        h:SetAttribute("ChilliRB", true);
        ry({
            p = h,
            B = l,
            T = 0.45,
            Modal = true,
            S = g,
            Z = 1
        });
        local g = Vy({
            p = h,
            a = true,
            A = B,
            B = l,
            T = 0.18,
            P = F,
            S = t(430, 316),
            Z = 10
        });
        local z = Yy("UIScale", {
            p = g
        });
        local function k()
            local i = J();
            z.Scale = Q(R(Q(i.X / 1280, i.Y / 720), 0.72, 1.35), i.X * 0.96 / 430, i.Y * 0.94 / g.Size.Y.Offset);
        end;
        k();
        if workspace.CurrentCamera then
            local J = workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(k);
            local function z()
                J:Disconnect();
            end;
            h.Destroying:Connect(z);
        end;
        H(g, 2);
        k = Vy({
            p = g,
            B = y,
            P = t(22, 22),
            S = t(5, 26),
            Z = 12
        });
        c(k, m);
        H(k, 1.4);
        O(g, 21, 38, 20, 370, 30, I.Title, true);
        Vy({
            p = g,
            B = y,
            T = 0.82,
            P = t(22, 58),
            S = t(386, 1),
            Z = 12
        });
        c(O(g, 17, 22, 68, 386, 24, I.Warn, false, {
            TextColor3 = Z(255, 95, 115)
        }), ColorSequence.new(Z(245, 90, 115), Z(215, 45, 70)));
        q, k = I.Body, {
            TextWrapped = true
        };
        k.TextYAlignment, k.LineHeight, k.TextTransparency = V.TextYAlignment.Top, 1.14, 0.12;
        O(g, 15, 22, 98, 386, 74, q, false, k);
        O(g, 14, 22, 176, 386, 46, I.Tip, false, {
            TextWrapped = true,
            TextYAlignment = V.TextYAlignment.Top,
            LineHeight = 1.12,
            TextColor3 = Z(255, 176, 120),
            RichText = true
        });
        local function J(z)
            h:Destroy();
            if x.dlg == h then
                x.dlg = nil;
            end;
            Fy(z);
        end;
        local function x(h, z, i, a, A, o, N)
            local qy = ry({
                p = g,
                a = true,
                T = 1,
                P = t(h, z),
                S = t(i, a),
                Z = 14
            });
            a = Vy({
                p = qy,
                A = B,
                B = o and Z(160, 32, 48) or Z(19, 22, 33),
                P = F,
                S = r(1, 0.92),
                Z = 12
            });
            H(a, 1.6);
            z = Vy({
                p = a,
                A = G,
                B = y,
                P = _,
                S = r(1, 0.9),
                Z = 12
            });
            c(z, o and m or e);
            c(Vy({
                p = z,
                A = B,
                B = y,
                P = F,
                S = r(0.965, 0.88),
                Z = 13
            }), o and v or e);
            return qy, O(qy, N or 17, 0, 0, 0, 0, A, true, {
                AnchorPoint = B,
                Position = F,
                Size = r(0.9, 0.6),
                TextWrapped = true,
                TextXAlignment = V.TextXAlignment.Center,
                ZIndex = 15
            });
        end;
        k, q = ipairs, {
            {
                22,
                I.Cancel or "Cancel",
                I.no
            },
            {
                224,
                I.Accept or "OK",
                I.ok
            }
        };
        for I, e in k(q) do
            local q, G = e[1], e[2];
            local _, g = x(q, 244, 184, 46, G, I == 2), function()
                J(e[3]);
            end;
            _.MouseButton1Click:Connect(g);
        end;
    end;
    zy.TopPick = function(q, I, J, x, e)
        local G = q;
        local _ = q.main.Top;
        local g = _.Close:Clone();
        q = g:FindFirstChildOfClass("UIAspectRatioConstraint");
        if q then
            q:Destroy();
        end;
        g.Name, g.AnchorPoint, g.Position, g.Size = "Pick", M(1, 0.5), Y(1 - 0.0882 / jy, 0, 0.434, 0), Y(0.205 / jy, 0, 0.6588137149810791, 0);
        g.Parent = _;
        q = g.Main.Color;
        local _ = q.Label;
        _.AnchorPoint, _.Position, _.Size = s, r(0.3, 0.5), r(0.64, 0.78);
        _.Text = I;
        Yy("ImageLabel", {
            p = q,
            n = "Icon",
            BackgroundTransparency = 1,
            AnchorPoint = s,
            Position = r(0.07, 0.5),
            Size = r(0.7, 0.7),
            SizeConstraint = V.SizeConstraint.RelativeYY,
            Image = U[1]("search"),
            ScaleType = V.ScaleType.Fit,
            ZIndex = 7
        });
        local q;
        local function U()
            if q then
                q:Destroy();
                q = nil;
            end;
        end;
        Cy(g, function()
            if q then
                return U();
            end;
            local I, H, c, O = G.main, g.AbsolutePosition, g.AbsoluteSize, # J > 6 and 2 or 1;
            local G, g = c.Y * 0.8, c.X * 1.15 * O + (O - 1) * 4;
            q = Vy({
                p = I,
                n = "PickMenu",
                A = M(1, 0),
                B = l,
                T = 0.2,
                Z = 200,
                P = t(H.X - I.AbsolutePosition.X + c.X, H.Y - I.AbsolutePosition.Y + c.Y + 8),
                S = t(g + 8, math.ceil(# J / O) * (G + 4) + 4),
                ty(0.03)
            });
            Yy("UIGridLayout", {
                p = q,
                CellSize = Y(1 / O, - (O - 1) * 2, 0, G),
                CellPadding = Y(0, 4, 0, 4),
                SortOrder = V.SortOrder.LayoutOrder
            });
            Yy("UIPadding", {
                p = q,
                PaddingTop = L(0, 4),
                PaddingBottom = L(0, 4),
                PaddingLeft = L(0, 4),
                PaddingRight = L(0, 4)
            });
            for g, H in ipairs(J) do
                c = H == x;
                I = ry({
                    p = q,
                    n = "Item",
                    LayoutOrder = g,
                    B = c and y or Z(19, 22, 33),
                    T = c and 0 or 0.25,
                    S = Y(1, 0, 0, G),
                    Z = 201,
                    ty(0.05)
                });
                if c then
                    My(T({
                        0,
                        Z(255, 145, 160)
                    }, {
                        1,
                        Z(215, 45, 70)
                    })).Parent = I;
                end;
                ny({
                    p = I,
                    A = s,
                    P = r(0.07, 0.5),
                    S = r(0.86, 0.62),
                    x = H,
                    W = true,
                    X = j,
                    Z = 202
                }, D);
                Cy(I, function()
                    x = H;
                    U();
                    Fy(e, H);
                end);
            end;
        end);
        return function(q)
            _.Text = q;
        end;
    end;
    local q, U = Font.new("rbxasset://fonts/families/RobotoMono.json", V.FontWeight.Bold), {};
    U.Center = V.TextXAlignment.Center;
    U.Right = S;
    local I = {};
    I.__index = I;
    local function J(x)
        return x == "code" and q or x or X;
    end;
    local function q(x, s)
        if type(x) == "string" then
            return Color3.fromHex(x);
        end;
        return x or s;
    end;
    local function x(s, e)
        return R(s or e, 0, 1);
    end;
    local function s(e, G, _)
        local g, H = typeof(G), e:FindFirstChild("ChilliCanvasGradient");
        if g == "Instance" and G:IsA("UIGradient") then
            if H then
                H:Destroy();
            end;
            H = G:Clone();
            H.Name = "ChilliCanvasGradient";
            H.Parent = e;
        else
            if g == "ColorSequence" then
                H = H or Yy("UIGradient", {
                    n = "ChilliCanvasGradient",
                    p = e
                });
                H.Color = G;
            else
                return;
            end;
        end;
        if _ ~= nil then
            H.Rotation = _;
        end;
    end;
    local function e(G, _)
        local g = G:FindFirstChildOfClass("UICorner");
        if _ <= 0 then
            if g then
                g:Destroy();
            end;
            return;
        end;
        (g or Yy("UICorner", {
            p = G
        })).CornerRadius = L(0, C(_ + 0.5));
    end;
    local function L(G, _, g, H, R, c, O)
        if not (O) then
            if _.StrokeColor == nil then
                if _.StrokeThickness == nil then
                    return;
                end;
            end;
        end;
        local O, X = G:FindFirstChildOfClass("UIStroke"), (_.StrokeThickness or H) * R;
        if X <= 0 then
            if O then
                O:Destroy();
            end;
            return;
        end;
        O = O or Yy("UIStroke", {
            LineJoinMode = V.LineJoinMode.Round,
            p = G
        });
        O.ApplyStrokeMode, O.Color, O.Thickness, O.Transparency = c, q(_.StrokeColor, g), E(0.01, X), x(_.StrokeTransparency, 0);
    end;
    local function G(_, g)
        return C(_ * g + 0.5);
    end;
    local function _(g, H, R)
        local c = H.Width;
        g.Size, g.Position = Y(c and 0 or 1, c and G(c, R) or 0, 0, G(H.Height or 1, R)), t(G(H.X or 0, R), G(H.Y or 0, R));
    end;
    local function g(H, R, c)
        _(R, c, H.u);
        if c.Visible ~= nil then
            R.Visible = c.Visible ~= false;
        end;
        local O = q(c.Background);
        if O then
            R.BackgroundColor3, R.BackgroundTransparency = O, x(c.BackgroundTransparency, 0);
        elseif c.BackgroundTransparency ~= nil then
            R.BackgroundTransparency = x(c.BackgroundTransparency, 1);
        end;
        if c.Corner ~= nil then
            e(R, c.Corner * H.u);
        end;
    end;
    local function H(R, c)
        R.pa[# R.pa + 1] = c;
        R.dirty = true;
    end;
    local function R(c, O, X)
        X = if type(X) == "table" then X.Get() else X;
        c.pp[# c.pp + 1] = {
            O,
            X or c.root
        };
        c.dirty = true;
    end;
    local function c(O, X, D, h)
        R(O, X, D.Parent);
        local T = {
            Spec = D,
            Apply = h,
            Get = function()
                return X;
            end
        };
        T.Set = function(X)
            for h, z in next, X, nil do
                D[h] = z;
            end;
            H(O, T);
            return T;
        end;
        O.el[# O.el + 1] = T;
        H(O, T);
        return T;
    end;
    local function H(O, X, D, h)
        X.Text, X.FontFace, X.TextSize, X.TextColor3 = P(D.Text or ""), J(D.Font), E(6, C(O.ts * (D.Scale or 1) + 0.5)), q(D.Color, h);
    end;
    I.Frame = function(J, O)
        local X = Vy({
            n = O.Name or "Panel",
            B = l,
            T = 1,
            Z = 6
        });
        return c(J, X, O, function()
            g(J, X, O);
            L(X, O, l, 0.06, J.u, K);
            s(X, O.Gradient, O.GradientRotation);
        end);
    end;
    I.Text = function(J, O)
        local X = Yy("TextLabel", {
            n = O.Name or "Text",
            RichText = true,
            Z = O.ZIndex or 7
        });
        return c(J, X, O, function()
            H(J, X, O, J.sty.TextColor);
            X.TextWrapped, X.LineHeight, X.TextStrokeTransparency, X.TextXAlignment, X.TextYAlignment = O.Wrap ~= false, J.lh, x(O.TextStrokeTransparency, J.sty.TextStrokeTransparency), U[O.Align] or j, O.VAlign == "center" and V.TextYAlignment.Center or V.TextYAlignment.Top;
            s(X, O.Gradient, O.GradientRotation);
            L(X, O, l, 0.1, X.TextSize, d);
            g(J, X, O);
        end);
    end;
    I.Button = function(U, J)
        local s, O, X = ry({
            n = "Button",
            B = q(J.Background, l),
            RichText = true,
            Z = 8
        }), false, false;
        local function D()
            local h = x(J.BackgroundTransparency, 0.35);
            local T = X and x(J.PressTransparency, h - 0.18) or O and x(J.HoverTransparency, h - 0.12);
            s.BackgroundTransparency = T or h;
        end;
        local h = c(U, s, J, function()
            H(U, s, J, y);
            L(s, J, l, 0.05, U.u, K, true);
            e(s, (J.Corner or 0.3) * U.u);
            _(s, J, U.u);
            D();
        end);
        py(s.MouseEnter, function()
            O = true;
            D();
        end);
        py(s.MouseLeave, function()
            O, X = false, false;
            D();
        end);
        py(s.MouseButton1Down, function()
            X = true;
            D();
        end);
        py(s.MouseButton1Up, function()
            X = false;
            D();
        end);
        py(s.Activated, function()
            pcall(J.Callback, h);
        end);
        return h;
    end;
    I.Image = function(U, J)
        local s = Yy("ImageLabel", {
            n = "Image",
            B = l,
            T = 1,
            ScaleType = V.ScaleType.Fit,
            Z = J.ZIndex or 7
        });
        return c(U, s, J, function()
            s.Image = P(J.Image or "");
            g(U, s, J);
            L(s, J, y, 0.08, U.u, K);
            e(s, (J.Corner or 0.3) * U.u);
        end);
    end;
    I.Bar = function(U, J)
        local L = Vy({
            n = "Bar",
            C = true,
            Z = 7
        });
        local s = Vy({
            p = L,
            n = "Fill",
            S = r(0, 1),
            Z = 8
        });
        return c(U, L, J, function()
            g(U, L, J);
            s.BackgroundColor3, s.Size = q(J.FillColor, n), r(x(J.Alpha, 0), 1);
            local q = (J.Corner or 0.16) * U.u;
            e(L, q);
            e(s, q);
        end);
    end;
    I.Root = function(q)
        return q.root;
    end;
    I.Dock = function(q)
        return q.dock;
    end;
    I.Unit = function(q)
        return q.u;
    end;
    I.Width = function(q)
        return q.w;
    end;
    I.TextSize = function(q)
        return q.ts;
    end;
    I.Query = function(q)
        return q.query;
    end;
    I.SetDock = function(q, U, J)
        q.du, q.dg = E(0, U), J.Gap;
        q.dirty = true;
        if J.Divider ~= nil then
            q.dr = J.Divider ~= false;
        end;
    end;
    I.SetContentLines = function(q, U)
        q.ch = f(U * q.u);
        q.dirty = true;
    end;
    I.OnResize = function(q, U)
        q.rh[# q.rh + 1] = U;
    end;
    I.Attach = R;
    local function q(U)
        for J = # U.pp, 1, - 1 do
            local x = U.pp[J];
            if x[1].Parent == nil then
                if x[2].Parent ~= nil then
                    x[1].Parent = x[2];
                end;
            end;
            if x[1].Parent ~= nil then
                table.remove(U.pp, J);
            end;
        end;
    end;
    local function U(J)
        local x = game;
        if not (J:IsDescendantOf(x)) then
            return false;
        end;
        while J do
            if J:IsA("GuiObject") then
                if not (J.Visible) then
                    return false;
                end;
            end;
            if J:IsA("LayerCollector") then
                return J.Enabled;
            end;
            J = J.Parent;
        end;
        return false;
    end;
    ay.Surface = function(J, x)
        local L = x.Style;
        local n = x.ShowTitle ~= false;
        local s = x.Search == true;
        local e = J:Row(x.Name);
        e.canvas = true;
        e.ratio = nil;
        local J = e.r;
        local _ = e.m;
        local g = e.lb;
        local H = _:FindFirstChildOfClass("UIStroke");
        _.ClipsDescendants, _.BackgroundTransparency, H.Transparency, g.AnchorPoint = true, L.BackgroundTransparency, L.StrokeTransparency or 0, M(0, 0);
        g.Visible = n;
        pcall(function()
            H.StrokeSizingMode = V.StrokeSizingMode.FixedSize;
        end);
        local M = Vy({
            p = _,
            n = "SearchField",
            A = B,
            B = l,
            T = 0.6,
            V = s,
            Z = 4,
            ty(0.1)
        });
        local l = yy(Yy("TextBox", {
            p = M,
            n = "SearchInput",
            A = B,
            P = F,
            S = r(0.9, 0.56),
            PH = x.SearchPlaceholder or "Search...",
            PC3 = xy,
            Z = 5
        }));
        local r = Yy("ScrollingFrame", {
            p = _,
            n = "CanvasScroll",
            a = true,
            T = 1,
            CanvasSize = Y(),
            ElasticBehavior = V.ElasticBehavior.Never,
            ScrollBarImageColor3 = L.ScrollBarColor or y,
            ScrollingDirection = V.ScrollingDirection.Y,
            Z = 5
        });
        local y = Vy({
            p = _,
            n = "CanvasDock",
            T = 1,
            V = false,
            Z = 7
        });
        local B = Vy({
            p = _,
            n = "CanvasDockRule",
            B = Z(160, 170, 195),
            V = false,
            Z = 7
        });
        local Z = Vy({
            p = r,
            n = "CanvasRoot",
            AutomaticSize = V.AutomaticSize.Y,
            T = 1,
            S = Zy(0),
            Z = 6
        });
        local V = setmetatable({
            sty = L,
            root = Z,
            dock = y,
            el = {},
            pp = {},
            pa = {},
            rh = {},
            b = x.Build,
            u = 16,
            ts = 13,
            lh = L.LineHeight,
            w = 0,
            query = "",
            du = 0,
            dr = true,
            dirty = true
        }, I);
        local function I()
            local F, R = J.Parent, J.AbsoluteSize.X;
            if F then
                if R <= 0 then
                    return;
                end;
            else
                return;
            end;
            local c = F.AbsoluteSize.X * u / jy;
            local O, X = c / 10 * 0.85, R * 0.025;
            local D, h = O * 0.2 * (L.Padding or 1), E(8, C(c * 0.026 * L.TextScale + 0.5));
            local T, z = h * L.LineHeight, E(1, R - X * 2);
            V.ts = h;
            V.u = T;
            V.w = z;
            H.Thickness = E(1, O * 0.05);
            local H, k = R * 0.28, R * 0.845;
            if s then
                M.Size, M.Position = t(H, O * 0.62), t(k, O / 2);
            end;
            F = O * 0.64;
            g.Position, g.Size = t(X, (O - F) / 2), t(E(1, (s and k - H / 2 - X or R - X) - X), F);
            R = (n or s) and O or D;
            if V.du > 0 then
                H, F, k = G(V.du, T), G(V.dg, T), V.dr and E(1, C(h * 0.12 + 0.5)) or 0;
                y.Visible, y.Position, y.Size = true, t(X, R), t(z, H);
                B.Visible = k > 0;
                if k > 0 then
                    B.Position, B.Size = t(X, R + H + F), t(z, k);
                    R += H + F * 2 + k;
                else
                    R += H + F;
                end;
            else
                y.Visible = false;
                B.Visible = false;
            end;
            q(V);
            H = V.b;
            if H then
                V.b = nil;
                Fy(H, V, z, T);
            end;
            for y, y in ipairs(V.rh) do
                Fy(y, V, z, T);
            end;
            q(V);
            for y, y in ipairs(V.el) do
                pcall(y.Apply);
            end;
            k = E(V.ch or f(Z.AbsoluteSize.Y), f(T * L.MinLines), 1);
            H = Q(k, f(T * C(L.MaxLines)));
            T = k > H + 0.5;
            r.Position, r.Size, r.CanvasSize = t(X, R), t(z, H), t(0, k);
            r.ScrollBarThickness = T and E(2, C(c * 0.006 + 0.5)) or 0;
            r.ScrollingEnabled = T;
            X = E(1, f(R + H + D));
            _.Size = Zy(X);
            J.Size = Y(u, 0, 0, X + f(O * 0.15 / 0.85));
        end;
        e.fit = function()
            V.dirty = true;
        end;
        local u = - 1;
        local Y = - 1;
        Jy(J, "AbsoluteSize", function()
            if b(J.AbsoluteSize.X - u) >= 0.5 then
                u = J.AbsoluteSize.X;
                V.dirty = true;
            end;
        end);
        Jy(Z, "AbsoluteSize", function()
            if b(Z.AbsoluteSize.Y - Y) >= 0.5 then
                Y = Z.AbsoluteSize.Y;
                V.dirty = true;
            end;
        end);
        oy(e.fit);
        Jy(l, "Text", function()
            if V.query ~= l.Text then
                V.query = l.Text;
                V.dirty = true;
                pcall(x.OnSearch, V, V.query);
            end;
        end);
        py(l.Focused, function()
            W(M, 0.42, 0.16);
        end);
        py(l.FocusLost, function()
            W(M, 0.6, 0.16);
        end);
        local u, W, x = 0.2, true, 0;
        py(p.Heartbeat, function(p)
            if J.Parent == nil then
                return;
            end;
            u += p;
            if u >= 0.2 then
                u = 0;
                W = U(J);
            end;
            if # V.pp > 0 then
                q(V);
                V.dirty = true;
            end;
            if # V.pa > 0 then
                for q, q in ipairs(V.pa) do
                    pcall(q.Apply);
                end;
                table.clear(V.pa);
                V.dirty = true;
            end;
            if V.dirty then
                if W then
                    if os.clock() - x >= 0.1 then
                        p = os.clock();
                        V.dirty = false;
                        x = p;
                        local q, U = pcall(I);
                        if not (q) then
                            V.dirty = true;
                            if not (V.warned) then
                                V.warned = true;
                                w.errs[# w.errs + 1] = "canvas " .. P(U);
                            end;
                        end;
                    end;
                end;
            end;
        end);
    end;
    ay.CreateCanvas = ay.Surface;
    ay.CreateText = function(q, U)
        return q:Text(U.Name, U.Text);
    end;
    ay.CreateToggle = function(q, U)
        return q:Toggle(U.Name, U.Default, U.Callback, U.Note);
    end;
    ay.CreateDropdown = function(q, U)
        return q:Dropdown(U.Name, U.Options, U.Default, U.Callback, U.Multi, U.Note);
    end;
end;
return w;