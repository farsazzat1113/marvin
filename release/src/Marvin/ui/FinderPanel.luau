--!nonstrict
-- Plain-Instance UI for the first-party finder. The panel owns no state: it
-- renders Finder/ClientSession values and calls their methods. Consent is
-- independent per capability, off by default, never persisted, and every row
-- labels its provenance and age. Teleports are always "issued, not arrived".
local parse = require(if script then script.Parent.Parent.core.parse else "../core/parse")
local present = require(if script then script.Parent.Parent.core.present else "../core/present")
local FinderPanel = {}

FinderPanel.__index = FinderPanel

-- Canonical rarity menu lives in core.present (legacy parity, UNKNOWN.lua:1626).
local RARITY_ORDER = present.RARITY_ORDER
local RARITY_NAMES = present.RARITY_NAMES
local MAX_ROWS = 50

-- Band colors for present.weightBand (legacy weightPresentation colors,
-- UNKNOWN.lua:3002-3019: red/yellow/green, neutral grey).
local BAND_COLORS = {
    low = Color3.fromRGB(245, 85, 85),
    mid = Color3.fromRGB(255, 210, 75),
    high = Color3.fromRGB(100, 240, 140),
    neutral = Color3.fromRGB(220, 224, 235),
    none = Color3.fromRGB(220, 224, 235),
}

local STATUS_TEXT = {
    local_only = "Local scan only - feed and sharing are off.",
    consent_pending = "Requesting consent...",
    revocation_pending = "Revoking consent...",
    consent_active = "Consent active (30s lease, renewed while enabled).",
    consent_timeout = "Consent request timed out - staying local.",
    consent_failed = "Consent was not acknowledged - staying local.",
    owner_disabled = "The experience owner disabled that capability.",
    server_unavailable = "Sharing service unavailable - local scan only.",
    feed_pending = "Fetching public feed...",
    feed_updated = "Public feed updated.",
    feed_failed = "Feed request failed.",
    feed_timeout = "Feed request timed out.",
    feed_invalid = "Feed data failed validation and was discarded.",
    join_pending = "Requesting teleport...",
    join_issued = "Teleport requested - arrival is not guaranteed.",
    join_failed = "Teleport rejected or the target changed.",
    join_timeout_outcome_unknown = "Join timed out - outcome unknown.",
    sharing_active = "Sharing this server's tagged eggs publicly.",
    share_failed = "Publish failed; it will retry or expire.",
}

-- Display formatting: values may be unknown, never invented. Rate text comes
-- from core.present (legacy money() layout), thresholds from core.parse.
local function formatRate(rate: any): string
    return present.rateText(rate)
end
local function provenanceTag(p: any): string
    if p == "display" then return "displayed" end
    if p == "estimate" then return "estimated" end
    if p == "owner" then return "owner" end
    return "unknown"
end

local function button(parent: any, text: string): any
    local b = Instance.new("TextButton")
    b.Text = text
    b.TextColor3 = Color3.fromRGB(230, 230, 235)
    b.BackgroundColor3 = Color3.fromRGB(58, 58, 70)
    b.BorderSizePixel = 0
    b.TextSize = 13
    b.Font = Enum.Font.Gotham
    b.AutoButtonColor = true
    b.Parent = parent
    return b
end
local function label(parent: any, text: string, size: number?): any
    local l = Instance.new("TextLabel")
    l.Text = text
    l.TextColor3 = Color3.fromRGB(220, 220, 228)
    l.BackgroundTransparency = 1
    l.TextSize = size or 13
    l.Font = Enum.Font.Gotham
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextWrapped = true
    l.Parent = parent
    return l
end

function FinderPanel.new(player: any, finder: any, session: any)
    local self = setmetatable({ finder = finder, session = session, rows = {} }, FinderPanel)

    local gui = Instance.new("ScreenGui")
    gui.Name = "MarvinFinder"
    gui.ResetOnSpawn = false
    self.gui = gui

    local frame = Instance.new("Frame")
    frame.Size = UDim2.new(0, 460, 0, 430)
    frame.Position = UDim2.new(0, 20, 0, 60)
    frame.BackgroundColor3 = Color3.fromRGB(26, 26, 34)
    frame.BorderSizePixel = 0
    frame.Active = true
    frame.Draggable = true
    frame.Parent = gui
    self.frame = frame

    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 8); pad.PaddingLeft = UDim.new(0, 8)
    pad.PaddingRight = UDim.new(0, 8); pad.PaddingBottom = UDim.new(0, 8)
    pad.Parent = frame
    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 6)
    layout.FillDirection = Enum.FillDirection.Vertical
    layout.Parent = frame

    local titleBar = Instance.new("Frame")
    titleBar.BackgroundTransparency = 1
    titleBar.Size = UDim2.new(1, 0, 0, 20)
    titleBar.Parent = frame
    local titleLayout = Instance.new("UIListLayout")
    titleLayout.FillDirection = Enum.FillDirection.Horizontal
    titleLayout.Parent = titleBar
    local title = label(titleBar, "MARVIN - first-party egg finder", 15)
    title.Size = UDim2.new(1, -30, 1, 0)
    local closeButton = button(titleBar, "X")
    closeButton.Size = UDim2.new(0, 26, 1, 0)
    closeButton.BackgroundColor3 = Color3.fromRGB(96, 40, 46)
    closeButton.MouseButton1Click:Connect(function()
        frame.Visible = false -- reopen with the F hotkey
    end)
    self.status = label(frame, "", 12)
    self.status.Size = UDim2.new(1, 0, 0, 30)
    self.quality = label(frame, "", 11)
    self.quality.Size = UDim2.new(1, 0, 0, 16)
    -- Connection status for the public feed: off / connecting / ok / error.
    self.feedLine = label(frame, "", 11)
    self.feedLine.Size = UDim2.new(1, 0, 0, 16)

    local consents = Instance.new("Frame")
    consents.BackgroundTransparency = 1
    consents.Size = UDim2.new(1, 0, 0, 28)
    consents.Parent = frame
    local cl = Instance.new("UIListLayout")
    cl.FillDirection = Enum.FillDirection.Horizontal
    cl.Padding = UDim.new(0, 6)
    cl.Parent = consents
    self.readButton = button(consents, "")
    self.readButton.Size = UDim2.new(0.5, -3, 1, 0)
    self.shareButton = button(consents, "")
    self.shareButton.Size = UDim2.new(0.5, -3, 1, 0)
    self.readButton.MouseButton1Click:Connect(function()
        session:setConsent(not session.desiredRead, session.desiredShare)
        self:renderStatus()
    end)
    self.shareButton.MouseButton1Click:Connect(function()
        session:setConsent(session.desiredRead, not session.desiredShare)
        self:renderStatus()
    end)

    local toggles = Instance.new("Frame")
    toggles.BackgroundTransparency = 1
    toggles.Size = UDim2.new(1, 0, 0, 28)
    toggles.Parent = frame
    local tl = Instance.new("UIListLayout")
    tl.FillDirection = Enum.FillDirection.Horizontal
    tl.Padding = UDim.new(0, 6)
    tl.Parent = toggles
    self.smartButton = button(toggles, "")
    self.smartButton.Size = UDim2.new(0.34, -4, 1, 0)
    self.scopeButton = button(toggles, "")
    self.scopeButton.Size = UDim2.new(0.33, -4, 1, 0)
    self.rarityButton = button(toggles, "")
    self.rarityButton.Size = UDim2.new(0.33, -4, 1, 0)
    self.smartButton.MouseButton1Click:Connect(function()
        if not finder:setSmartJoin(not finder.smartJoin) then
            self.flash = "Smart Join needs feed consent first."
        end
        self:renderStatus()
    end)
    self.scopeButton.MouseButton1Click:Connect(function()
        finder:setScope(finder.scope == "local" and "all" or "local")
        self:render()
    end)
    self.rarityButton.MouseButton1Click:Connect(function()
        local current, nextIndex = finder.preferences.minRank, 1
        for i, rank in ipairs(RARITY_ORDER) do
            if rank == current then nextIndex = i % #RARITY_ORDER + 1 end
        end
        finder:setRank(RARITY_ORDER[nextIndex])
        self:render()
    end)

    local filters = Instance.new("Frame")
    filters.BackgroundTransparency = 1
    filters.Size = UDim2.new(1, 0, 0, 28)
    filters.Parent = frame
    local fl = Instance.new("UIListLayout")
    fl.FillDirection = Enum.FillDirection.Horizontal
    fl.Padding = UDim.new(0, 6)
    fl.Parent = filters
    local function box(placeholder: string, width: number): any
        local b = Instance.new("TextBox")
        b.PlaceholderText = placeholder
        b.Text = ""
        b.TextColor3 = Color3.fromRGB(230, 230, 235)
        b.BackgroundColor3 = Color3.fromRGB(40, 40, 50)
        b.BorderSizePixel = 0
        b.TextSize = 13
        b.Font = Enum.Font.Gotham
        b.ClearTextOnFocus = false
        b.Size = UDim2.new(width, -4, 1, 0)
        b.Parent = filters
        return b
    end
    self.searchBox = box("search name/mutation", 0.4)
    self.serverMinBox = box("feed min B/s", 0.3)
    self.smartMinBox = box("smart join min B/s", 0.3)
    self.searchBox.FocusLost:Connect(function()
        finder:setQuery(self.searchBox.Text)
        self:render()
    end)
    self.serverMinBox.FocusLost:Connect(function()
        local ok = finder:setThreshold("serversMinValue", self.serverMinBox.Text)
        if not ok then self.flash = "Feed minimum must be 1B-50B." end
        self:render()
    end)
    self.smartMinBox.FocusLost:Connect(function()
        local ok = finder:setThreshold("autoJoinMinValue", self.smartMinBox.Text)
        if not ok then self.flash = "Smart join minimum must be 1B-50B." end
        self:render()
    end)

    self.refreshButton = button(frame, "Refresh local scan")
    self.refreshButton.Size = UDim2.new(1, 0, 0, 26)
    self.refreshButton.MouseButton1Click:Connect(function()
        finder:refresh()
        self:render()
    end)

    local list = Instance.new("ScrollingFrame")
    list.Size = UDim2.new(1, 0, 1, -218)
    list.CanvasSize = UDim2.new(0, 0, 0, 0)
    list.AutomaticCanvasSize = Enum.AutomaticSize.Y
    list.ScrollBarThickness = 6
    list.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
    list.BorderSizePixel = 0
    list.Parent = frame
    local ll = Instance.new("UIListLayout")
    ll.Padding = UDim.new(0, 4)
    ll.Parent = list
    self.list = list

    gui.Parent = player:WaitForChild("PlayerGui")
    self:render()
    return self
end

function FinderPanel:_maybeSmartJoin()
    -- Mirrors legacy Smart Join, gated on consent and revalidated server-side.
    if not self.finder.smartJoin or self.session.joinPending then return end
    local choice = self.finder:choose()
    if choice.action == "join" then
        self.session:requestJoin(choice.target, choice.entry.key, "smart")
    elseif choice.action == "stay" then
        -- Legacy: "top egg is already in this server!" (UNKNOWN.lua:2507)
        self.flash = "Smart Join: the best egg is already in this server."
    elseif choice.reason == "no_eligible_candidate" then
        -- Legacy standby/sniper mode (UNKNOWN.lua:2564-2568): keep listening.
        self.flash = "Smart Join: listening for a server at or above "
            .. parse.formatCompact(self.finder.preferences.autoJoinMinValue) .. "/s..."
    end
end

function FinderPanel:renderStatus()
    local session = self.session
    local text = self.flash or STATUS_TEXT[session.status] or tostring(session.status)
    self.flash = nil
    self.status.Text = text
    local view = self.finder:view()
    -- Trend comes from the local scan history ring (rising/falling/flat).
    local trendArrow = ({ rising = "↑", falling = "↓" })[view.trend] or "→"
    self.quality.Text = string.format("rows %d | coverage %.1f%% (%s) | trend %s | scope %s",
        view.summary.count, view.quality.coverage, view.quality.grade, trendArrow, view.scope)
    -- Connection status (legacy reportStatus/queryStatus line): the feed is
    -- off, connecting, healthy with a freshness age, or in its last error.
    local feed = view.feed
    if feed.state == "off" then
        self.feedLine.Text = "feed: off (consent required)"
    elseif feed.state == "connecting" then
        self.feedLine.Text = "feed: connecting..."
    elseif feed.state == "error" then
        self.feedLine.Text = "feed: error - " .. tostring(feed.error or "unknown")
    else
        self.feedLine.Text = string.format("feed: ok, %ds ago (%d entries)", feed.ageSeconds or 0, feed.count)
    end
    local readOn = self.finder.readConsent
    local shareOn = self.finder.shareConsent
    self.readButton.Text = "View public feed: " .. (readOn and "ON" or "OFF")
    self.shareButton.Text = "Share this server: " .. (shareOn and "ON" or "OFF")
    self.smartButton.Text = "Smart Join: " .. (self.finder.smartJoin and "ON" or "OFF")
    self.scopeButton.Text = "Scope: " .. (view.scope == "all" and "Local+Feed" or "Local")
    local rank = self.finder.preferences.minRank
    self.rarityButton.Text = "Rarity: " .. (RARITY_NAMES[rank] or tostring(rank))
end

function FinderPanel:render()
    if not self.gui.Parent then return end
    local finder = self.finder
    local session = self.session
    self:renderStatus()
    self.serverMinBox.Text = parse.formatCompact(finder.preferences.serversMinValue)
    self.smartMinBox.Text = parse.formatCompact(finder.preferences.autoJoinMinValue)
    for _, child in ipairs(self.list:GetChildren()) do
        if not child:IsA("UIListLayout") then child:Destroy() end
    end
    local view = finder:view()
    local shown = 0
    for _, row in ipairs(view.rows) do
        if shown >= MAX_ROWS then break end
        shown += 1
        local entry = row.entry
        local line = Instance.new("Frame")
        line.Size = UDim2.new(1, -8, 0, 40)
        line.BackgroundColor3 = entry.source == "shared"
            and Color3.fromRGB(38, 44, 60) or Color3.fromRGB(42, 42, 52)
        line.BorderSizePixel = 0
        line.Parent = self.list
        local text = label(line, "", 12)
        text.Size = UDim2.new(1, -70, 1, 0)
        text.Position = UDim2.new(0, 6, 0, 0)
        local age = entry.ageSeconds and string.format("%ds ago", math.floor(entry.ageSeconds)) or "age unknown"
        -- Mutation display names are canonicalised by core.present (legacy
        -- mutationNames: golden/silver/rainbow first, "Unknown" honoured).
        local names = present.mutationNames(entry)
        local mut = #names > 0 and (" | " .. table.concat(names, ", ")) or ""
        local rarity = entry.rarityTier and RARITY_NAMES[entry.rarityTier]
        local weightText, band = present.weightBand({ scale = entry.mutationMultiplier })
        local chip = weightText ~= "—" and (" " .. weightText) or ""
        text.Text = string.format("%s - %s (%s, %s)%s%s%s", entry.name, formatRate(entry.rate),
            provenanceTag(entry.provenance), age, mut, rarity and (" | " .. rarity) or "", chip)
        text.TextColor3 = BAND_COLORS[band] or BAND_COLORS.neutral
        -- Join presentation mirrors legacy joinPresentation: HERE for local
        -- rows, JOINING for the in-flight target, JOIN otherwise. The release
        -- never lists full/taken servers (the server adapter filters them).
        local stateLabel, stateEnabled = present.joinState(entry, {
            myServer = view.scope == "local",
            joining = session.joinPending ~= nil,
            joiningKey = session.joinPending and session.joinPending.key or nil,
        })
        if entry.source == "shared" and entry.target and finder.readConsent then
            local join = button(line, stateLabel == "JOIN" and "Join" or stateLabel == "JOINING" and "Joining..." or stateLabel)
            join.Size = UDim2.new(0, 56, 0, 28)
            join.Position = UDim2.new(1, -62, 0, 6)
            -- Legacy joinPresentation colors (UNKNOWN.lua:2542-2544): taken
            -- red, full red, here grey, otherwise green.
            join.BackgroundColor3 = stateLabel == "TAKEN" and Color3.fromRGB(235, 55, 65)
                or (stateLabel == "FULL") and Color3.fromRGB(255, 75, 85)
                or (stateLabel == "HERE") and Color3.fromRGB(86, 90, 100)
                or Color3.fromRGB(40, 160, 85)
            join.Active = stateEnabled
            join.AutoButtonColor = stateEnabled
            if stateEnabled then
                join.MouseButton1Click:Connect(function()
                    self.session:requestJoin(entry.target, entry.key, "manual")
                    self:renderStatus()
                end)
            end
        elseif entry.source ~= "shared" then
            local here = button(line, "Here")
            here.Size = UDim2.new(0, 56, 0, 28)
            here.Position = UDim2.new(1, -62, 0, 6)
            here.Active = false
            here.AutoButtonColor = false
            here.BackgroundColor3 = Color3.fromRGB(86, 90, 100) -- legacy HERE grey
        end
    end
    if shown == 0 then
        -- Loading, error and empty states, in priority order.
        local emptyText = "No eggs match the current filters."
        if session.feedPending then
            emptyText = "Loading public feed..."
        elseif view.scope == "all" and view.readConsent then
            if view.feed.state == "error" then
                emptyText = "Public feed unavailable (" .. tostring(view.feed.error) .. ")."
            elseif view.feed.state == "connecting" then
                emptyText = "Connecting to the public feed..."
            elseif view.feed.state == "ok" then
                emptyText = "No servers report eggs above your filters right now."
            end
        elseif view.status == "scan_failed" then
            emptyText = "Local scan failed - fix the egg tags and press Refresh."
        end
        local empty = label(self.list, emptyText, 12)
        empty.Size = UDim2.new(1, -8, 0, 24)
    end
    self:_maybeSmartJoin()
end

-- Legacy parity (UNKNOWN.lua:2894): F toggles the panel; ignored while a
-- text box has focus; disconnected when the GUI is destroyed.
function FinderPanel:bindHotkey(userInputService: any, keyCode: any)
    local connection = userInputService.InputBegan:Connect(function(input, processed)
        if processed or userInputService:GetFocusedTextBox() then return end
        if input.KeyCode == keyCode then
            self.frame.Visible = not self.frame.Visible
        end
    end)
    self.gui.Destroying:Connect(function() connection:Disconnect() end)
end

return FinderPanel
