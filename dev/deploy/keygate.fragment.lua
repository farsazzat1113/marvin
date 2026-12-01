--[[
    Drop-in replacement for the key gate of the deployed build
    (`mostafaezzatrqm700-droid/FINDER@SCRIPT/UNKNOWN.lua`, decoded payload
    lines 2985-3072).

    What changes
      * an unreachable Worker no longer bricks the script: after
        `MAX_TRANSIENT` failed attempts it enters GRACE mode (runs, shows a
        permanent banner, never persists the unverified key);
      * a transient failure during a verified session is ignored instead of
        stopping the script;
      * only an explicit rejection (400/401/403) blocks the gate or ends the
        session, which is what the "already used by another account" rule needs;
      * retries back off (2s, 4s, 8s, capped at 16s) and honour `Retry-After`;
      * the gate auto-retries a saved key instead of parking a dead window.

    The policy lives in dev/src/marvin/product/keygate.luau and is inlined here
    by dev/tools/patch_deployed.py at the marker below, so there is exactly one
    implementation of the rules.
]]

--- @inline dev/src/marvin/product/keygate.luau

do
    local Players = game:GetService('Players')
    local Http = game:GetService('HttpService')
    local player = Players.LocalPlayer
    if not player then
        warn('UNKNOWN: Join the game first')
        return
    end

    local env = _G
    pcall(function()
        if type(getgenv) == 'function' then
            env = getgenv()
        end
    end)
    if type(env) == 'table' and env.__UNKNOWN_GATE_RUNNING then
        warn('UNKNOWN: key gate is already active')
        return
    end
    if type(env) == 'table' then
        env.__UNKNOWN_GATE_RUNNING = true
    end

    local playerGui = player:WaitForChild('PlayerGui')
    local oldGate = playerGui:FindFirstChild('UNKNOWN_KeyGate')
    if oldGate then
        oldGate:Destroy()
    end

    local API = 'https://unknown-keys.unknownsystem.workers.dev/api/check'
    local DISCORD = 'https://discord.gg/u4E3MAxXh'
    local KEY_FILE = 'UNKNOWN_saved_key.txt'
    local REVALIDATE = 30
    local MAX_TRANSIENT = 3
    local BACKOFF_BASE, BACKOFF_MAX = 2, 16

    local requestFn = (type(request) == 'function' and request)
        or (type(http_request) == 'function' and http_request)
        or (type(syn) == 'table' and type(syn.request) == 'function' and syn.request)
        or (type(http) == 'table' and type(http.request) == 'function' and http.request)

    local gate = keygate.new({
        revalidateSeconds = REVALIDATE,
        maxTransient = MAX_TRANSIENT,
        backoffBase = BACKOFF_BASE,
        backoffMax = BACKOFF_MAX,
        graceEnabled = true,
        hasTransport = type(requestFn) == 'function',
    })

    --- One HTTP attempt, shaped for keygate.classify. Never throws.
    local function attemptHttp(keyValue)
        if type(requestFn) ~= 'function' then
            return { ok = false, error = 'This executor cannot make HTTP requests.' }
        end
        local ok, response = pcall(requestFn, {
            Url = API,
            Method = 'POST',
            Headers = { ['Content-Type'] = 'application/json' },
            Body = Http:JSONEncode({ userId = tostring(player.UserId), key = keyValue }),
        })
        if not ok or type(response) ~= 'table' then
            return { ok = false, error = 'Connection failed.' }
        end
        local status = tonumber(response.StatusCode or response.Status or 0) or 0
        local body = nil
        local raw = response.Body or response.body
        if type(raw) == 'string' and #raw > 0 then
            local parsed, decoded = pcall(function()
                return Http:JSONDecode(raw)
            end)
            if parsed and type(decoded) == 'table' then
                body = decoded
            end
        end
        local headers = response.Headers or response.headers
        local retryAfter = type(headers) == 'table' and tonumber(headers['retry-after'] or headers['Retry-After']) or nil
        return { ok = true, status = status, body = body, retryAfter = retryAfter }
    end

    -- UI ------------------------------------------------------------------
    local screen = Instance.new('ScreenGui')
    screen.Name = 'UNKNOWN_KeyGate'
    screen.ResetOnSpawn = false
    screen.IgnoreGuiInset = true
    screen.DisplayOrder = 5000
    screen.Parent = playerGui

    local shade = Instance.new('Frame')
    shade.Size = UDim2.fromScale(1, 1)
    shade.BackgroundColor3 = Color3.fromRGB(4, 2, 8)
    shade.BackgroundTransparency = 0.28
    shade.Parent = screen

    local panel = Instance.new('Frame')
    panel.Name = 'Panel'
    panel.AnchorPoint = Vector2.new(0.5, 0.5)
    panel.Position = UDim2.fromScale(0.5, 0.5)
    panel.Size = UDim2.new(0.88, 0, 0, 296)
    panel.BackgroundColor3 = Color3.fromRGB(16, 11, 24)
    panel.BorderSizePixel = 0
    panel.Parent = shade

    local constraint = Instance.new('UISizeConstraint')
    constraint.MaxSize = Vector2.new(490, 296)
    constraint.Parent = panel
    local corner = Instance.new('UICorner')
    corner.CornerRadius = UDim.new(0, 17)
    corner.Parent = panel
    local edge = Instance.new('UIStroke')
    edge.Color = Color3.fromRGB(135, 64, 213)
    edge.Thickness = 1.5
    edge.Transparency = 0.12
    edge.Parent = panel
    local gradient = Instance.new('UIGradient')
    gradient.Color = ColorSequence.new(Color3.fromRGB(25, 15, 40), Color3.fromRGB(12, 10, 19))
    gradient.Rotation = 90
    gradient.Parent = panel

    local function label(text, y, height, size, color)
        local item = Instance.new('TextLabel')
        item.BackgroundTransparency = 1
        item.Position = UDim2.new(0, 22, 0, y)
        item.Size = UDim2.new(1, -44, 0, height)
        item.Font = Enum.Font.Gotham
        item.Text = text
        item.TextSize = size
        item.TextColor3 = color or Color3.fromRGB(210, 200, 232)
        item.TextXAlignment = Enum.TextXAlignment.Left
        item.TextWrapped = true
        item.Parent = panel
        return item
    end

    local title = label('\226\151\134  UNKNOWN', 20, 30, 22, Color3.fromRGB(247, 242, 255))
    title.Font = Enum.Font.GothamBold
    label('PRIVATE ACCESS  \226\128\162  KEY SYSTEM', 52, 20, 11, Color3.fromRGB(185, 139, 241))

    local input = Instance.new('TextBox')
    input.Position = UDim2.new(0, 22, 0, 87)
    input.Size = UDim2.new(1, -44, 0, 48)
    input.BackgroundColor3 = Color3.fromRGB(9, 7, 14)
    input.TextColor3 = Color3.new(1, 1, 1)
    input.PlaceholderColor3 = Color3.fromRGB(120, 105, 140)
    input.PlaceholderText = 'Enter your key'
    input.Font = Enum.Font.Gotham
    input.TextSize = 15
    input.ClearTextOnFocus = false
    input.Parent = panel
    local inputCorner = Instance.new('UICorner')
    inputCorner.CornerRadius = UDim.new(0, 9)
    inputCorner.Parent = input
    local inputPad = Instance.new('UIPadding')
    inputPad.PaddingLeft = UDim.new(0, 12)
    inputPad.PaddingRight = UDim.new(0, 12)
    inputPad.Parent = input

    local function button(text, x, width, color)
        local item = Instance.new('TextButton')
        item.Position = UDim2.new(x, 0, 0, 148)
        item.Size = UDim2.new(width, -4, 0, 44)
        item.BackgroundColor3 = color
        item.TextColor3 = Color3.new(1, 1, 1)
        item.Font = Enum.Font.GothamBold
        item.TextSize = 14
        item.Text = text
        item.BorderSizePixel = 0
        item.AutoButtonColor = true
        item.Parent = panel
        local itemCorner = Instance.new('UICorner')
        itemCorner.CornerRadius = UDim.new(0, 9)
        itemCorner.Parent = item
        return item
    end

    local continueButton = button('CONTINUE', 0.05, 0.45, Color3.fromRGB(122, 49, 204))
    local keyButton = button('GET KEY', 0.5, 0.45, Color3.fromRGB(45, 33, 61))
    local statusLabel = label('Checking access...', 203, 60, 12, Color3.fromRGB(199, 174, 220))

    local banner = Instance.new('TextLabel')
    banner.Name = 'UNKNOWN_GateBanner'
    banner.AnchorPoint = Vector2.new(0.5, 1)
    banner.Position = UDim2.fromScale(0.5, 0.985)
    banner.Size = UDim2.fromOffset(430, 34)
    banner.BackgroundColor3 = Color3.fromRGB(120, 32, 32)
    banner.BackgroundTransparency = 0.15
    banner.TextColor3 = Color3.fromRGB(255, 236, 236)
    banner.Font = Enum.Font.GothamMedium
    banner.TextSize = 13
    banner.Text = ''
    banner.Visible = false
    banner.ResetOnSpawn = false
    banner.Parent = playerGui

    local started = false
    local busy = false

    local function showBanner(text)
        banner.Text = text or ''
        banner.Visible = text ~= nil and text ~= ''
    end

    local function note(text)
        statusLabel.Text = text
    end

    --- Run the script that the gate protects.
    local function begin()
        if started then
            return
        end
        started = true
        screen:Destroy()

        if gate:shouldPersist() and type(writefile) == 'function' then
            pcall(writefile, KEY_FILE, gate.key)
        end

        if type(env) == 'table' then
            env.__UNKNOWN_GATE = gate:snapshot()
        end

        local ok, err = pcall(startUnknown)
        if not ok then
            warn('[UNKNOWN STARTUP ERROR] ' .. tostring(err))
            return
        end

        if gate:inGrace() then
            showBanner(keygate.MESSAGE.grace)
        end

        task.spawn(function()
            while true do
                local now = os.clock()
                local wait = gate:wait(now) or REVALIDATE
                task.wait(math.max(1, wait))

                local verdict = gate:check(attemptHttp(gate.key), os.clock())
                if type(env) == 'table' then
                    env.__UNKNOWN_GATE = gate:snapshot()
                end

                if verdict.stop then
                    showBanner(nil)
                    if type(env) == 'table' and type(env.__UNKNOWN_STOP_ACTIVE) == 'function' then
                        pcall(env.__UNKNOWN_STOP_ACTIVE)
                    end
                    pcall(function()
                        game:GetService('StarterGui'):SetCore('SendNotification', {
                            Title = 'UNKNOWN',
                            Text = 'Key expired or access revoked. Restart to enter a new key.',
                            Duration = 8,
                        })
                    end)
                    warn('UNKNOWN: access expired or revoked: ' .. tostring(verdict.message))
                    break
                elseif gate:inGrace() then
                    showBanner(keygate.MESSAGE.grace)
                else
                    showBanner(nil)
                end
            end
        end)
    end

    --- One user- or timer-driven check.
    local function evaluate(keyValue)
        if busy or started then
            return
        end
        busy = true
        gate:setKey(keyValue)
        note('Checking access...')

        local verdict = gate:check(attemptHttp(gate.key), os.clock())
        busy = false

        if type(env) == 'table' then
            env.__UNKNOWN_GATE = gate:snapshot()
        end

        if gate:isBlocked() then
            note(verdict.message or keygate.MESSAGE.denied)
        elseif gate:shouldRun() then
            note(gate:inGrace() and 'Verification unavailable - starting in grace mode.' or 'Access granted.')
            begin()
        else
            note(string.format('%s Retrying in %ds...', verdict.message or keygate.MESSAGE.threw, math.floor(verdict.retryAfter or BACKOFF_BASE)))
            task.delay(math.max(1, verdict.retryAfter or BACKOFF_BASE), function()
                evaluate(gate.key)
            end)
        end
    end

    continueButton.Activated:Connect(function()
        task.spawn(evaluate, keygate.sanitizeKey(input.Text))
    end)

    keyButton.Activated:Connect(function()
        local copy = (type(setclipboard) == 'function' and setclipboard)
            or (type(toclipboard) == 'function' and toclipboard)
        local copied = copy and pcall(copy, DISCORD)
        if copied then
            note('Discord link copied! Open it in your browser.')
        else
            note('Open this link in your browser: ' .. DISCORD)
        end
    end)

    local saved = ''
    if type(readfile) == 'function' then
        local ok, contents = pcall(readfile, KEY_FILE)
        if ok and type(contents) == 'string' then
            saved = keygate.sanitizeKey(contents)
        end
    end
    if saved ~= '' then
        input.Text = saved
        task.spawn(evaluate, saved)
    else
        note('Enter your key to continue.')
    end
end
