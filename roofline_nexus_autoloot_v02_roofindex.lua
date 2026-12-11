--[[
    ROOFLINE NEXUS | BUILDING + ROOF INDEX SCANNER
    By Halerax67 | v0.2

    Experimental client-side helper for RoofLine - PlaceId 101491736266699.
    v0.2 fixes landmark discovery by reading the game's RoofList / RoofPos
    attributes in addition to ProximityPrompts and ClickDetectors. It also
    searches named landmark models (Parus / Sails / Паруса).

    IMPORTANT:
    - Roof targets are map navigation anchors, not loot prompts.
    - A roof teleport may not award Roof Index credit; real walking may be
      required by the game's progression check.
    - Teleport / interaction behavior is not verified in a live server.
    - Roof Index rewards may require actual walking input; a direct warp may
      not award RF. Garage loot and roof-index RF are different systems.
    - Third-party executors and automation can violate Roblox Terms and may
      risk your account. Use only if you accept that risk.

    Controls:
      RightShift = show/hide menu
      F6         = start/stop route
      F7         = rescan map
]]

if game.PlaceId ~= 101491736266699 then
    warn("[RoofLine Nexus] This build targets RoofLine PlaceId 101491736266699.")
end

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

local THEME = {
    bg = Color3.fromRGB(17, 13, 27),
    panel = Color3.fromRGB(28, 21, 43),
    panel2 = Color3.fromRGB(39, 29, 58),
    panel3 = Color3.fromRGB(49, 36, 71),
    accent = Color3.fromRGB(179, 126, 255),
    accent2 = Color3.fromRGB(116, 87, 190),
    text = Color3.fromRGB(245, 239, 255),
    muted = Color3.fromRGB(174, 158, 196),
    green = Color3.fromRGB(115, 224, 171),
    red = Color3.fromRGB(255, 125, 145),
    yellow = Color3.fromRGB(255, 211, 125),
}

local State = {
    visible = true,
    running = false,
    scanning = false,
    autoInteract = true,
    includeSell = false,
    skipUnknown = true,
    stopOnFull = true,
    delay = 2.2,
    interactHold = 0.8,
    includeRoofIndex = true,
    approachDistance = 4.5,
    targets = {},
    targetOrder = {},
    selected = {},
    logs = {},
    processed = 0,
    lastError = "",
}

local function getGuiParent()
    if typeof(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then return hui end
    end
    return CoreGui
end

local GUI_PARENT = getGuiParent()
pcall(function()
    local old = GUI_PARENT:FindFirstChild("RoofLineNexusAutoLoot")
    if old then old:Destroy() end
end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "RoofLineNexusAutoLoot"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
ScreenGui.Parent = GUI_PARENT

local function make(className, props, parent)
    local obj = Instance.new(className)
    for k, v in pairs(props or {}) do
        pcall(function() obj[k] = v end)
    end
    obj.Parent = parent
    return obj
end

local function corner(parent, radius)
    return make("UICorner", {CornerRadius = UDim.new(0, radius or 12)}, parent)
end

local function stroke(parent, color, transparency, thickness)
    return make("UIStroke", {
        Color = color or THEME.accent,
        Transparency = transparency or 0.65,
        Thickness = thickness or 1,
    }, parent)
end

local function gradient(parent, c1, c2, rotation)
    return make("UIGradient", {
        Color = ColorSequence.new(c1 or THEME.panel2, c2 or THEME.panel),
        Rotation = rotation or 25,
    }, parent)
end

local function tween(obj, duration, props, style)
    local info = TweenInfo.new(duration or 0.2, style or Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
    local tw = TweenService:Create(obj, info, props)
    tw:Play()
    return tw
end

local Main = make("Frame", {
    Name = "Main",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(690, 475),
    BackgroundColor3 = THEME.bg,
    BackgroundTransparency = 0.07,
    BorderSizePixel = 0,
}, ScreenGui)
corner(Main, 18)
stroke(Main, THEME.accent, 0.45, 1.2)
gradient(Main, Color3.fromRGB(33, 23, 53), Color3.fromRGB(15, 12, 24), 35)

local Top = make("Frame", {
    Name = "TopBar",
    Size = UDim2.new(1, 0, 0, 64),
    BackgroundColor3 = THEME.panel2,
    BackgroundTransparency = 0.12,
    BorderSizePixel = 0,
}, Main)
corner(Top, 18)
make("Frame", {
    Position = UDim2.new(0, 0, 1, -18),
    Size = UDim2.new(1, 0, 0, 18),
    BackgroundColor3 = THEME.panel2,
    BorderSizePixel = 0,
}, Top)

local Brand = make("TextLabel", {
    Position = UDim2.fromOffset(20, 10),
    Size = UDim2.fromOffset(300, 27),
    BackgroundTransparency = 1,
    Text = "ROOFLINE  NEXUS",
    Font = Enum.Font.GothamBlack,
    TextSize = 21,
    TextColor3 = THEME.text,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Top)
local Subtitle = make("TextLabel", {
    Position = UDim2.fromOffset(21, 37),
    Size = UDim2.fromOffset(330, 16),
    BackgroundTransparency = 1,
    Text = "AUTO LOOT ROUTE SCANNER  •  BY HALERAX67",
    Font = Enum.Font.GothamMedium,
    TextSize = 9,
    TextColor3 = THEME.muted,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Top)

local StatusPill = make("TextLabel", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -58, 0.5, 0),
    Size = UDim2.fromOffset(105, 27),
    BackgroundColor3 = Color3.fromRGB(39, 73, 61),
    Text = "●  IDLE",
    Font = Enum.Font.GothamBold,
    TextSize = 10,
    TextColor3 = THEME.green,
    BorderSizePixel = 0,
}, Top)
corner(StatusPill, 9)

local Close = make("TextButton", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -15, 0.5, 0),
    Size = UDim2.fromOffset(29, 29),
    BackgroundColor3 = Color3.fromRGB(88, 47, 76),
    Text = "×",
    Font = Enum.Font.GothamBold,
    TextSize = 22,
    TextColor3 = THEME.text,
    BorderSizePixel = 0,
    AutoButtonColor = false,
}, Top)
corner(Close, 9)

local Sidebar = make("Frame", {
    Position = UDim2.fromOffset(14, 78),
    Size = UDim2.fromOffset(145, 382),
    BackgroundColor3 = THEME.panel,
    BackgroundTransparency = 0.1,
    BorderSizePixel = 0,
}, Main)
corner(Sidebar, 14)
stroke(Sidebar, THEME.accent2, 0.72, 1)

local Content = make("Frame", {
    Position = UDim2.fromOffset(172, 78),
    Size = UDim2.new(1, -186, 1, -93),
    BackgroundTransparency = 1,
}, Main)

local pageFrames = {}
local activePage = "Targets"

local function createPage(name)
    local page = make("Frame", {
        Name = name,
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
        Visible = false,
    }, Content)
    pageFrames[name] = page
    return page
end

local TargetsPage = createPage("Targets")
local SettingsPage = createPage("Settings")
local LogsPage = createPage("Logs")
TargetsPage.Visible = true

local function pageButton(text, y, pageName, icon)
    local b = make("TextButton", {
        Position = UDim2.fromOffset(10, y),
        Size = UDim2.new(1, -20, 0, 39),
        BackgroundColor3 = pageName == activePage and THEME.panel3 or THEME.panel,
        Text = (icon or "") .. "  " .. text,
        Font = Enum.Font.GothamSemibold,
        TextSize = 11,
        TextColor3 = pageName == activePage and THEME.text or THEME.muted,
        TextXAlignment = Enum.TextXAlignment.Left,
        BorderSizePixel = 0,
        AutoButtonColor = false,
    }, Sidebar)
    corner(b, 9)
    local pad = make("UIPadding", {PaddingLeft = UDim.new(0, 10)}, b)
    b.MouseButton1Click:Connect(function()
        activePage = pageName
        for name, frame in pairs(pageFrames) do frame.Visible = name == pageName end
        for _, child in ipairs(Sidebar:GetChildren()) do
            if child:IsA("TextButton") then
                local isActive = child == b
                tween(child, 0.16, {
                    BackgroundColor3 = isActive and THEME.panel3 or THEME.panel,
                    TextColor3 = isActive and THEME.text or THEME.muted,
                })
            end
        end
    end)
    return b
end

make("TextLabel", {
    Position = UDim2.fromOffset(17, 15),
    Size = UDim2.fromOffset(110, 17),
    BackgroundTransparency = 1,
    Text = "NAVIGATION",
    Font = Enum.Font.GothamBold,
    TextSize = 9,
    TextColor3 = THEME.muted,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Sidebar)
pageButton("Buildings", 43, "Targets", "⌂")
pageButton("Settings", 88, "Settings", "⚙")
pageButton("Activity Log", 133, "Logs", "◷")

local SideInfo = make("Frame", {
    Position = UDim2.fromOffset(10, 315),
    Size = UDim2.new(1, -20, 0, 55),
    BackgroundColor3 = THEME.panel2,
    BorderSizePixel = 0,
}, Sidebar)
corner(SideInfo, 10)
make("TextLabel", {
    Position = UDim2.fromOffset(9, 7), Size = UDim2.new(1, -18, 0, 15),
    BackgroundTransparency = 1, Text = "DISCOVERED", Font = Enum.Font.GothamBold,
    TextSize = 8, TextColor3 = THEME.muted, TextXAlignment = Enum.TextXAlignment.Left,
}, SideInfo)
local CountLabel = make("TextLabel", {
    Position = UDim2.fromOffset(9, 22), Size = UDim2.new(1, -18, 0, 23),
    BackgroundTransparency = 1, Text = "0 BUILDINGS", Font = Enum.Font.GothamBlack,
    TextSize = 14, TextColor3 = THEME.text, TextXAlignment = Enum.TextXAlignment.Left,
}, SideInfo)

local function label(parent, text, pos, size, color, textSize, font)
    return make("TextLabel", {
        Position = pos, Size = size, BackgroundTransparency = 1,
        Text = text, Font = font or Enum.Font.GothamSemibold,
        TextSize = textSize or 11, TextColor3 = color or THEME.text,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextWrapped = true,
    }, parent)
end

local function button(parent, text, pos, size, callback, color)
    local b = make("TextButton", {
        Position = pos, Size = size, BackgroundColor3 = color or THEME.panel3,
        Text = text, Font = Enum.Font.GothamBold, TextSize = 10,
        TextColor3 = THEME.text, BorderSizePixel = 0, AutoButtonColor = false,
    }, parent)
    corner(b, 9)
    stroke(b, THEME.accent, 0.78, 1)
    b.MouseEnter:Connect(function() tween(b, 0.13, {BackgroundColor3 = THEME.accent2}) end)
    b.MouseLeave:Connect(function() tween(b, 0.13, {BackgroundColor3 = color or THEME.panel3}) end)
    b.MouseButton1Click:Connect(function()
        if callback then callback(b) end
    end)
    return b
end

local function card(parent, pos, size)
    local c = make("Frame", {
        Position = pos, Size = size, BackgroundColor3 = THEME.panel,
        BackgroundTransparency = 0.08, BorderSizePixel = 0,
    }, parent)
    corner(c, 12)
    stroke(c, THEME.accent2, 0.78, 1)
    return c
end

-- TARGETS PAGE ---------------------------------------------------------------
local HeaderCard = card(TargetsPage, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 72))
label(HeaderCard, "BUILDING DISCOVERY", UDim2.fromOffset(13, 9), UDim2.new(1, -26, 0, 18), THEME.text, 13, Enum.Font.GothamBold)
label(HeaderCard, "Reads Roof Index landmarks + garage / loot interactions from the loaded map.", UDim2.fromOffset(13, 31), UDim2.new(1, -26, 0, 18), THEME.muted, 9)

local ScanButton = button(TargetsPage, "↻  RESCAN MAP", UDim2.new(1, -122, 0, 84), UDim2.fromOffset(122, 31), nil, THEME.accent2)
local TargetStatus = label(TargetsPage, "No scan yet. Press RESCAN MAP.", UDim2.fromOffset(0, 84), UDim2.new(1, -132, 0, 31), THEME.muted, 9)

local ListCard = card(TargetsPage, UDim2.fromOffset(0, 122), UDim2.new(1, 0, 1, -185))
label(ListCard, "DISCOVERED ROOFS, LANDMARKS & INTERACTABLES", UDim2.fromOffset(12, 8), UDim2.new(1, -24, 0, 18), THEME.text, 10, Enum.Font.GothamBold)
local TargetScroll = make("ScrollingFrame", {
    Position = UDim2.fromOffset(9, 32), Size = UDim2.new(1, -18, 1, -40),
    BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = 4, ScrollBarImageColor3 = THEME.accent,
    CanvasSize = UDim2.fromOffset(0, 0), AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, ListCard)
make("UIListLayout", {Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder}, TargetScroll)

local ControlRow = make("Frame", {
    Position = UDim2.new(0, 0, 1, -51), Size = UDim2.new(1, 0, 0, 43),
    BackgroundTransparency = 1,
}, TargetsPage)
local StartButton = button(ControlRow, "▶  START FARM", UDim2.fromOffset(0, 0), UDim2.new(0.49, -4, 1, 0), nil, Color3.fromRGB(60, 111, 87))
local StopButton = button(ControlRow, "■  STOP", UDim2.new(0.51, 4, 0, 0), UDim2.new(0.49, -4, 1, 0), nil, Color3.fromRGB(110, 54, 72))

-- SETTINGS PAGE --------------------------------------------------------------
local SettingsCard = card(SettingsPage, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 330))
label(SettingsCard, "ROUTE SETTINGS", UDim2.fromOffset(14, 12), UDim2.new(1, -28, 0, 22), THEME.text, 13, Enum.Font.GothamBold)

local function toggleRow(parent, y, title, description, initial, setter)
    label(parent, title, UDim2.fromOffset(14, y), UDim2.new(1, -100, 0, 18), THEME.text, 10, Enum.Font.GothamBold)
    label(parent, description, UDim2.fromOffset(14, y + 18), UDim2.new(1, -100, 0, 21), THEME.muted, 8)
    local b = make("TextButton", {
        Position = UDim2.new(1, -70, 0, y + 5), Size = UDim2.fromOffset(54, 24),
        BackgroundColor3 = initial and THEME.accent2 or THEME.panel3,
        Text = initial and "ON" or "OFF", Font = Enum.Font.GothamBold,
        TextSize = 9, TextColor3 = THEME.text, BorderSizePixel = 0,
        AutoButtonColor = false,
    }, parent)
    corner(b, 12)
    local value = initial
    b.MouseButton1Click:Connect(function()
        value = not value
        b.Text = value and "ON" or "OFF"
        tween(b, 0.16, {BackgroundColor3 = value and THEME.accent2 or THEME.panel3})
        setter(value)
    end)
    return b
end

toggleRow(SettingsCard, 48, "AUTO INTERACT", "Use detected prompt interaction when supported.", State.autoInteract, function(v) State.autoInteract = v end)
toggleRow(SettingsCard, 94, "INCLUDE SELL PROMPTS", "Also scan vendor / sell interactions (off by default).", State.includeSell, function(v) State.includeSell = v end)
toggleRow(SettingsCard, 140, "SKIP UNKNOWN PROMPTS", "Only process prompts matching loot / garage keywords.", State.skipUnknown, function(v) State.skipUnknown = v end)
toggleRow(SettingsCard, 186, "INCLUDE ROOF INDEX", "Add map-published roofs such as large landmarks to the list.", State.includeRoofIndex, function(v) State.includeRoofIndex = v end)

label(SettingsCard, "INTERACTION DELAY", UDim2.fromOffset(14, 237), UDim2.new(0, 180, 0, 18), THEME.text, 9, Enum.Font.GothamBold)
local DelayValue = label(SettingsCard, string.format("%.1fs", State.delay), UDim2.new(1, -75, 0, 237), UDim2.fromOffset(55, 18), THEME.accent, 10, Enum.Font.GothamBold)
local DelayMinus = button(SettingsCard, "−", UDim2.fromOffset(14, 260), UDim2.fromOffset(38, 27), function()
    State.delay = math.max(0.8, State.delay - 0.2)
    DelayValue.Text = string.format("%.1fs", State.delay)
end)
local DelayPlus = button(SettingsCard, "+", UDim2.fromOffset(59, 260), UDim2.fromOffset(38, 27), function()
    State.delay = math.min(8, State.delay + 0.2)
    DelayValue.Text = string.format("%.1fs", State.delay)
end)
label(SettingsCard, "Use slower timing if the prompt or door fails to register.", UDim2.fromOffset(109, 260), UDim2.new(1, -122, 0, 27), THEME.muted, 8)

local WarningCard = card(SettingsPage, UDim2.fromOffset(0, 345), UDim2.new(1, 0, 0, 48))
label(WarningCard, "NOTE: Roof Index credit may require real movement after landing.", UDim2.fromOffset(10, 5), UDim2.new(1, -20, 1, -10), THEME.yellow, 9, Enum.Font.GothamSemibold)

-- LOG PAGE -------------------------------------------------------------------
local LogCard = card(LogsPage, UDim2.fromOffset(0, 0), UDim2.new(1, 0, 1, 0))
label(LogCard, "ACTIVITY LOG", UDim2.fromOffset(12, 9), UDim2.new(1, -24, 0, 18), THEME.text, 11, Enum.Font.GothamBold)
local LogScroll = make("ScrollingFrame", {
    Position = UDim2.fromOffset(9, 32), Size = UDim2.new(1, -18, 1, -42),
    BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
    ScrollBarImageColor3 = THEME.accent, AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, LogCard)
make("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, LogScroll)

local function log(message, color)
    local timestamp = os.date("%H:%M:%S")
    local entry = timestamp .. "  " .. tostring(message)
    table.insert(State.logs, 1, entry)
    if #State.logs > 60 then table.remove(State.logs) end
    local line = make("TextLabel", {
        Size = UDim2.new(1, -8, 0, 25), BackgroundColor3 = THEME.panel2,
        BackgroundTransparency = 0.18, BorderSizePixel = 0,
        Text = entry, Font = Enum.Font.Code, TextSize = 9,
        TextColor3 = color or THEME.muted, TextXAlignment = Enum.TextXAlignment.Left,
    }, LogScroll)
    corner(line, 6)
    make("UIPadding", {PaddingLeft = UDim.new(0, 8)}, line)
    local children = {}
    for _, child in ipairs(LogScroll:GetChildren()) do
        if child:IsA("TextLabel") then table.insert(children, child) end
    end
    while #children > 35 do
        children[#children]:Destroy()
        table.remove(children)
    end
    LogScroll.CanvasPosition = Vector2.new(0, 0)
end

-- DRAG WINDOW ---------------------------------------------------------------
local dragging, dragStart, startPos
Top.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        startPos = Main.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then dragging = false end
        end)
    end
end)
UserInputService.InputChanged:Connect(function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
    end
end)

-- DISCOVERY ------------------------------------------------------------------
local KEYWORDS = {
    garage = {"garage", "storage", "workshop"},
    loot = {"loot", "search", "collect", "take", "steal", "open", "pickup", "pick up", "container", "crate", "box", "item"},
    sell = {"sell", "vendor", "buyer", "trade"},
}

local function containsAny(text, words)
    text = string.lower(tostring(text or ""))
    for _, word in ipairs(words) do
        if string.find(text, word, 1, true) then return true end
    end
    return false
end

local function promptPart(prompt)
    local parent = prompt and prompt.Parent
    if not parent then return nil end
    if parent:IsA("BasePart") then return parent end
    if parent:IsA("Attachment") and parent.Parent and parent.Parent:IsA("BasePart") then
        return parent.Parent
    end
    return parent:FindFirstAncestorWhichIsA("BasePart")
end

local function nearestModel(inst)
    local current = inst
    for _ = 1, 8 do
        if not current then break end
        if current:IsA("Model") then return current end
        current = current.Parent
    end
    return inst and inst.Parent or nil
end

local function classifyPrompt(prompt)
    local part = promptPart(prompt)
    local model = nearestModel(prompt)
    local bits = {
        prompt.Name,
        prompt.ActionText,
        prompt.ObjectText,
        part and part.Name,
        model and model.Name,
    }
    local text = table.concat(bits, " ")
    local actionText = string.lower(tostring(prompt.ActionText or ""))
    if containsAny(actionText, {"close", "lock", "exit", "shut"}) then return nil, text end
    if containsAny(text, KEYWORDS.sell) then return "SELL", text end
    if containsAny(text, KEYWORDS.garage) then return "GARAGE", text end
    if containsAny(text, KEYWORDS.loot) then return "LOOT", text end
    if not State.skipUnknown then return "OTHER", text end
    return nil, text
end

local function findClickDetectors()
    local found = {}
    for _, inst in ipairs(Workspace:GetDescendants()) do
        if inst:IsA("ClickDetector") then
            local p = inst.Parent
            local m = nearestModel(inst)
            local txt = (inst.Name .. " " .. (p and p.Name or "") .. " " .. (m and m.Name or ""))
            if containsAny(txt, {"garage", "loot", "search", "open", "sell", "crate", "box"}) then
                table.insert(found, {kind = "CLICK", object = inst, model = m, part = p})
            end
        end
    end
    return found
end

-- Roof Index / landmark discovery -------------------------------------------
-- RoofLine exposes its canonical roof checklist and map anchors as attributes.
-- This is the important difference from the old scanner, which only knew about
-- interaction prompts and therefore missed non-interactive towers such as Parus.
local function parseRoofIndex()
    local entries = {}
    local raw = Workspace:GetAttribute("RoofList")
    if type(raw) ~= "string" or raw == "" then
        return entries
    end

    for line in string.gmatch(raw, "[^\r\n]+") do
        local id, name, sub, tier, reward = line:match("^(.-)|(.-)|(.-)|(%d+)|(%d+)$")
        if id and id ~= "" then
            entries[#entries + 1] = {
                id = id,
                name = (name ~= "" and name) or id,
                sub = sub or "",
                tier = tonumber(tier) or 1,
                reward = tonumber(reward) or 0,
            }
        end
    end
    return entries
end

local function parseRoofPositions()
    local points = {}
    local raw = Workspace:GetAttribute("RoofPos")
    if type(raw) ~= "string" or raw == "" then
        return points
    end

    for line in string.gmatch(raw, "[^\r\n]+") do
        local id, x, z = line:match("^(.-)|(-?[%d%.]+)|(-?[%d%.]+)")
        if id and id ~= "" then
            points[id] = {x = tonumber(x), z = tonumber(z)}
        end
    end
    return points
end

local function isGroundLike(name)
    name = string.lower(tostring(name or ""))
    local words = {
        "otmostka", "grass", "asphalt", "ground", "road", "pavement",
        "sidewalk", "terrain", "дорога", "земля", "тротуар", "газон",
    }
    return containsAny(name, words)
end

local function findRoofPart(model)
    if not model then return nil end
    local bestRoof, bestRoofArea = nil, -1
    local fallback, fallbackY = nil, -math.huge

    for _, part in ipairs(model:GetDescendants()) do
        if part:IsA("BasePart") and part.CFrame.UpVector.Y > 0.7 then
            local lowered = string.lower(part.Name)
            local area = part.Size.X * part.Size.Z
            local roofLike = containsAny(lowered, {
                "roof", "rooftop", "deck", "parus", "sail", "крыша", "кровля", "площадка",
            })

            if roofLike and area > bestRoofArea then
                bestRoof, bestRoofArea = part, area
            end

            if not isGroundLike(lowered) and area >= 50 and part.Position.Y > 8 then
                if part.Position.Y > fallbackY then
                    fallback, fallbackY = part, part.Position.Y
                end
            end
        end
    end

    return bestRoof or fallback
end

local function findModelByMapId(id)
    local direct = Workspace:FindFirstChild(id)
    if direct and (direct:IsA("Model") or direct:IsA("Folder")) then
        return direct
    end

    local nested = Workspace:FindFirstChild(id, true)
    if nested and (nested:IsA("Model") or nested:IsA("Folder")) then
        return nested
    end
    return nil
end

local function roofAnchor(id, modelOverride)
    local model = modelOverride or findModelByMapId(id)
    local roofPart = findRoofPart(model)
    if roofPart then
        local top = roofPart.CFrame * Vector3.new(0, roofPart.Size.Y * 0.5, 0)
        return top, model
    end

    -- Some map versions publish only X/Z anchors; raycast down to the actual
    -- top surface so the fallback follows the currently loaded map geometry.
    local point = parseRoofPositions()[id]
    if not point or not point.x or not point.z then
        return nil, model
    end

    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = {LocalPlayer.Character}
    local hit = Workspace:Raycast(
        Vector3.new(point.x, 1200, point.z),
        Vector3.new(0, -2400, 0),
        params
    )
    if hit and hit.Position.Y > 5 then
        return hit.Position, model
    end
    return nil, model
end

local function getRoofsDone()
    local raw = LocalPlayer:GetAttribute("RoofsDone")
    if type(raw) ~= "string" or raw == "" then return {} end
    local ok, decoded = pcall(function()
        return game:GetService("HttpService"):JSONDecode(raw)
    end)
    if ok and type(decoded) == "table" then return decoded end
    return {}
end

local LANDMARK_NAME_HINTS = {"parus", "parusa", "sail", "sails", "парус", "Парус", "Паруса", "ПАРУС", "ПАРУСА"}
local function findNamedLandmarks(existingIds)
    local found = {}
    for _, inst in ipairs(Workspace:GetDescendants()) do
        if inst:IsA("Model") and containsAny(inst.Name, LANDMARK_NAME_HINTS) then
            local fullName = inst:GetFullName()
            if not existingIds[fullName] and not existingIds[inst.Name] then
                local point = roofAnchor(inst.Name, inst)
                found[#found + 1] = {
                    id = fullName,
                    name = inst.Name,
                    model = inst,
                    point = point,
                    source = "LANDMARK MODEL",
                }
                existingIds[fullName] = true
                existingIds[inst.Name] = true
            end
        end
    end
    return found
end

local function makeTargetKey(model, prompt)
    if model then
        local ok, fullName = pcall(function() return model:GetFullName() end)
        if ok then return fullName end
    end
    return prompt and prompt:GetFullName() or tostring(prompt)
end

local function clearTargetRows()
    for _, child in ipairs(TargetScroll:GetChildren()) do
        if child:IsA("Frame") or child:IsA("TextButton") then child:Destroy() end
    end
end

local function rebuildTargetRows()
    clearTargetRows()
    local order = 0
    for _, key in ipairs(State.targetOrder) do
        local target = State.targets[key]
        if target then
            order += 1
            local selected = State.selected[key] == true
            local row = make("Frame", {
                Size = UDim2.new(1, -4, 0, 56),
                BackgroundColor3 = selected and Color3.fromRGB(54, 39, 78) or THEME.panel2,
                BackgroundTransparency = 0.05,
                BorderSizePixel = 0,
                LayoutOrder = order,
            }, TargetScroll)
            corner(row, 9)
            local color = target.category == "SELL" and THEME.yellow
                or (target.category == "GARAGE" and THEME.accent
                or (target.category == "ROOF" and Color3.fromRGB(121, 190, 255) or THEME.green))
            make("Frame", {Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(3, 56), BackgroundColor3 = color, BorderSizePixel = 0}, row)
            label(row, target.name, UDim2.fromOffset(10, 5), UDim2.new(1, -102, 0, 18), THEME.text, 9, Enum.Font.GothamBold)

            local detail
            if target.category == "ROOF" then
                detail = target.details or "ROOF INDEX LANDMARK"
            else
                detail = string.format("%s  •  %d prompt(s)", target.category, #(target.prompts or {}))
            end
            label(row, detail, UDim2.fromOffset(10, 27), UDim2.new(1, -102, 0, 17), THEME.muted, 8)
            local selectButton = make("TextButton", {
                AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -7, 0.5, 0),
                Size = UDim2.fromOffset(78, 29), BackgroundColor3 = selected and THEME.accent2 or THEME.panel3,
                Text = selected and "SELECTED" or "SELECT", Font = Enum.Font.GothamBold,
                TextSize = 8, TextColor3 = THEME.text, BorderSizePixel = 0,
                AutoButtonColor = false,
            }, row)
            corner(selectButton, 8)
            selectButton.MouseButton1Click:Connect(function()
                State.selected[key] = not State.selected[key] or nil
                rebuildTargetRows()
            end)
        end
    end
    local selectedCount = 0
    for key, value in pairs(State.selected) do
        if value and State.targets[key] then selectedCount += 1 end
    end
    TargetStatus.Text = string.format("%d discovered  •  %d selected", #State.targetOrder, selectedCount)
    CountLabel.Text = tostring(#State.targetOrder) .. " TARGETS"
end

local function rescan()
    if State.scanning then return end
    State.scanning = true
    TargetStatus.Text = "Scanning RoofList / RoofPos + map interactions..."
    log("Scanning map roof index, landmarks and prompts", THEME.yellow)
    table.clear(State.targets)
    table.clear(State.targetOrder)

    local grouped = {}
    local totalPrompts = 0
    local roofCount = 0

    -- Canonical Roof Index metadata: this finds non-interactive landmark roofs
    -- which the old prompt-only scanner could never discover.
    local roofEntries = parseRoofIndex()
    local roofDone = getRoofsDone()
    local roofIds = {}
    if State.includeRoofIndex then
        for _, entry in ipairs(roofEntries) do
            local point, model = roofAnchor(entry.id)
            local key = "ROOF::" .. entry.id
            roofIds[entry.id] = true
            roofIds[entry.name] = true
            if model then
                roofIds[model.Name] = true
                roofIds[model:GetFullName()] = true
            end

            local done = roofDone[entry.id] == true
            local anchorState = point and (done and "DONE" or "NOT DONE") or "ANCHOR PENDING"
            State.targets[key] = {
                key = key,
                name = entry.name,
                category = "ROOF",
                prompts = {},
                roofId = entry.id,
                roofModel = model,
                roofPoint = point,
                tier = entry.tier,
                reward = entry.reward,
                details = string.format("ROOF INDEX  •  TIER %d  •  %d RF  •  %s", entry.tier, entry.reward, anchorState),
            }
            table.insert(State.targetOrder, key)
            roofCount += 1
            if not point then
                log("Roof listed but anchor not streamed yet: " .. tostring(entry.name) .. " [" .. tostring(entry.id) .. "]", THEME.yellow)
            end
        end

        -- Fallback for named landmark models such as Parus / Sails when the
        -- model exists in Workspace but is absent from the current RoofList.
        local namedLandmarks = findNamedLandmarks(roofIds)
        for _, landmark in ipairs(namedLandmarks) do
            local key = "LANDMARK::" .. landmark.id
            State.targets[key] = {
                key = key,
                name = landmark.name,
                category = "ROOF",
                prompts = {},
                roofId = landmark.name,
                roofModel = landmark.model,
                roofPoint = landmark.point,
                details = landmark.point and "NAMED MAP LANDMARK  •  MODEL ANCHOR" or "NAMED LANDMARK  •  ROOF PART NOT STREAMED",
            }
            table.insert(State.targetOrder, key)
            roofCount += 1
        end
    end

    -- Prompt / ClickDetector scanner remains for garages and loot containers.
    for _, inst in ipairs(Workspace:GetDescendants()) do
        if inst:IsA("ProximityPrompt") and inst.Enabled then
            local category, description = classifyPrompt(inst)
            if category and (category ~= "SELL" or State.includeSell) then
                local part = promptPart(inst)
                local model = nearestModel(inst)
                local key = makeTargetKey(model, inst)
                grouped[key] = grouped[key] or {
                    key = key,
                    model = model,
                    name = model and model.Name or (inst.ObjectText ~= "" and inst.ObjectText or inst.Name),
                    category = category,
                    prompts = {},
                }
                local target = grouped[key]
                if category == "GARAGE" then target.category = "GARAGE" end
                table.insert(target.prompts, {kind = "PROMPT", object = inst, part = part, description = description, category = category})
                totalPrompts += 1
            end
        end
    end

    for _, info in ipairs(findClickDetectors()) do
        local key = makeTargetKey(info.model, info.object)
        grouped[key] = grouped[key] or {
            key = key, model = info.model,
            name = info.model and info.model.Name or (info.part and info.part.Name or "Click Target"),
            category = "LOOT", prompts = {},
        }
        table.insert(grouped[key].prompts, info)
        totalPrompts += 1
    end

    for key, target in pairs(grouped) do
        local usable = {}
        for _, entry in ipairs(target.prompts) do
            if entry.object and entry.object.Parent then table.insert(usable, entry) end
        end
        if #usable > 0 then
            target.prompts = usable
            State.targets[key] = target
            table.insert(State.targetOrder, key)
        end
    end

    table.sort(State.targetOrder, function(a, b)
        local ta, tb = State.targets[a], State.targets[b]
        local priority = {ROOF = 1, GARAGE = 2, LOOT = 3, OTHER = 4, SELL = 5}
        local pa = priority[ta.category] or 9
        local pb = priority[tb.category] or 9
        if pa ~= pb then return pa < pb end
        return tostring(ta.name) < tostring(tb.name)
    end)

    -- Keep only selections that still exist after the scan.
    for key in pairs(State.selected) do
        if not State.targets[key] then State.selected[key] = nil end
    end
    rebuildTargetRows()
    State.scanning = false
    log(string.format("Scan complete: %d roof / landmark targets + %d interactable groups", roofCount, #State.targetOrder - roofCount), THEME.green)

    if #State.targetOrder == 0 then
        local rawRoofList = Workspace:GetAttribute("RoofList")
        if type(rawRoofList) ~= "string" or rawRoofList == "" then
            TargetStatus.Text = "RoofList not loaded yet. Wait for map streaming, then rescan."
            log("Workspace RoofList attribute is empty / unavailable", THEME.red)
        else
            TargetStatus.Text = "No roof anchors or matching loot prompts found. Check map streaming."
        end
    end
end

ScanButton.MouseButton1Click:Connect(rescan)

-- MOVEMENT / INTERACTION -----------------------------------------------------
local function getCharacterParts()
    local character = LocalPlayer.Character
    if not character then return nil end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root or humanoid.Health <= 0 then return nil end
    return character, humanoid, root
end

local function targetCFrame(part)
    if not part or not part:IsA("BasePart") then return nil end
    local point = part.Position + Vector3.new(0, 2.2, 0) + (part.CFrame.LookVector * State.approachDistance)
    return CFrame.lookAt(point, part.Position + Vector3.new(0, 1, 0))
end

local function teleportNear(part)
    local character, humanoid, root = getCharacterParts()
    if not character then return false, "Character unavailable" end
    local cf = targetCFrame(part)
    if not cf then return false, "Target part unavailable" end
    local ok, err = pcall(function()
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        root.CFrame = cf
    end)
    if not ok then return false, tostring(err) end
    return true
end

local function interactPrompt(prompt)
    if not prompt or not prompt.Parent or not prompt.Enabled then return false, "Prompt disabled / removed" end
    if typeof(fireproximityprompt) == "function" then
        local ok, err = pcall(function()
            fireproximityprompt(prompt, math.max(1, State.interactHold))
        end)
        if ok then return true end
        State.lastError = tostring(err)
    end

    -- Fallback to the client ProximityPrompt input API when available.
    local began = false
    local okBegin = pcall(function()
        prompt:InputHoldBegin()
        began = true
    end)
    if okBegin and began then
        task.wait(math.max(prompt.HoldDuration or 0, State.interactHold))
        pcall(function() prompt:InputHoldEnd() end)
        return true
    end
    return false, "Executor does not expose a working ProximityPrompt interaction method"
end

local function interactClick(clickDetector)
    if not clickDetector or not clickDetector.Parent then return false, "ClickDetector removed" end
    if typeof(fireclickdetector) == "function" then
        local ok = pcall(fireclickdetector, clickDetector)
        return ok, ok and nil or "fireclickdetector failed"
    end
    return false, "Executor has no fireclickdetector"
end

local function isInventoryLikelyFull()
    -- No verified inventory-full property is documented for the current alpha.
    -- This intentionally remains a no-op rather than guessing private values.
    return false
end

local function processTarget(target)
    if not target then return end
    log("Route → " .. target.name, THEME.accent)
    local processedHere = 0

    if target.category == "ROOF" then
        local point = target.roofPoint
        if not point then
            point = select(1, roofAnchor(target.roofId, target.roofModel))
        end
        local character = LocalPlayer.Character
        local humanoid = character and character:FindFirstChildOfClass("Humanoid")
        local root = character and character:FindFirstChild("HumanoidRootPart")
        if not point then
            log("Roof anchor missing: " .. tostring(target.name), THEME.red)
            return 0
        end
        if not (character and humanoid and humanoid.Health > 0 and root) then
            log("Character unavailable for roof navigation", THEME.red)
            return 0
        end

        local ok, err = pcall(function()
            character:PivotTo(CFrame.new(point + Vector3.new(0, 4, 0)))
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end)
        if ok then
            processedHere = 1
            State.processed += 1
            log("Arrived at roof landmark: " .. tostring(target.name), THEME.green)
            log("Walk across the roof manually if you need Roof Index credit", THEME.yellow)
        else
            log("Roof navigation failed: " .. tostring(err), THEME.red)
        end
        task.wait(State.delay)
        return processedHere
    end

    for _, entry in ipairs(target.prompts or {}) do
        if not State.running then break end
        local obj = entry.object
        local part = entry.part or promptPart(obj)
        if not obj or not obj.Parent or not part or not part.Parent then
            log("Skipped stale target in " .. target.name, THEME.yellow)
            continue
        end
        if entry.category == "SELL" and not State.includeSell then
            continue
        end
        if State.stopOnFull and isInventoryLikelyFull() then
            State.running = false
            log("Stopped: inventory may be full", THEME.red)
            break
        end

        local okTp, tpErr = teleportNear(part)
        if not okTp then
            log("Teleport failed: " .. tostring(tpErr), THEME.red)
            continue
        end
        task.wait(0.45)

        if State.autoInteract then
            local okInteract, interactErr
            if entry.kind == "CLICK" or obj:IsA("ClickDetector") then
                okInteract, interactErr = interactClick(obj)
            else
                okInteract, interactErr = interactPrompt(obj)
            end
            if okInteract then
                processedHere += 1
                State.processed += 1
                log("Interacted: " .. (obj.Name or "target"), THEME.green)
            else
                log("Interaction unavailable: " .. tostring(interactErr), THEME.yellow)
            end
        else
            log("Arrived near " .. (obj.Name or "target") .. " (auto-interact OFF)", THEME.muted)
        end
        task.wait(State.delay)
    end

    return processedHere
end

local function getSelectedTargets()
    local list = {}
    for _, key in ipairs(State.targetOrder) do
        if State.selected[key] and State.targets[key] then
            local target = State.targets[key]
            if target.category ~= "SELL" or State.includeSell then
                table.insert(list, target)
            end
        end
    end
    return list
end

local farmToken = 0
local function stopFarm(reason)
    State.running = false
    farmToken += 1
    StatusPill.Text = "●  IDLE"
    StatusPill.TextColor3 = THEME.green
    StatusPill.BackgroundColor3 = Color3.fromRGB(39, 73, 61)
    if reason then log(reason, THEME.yellow) end
end

local function startFarm()
    if State.running then return end
    local targets = getSelectedTargets()
    if #targets == 0 then
        log("Select at least one discovered building first", THEME.red)
        TargetStatus.Text = "Select one or more discovered buildings first."
        return
    end
    State.running = true
    farmToken += 1
    local myToken = farmToken
    StatusPill.Text = "●  RUNNING"
    StatusPill.TextColor3 = THEME.green
    StatusPill.BackgroundColor3 = Color3.fromRGB(39, 73, 61)
    log("Auto route started: " .. #targets .. " selected building(s)", THEME.green)

    task.spawn(function()
        local index = 1
        while State.running and farmToken == myToken do
            local currentTargets = getSelectedTargets()
            if #currentTargets == 0 then
                stopFarm("Stopped: no selected targets remain")
                break
            end
            if index > #currentTargets then index = 1 end
            processTarget(currentTargets[index])
            index += 1
            task.wait(0.5)
        end
        if farmToken == myToken then
            State.running = false
            StatusPill.Text = "●  IDLE"
            StatusPill.TextColor3 = THEME.green
            StatusPill.BackgroundColor3 = Color3.fromRGB(39, 73, 61)
        end
    end)
end

StartButton.MouseButton1Click:Connect(startFarm)
StopButton.MouseButton1Click:Connect(function() stopFarm("Farm stopped by user") end)

-- KEYBINDS / MENU ANIMATION --------------------------------------------------
local function setVisible(value)
    State.visible = value
    if value then
        Main.Visible = true
        Main.Size = UDim2.fromOffset(650, 445)
        tween(Main, 0.22, {Size = UDim2.fromOffset(690, 475)}, Enum.EasingStyle.Back)
    else
        tween(Main, 0.15, {Size = UDim2.fromOffset(650, 445)})
        task.delay(0.16, function()
            if not State.visible then Main.Visible = false end
        end)
    end
end

Close.MouseButton1Click:Connect(function() setVisible(false) end)
UserInputService.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Enum.KeyCode.RightShift then
        setVisible(not State.visible)
    elseif input.KeyCode == Enum.KeyCode.F6 then
        if State.running then stopFarm("F6: stopped") else startFarm() end
    elseif input.KeyCode == Enum.KeyCode.F7 then
        rescan()
    end
end)

-- CLEANUP / TELEMETRY --------------------------------------------------------
ScreenGui.Destroying:Connect(function()
    State.running = false
    farmToken += 1
end)

LocalPlayer.CharacterAdded:Connect(function()
    if State.running then
        stopFarm("Character respawned; route paused")
    end
end)

log("RoofLine Nexus loaded", THEME.green)
log("PlaceId: " .. tostring(game.PlaceId), THEME.muted)
log("Press F7 / RESCAN MAP to read RoofList, RoofPos and loot prompts", THEME.yellow)
log("Select a roof landmark (e.g. Parus) or a garage target, then START FARM", THEME.muted)

-- Run an initial scan after streaming settles. RoofList may arrive later through
-- streaming / map initialization, so rescan automatically when either attribute changes.
Workspace:GetAttributeChangedSignal("RoofList"):Connect(function()
    task.delay(0.6, function()
        if ScreenGui.Parent and not State.scanning then rescan() end
    end)
end)
Workspace:GetAttributeChangedSignal("RoofPos"):Connect(function()
    task.delay(0.6, function()
        if ScreenGui.Parent and not State.scanning then rescan() end
    end)
end)
task.delay(3, rescan)
