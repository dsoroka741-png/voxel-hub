--[[
    VOXEL HUB | custom build for Voxel Wars (Voxel Front)
    Version: 0.4
    UI: RightShift

    Target experience PlaceId: 78884249003161
    This is an independently written client-side script.
    Silent Aim targets the confirmed FireRifle remote payload only.
]]

--// Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local GuiService = game:GetService("GuiService")

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local PlaceId = game.PlaceId

--// Target guard (Voxel Wars by Voxel Front)
if PlaceId ~= 78884249003161 then
    warn("[VOXEL HUB] This build targets Voxel Wars by Voxel Front (PlaceId 78884249003161). Current PlaceId: " .. tostring(PlaceId))
    return
end

--// Stop a previous copy if the script is re-executed
local ENV = (type(getgenv) == "function" and getgenv()) or _G
if type(ENV.__VOXEL_HUB_CLEANUP) == "function" then
    pcall(ENV.__VOXEL_HUB_CLEANUP)
end

--// Configuration
local Config = {
    SilentAim = false,
    CameraAim = false,
    TriggerBot = false,
    TriggerRequiresRMB = false,
    TriggerDelay = 70,
    TriggerInterval = 120,
    TriggerRange = 700,
    WallCheck = true,
    TeamCheck = true,
    TargetPlayers = true,
    TargetBots = true,
    ShowFOV = true,
    ESPPlayers = true,
    ESPBots = true,
    ESPNames = true,
    ESPHealth = true,
    ESPDistance = true,
    ESPEnemyOnly = true,
    ESPMaxDistance = 2500,
    TargetPart = "Head",
    FOV = 160,
    HitChance = 100,
    Smoothness = 10,
}

local Connections = {}
local Alive = true
local SetStatus

local function track(connection)
    table.insert(Connections, connection)
    return connection
end

--// Small helpers
local function make(className, properties, parent)
    local object = Instance.new(className)
    for key, value in pairs(properties or {}) do
        object[key] = value
    end
    object.Parent = parent
    return object
end

local function addCorner(parent, radius)
    make("UICorner", { CornerRadius = UDim.new(0, radius or 10) }, parent)
end

local function addStroke(parent, color, transparency, thickness)
    make("UIStroke", {
        Color = color,
        Transparency = transparency or 0,
        Thickness = thickness or 1,
    }, parent)
end

local function tween(object, properties, duration)
    local info = TweenInfo.new(duration or 0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
    TweenService:Create(object, info, properties):Play()
end

--// Find Voxel game remotes
local VoxelFolder = ReplicatedStorage:FindFirstChild("Voxel")
local RemotesFolder = VoxelFolder and VoxelFolder:FindFirstChild("Remotes")
-- FireRifle is the confirmed rifle remote for this experience.
local FireRifle = RemotesFolder and RemotesFolder:FindFirstChild("FireRifle")
if FireRifle and not FireRifle:IsA("RemoteEvent") then
    FireRifle = nil
end

--// UI root
local UIParent
if type(gethui) == "function" then
    local ok, result = pcall(gethui)
    if ok and result then
        UIParent = result
    end
end
UIParent = UIParent or CoreGui

local oldGui = UIParent:FindFirstChild("VoxelHub_Custom")
if oldGui then
    oldGui:Destroy()
end

local Colors = {
    Background = Color3.fromRGB(9, 11, 18),
    Panel = Color3.fromRGB(15, 19, 30),
    PanelLight = Color3.fromRGB(22, 27, 42),
    PanelHover = Color3.fromRGB(31, 37, 56),
    Accent = Color3.fromRGB(153, 113, 255),
    Accent2 = Color3.fromRGB(63, 205, 255),
    AccentDark = Color3.fromRGB(91, 67, 179),
    Text = Color3.fromRGB(244, 246, 255),
    Muted = Color3.fromRGB(145, 154, 179),
    Green = Color3.fromRGB(85, 225, 163),
    Red = Color3.fromRGB(255, 101, 125),
    Border = Color3.fromRGB(43, 51, 74),
}

local Gui = make("ScreenGui", {
    Name = "VoxelHub_Custom",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, UIParent)

local Main = make("Frame", {
    Name = "Main",
    Size = UDim2.fromOffset(880, 580),
    Position = UDim2.new(0.5, -440, 0.5, -290),
    BackgroundColor3 = Colors.Background,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, Gui)
addCorner(Main, 18)
addStroke(Main, Colors.Border, 0.08, 1.2)
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(13, 17, 29)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 10, 17)),
    }),
    Rotation = 35,
}, Main)
local MainScale = make("UIScale", { Scale = 1 }, Main)
local function refreshUIScale()
    local currentCamera = workspace.CurrentCamera
    if not currentCamera then return end
    local viewport = currentCamera.ViewportSize
    MainScale.Scale = math.clamp(math.min(viewport.X / 1020, viewport.Y / 720), 0.72, 1)
end
refreshUIScale()

local Header = make("Frame", {
    Name = "Header",
    Size = UDim2.new(1, 0, 0, 76),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
}, Main)
addCorner(Header, 18)
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(24, 26, 47)),
        ColorSequenceKeypoint.new(0.55, Color3.fromRGB(18, 22, 37)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(15, 20, 31)),
    }),
    Rotation = 0,
}, Header)

make("Frame", {
    Position = UDim2.new(0, 0, 1, -15),
    Size = UDim2.new(1, 0, 0, 15),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
}, Header)

local LogoTile = make("Frame", {
    Position = UDim2.fromOffset(18, 15),
    Size = UDim2.fromOffset(46, 46),
    BackgroundColor3 = Colors.Accent,
    BorderSizePixel = 0,
}, Header)
addCorner(LogoTile, 13)
make("UIGradient", {
    Color = ColorSequence.new(Colors.Accent2, Colors.Accent),
    Rotation = 35,
}, LogoTile)
make("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "V",
    TextColor3 = Color3.new(1, 1, 1),
    TextSize = 25,
    Font = Enum.Font.GothamBlack,
}, LogoTile)

local AccentBar = make("Frame", {
    Position = UDim2.new(0, 0, 1, -2),
    Size = UDim2.new(1, 0, 0, 2),
    BackgroundColor3 = Colors.Accent,
    BorderSizePixel = 0,
}, Header)
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Colors.Accent2),
        ColorSequenceKeypoint.new(0.5, Colors.Accent),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(91, 89, 255)),
    }),
}, AccentBar)

local Title = make("TextLabel", {
    Position = UDim2.fromOffset(76, 15),
    Size = UDim2.fromOffset(260, 28),
    BackgroundTransparency = 1,
    Text = "VOXEL HUB  /  OVERDRIVE",
    TextColor3 = Colors.Text,
    TextSize = 19,
    Font = Enum.Font.GothamBlack,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Header)

make("TextLabel", {
    Position = UDim2.fromOffset(77, 43),
    Size = UDim2.fromOffset(300, 16),
    BackgroundTransparency = 1,
    Text = "CUSTOM CLIENT  •  VOXEL WARS  •  BUILD 0.4",
    TextColor3 = Colors.Muted,
    TextSize = 9,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Header)

local StatusPill = make("Frame", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -58, 0.5, 0),
    Size = UDim2.fromOffset(148, 30),
    BackgroundColor3 = Color3.fromRGB(20, 43, 39),
    BorderSizePixel = 0,
}, Header)
addCorner(StatusPill, 10)
local StatusDot = make("Frame", {
    Position = UDim2.fromOffset(11, 11),
    Size = UDim2.fromOffset(8, 8),
    BackgroundColor3 = Colors.Green,
    BorderSizePixel = 0,
}, StatusPill)
addCorner(StatusDot, 10)
local StatusLabel = make("TextLabel", {
    Position = UDim2.fromOffset(27, 0),
    Size = UDim2.new(1, -34, 1, 0),
    BackgroundTransparency = 1,
    Text = "INITIALIZING",
    TextColor3 = Colors.Green,
    TextSize = 9,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, StatusPill)

SetStatus = function(message, isError)
    if StatusLabel and StatusLabel.Parent then
        StatusLabel.Text = string.upper(tostring(message))
        StatusLabel.TextColor3 = isError and Colors.Red or Colors.Green
        StatusDot.BackgroundColor3 = isError and Colors.Red or Colors.Green
        StatusPill.BackgroundColor3 = isError and Color3.fromRGB(52, 27, 38) or Color3.fromRGB(20, 43, 39)
    end
end

local CloseButton = make("TextButton", {
    Position = UDim2.new(1, -42, 0, 24),
    Size = UDim2.fromOffset(26, 26),
    BackgroundColor3 = Colors.PanelLight,
    Text = "×",
    TextColor3 = Colors.Text,
    TextSize = 20,
    Font = Enum.Font.GothamMedium,
    AutoButtonColor = false,
}, Header)
addCorner(CloseButton, 8)

local Sidebar = make("Frame", {
    Position = UDim2.fromOffset(14, 90),
    Size = UDim2.new(0, 158, 1, -104),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
}, Main)
addCorner(Sidebar, 11)

local Content = make("Frame", {
    Position = UDim2.fromOffset(184, 90),
    Size = UDim2.new(1, -198, 1, -104),
    BackgroundColor3 = Colors.Panel,
    BorderSizePixel = 0,
}, Main)
addCorner(Content, 11)

local PageTitle = make("TextLabel", {
    Position = UDim2.fromOffset(20, 14),
    Size = UDim2.new(1, -36, 0, 26),
    BackgroundTransparency = 1,
    Text = "COMBAT",
    TextColor3 = Colors.Text,
    TextSize = 15,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Content)

local PageHint = make("TextLabel", {
    Position = UDim2.fromOffset(21, 42),
    Size = UDim2.new(1, -36, 0, 16),
    BackgroundTransparency = 1,
    Text = "Targeting and line-of-sight controls",
    TextColor3 = Colors.Muted,
    TextSize = 10,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Content)

local Pages = {}
local TabButtons = {}

make("TextLabel", {
    Position = UDim2.fromOffset(16, 13),
    Size = UDim2.new(1, -30, 0, 18),
    BackgroundTransparency = 1,
    Text = "WORKSPACE",
    TextColor3 = Colors.Muted,
    TextSize = 9,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Sidebar)

local function createPage(name)
    local page = make("ScrollingFrame", {
        Name = name,
        Position = UDim2.fromOffset(15, 70),
        Size = UDim2.new(1, -30, 1, -82),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 4,
        ScrollBarImageColor3 = Colors.Accent,
        ScrollBarImageTransparency = 0.15,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, Content)
    local layout = make("UIListLayout", {
        Padding = UDim.new(0, 8),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, page)
    make("UIPadding", {
        PaddingTop = UDim.new(0, 2),
        PaddingBottom = UDim.new(0, 8),
        PaddingRight = UDim.new(0, 5),
    }, page)
    Pages[name] = page
    return page
end

local CombatPage = createPage("Combat")
local VisualPage = createPage("Visuals")
local SettingsPage = createPage("Settings")

local function showPage(name)
    for pageName, page in pairs(Pages) do
        page.Visible = pageName == name
    end
    for tabName, button in pairs(TabButtons) do
        local selected = tabName == name
        tween(button, {
            BackgroundColor3 = selected and Colors.AccentDark or Colors.Panel,
            TextColor3 = selected and Colors.Text or Colors.Muted,
        }, 0.12)
    end
    PageTitle.Text = string.upper(name)
    if name == "Combat" then
        PageHint.Text = "TARGET ACQUISITION  /  AIM CONTROLS  /  LINE OF SIGHT"
    elseif name == "Visuals" then
        PageHint.Text = "PLAYER OVERLAYS  /  BOT OVERLAYS  /  RANGE"
    else
        PageHint.Text = "INTERFACE  /  KEYBINDS  /  DIAGNOSTICS"
    end
end

local function createTab(name, y)
    local tabGlyphs = { Combat = "◈", Visuals = "◎", Settings = "⚙" }
    local button = make("TextButton", {
        Position = UDim2.fromOffset(9, y),
        Size = UDim2.new(1, -18, 0, 43),
        BackgroundColor3 = Colors.Panel,
        Text = (tabGlyphs[name] or "•") .. "    " .. string.upper(name),
        TextColor3 = Colors.Muted,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
        AutoButtonColor = false,
    }, Sidebar)
    addCorner(button, 10)
    make("UIPadding", { PaddingLeft = UDim.new(0, 14) }, button)
    addStroke(button, Colors.Border, 0.72, 1)
    track(button.MouseEnter:Connect(function()
        if PageTitle.Text ~= string.upper(name) then
            tween(button, { BackgroundColor3 = Colors.PanelHover }, 0.12)
        end
    end))
    track(button.MouseLeave:Connect(function()
        if PageTitle.Text ~= string.upper(name) then
            tween(button, { BackgroundColor3 = Colors.Panel }, 0.12)
        end
    end))
    TabButtons[name] = button
    track(button.MouseButton1Click:Connect(function()
        showPage(name)
    end))
end

createTab("Combat", 42)
createTab("Visuals", 94)
createTab("Settings", 146)

local SidebarFooter = make("Frame", {
    AnchorPoint = Vector2.new(0, 1),
    Position = UDim2.new(0, 9, 1, -10),
    Size = UDim2.new(1, -18, 0, 58),
    BackgroundColor3 = Colors.PanelLight,
    BorderSizePixel = 0,
}, Sidebar)
addCorner(SidebarFooter, 10)
addStroke(SidebarFooter, Colors.Border, 0.78, 1)
make("TextLabel", {
    Position = UDim2.fromOffset(10, 8),
    Size = UDim2.new(1, -20, 0, 16),
    BackgroundTransparency = 1,
    Text = "VOXEL OVERDRIVE",
    TextColor3 = Colors.Text,
    TextSize = 9,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, SidebarFooter)
make("TextLabel", {
    Position = UDim2.fromOffset(10, 27),
    Size = UDim2.new(1, -20, 0, 14),
    BackgroundTransparency = 1,
    Text = "BUILD 0.4  •  CUSTOM",
    TextColor3 = Colors.Accent2,
    TextSize = 8,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Left,
}, SidebarFooter)

local function createRow(parent, height)
    local row = make("Frame", {
        Size = UDim2.new(1, -3, 0, height or 50),
        BackgroundColor3 = Colors.PanelLight,
        BorderSizePixel = 0,
    }, parent)
    addCorner(row, 11)
    addStroke(row, Colors.Border, 0.78, 1)
    track(row.MouseEnter:Connect(function()
        tween(row, { BackgroundColor3 = Colors.PanelHover }, 0.12)
    end))
    track(row.MouseLeave:Connect(function()
        tween(row, { BackgroundColor3 = Colors.PanelLight }, 0.12)
    end))
    return row
end

local function addToggle(parent, label, key, description)
    local row = createRow(parent, description and 54 or 46)
    make("TextLabel", {
        Position = UDim2.fromOffset(12, description and 7 or 0),
        Size = UDim2.new(1, -100, 0, description and 20 or 46),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Colors.Text,
        TextSize = 11,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = description and Enum.TextYAlignment.Bottom or Enum.TextYAlignment.Center,
    }, row)
    if description then
        make("TextLabel", {
            Position = UDim2.fromOffset(12, 29),
            Size = UDim2.new(1, -100, 0, 14),
            BackgroundTransparency = 1,
            Text = description,
            TextColor3 = Colors.Muted,
            TextSize = 9,
            Font = Enum.Font.Gotham,
            TextXAlignment = Enum.TextXAlignment.Left,
        }, row)
    end

    local button = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -13, 0.5, 0),
        Size = UDim2.fromOffset(48, 26),
        BackgroundColor3 = Config[key] and Colors.AccentDark or Colors.Background,
        Text = "",
        AutoButtonColor = false,
    }, row)
    addCorner(button, 20)
    local thumb = make("Frame", {
        AnchorPoint = Vector2.new(0, 0.5),
        Position = Config[key] and UDim2.new(1, -23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
        Size = UDim2.fromOffset(20, 20),
        BackgroundColor3 = Config[key] and Color3.new(1, 1, 1) or Colors.Muted,
        BorderSizePixel = 0,
    }, button)
    addCorner(thumb, 20)

    local function refresh()
        local enabled = Config[key]
        tween(button, { BackgroundColor3 = enabled and Colors.Accent or Colors.Background }, 0.14)
        tween(thumb, {
            Position = enabled and UDim2.new(1, -23, 0.5, 0) or UDim2.new(0, 3, 0.5, 0),
            BackgroundColor3 = enabled and Color3.new(1, 1, 1) or Colors.Muted,
        }, 0.14)
    end

    track(button.MouseButton1Click:Connect(function()
        Config[key] = not Config[key]
        refresh()
    end))
    return row
end

local function addSlider(parent, label, key, minimum, maximum, suffix)
    local row = createRow(parent, 64)
    make("TextLabel", {
        Position = UDim2.fromOffset(12, 7),
        Size = UDim2.new(1, -90, 0, 18),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Colors.Text,
        TextSize = 11,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)

    local valueLabel = make("TextLabel", {
        AnchorPoint = Vector2.new(1, 0),
        Position = UDim2.new(1, -12, 0, 7),
        Size = UDim2.fromOffset(65, 18),
        BackgroundTransparency = 1,
        TextColor3 = Colors.Accent,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Right,
    }, row)

    local trackBar = make("Frame", {
        Position = UDim2.fromOffset(12, 39),
        Size = UDim2.new(1, -24, 0, 7),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
    }, row)
    addCorner(trackBar, 6)

    local fill = make("Frame", {
        Size = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = Colors.Accent,
        BorderSizePixel = 0,
    }, trackBar)
    addCorner(fill, 6)
    make("UIGradient", { Color = ColorSequence.new(Colors.Accent2, Colors.Accent) }, fill)

    local knob = make("Frame", {
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.fromOffset(14, 14),
        BackgroundColor3 = Colors.Text,
        BorderSizePixel = 0,
    }, trackBar)
    addCorner(knob, 20)
    addStroke(knob, Colors.Accent, 0.08, 1.5)

    local function setValue(value)
        value = math.clamp(math.floor(value + 0.5), minimum, maximum)
        Config[key] = value
        local alpha = (value - minimum) / (maximum - minimum)
        fill.Size = UDim2.new(alpha, 0, 1, 0)
        knob.Position = UDim2.new(alpha, 0, 0.5, 0)
        valueLabel.Text = tostring(value) .. (suffix or "")
    end
    setValue(Config[key])

    local dragging = false
    local function updateFromX(x)
        local width = math.max(trackBar.AbsoluteSize.X, 1)
        local alpha = math.clamp((x - trackBar.AbsolutePosition.X) / width, 0, 1)
        setValue(minimum + (maximum - minimum) * alpha)
    end

    track(trackBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            updateFromX(input.Position.X)
        end
    end))
    track(UserInputService.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
            updateFromX(input.Position.X)
        end
    end))
    track(UserInputService.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
    return row
end

local function addChoice(parent, label, key, choices)
    local row = createRow(parent, 46)
    make("TextLabel", {
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -135, 1, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Colors.Text,
        TextSize = 11,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local button = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -11, 0.5, 0),
        Size = UDim2.fromOffset(118, 28),
        BackgroundColor3 = Colors.Background,
        Text = Config[key],
        TextColor3 = Colors.Accent,
        TextSize = 9,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
    }, row)
    addCorner(button, 8)
    addStroke(button, Colors.Border, 0.65, 1)
    track(button.MouseButton1Click:Connect(function()
        local index = table.find(choices, Config[key]) or 0
        index = (index % #choices) + 1
        Config[key] = choices[index]
        button.Text = Config[key]
    end))
    return row
end

--// Trigger engine diagnostics card
local triggerStatusCard = createRow(CombatPage, 66)
make("TextLabel", {
    Position = UDim2.fromOffset(13, 9),
    Size = UDim2.new(1, -26, 0, 16),
    BackgroundTransparency = 1,
    Text = "TRIGGER ENGINE  /  LIVE DIAGNOSTICS",
    TextColor3 = Colors.Accent2,
    TextSize = 9,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, triggerStatusCard)
local TriggerDiagLabel = make("TextLabel", {
    Position = UDim2.fromOffset(13, 29),
    Size = UDim2.new(1, -26, 0, 22),
    BackgroundTransparency = 1,
    Text = "INPUT: DETECTING  •  STATE: DISABLED",
    TextColor3 = Colors.Muted,
    TextSize = 10,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Left,
}, triggerStatusCard)

--// Combat controls
addToggle(CombatPage, "Silent Aim", "SilentAim", "Redirects supported weapon shot vectors")
addToggle(CombatPage, "Camera Aim", "CameraAim", "Hold RMB to smoothly track the selected target")
addToggle(CombatPage, "Triggerbot", "TriggerBot", "Auto-click when a valid enemy is directly under your crosshair")
addToggle(CombatPage, "Triggerbot: Hold RMB", "TriggerRequiresRMB", "Only activate while holding the right mouse button")
addSlider(CombatPage, "Trigger Delay", "TriggerDelay", 0, 400, " ms")
addSlider(CombatPage, "Trigger Interval", "TriggerInterval", 60, 500, " ms")
addSlider(CombatPage, "Trigger Range", "TriggerRange", 100, 3000, " studs")
addToggle(CombatPage, "Wall Check", "WallCheck", "Skip targets blocked by map geometry")
addToggle(CombatPage, "Team Check", "TeamCheck", "Ignore players and bots on your team")
addToggle(CombatPage, "Target Players", "TargetPlayers")
addToggle(CombatPage, "Target Bots", "TargetBots")
addChoice(CombatPage, "Aim Part", "TargetPart", { "Head", "UpperTorso", "HumanoidRootPart" })
addSlider(CombatPage, "FOV Radius", "FOV", 40, 500, " px")
addSlider(CombatPage, "Hit Chance", "HitChance", 1, 100, "%")
addSlider(CombatPage, "Camera Smoothness", "Smoothness", 1, 30, "x")
local aimHint = createRow(CombatPage, 52)
make("TextLabel", {
    Position = UDim2.fromOffset(12, 6),
    Size = UDim2.new(1, -24, 1, -12),
    BackgroundTransparency = 1,
    Text = "Close the menu with RightShift to arm the trigger. The ray follows the locked crosshair or live cursor and respects walls and team filtering.",
    TextColor3 = Colors.Muted,
    TextSize = 10,
    Font = Enum.Font.Gotham,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
}, aimHint)

--// Visual controls
addToggle(VisualPage, "Player ESP", "ESPPlayers", "Highlight real player characters")
addToggle(VisualPage, "Bot ESP", "ESPBots", "Highlight bot rigs from workspace.BotRigs")
addToggle(VisualPage, "Show Names", "ESPNames")
addToggle(VisualPage, "Show Health", "ESPHealth")
addToggle(VisualPage, "Show Distance", "ESPDistance")
addToggle(VisualPage, "Enemies Only", "ESPEnemyOnly", "Hide teammates when team data is available")
addToggle(VisualPage, "Show FOV Circle", "ShowFOV", "Draw the targeting radius around screen center")
addSlider(VisualPage, "ESP Max Distance", "ESPMaxDistance", 250, 5000, " studs")

local visualNote = createRow(VisualPage, 52)
make("TextLabel", {
    Position = UDim2.fromOffset(12, 6),
    Size = UDim2.new(1, -24, 1, -12),
    BackgroundTransparency = 1,
    Text = "Player and bot overlays use local Highlight + BillboardGui objects. FOV circle uses Drawing when supported by the executor.",
    TextColor3 = Colors.Muted,
    TextSize = 10,
    Font = Enum.Font.Gotham,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
}, visualNote)

--// Settings controls
local hotkeyRow = createRow(SettingsPage, 48)
make("TextLabel", {
    Position = UDim2.fromOffset(12, 0),
    Size = UDim2.new(1, -100, 1, 0),
    BackgroundTransparency = 1,
    Text = "Toggle menu",
    TextColor3 = Colors.Text,
    TextSize = 11,
    Font = Enum.Font.GothamSemibold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, hotkeyRow)
make("TextLabel", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -11, 0.5, 0),
    Size = UDim2.fromOffset(70, 25),
    BackgroundColor3 = Colors.Background,
    Text = "RIGHTSHIFT",
    TextColor3 = Colors.Accent,
    TextSize = 8,
    Font = Enum.Font.GothamBold,
}, hotkeyRow)
addCorner(hotkeyRow:FindFirstChildOfClass("TextLabel"), 7)

local unloadButton = make("TextButton", {
    Size = UDim2.new(1, -3, 0, 42),
    BackgroundColor3 = Color3.fromRGB(75, 35, 48),
    Text = "UNLOAD VOXEL HUB",
    TextColor3 = Colors.Text,
    TextSize = 10,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
}, SettingsPage)
addCorner(unloadButton, 8)

showPage("Combat")

--// Drag window
local draggingWindow = false
local dragInput
local dragStart
local startPosition

track(Header.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
        draggingWindow = true
        dragStart = input.Position
        startPosition = Main.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                draggingWindow = false
            end
        end)
    end
end))

track(Header.InputChanged:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
        dragInput = input
    end
end))

track(UserInputService.InputChanged:Connect(function(input)
    if draggingWindow and input == dragInput then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(
            startPosition.X.Scale,
            startPosition.X.Offset + delta.X,
            startPosition.Y.Scale,
            startPosition.Y.Offset + delta.Y
        )
    end
end))

local MenuOpen = true
local function setMenuOpen(open)
    MenuOpen = open
    Main.Visible = open
end

track(UserInputService.InputBegan:Connect(function(input, processed)
    if not processed and input.KeyCode == Enum.KeyCode.RightShift then
        setMenuOpen(not MenuOpen)
        if MenuOpen then refreshUIScale() end
    end
end))

if workspace.CurrentCamera then
    track(workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refreshUIScale))
end

track(CloseButton.MouseButton1Click:Connect(function()
    setMenuOpen(false)
end))

--// Target selection and wall visibility
local RayParams = RaycastParams.new()
RayParams.FilterType = Enum.RaycastFilterType.Exclude
RayParams.IgnoreWater = true

local function isAlive(model)
    if not model or not model:IsA("Model") or model:GetAttribute("Alive") == false then
        return false
    end
    local humanoid = model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildWhichIsA("Humanoid", true)
    if humanoid then
        return humanoid.Health > 0
    end
    local health = model:GetAttribute("Health") or model:GetAttribute("health")
    return type(health) == "number" and health > 0
end

local function teamName(value)
    if typeof(value) == "Instance" then
        return value.Name
    end
    return value ~= nil and tostring(value) or nil
end

local function isTeammate(player, model)
    if not Config.TeamCheck then
        return false
    end

    if player then
        return LocalPlayer.Team ~= nil and player.Team ~= nil
            and (player.Team == LocalPlayer.Team or player.Team.Name == LocalPlayer.Team.Name)
    end

    local botTeam = model and model:GetAttribute("Team")
    if botTeam == nil or LocalPlayer.Team == nil then
        return false
    end

    return teamName(botTeam) == LocalPlayer.Team.Name
end

local function getTargetPart(model)
    return model:FindFirstChild(Config.TargetPart)
        or model:FindFirstChild("UpperTorso")
        or model:FindFirstChild("HumanoidRootPart")
        or model:FindFirstChild("Head")
end

local function hasLineOfSight(origin, model, part)
    if not Config.WallCheck then
        return true
    end
    if not origin or not part then
        return false
    end

    -- Keep the target in the raycast. A clear shot must hit the target model first.
    RayParams.FilterDescendantsInstances = { LocalPlayer.Character }
    local direction = part.Position - origin
    if direction.Magnitude <= 0.01 then
        return true
    end

    local result = workspace:Raycast(origin, direction, RayParams)
    return result ~= nil and result.Instance:IsDescendantOf(model)
end

local function getBestTarget(origin)
    Camera = workspace.CurrentCamera
    if not Camera then
        return nil, nil
    end

    local center = Camera.ViewportSize / 2
    local bestModel, bestPart = nil, nil
    local bestDistance = Config.FOV

    local function consider(model, player)
        if not model or model == LocalPlayer.Character or not isAlive(model) then
            return
        end
        if player and player == LocalPlayer then
            return
        end
        if isTeammate(player, model) then
            return
        end

        local part = getTargetPart(model)
        if not part or not part:IsA("BasePart") then
            return
        end

        local screenPoint, onScreen = Camera:WorldToViewportPoint(part.Position)
        if not onScreen then
            return
        end

        local screenDistance = (Vector2.new(screenPoint.X, screenPoint.Y) - center).Magnitude
        if screenDistance >= bestDistance then
            return
        end

        if not hasLineOfSight(origin or Camera.CFrame.Position, model, part) then
            return
        end

        bestDistance = screenDistance
        bestModel = model
        bestPart = part
    end

    if Config.TargetPlayers then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                consider(player.Character, player)
            end
        end
    end

    if Config.TargetBots then
        local botFolder = workspace:FindFirstChild("BotRigs")
        if botFolder then
            for _, model in ipairs(botFolder:GetChildren()) do
                if model:IsA("Model") then
                    consider(model, nil)
                end
            end
        end
    end

    return bestModel, bestPart
end

--// Triggerbot: use the same screen point that the click API will click.
--// When the game locks the cursor, this is the viewport center. Otherwise it is the live mouse position.
local triggerCandidate = nil
local triggerCandidateSince = 0
local lastTriggerShot = 0
local triggerInputWarningShown = false
local triggerInputBackend = "unavailable"
local triggerLastReason = "WAITING FOR TARGET"

local function getTriggerInputBackend()
    if type(mouse1click) == "function" then
        return "mouse1click"
    end
    if type(mouse1press) == "function" and type(mouse1release) == "function" then
        return "mouse1press / release"
    end
    local ok, virtualInput = pcall(function()
        return game:GetService("VirtualInputManager")
    end)
    if ok and virtualInput then
        local methodOk, method = pcall(function()
            return virtualInput.SendMouseButtonEvent
        end)
        if methodOk and type(method) == "function" then
            return "VirtualInputManager"
        end
    end
    return "unavailable"
end

local function getTriggerScreenPoint()
    Camera = workspace.CurrentCamera
    if not Camera then
        return nil
    end

    if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
        return Camera.ViewportSize / 2
    end

    local mousePos = UserInputService:GetMouseLocation()
    local inset = GuiService:GetGuiInset()
    return Vector2.new(mousePos.X - inset.X, mousePos.Y - inset.Y)
end

local function resolveTargetFromHit(hitInstance)
    if not hitInstance then
        return nil, nil, false
    end

    local botFolder = workspace:FindFirstChild("BotRigs")
    local cursor = hitInstance
    while cursor and cursor ~= workspace do
        if cursor:IsA("Model") then
            local player = Players:GetPlayerFromCharacter(cursor)
            if player and player ~= LocalPlayer and cursor == player.Character then
                return cursor, player, false
            end

            if botFolder and cursor:IsDescendantOf(botFolder) and isAlive(cursor) then
                return cursor, nil, true
            end
        end
        cursor = cursor.Parent
    end

    return nil, nil, false
end

local function getCrosshairTarget()
    Camera = workspace.CurrentCamera
    if not Camera then
        return nil
    end

    local screenPoint = getTriggerScreenPoint()
    if not screenPoint then
        return nil
    end

    local ray = Camera:ViewportPointToRay(screenPoint.X, screenPoint.Y)
    RayParams.FilterDescendantsInstances = { LocalPlayer.Character, Camera }
    local result = workspace:Raycast(ray.Origin, ray.Direction * Config.TriggerRange, RayParams)
    if not result then
        triggerLastReason = "NO HIT ON CROSSHAIR"
        return nil
    end

    local model, player, isBot = resolveTargetFromHit(result.Instance)
    if not model or model == LocalPlayer.Character or not isAlive(model) then
        triggerLastReason = "CROSSHAIR ON MAP / OBJECT"
        return nil
    end
    if player and not Config.TargetPlayers then
        triggerLastReason = "PLAYER TARGETING OFF"
        return nil
    end
    if isBot and not Config.TargetBots then
        triggerLastReason = "BOT TARGETING OFF"
        return nil
    end
    if isTeammate(player, model) then
        triggerLastReason = "TEAMMATE BLOCKED"
        return nil
    end

    triggerLastReason = "TARGET: " .. (player and player.Name or model.Name)
    return model
end

local function sendTriggerClick()
    if type(mouse1click) == "function" then
        local ok, result = pcall(mouse1click)
        if ok and result ~= false then return true end
    end

    if type(mouse1press) == "function" and type(mouse1release) == "function" then
        local ok = pcall(mouse1press)
        if not ok then return false end
        task.delay(0.035, function()
            pcall(mouse1release)
        end)
        return true
    end

    local ok, virtualInput = pcall(function()
        return game:GetService("VirtualInputManager")
    end)
    if ok and virtualInput then
        local mousePos = UserInputService:GetMouseLocation()
        local pressed = pcall(function()
            virtualInput:SendMouseButtonEvent(mousePos.X, mousePos.Y, 0, true, game, 0)
        end)
        if not pressed then return false end
        task.delay(0.035, function()
            pcall(function()
                virtualInput:SendMouseButtonEvent(mousePos.X, mousePos.Y, 0, false, game, 0)
            end)
        end)
        return true
    end

    return false
end

triggerInputBackend = getTriggerInputBackend()

local function updateTriggerbot(now)
    if not Config.TriggerBot or not Alive then
        triggerCandidate = nil
        triggerCandidateSince = 0
        triggerLastReason = Config.TriggerBot and "SCRIPT UNLOADING" or "DISABLED"
        return
    end
    if MenuOpen then
        triggerCandidate = nil
        triggerCandidateSince = 0
        triggerLastReason = "CLOSE MENU WITH RIGHTSHIFT"
        return
    end
    if UserInputService:GetFocusedTextBox() then
        triggerCandidate = nil
        triggerCandidateSince = 0
        triggerLastReason = "TEXTBOX FOCUSED"
        return
    end
    if Config.TriggerRequiresRMB and not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
        triggerCandidate = nil
        triggerCandidateSince = 0
        triggerLastReason = "HOLD RMB TO ARM"
        return
    end

    local model = getCrosshairTarget()
    if not model then
        triggerCandidate = nil
        triggerCandidateSince = 0
        return
    end

    if model ~= triggerCandidate then
        triggerCandidate = model
        triggerCandidateSince = now
    end

    local delaySeconds = math.max(Config.TriggerDelay, 0) / 1000
    local intervalSeconds = math.max(Config.TriggerInterval, 60) / 1000
    if now - triggerCandidateSince < delaySeconds then
        triggerLastReason = "TARGET ACQUIRED / DELAY"
        return
    end
    if now - lastTriggerShot < intervalSeconds then
        triggerLastReason = "TARGET ACQUIRED / COOLDOWN"
        return
    end

    if triggerInputBackend == "unavailable" then
        triggerInputBackend = getTriggerInputBackend()
    end
    local clicked = sendTriggerClick()
    if clicked then
        lastTriggerShot = now
        triggerLastReason = "FIRED AT " .. model.Name
    elseif not triggerInputWarningShown then
        triggerInputWarningShown = true
        triggerLastReason = "NO EXECUTOR MOUSE INPUT API"
        warn("[VOXEL HUB] Triggerbot found a target but cannot click: this executor does not expose a working mouse input function.")
    end
end

--// Executor Drawing FOV circle (optional)
local FOVCircle
if type(Drawing) == "table" and type(Drawing.new) == "function" then
    local ok, circle = pcall(Drawing.new, "Circle")
    if ok and circle then
        FOVCircle = circle
        FOVCircle.Visible = false
        FOVCircle.Thickness = 1.5
        FOVCircle.NumSides = 64
        FOVCircle.Radius = Config.FOV
        FOVCircle.Filled = false
        FOVCircle.Transparency = 1
        FOVCircle.Color = Colors.Accent
    end
end

--// Silent Aim shot redirection
-- The confirmed FireRifle payload uses args[1] = muzzle position and args[2] = shot direction.
-- Only the direction vector is changed; all other remote arguments are preserved.
local function rewriteShot(args)
    if not Config.SilentAim then
        return
    end
    if typeof(args[1]) ~= "Vector3" or typeof(args[2]) ~= "Vector3" then
        return
    end
    if math.random(1, 100) > Config.HitChance then
        return
    end

    local _, part = getBestTarget(args[1])
    if not part then
        return
    end

    local direction = part.Position - args[1]
    if direction.Magnitude > 0.01 then
        args[2] = direction.Unit
    end
end

local HookInstalled = false
if FireRifle
    and type(hookmetamethod) == "function"
    and type(newcclosure) == "function"
    and type(getnamecallmethod) == "function" then

    local oldNamecall
    local ok, result = pcall(function()
        oldNamecall = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
            local method = getnamecallmethod()
            local fromExecutor = type(checkcaller) == "function" and checkcaller()

            if self == FireRifle and method == "FireServer" and Config.SilentAim and not fromExecutor then
                local args = { ... }
                local argumentCount = select("#", ...)
                pcall(rewriteShot, args)
                return oldNamecall(self, (table.unpack or unpack)(args, 1, argumentCount))
            end

            return oldNamecall(self, ...)
        end))
    end)

    HookInstalled = ok and type(oldNamecall) == "function" and result ~= nil
end

--// Player + bot ESP
local ESPObjects = {}

local function espColor(player, model)
    if player and player.Team then
        return player.Team.TeamColor.Color
    end

    local value = model and model:GetAttribute("Team")
    local name = string.lower(teamName(value) or "")
    if string.find(name, "blue", 1, true) then
        return Color3.fromRGB(75, 155, 255)
    elseif string.find(name, "red", 1, true) then
        return Color3.fromRGB(255, 91, 105)
    end
    return Colors.Accent
end

local function getRoot(model)
    return model and (model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso"))
end

local function clearESP(model)
    local data = ESPObjects[model]
    if not data then return end
    for _, key in ipairs({ "Highlight", "Billboard" }) do
        local object = data[key]
        if object then
            pcall(function() object:Destroy() end)
        end
    end
    ESPObjects[model] = nil
end

local function ensureESP(model, player)
    if ESPObjects[model] then
        ESPObjects[model].Player = player
        return ESPObjects[model]
    end

    local highlight = Instance.new("Highlight")
    highlight.Name = "VoxelHub_ESP_Highlight"
    highlight.Adornee = model
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.FillTransparency = 0.72
    highlight.OutlineTransparency = 0.05
    highlight.Parent = model

    local billboard = Instance.new("BillboardGui")
    billboard.Name = "VoxelHub_ESP_Info"
    billboard.Size = UDim2.fromOffset(170, 44)
    billboard.StudsOffset = Vector3.new(0, 3.2, 0)
    billboard.AlwaysOnTop = true
    billboard.LightInfluence = 0
    billboard.Parent = model

    local label = Instance.new("TextLabel")
    label.Name = "Info"
    label.Size = UDim2.fromScale(1, 1)
    label.BackgroundTransparency = 1
    label.TextColor3 = Colors.Text
    label.TextStrokeTransparency = 0.2
    label.TextStrokeColor3 = Color3.new(0, 0, 0)
    label.Font = Enum.Font.GothamBold
    label.TextSize = 11
    label.TextWrapped = true
    label.Parent = billboard

    local data = { Highlight = highlight, Billboard = billboard, Label = label, Player = player }
    ESPObjects[model] = data
    return data
end

local function updateOneESP(model, player, isBot)
    if not model or model == LocalPlayer.Character or not isAlive(model) then
        if model then clearESP(model) end
        return
    end
    if player and not Config.ESPPlayers then clearESP(model); return end
    if isBot and not Config.ESPBots then clearESP(model); return end
    if Config.ESPEnemyOnly and isTeammate(player, model) then clearESP(model); return end

    local root = getRoot(model)
    local head = model:FindFirstChild("Head") or root
    local localRoot = getRoot(LocalPlayer.Character)
    if not root or not head or not localRoot then
        clearESP(model)
        return
    end

    local distance = (root.Position - localRoot.Position).Magnitude
    if distance > Config.ESPMaxDistance then
        clearESP(model)
        return
    end

    local color = espColor(player, model)
    local data = ensureESP(model, player)
    data.Highlight.Adornee = model
    data.Highlight.FillColor = color
    data.Highlight.OutlineColor = color
    data.Billboard.Adornee = head

    local lines = {}
    if Config.ESPNames then
        table.insert(lines, player and player.DisplayName or model.Name)
    end
    if Config.ESPHealth then
        local humanoid = model:FindFirstChildOfClass("Humanoid")
        if humanoid then
            table.insert(lines, string.format("HP %d/%d", math.max(0, math.floor(humanoid.Health + 0.5)), math.floor(humanoid.MaxHealth + 0.5)))
        end
    end
    if Config.ESPDistance then
        table.insert(lines, string.format("%.0f studs", distance))
    end
    data.Label.Text = table.concat(lines, "  |  ")
    data.Label.TextColor3 = color
end

local function updateESP()
    local seen = {}

    if Config.ESPPlayers then
        for _, player in ipairs(Players:GetPlayers()) do
            if player ~= LocalPlayer and player.Character then
                seen[player.Character] = true
                updateOneESP(player.Character, player, false)
            end
        end
    end

    if Config.ESPBots then
        local botFolder = workspace:FindFirstChild("BotRigs")
        if botFolder then
            for _, model in ipairs(botFolder:GetChildren()) do
                if model:IsA("Model") then
                    seen[model] = true
                    updateOneESP(model, nil, true)
                end
            end
        end
    end

    for model in pairs(ESPObjects) do
        if not seen[model] or not model.Parent then
            clearESP(model)
        end
    end
end

--// Runtime loop: FOV circle + optional camera aim
local lastESPUpdate = 0
track(RunService.RenderStepped:Connect(function()
    if not Alive then
        return
    end

    if os.clock() - lastESPUpdate >= 0.20 then
        lastESPUpdate = os.clock()
        pcall(updateESP)
    end

    Camera = workspace.CurrentCamera
    if not Camera then
        return
    end

    if FOVCircle then
        FOVCircle.Position = Camera.ViewportSize / 2
        FOVCircle.Radius = Config.FOV
        FOVCircle.Visible = Config.ShowFOV and (Config.SilentAim or Config.CameraAim or Config.TriggerBot)
    end

    updateTriggerbot(os.clock())
    if TriggerDiagLabel and TriggerDiagLabel.Parent then
        local inputLabel = triggerInputBackend == "unavailable" and "NO INPUT API" or triggerInputBackend
        TriggerDiagLabel.Text = "INPUT: " .. string.upper(inputLabel) .. "   •   " .. string.upper(triggerLastReason)
        TriggerDiagLabel.TextColor3 = triggerInputBackend == "unavailable" and Colors.Red or (Config.TriggerBot and Colors.Green or Colors.Muted)
    end

    if Config.CameraAim and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
        local model, part = getBestTarget(Camera.CFrame.Position)
        if model and part then
            local goal = CFrame.lookAt(Camera.CFrame.Position, part.Position)
            local alpha = math.clamp(1 / math.max(Config.Smoothness, 1), 0.025, 0.75)
            Camera.CFrame = Camera.CFrame:Lerp(goal, alpha)
        end
    end
end))

--// Unload / cleanup
local function cleanup()
    if not Alive then
        return
    end
    Alive = false

    for _, connection in ipairs(Connections) do
        pcall(function()
            connection:Disconnect()
        end)
    end
    table.clear(Connections)

    for model in pairs(ESPObjects) do
        clearESP(model)
    end

    if FOVCircle then
        pcall(function()
            FOVCircle:Remove()
        end)
        FOVCircle = nil
    end

    if Gui then
        pcall(function()
            Gui:Destroy()
        end)
    end

    if ENV.__VOXEL_HUB_CLEANUP == cleanup then
        ENV.__VOXEL_HUB_CLEANUP = nil
    end
end

ENV.__VOXEL_HUB_CLEANUP = cleanup

track(unloadButton.MouseButton1Click:Connect(cleanup))

if not VoxelFolder or not RemotesFolder then
    SetStatus("Voxel remotes not found", true)
elseif not FireRifle then
    SetStatus("FireRifle remote not found", true)
elseif HookInstalled then
    SetStatus("Ready  /  RightShift", false)
else
    SetStatus("Aim + ESP / no silent hook", true)
end

print("[VOXEL HUB v0.4] Loaded. RightShift opens/closes the menu. Triggerbot ray follows the locked crosshair or live cursor.")
