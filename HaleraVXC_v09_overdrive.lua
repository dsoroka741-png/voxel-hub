--[[
    HaleraVXC | custom client overlay for Voxel Wars (Voxel Front)
    Version: 0.9 LIQUID GLASS OVERDRIVE EXECUTOR EDITION
    UI: RightShift

    Target experience PlaceId: 78884249003161
    This is an independently written client-side script.
    Existing client-side aim/ESP modules retained from v0.7.
    Air Watch is local detection/alerts only; no auto-fire or missile remote.
    Credits: Halerax67.
]]

--// Services
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local CoreGui = game:GetService("CoreGui")
local Lighting = game:GetService("Lighting")
local Workspace = workspace

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera
local PlaceId = game.PlaceId

--// Target guard (Voxel Wars by Voxel Front)
if PlaceId ~= 78884249003161 then
    warn("[HaleraVXC] This build targets Voxel Wars by Voxel Front (PlaceId 78884249003161). Current PlaceId: " .. tostring(PlaceId))
    return
end

--// Stop a previous copy if the script is re-executed
local ENV = (type(getgenv) == "function" and getgenv()) or _G
if type(ENV.__HALERAVXC_CLEANUP) == "function" then
    pcall(ENV.__HALERAVXC_CLEANUP)
end

--// Configuration
local Config = {
    SilentAim = false,
    CameraAim = true,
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
    ESPBoxes = true,
    ESPTracers = true,
    ESPHighlight = true,
    ESPHealthBar = true,
    ESPMaxDistance = 2500,
    PurpleSky = false,
    PotatoMode = false,
    TargetPart = "Head",
    FOV = 160,
    HitChance = 100,
    Smoothness = 10,
    AirWatch = true,
    AirAlerts = true,
    AirMaxDistance = 4500,
    FPSCounter = true,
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

local oldGui = UIParent:FindFirstChild("HaleraVXC_Main")
if oldGui then
    oldGui:Destroy()
end

local Colors = {
    Background = Color3.fromRGB(15, 10, 28),
    Panel = Color3.fromRGB(30, 22, 48),
    PanelLight = Color3.fromRGB(43, 31, 66),
    PanelHover = Color3.fromRGB(62, 43, 91),
    Accent = Color3.fromRGB(195, 151, 255),
    Accent2 = Color3.fromRGB(130, 220, 255),
    AccentDark = Color3.fromRGB(123, 80, 183),
    Text = Color3.fromRGB(249, 246, 255),
    Muted = Color3.fromRGB(156, 145, 180),
    Green = Color3.fromRGB(116, 235, 190),
    Red = Color3.fromRGB(255, 105, 143),
    Border = Color3.fromRGB(173, 139, 220),
}

--// Always-on performance HUD (top-right, independent from the menu).
local FPSPanel = make("Frame", {
    Name = "HaleraVXC_FPSPanel",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -18, 0, 18),
    Size = UDim2.fromOffset(176, 54),
    BackgroundColor3 = Color3.fromRGB(20, 15, 33),
    BackgroundTransparency = 0.16,
    BorderSizePixel = 0,
    Visible = Config.FPSCounter,
    ZIndex = 30,
}, OverlayGui)
addCorner(FPSPanel, 13)
addStroke(FPSPanel, Colors.Border, 0.38, 1.2)
make("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(43, 29, 66), Color3.fromRGB(16, 13, 27)),
    Rotation = 0,
}, FPSPanel)
local FPSAccent = make("Frame", {
    Position = UDim2.fromOffset(0, 0),
    Size = UDim2.new(0, 3, 1, 0),
    BackgroundColor3 = Colors.Accent,
    BorderSizePixel = 0,
}, FPSPanel)
addCorner(FPSAccent, 5)
local FPSCaption = make("TextLabel", {
    Position = UDim2.fromOffset(13, 6),
    Size = UDim2.fromOffset(48, 12),
    BackgroundTransparency = 1,
    Text = "FPS",
    TextColor3 = Colors.Muted,
    TextSize = 9,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 31,
}, FPSPanel)
local FPSValue = make("TextLabel", {
    Position = UDim2.fromOffset(12, 17),
    Size = UDim2.fromOffset(76, 29),
    BackgroundTransparency = 1,
    Text = "--",
    TextColor3 = Colors.Green,
    TextSize = 25,
    Font = Enum.Font.GothamBlack,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 31,
}, FPSPanel)
local FPSFrameTime = make("TextLabel", {
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -10, 1, -7),
    Size = UDim2.fromOffset(70, 13),
    BackgroundTransparency = 1,
    Text = "-- ms",
    TextColor3 = Colors.Muted,
    TextSize = 8,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Right,
    ZIndex = 31,
}, FPSPanel)
local FPSBars = {}
for i = 1, 18 do
    local bar = make("Frame", {
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 96 + (i - 1) * 4, 0, 29),
        Size = UDim2.fromOffset(2, 5),
        BackgroundColor3 = Colors.Accent,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
    }, FPSPanel)
    addCorner(bar, 2)
    FPSBars[i] = bar
end
local FPSHistory = {}
local FPSFrames, FPSElapsed, FPSSmoothed = 0, 0, 60

local Gui = make("ScreenGui", {
    Name = "HaleraVXC_Main",
    DisplayOrder = 9999,
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, UIParent)

-- Local glass blur behind the panel; it fades with the menu and is removed on unload.
local GlassBlur = make("BlurEffect", {
    Name = "HaleraVXC_GlassBlur",
    Size = 0,
    Enabled = true,
}, Lighting)

local oldOverlay = UIParent:FindFirstChild("HaleraVXC_Overlay")
if oldOverlay then oldOverlay:Destroy() end
local OverlayGui = make("ScreenGui", {
    Name = "HaleraVXC_Overlay",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 9998,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, UIParent)

local Main = make("Frame", {
    Name = "Main",
    Size = UDim2.fromOffset(960, 630),
    Position = UDim2.new(0.5, -480, 0.5, -315),
    BackgroundColor3 = Colors.Background,
    BackgroundTransparency = 0.16,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, Gui)
addCorner(Main, 23)
addStroke(Main, Colors.Border, 0.22, 1.6)
local MainGlow = make("Frame", {
    Name = "TopGlow",
    Position = UDim2.new(0, 0, 0, 0),
    Size = UDim2.new(1, 0, 0, 150),
    BackgroundColor3 = Color3.fromRGB(93, 52, 151),
    BackgroundTransparency = 0.82,
    BorderSizePixel = 0,
    ZIndex = 1,
}, Main)
addCorner(MainGlow, 20)
make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(112, 77, 173)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(14, 10, 23)),
    }),
    Transparency = NumberSequence.new({
        NumberSequenceKeypoint.new(0, 0.18),
        NumberSequenceKeypoint.new(1, 1),
    }),
    Rotation = 90,
}, MainGlow)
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
    MainScale.Scale = math.clamp(math.min(viewport.X / 1100, viewport.Y / 790), 0.72, 1)
end
refreshUIScale()

local Header = make("Frame", {
    Name = "Header",
    Size = UDim2.new(1, 0, 0, 82),
    BackgroundColor3 = Colors.Panel,
    BackgroundTransparency = 0.22,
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
    BackgroundTransparency = 0.24,
    BorderSizePixel = 0,
}, Header)

local LogoTile = make("Frame", {
    Position = UDim2.fromOffset(19, 17),
    Size = UDim2.fromOffset(48, 48),
    BackgroundColor3 = Colors.Accent,
    BorderSizePixel = 0,
}, Header)
addCorner(LogoTile, 15)
local LogoGradient = make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Colors.Accent2),
        ColorSequenceKeypoint.new(0.55, Colors.Accent),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(226, 130, 255)),
    }),
    Rotation = 35,
}, LogoTile)
addStroke(LogoTile, Color3.fromRGB(220, 190, 255), 0.35, 1)
make("TextLabel", {
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    Text = "H",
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
local AccentGradient = make("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Colors.Accent2),
        ColorSequenceKeypoint.new(0.5, Colors.Accent),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(238, 121, 255)),
    }),
    Rotation = 0,
}, AccentBar)
track(RunService.RenderStepped:Connect(function(dt)
    if Alive and AccentGradient and AccentGradient.Parent then
        AccentGradient.Offset = Vector2.new((os.clock() * 0.12) % 1, 0)
        AccentGradient.Rotation = (os.clock() * 18) % 360
    end
    if Alive and LogoGradient and LogoGradient.Parent then
        LogoGradient.Rotation = (os.clock() * 24) % 360
    end
end))

local Title = make("TextLabel", {
    Position = UDim2.fromOffset(78, 13),
    Size = UDim2.fromOffset(330, 30),
    BackgroundTransparency = 1,
    Text = "HALERAVXC  /  LIQUID GLASS",
    TextColor3 = Colors.Text,
    TextSize = 21,
    Font = Enum.Font.GothamBlack,
    TextXAlignment = Enum.TextXAlignment.Left,
}, Header)

make("TextLabel", {
    Position = UDim2.fromOffset(79, 45),
    Size = UDim2.fromOffset(330, 17),
    BackgroundTransparency = 1,
    Text = "VOXEL WARS  •  BY HALERAX67  •  BUILD 0.9",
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
addStroke(CloseButton, Colors.Border, 0.45, 1)
track(CloseButton.MouseEnter:Connect(function()
    tween(CloseButton, {BackgroundColor3 = Color3.fromRGB(92, 40, 75), TextColor3 = Colors.Red}, 0.12)
end))
track(CloseButton.MouseLeave:Connect(function()
    tween(CloseButton, {BackgroundColor3 = Colors.PanelLight, TextColor3 = Colors.Text}, 0.12)
end))

local Sidebar = make("Frame", {
    Position = UDim2.fromOffset(15, 96),
    Size = UDim2.new(0, 174, 1, -111),
    BackgroundColor3 = Colors.Panel,
    BackgroundTransparency = 0.28,
    BorderSizePixel = 0,
}, Main)
addCorner(Sidebar, 14)
addStroke(Sidebar, Colors.Border, 0.6, 1)
make("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(22, 16, 38), Color3.fromRGB(13, 10, 22)),
    Rotation = 90,
}, Sidebar)

local Content = make("Frame", {
    Position = UDim2.fromOffset(202, 96),
    Size = UDim2.new(1, -217, 1, -111),
    BackgroundColor3 = Colors.Panel,
    BackgroundTransparency = 0.28,
    BorderSizePixel = 0,
}, Main)
addCorner(Content, 14)
addStroke(Content, Colors.Border, 0.66, 1)
make("UIGradient", {
    Color = ColorSequence.new(Color3.fromRGB(20, 15, 33), Color3.fromRGB(12, 9, 21)),
    Rotation = 90,
}, Content)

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
local TabIndicators = {}

make("TextLabel", {
    Position = UDim2.fromOffset(16, 13),
    Size = UDim2.new(1, -30, 0, 18),
    BackgroundTransparency = 1,
    Text = "NAVIGATION",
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
local EnvironmentPage = createPage("Environment")
local PerformancePage = createPage("Performance")
local AirWatchPage = createPage("Air Watch")
local SettingsPage = createPage("Settings")

local function showPage(name)
    for pageName, page in pairs(Pages) do
        page.Visible = pageName == name
    end
    for tabName, button in pairs(TabButtons) do
        local selected = tabName == name
        tween(button, {
            BackgroundColor3 = selected and Colors.PanelHover or Colors.Panel,
            TextColor3 = selected and Colors.Text or Colors.Muted,
        }, 0.18)
        local indicator = TabIndicators[tabName]
        if indicator then
            tween(indicator, {
                BackgroundTransparency = selected and 0 or 1,
                Size = selected and UDim2.new(0, 3, 0, 25) or UDim2.new(0, 3, 0, 8),
            }, 0.18)
        end
    end
    PageTitle.TextTransparency = 1
    PageHint.TextTransparency = 1
    tween(PageTitle, { TextTransparency = 0 }, 0.18)
    tween(PageHint, { TextTransparency = 0 }, 0.18)
    PageTitle.Text = string.upper(name)
    if name == "Combat" then
        PageHint.Text = "TARGET ACQUISITION  /  AIM CONTROLS  /  LINE OF SIGHT"
    elseif name == "Visuals" then
        PageHint.Text = "PLAYER ESP  /  BOXES  /  TRACERS  /  HEALTH"
    elseif name == "Environment" then
        PageHint.Text = "LOCAL SKYBOX  /  PURPLE ATMOSPHERE  /  COLOR GRADE"
    elseif name == "Performance" then
        PageHint.Text = "CLIENT VISUAL REDUCTION  /  FPS PRESET"
    elseif name == "Air Watch" then
        PageHint.Text = "AIR + GROUND VEHICLE TRACKING  /  CONTACT WARNINGS"
    else
        PageHint.Text = "INTERFACE  /  KEYBINDS  /  CLEANUP"
    end
end

local function createTab(name, y)
    local tabGlyphs = { Combat = "◈", Visuals = "◎", Environment = "✦", Performance = "◇", ["Air Watch"] = "⌁", Settings = "⚙" }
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
    addCorner(button, 11)
    make("UIPadding", { PaddingLeft = UDim.new(0, 16) }, button)
    addStroke(button, Colors.Border, 0.78, 1)
    local indicator = make("Frame", {
        Name = "ActiveIndicator",
        AnchorPoint = Vector2.new(0, 0.5),
        Position = UDim2.new(0, 0, 0.5, 0),
        Size = UDim2.new(0, 3, 0, 8),
        BackgroundColor3 = Colors.Accent2,
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
    }, button)
    addCorner(indicator, 4)
    TabIndicators[name] = indicator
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
createTab("Visuals", 92)
createTab("Environment", 142)
createTab("Performance", 192)
createTab("Air Watch", 242)
createTab("Settings", 292)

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
    Text = "DEVELOPER  /  HALERAX67",
    TextColor3 = Colors.Text,
    TextSize = 9,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, SidebarFooter)
make("TextLabel", {
    Position = UDim2.fromOffset(10, 27),
    Size = UDim2.new(1, -20, 0, 14),
    BackgroundTransparency = 1,
    Text = "LIQUID GLASS  •  0.9",
    TextColor3 = Colors.Accent2,
    TextSize = 8,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Left,
}, SidebarFooter)

local function createRow(parent, height)
    local row = make("Frame", {
        Size = UDim2.new(1, -3, 0, height or 50),
        BackgroundColor3 = Colors.PanelLight,
        BackgroundTransparency = 0.22,
        BorderSizePixel = 0,
    }, parent)
    addCorner(row, 12)
    addStroke(row, Colors.Border, 0.68, 1)
    make("UIGradient", {
        Color = ColorSequence.new(Color3.fromRGB(28, 20, 45), Color3.fromRGB(20, 14, 34)),
        Rotation = 0,
    }, row)
    track(row.MouseEnter:Connect(function()
        tween(row, { BackgroundColor3 = Colors.PanelHover }, 0.12)
    end))
    track(row.MouseLeave:Connect(function()
        tween(row, { BackgroundColor3 = Colors.PanelLight }, 0.12)
    end))
    return row
end

local function addToggle(parent, label, key, description, onChanged)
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
        if onChanged then
            pcall(onChanged, Config[key])
        end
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
        tween(fill, { Size = UDim2.new(alpha, 0, 1, 0) }, 0.08)
        tween(knob, { Position = UDim2.new(alpha, 0, 0.5, 0) }, 0.08)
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

--// Combat controls
addToggle(CombatPage, "Silent Aim", "SilentAim", "Redirects the supported rifle shot vector")
addToggle(CombatPage, "Always-on Aim", "CameraAim", "Tracks the best visible target continuously while enabled")
addToggle(CombatPage, "Wall Check", "WallCheck", "Skip targets blocked by map geometry")
addToggle(CombatPage, "Team Check", "TeamCheck", "Ignore players and bots on your team")
addToggle(CombatPage, "Target Players", "TargetPlayers")
addToggle(CombatPage, "Target Bots", "TargetBots")
addChoice(CombatPage, "Aim Part", "TargetPart", { "Head", "UpperTorso", "HumanoidRootPart" })
addSlider(CombatPage, "FOV Radius", "FOV", 40, 500, " px")
addSlider(CombatPage, "Hit Chance", "HitChance", 1, 100, "%")
addSlider(CombatPage, "Camera Smoothness", "Smoothness", 1, 30, "x")

--// Visual controls
addToggle(VisualPage, "Player ESP", "ESPPlayers", "Show every other player character")
addToggle(VisualPage, "Bot ESP", "ESPBots", "Show BotRigs when the folder exists")
addToggle(VisualPage, "2D Boxes", "ESPBoxes", "Screen-space outline around each target")
addToggle(VisualPage, "Tracer Lines", "ESPTracers", "Line from the bottom of the screen to a target")
addToggle(VisualPage, "Model Highlight", "ESPHighlight", "Local through-wall highlight")
addToggle(VisualPage, "Names", "ESPNames")
addToggle(VisualPage, "Health Text", "ESPHealth")
addToggle(VisualPage, "Health Bar", "ESPHealthBar")
addToggle(VisualPage, "Distance", "ESPDistance")
addToggle(VisualPage, "Enemies Only", "ESPEnemyOnly", "Hide teammates when team data is available")
addSlider(VisualPage, "ESP Max Distance", "ESPMaxDistance", 250, 5000, " studs")
addToggle(VisualPage, "Show FOV Circle", "ShowFOV", "Draw targeting radius around screen center")

--// Environment controls
local function createTextInput(parent, placeholder, initialText)
    local row = createRow(parent, 48)
    local input = make("TextBox", {
        Position = UDim2.fromOffset(10, 7),
        Size = UDim2.new(1, -20, 1, -14),
        BackgroundColor3 = Colors.Background,
        BorderSizePixel = 0,
        ClearTextOnFocus = false,
        PlaceholderText = placeholder,
        PlaceholderColor3 = Colors.Muted,
        Text = initialText or "",
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    addCorner(input, 8)
    addStroke(input, Colors.Border, 0.45, 1)
    make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 8) }, input)
    return input
end

local SkyAssetInput = createTextInput(EnvironmentPage, "Skybox image asset ID (numbers only)", "")
local function addAction(parent, label, buttonText, callback)
    local row = createRow(parent, 48)
    make("TextLabel", {
        Position = UDim2.fromOffset(12, 0),
        Size = UDim2.new(1, -130, 1, 0),
        BackgroundTransparency = 1,
        Text = label,
        TextColor3 = Colors.Text,
        TextSize = 10,
        Font = Enum.Font.GothamSemibold,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, row)
    local button = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -10, 0.5, 0),
        Size = UDim2.fromOffset(108, 29),
        BackgroundColor3 = Colors.AccentDark,
        Text = buttonText,
        TextColor3 = Colors.Text,
        TextSize = 9,
        Font = Enum.Font.GothamBold,
        AutoButtonColor = false,
    }, row)
    addCorner(button, 8)
    addStroke(button, Colors.Accent, 0.45, 1)
    track(button.MouseEnter:Connect(function() tween(button, {BackgroundColor3 = Colors.Accent}, 0.12) end))
    track(button.MouseLeave:Connect(function() tween(button, {BackgroundColor3 = Colors.AccentDark}, 0.12) end))
    track(button.MouseButton1Click:Connect(function() pcall(callback) end))
    return row
end

local OriginalLighting = {
    ClockTime = Lighting.ClockTime,
    Brightness = Lighting.Brightness,
    Ambient = Lighting.Ambient,
    OutdoorAmbient = Lighting.OutdoorAmbient,
    FogColor = Lighting.FogColor,
    FogEnd = Lighting.FogEnd,
    ColorShift_Top = Lighting.ColorShift_Top,
    ColorShift_Bottom = Lighting.ColorShift_Bottom,
}
local OriginalGlobalShadows = Lighting.GlobalShadows
local originalSky = Lighting:FindFirstChildOfClass("Sky")
local originalSkyClone = originalSky and originalSky:Clone() or nil
local customSky
local purpleAtmosphere
local purpleGrade

local function clearCustomSky()
    if customSky then pcall(function() customSky:Destroy() end); customSky = nil end
    local current = Lighting:FindFirstChild("HaleraVXC_MainSky")
    if current then current:Destroy() end
    if originalSkyClone and not Lighting:FindFirstChildOfClass("Sky") then
        pcall(function() originalSkyClone:Clone().Parent = Lighting end)
    end
end

local function setPurpleSky(enabled)
    Config.PurpleSky = enabled
    if enabled then
        if not purpleAtmosphere or not purpleAtmosphere.Parent then
            purpleAtmosphere = make("Atmosphere", {
                Name = "HaleraVXC_PurpleAtmosphere",
                Color = Color3.fromRGB(194, 163, 255),
                Decay = Color3.fromRGB(86, 56, 145),
                Density = 0.24,
                Haze = 1.6,
                Glare = 0.12,
                Offset = 0.08,
            }, Lighting)
        end
        if not purpleGrade or not purpleGrade.Parent then
            purpleGrade = make("ColorCorrectionEffect", {
                Name = "HaleraVXC_PurpleGrade",
                TintColor = Color3.fromRGB(224, 203, 255),
                Saturation = 0.16,
                Contrast = 0.08,
                Brightness = 0.015,
            }, Lighting)
        end
        Lighting.ClockTime = 17.6
        Lighting.Brightness = math.max(OriginalLighting.Brightness, 2)
        Lighting.Ambient = Color3.fromRGB(92, 72, 131)
        Lighting.OutdoorAmbient = Color3.fromRGB(129, 105, 173)
        Lighting.FogColor = Color3.fromRGB(113, 82, 166)
        Lighting.FogEnd = 1600
        Lighting.ColorShift_Top = Color3.fromRGB(100, 58, 158)
        Lighting.ColorShift_Bottom = Color3.fromRGB(56, 37, 91)
        SetStatus("Purple atmosphere enabled", false)
    else
        if purpleAtmosphere then purpleAtmosphere:Destroy(); purpleAtmosphere = nil end
        if purpleGrade then purpleGrade:Destroy(); purpleGrade = nil end
        for key, value in pairs(OriginalLighting) do
            pcall(function() Lighting[key] = value end)
        end
        SetStatus("Original atmosphere restored", false)
    end
end

local function applyImageSky(assetId)
    assetId = tostring(assetId or ""):gsub("%s", "")
    if assetId == "" or not assetId:match("^%d+$") then
        SetStatus("Enter a numeric asset ID", true)
        return
    end
    local prior = Lighting:FindFirstChildOfClass("Sky")
    if prior and prior ~= customSky then prior:Destroy() end
    if customSky then customSky:Destroy() end
    customSky = make("Sky", { Name = "HaleraVXC_MainSky" }, Lighting)
    local content = "rbxassetid://" .. assetId
    customSky.SkyboxBk = content
    customSky.SkyboxDn = content
    customSky.SkyboxFt = content
    customSky.SkyboxLf = content
    customSky.SkyboxRt = content
    customSky.SkyboxUp = content
    customSky.CelestialBodiesShown = false
    customSky.StarCount = 0
    SetStatus("Custom sky applied locally", false)
end

addToggle(EnvironmentPage, "Purple Sky Preset", "PurpleSky", "Lavender atmosphere and purple color grade", setPurpleSky)
addAction(EnvironmentPage, "Apply image skybox", "APPLY SKY", function() applyImageSky(SkyAssetInput.Text) end)
addAction(EnvironmentPage, "Restore original sky", "RESTORE", function()
    clearCustomSky()
    if Config.PurpleSky then setPurpleSky(false) end
    SetStatus("Original sky restored", false)
end)

--// MEGA POTATO MODE: aggressive local visual simplification with exact property restoration.
local changedProperties = {}

local function rememberAndSet(instance, property, value)
    if not instance then return end
    local ok, oldValue = pcall(function() return instance[property] end)
    if not ok then return end
    changedProperties[instance] = changedProperties[instance] or {}
    if changedProperties[instance][property] == nil then
        changedProperties[instance][property] = oldValue
    end
    pcall(function() instance[property] = value end)
end

local function simplifyInstance(instance)
    if instance:IsA("BasePart") then
        rememberAndSet(instance, "CastShadow", false)
        rememberAndSet(instance, "Material", Enum.Material.SmoothPlastic)
        rememberAndSet(instance, "Reflectance", 0)
        if instance:IsA("MeshPart") then
            pcall(function() rememberAndSet(instance, "RenderFidelity", Enum.RenderFidelity.Performance) end)
        end
    elseif instance:IsA("ParticleEmitter") then
        rememberAndSet(instance, "Enabled", false)
        rememberAndSet(instance, "Rate", 0)
    elseif instance:IsA("Trail") or instance:IsA("Beam") or instance:IsA("Smoke")
        or instance:IsA("Fire") or instance:IsA("Sparkles") then
        rememberAndSet(instance, "Enabled", false)
    elseif instance:IsA("PointLight") or instance:IsA("SpotLight") or instance:IsA("SurfaceLight") then
        rememberAndSet(instance, "Shadows", false)
        rememberAndSet(instance, "Enabled", false)
    elseif instance:IsA("Decal") or instance:IsA("Texture") then
        rememberAndSet(instance, "Transparency", 1)
    elseif instance:IsA("PostEffect") or instance:IsA("Clouds") then
        rememberAndSet(instance, "Enabled", false)
    elseif instance:IsA("SurfaceGui") or instance:IsA("BillboardGui") then
        -- World-space decorative UI is expensive; regular ScreenGuis are untouched.
        rememberAndSet(instance, "Enabled", false)
    end
end

local function setPotatoMode(enabled)
    Config.PotatoMode = enabled
    if enabled then
        -- Lighting quality reductions.
        rememberAndSet(Lighting, "GlobalShadows", false)
        rememberAndSet(Lighting, "EnvironmentDiffuseScale", 0)
        rememberAndSet(Lighting, "EnvironmentSpecularScale", 0)
        rememberAndSet(Lighting, "Brightness", math.min(Lighting.Brightness, 1.5))

        -- Terrain water and decoration reductions.
        local currentTerrain = Workspace:FindFirstChildOfClass("Terrain")
        if currentTerrain then
            rememberAndSet(currentTerrain, "Decoration", false)
            rememberAndSet(currentTerrain, "WaterWaveSize", 0)
            rememberAndSet(currentTerrain, "WaterWaveSpeed", 0)
            rememberAndSet(currentTerrain, "WaterReflectance", 0)
        end

        for _, instance in ipairs(Workspace:GetDescendants()) do
            pcall(simplifyInstance, instance)
        end
        for _, instance in ipairs(Lighting:GetDescendants()) do
            pcall(simplifyInstance, instance)
        end
        SetStatus("MEGA POTATO MODE ENABLED", false)
    else
        for instance, properties in pairs(changedProperties) do
            if instance and instance.Parent then
                for property, oldValue in pairs(properties) do
                    pcall(function() instance[property] = oldValue end)
                end
            end
        end
        table.clear(changedProperties)
        SetStatus("Original graphics restored", false)
    end
end

track(Workspace.DescendantAdded:Connect(function(instance)
    if Alive and Config.PotatoMode then
        task.defer(function()
            if Alive and Config.PotatoMode and instance.Parent then pcall(simplifyInstance, instance) end
        end)
    end
end))
track(Lighting.DescendantAdded:Connect(function(instance)
    if Alive and Config.PotatoMode then
        task.defer(function()
            if Alive and Config.PotatoMode and instance.Parent then pcall(simplifyInstance, instance) end
        end)
    end
end))

addToggle(PerformancePage, "MEGA POTATO MODE", "PotatoMode", "Extreme local graphics reduction; originals are restored when disabled", setPotatoMode)
addToggle(PerformancePage, "FPS Counter", "FPSCounter", "Show live FPS and frame time in the top-right corner", function(enabled)
    if FPSPanel then FPSPanel.Visible = enabled end
end)
addAction(PerformancePage, "Restore modified graphics", "RESTORE", function()
    if Config.PotatoMode then setPotatoMode(false) end
end)

--// Air Watch: local warning/awareness only. No weapon remotes or auto-fire.
local AirWatchStatus = make("TextLabel", {
    Size = UDim2.new(1, -3, 0, 76),
    BackgroundColor3 = Colors.PanelLight,
    BackgroundTransparency = 0.20,
    BorderSizePixel = 0,
    Text = "SCANNING FOR AIR / GROUND VEHICLES...",
    TextColor3 = Colors.Accent2,
    TextSize = 12,
    Font = Enum.Font.GothamBold,
    TextWrapped = true,
}, AirWatchPage)
addCorner(AirWatchStatus, 13)
addStroke(AirWatchStatus, Colors.Border, 0.48, 1)

local AirWatchList = make("Frame", {
    Size = UDim2.new(1, -3, 0, 164),
    BackgroundColor3 = Colors.PanelLight,
    BackgroundTransparency = 0.24,
    BorderSizePixel = 0,
}, AirWatchPage)
addCorner(AirWatchList, 13)
addStroke(AirWatchList, Colors.Border, 0.55, 1)
make("TextLabel", {
    Position = UDim2.fromOffset(13, 9),
    Size = UDim2.new(1, -26, 0, 18),
    BackgroundTransparency = 1,
    Text = "AIR + VEHICLE CONTACTS  /  NEAREST FIRST",
    TextColor3 = Colors.Text,
    TextSize = 10,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, AirWatchList)
local AirContactLabels = {}
for i = 1, 5 do
    local label = make("TextLabel", {
        Position = UDim2.fromOffset(13, 31 + (i - 1) * 24),
        Size = UDim2.new(1, -26, 0, 20),
        BackgroundTransparency = 1,
        Text = tostring(i) .. ".  NO CONTACT",
        TextColor3 = Colors.Muted,
        TextSize = 9,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
    }, AirWatchList)
    AirContactLabels[i] = label
end

local AirNote = make("TextLabel", {
    Size = UDim2.new(1, -3, 0, 64),
    BackgroundTransparency = 1,
    Text = "LOCAL TRACKING ONLY  •  Air and ground vehicles are detected by model names / attributes. No weapon remotes or auto-fire are used.",
    TextColor3 = Colors.Muted,
    TextSize = 9,
    Font = Enum.Font.Gotham,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Left,
}, AirWatchPage)

addToggle(AirWatchPage, "Air / Vehicle Detector", "AirWatch", "Track aircraft, helicopters, tanks and ground vehicles locally")
addToggle(AirWatchPage, "Contact Alerts", "AirAlerts", "Show a status alert when a new air contact appears")
addSlider(AirWatchPage, "Detection Range", "AirMaxDistance", 300, 6000, " studs")

local AirContacts = {}
local LastAirAlert = 0
local function getAirModelRoot(model)
    if model.PrimaryPart then return model.PrimaryPart end
    local seat = model:FindFirstChildWhichIsA("VehicleSeat", true)
    if seat then return seat end
    return model:FindFirstChildWhichIsA("BasePart", true)
end

local function classifyAirModel(model)
    local name = string.lower(model.Name or "")
    local function hasAny(text, tokens)
        for _, token in ipairs(tokens) do
            if string.find(text, token, 1, true) then return true end
        end
        return false
    end

    if hasAny(name, {"helicopter", "heli", "chopper", "rotor"}) then return "HELICOPTER" end
    if hasAny(name, {"gunship", "attackship"}) then return "GUNSHIP" end
    if hasAny(name, {"aircraft", "airplane", "plane", "jet", "fighter", "bomber"}) then return "AIRCRAFT" end
    if hasAny(name, {"tank", "apc", "armored", "armour", "armor", "ifv"}) then return "ARMORED" end
    if hasAny(name, {"vehicle", "truck", "jeep", "car", "buggy", "pickup", "transport"}) then return "GROUND VEHICLE" end

    local attributeKeys = {"VehicleType", "VehicleClass", "Class", "Type"}
    for _, key in ipairs(attributeKeys) do
        local value = model:GetAttribute(key)
        if type(value) == "string" then
            local lowered = string.lower(value)
            if hasAny(lowered, {"heli", "chopper", "rotor"}) then return "HELICOPTER" end
            if hasAny(lowered, {"gunship"}) then return "GUNSHIP" end
            if hasAny(lowered, {"air", "plane", "jet", "fighter", "bomber"}) then return "AIRCRAFT" end
            if hasAny(lowered, {"tank", "apc", "armored", "armour", "armor", "ifv"}) then return "ARMORED" end
            if hasAny(lowered, {"vehicle", "truck", "jeep", "car", "buggy", "pickup"}) then return "GROUND VEHICLE" end
        end
    end
    return nil
end

local function getBearingLabel(worldPosition)
    local camera = Workspace.CurrentCamera
    if not camera then return "UNKNOWN" end
    local localDirection = camera.CFrame:VectorToObjectSpace(worldPosition - camera.CFrame.Position)
    if math.abs(localDirection.X) > math.abs(localDirection.Z) then
        return localDirection.X > 0 and "RIGHT" or "LEFT"
    end
    return localDirection.Z < 0 and "AHEAD" or "BEHIND"
end

local function updateAirWatch()
    if not Config.AirWatch then
        AirWatchStatus.Text = "AIR WATCH DISABLED"
        AirWatchStatus.TextColor3 = Colors.Muted
        for i, label in ipairs(AirContactLabels) do
            label.Text = tostring(i) .. ".  DISABLED"
            label.TextColor3 = Colors.Muted
        end
        AirContacts = {}
        return
    end

    local localCharacter = LocalPlayer.Character
    local localRoot = localCharacter and (localCharacter:FindFirstChild("HumanoidRootPart") or localCharacter.PrimaryPart)
    local origin = localRoot and localRoot.Position or (Workspace.CurrentCamera and Workspace.CurrentCamera.CFrame.Position)
    if not origin then return end

    local found = {}
    local ok, descendants = pcall(function() return Workspace:GetDescendants() end)
    if ok and descendants then
        for _, instance in ipairs(descendants) do
            if instance:IsA("Model") and instance ~= localCharacter and not Players:GetPlayerFromCharacter(instance) then
                local className = classifyAirModel(instance)
                if className then
                    local root = getAirModelRoot(instance)
                    if root and root:IsDescendantOf(Workspace) then
                        local distance = (root.Position - origin).Magnitude
                        if distance <= Config.AirMaxDistance then
                            table.insert(found, {
                                Model = instance,
                                Name = instance.Name,
                                Class = className,
                                Distance = distance,
                                Bearing = getBearingLabel(root.Position),
                                Altitude = root.Position.Y - origin.Y,
                            })
                        end
                    end
                end
            end
        end
    end
    table.sort(found, function(a, b) return a.Distance < b.Distance end)
    AirContacts = found

    if #found == 0 then
        AirWatchStatus.Text = "NO RECOGNIZED AIR / VEHICLE CONTACTS\nScanning model names and vehicle attributes..."
        AirWatchStatus.TextColor3 = Colors.Muted
    else
        local nearest = found[1]
        AirWatchStatus.Text = string.format("VEHICLE CONTACT  •  %s\n%s  /  %.0f studs  /  %s", nearest.Class, nearest.Name, nearest.Distance, nearest.Bearing)
        AirWatchStatus.TextColor3 = Colors.Accent2
        if Config.AirAlerts and os.clock() - LastAirAlert > 7 then
            LastAirAlert = os.clock()
            SetStatus("Vehicle contact: " .. string.sub(nearest.Name, 1, 18), false)
        end
    end

    for i, label in ipairs(AirContactLabels) do
        local contact = found[i]
        if contact then
            label.Text = string.format("%d.  %s  •  %.0f m  •  %s", i, contact.Class, contact.Distance, contact.Bearing)
            label.TextColor3 = Colors.Text
        else
            label.Text = tostring(i) .. ".  NO CONTACT"
            label.TextColor3 = Colors.Muted
        end
    end
end

task.spawn(function()
    while Alive do
        pcall(updateAirWatch)
        task.wait(Config.PotatoMode and 3.5 or 2.0)
    end
end)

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
    Text = "UNLOAD HALERAVXC",
    TextColor3 = Colors.Text,
    TextSize = 10,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
}, SettingsPage)
addCorner(unloadButton, 8)

showPage("Combat")
FPSPanel.Visible = Config.FPSCounter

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
if GlassBlur then GlassBlur.Size = 8 end
local menuTween
local function setMenuOpen(open)
    MenuOpen = open
    if menuTween then pcall(function() menuTween:Cancel() end) end
    if open then
        Main.Visible = true
        if GlassBlur then tween(GlassBlur, {Size = 8}, 0.22) end
        MainScale.Scale = 0.90
        Main.Rotation = -0.5
        menuTween = TweenService:Create(MainScale, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1})
        menuTween:Play()
        TweenService:Create(Main, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Rotation = 0}):Play()
    else
        if GlassBlur then tween(GlassBlur, {Size = 0}, 0.18) end
        menuTween = TweenService:Create(MainScale, TweenInfo.new(0.16, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {Scale = 0.90})
        menuTween:Play()
        TweenService:Create(Main, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Rotation = 0.5}):Play()
        task.delay(0.15, function()
            if Alive and not MenuOpen and Main and Main.Parent then Main.Visible = false end
        end)
    end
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

--// Player + bot ESP: 2D boxes, tracers, health bars and local highlights.
local ESPObjects = {}
local OverlayRoot = make("Frame", {
    Name = "ESPOverlayRoot",
    BackgroundTransparency = 1,
    Size = UDim2.fromScale(1, 1),
    Position = UDim2.fromScale(0, 0),
    Active = false,
}, OverlayGui)

local function espColor(player, model)
    if player and player.Team then
        local teamColor = player.Team.TeamColor and player.Team.TeamColor.Color
        if teamColor then return teamColor end
    end
    local value = model and model:GetAttribute("Team")
    local name = string.lower(teamName(value) or "")
    if string.find(name, "blue", 1, true) then
        return Color3.fromRGB(90, 168, 255)
    elseif string.find(name, "red", 1, true) then
        return Color3.fromRGB(255, 99, 128)
    end
    return Color3.fromRGB(190, 133, 255)
end

local function getRoot(model)
    return model and (model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso"))
end

local function safeRemoveDrawing(object)
    if object then pcall(function() object:Remove() end) end
end

local function createDrawing(kind)
    if type(Drawing) ~= "table" or type(Drawing.new) ~= "function" then return nil end
    local ok, object = pcall(Drawing.new, kind)
    if ok and object then
        pcall(function() object.Visible = false end)
        return object
    end
    return nil
end

local function makeFallbackOverlay()
    local box = make("Frame", {
        Name = "ESPBox",
        BackgroundTransparency = 1,
        BorderSizePixel = 1,
        BorderColor3 = Colors.Accent,
        Visible = false,
        ZIndex = 3,
    }, OverlayRoot)
    local boxStroke = make("UIStroke", {Color = Colors.Accent, Thickness = 1.25, Transparency = 0.05}, box)
    local tracer = make("Frame", {
        Name = "ESPTracer",
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundColor3 = Colors.Accent,
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 2,
    }, OverlayRoot)
    addCorner(tracer, 2)
    local name = make("TextLabel", {
        Name = "ESPName",
        BackgroundTransparency = 1,
        TextColor3 = Colors.Text,
        TextStrokeColor3 = Color3.new(0, 0, 0),
        TextStrokeTransparency = 0.1,
        TextSize = 12,
        Font = Enum.Font.GothamBold,
        Text = "",
        Visible = false,
        ZIndex = 4,
    }, OverlayRoot)
    local info = make("TextLabel", {
        Name = "ESPInfo",
        BackgroundTransparency = 1,
        TextColor3 = Colors.Text,
        TextStrokeColor3 = Color3.new(0, 0, 0),
        TextStrokeTransparency = 0.15,
        TextSize = 10,
        Font = Enum.Font.GothamMedium,
        Text = "",
        Visible = false,
        ZIndex = 4,
    }, OverlayRoot)
    local healthBg = make("Frame", {
        Name = "ESPHealthBG",
        BackgroundColor3 = Color3.fromRGB(15, 13, 20),
        BorderSizePixel = 0,
        Visible = false,
        ZIndex = 4,
    }, OverlayRoot)
    local healthFill = make("Frame", {
        Name = "ESPHealthFill",
        BackgroundColor3 = Color3.fromRGB(103, 235, 165),
        BorderSizePixel = 0,
        AnchorPoint = Vector2.new(0, 1),
        Position = UDim2.new(0, 0, 1, 0),
        Size = UDim2.new(1, 0, 1, 0),
        Visible = true,
        ZIndex = 5,
    }, healthBg)
    return {Box = box, BoxStroke = boxStroke, Tracer = tracer, Name = name, Info = info, HealthBG = healthBg, HealthFill = healthFill}
end

local function hideOverlay(data)
    if not data then return end
    for _, key in ipairs({"Box", "Tracer", "Name", "Info", "HealthBG"}) do
        local obj = data.Fallback and data.Fallback[key]
        if obj then pcall(function() obj.Visible = false end) end
    end
    for _, key in ipairs({"DrawBox", "DrawTracer", "DrawName", "DrawInfo", "DrawHealthBG", "DrawHealth"}) do
        local obj = data[key]
        if obj then pcall(function() obj.Visible = false end) end
    end
end

local function clearESP(model)
    local data = ESPObjects[model]
    if not data then return end
    if data.Highlight then pcall(function() data.Highlight:Destroy() end) end
    if data.Fallback then
        for _, object in pairs(data.Fallback) do
            pcall(function() object:Destroy() end)
        end
    end
    for _, key in ipairs({"DrawBox", "DrawTracer", "DrawName", "DrawInfo", "DrawHealthBG", "DrawHealth"}) do
        safeRemoveDrawing(data[key])
    end
    ESPObjects[model] = nil
end

local function ensureESP(model, player)
    if ESPObjects[model] then
        ESPObjects[model].Player = player
        return ESPObjects[model]
    end
    local highlight = Instance.new("Highlight")
    highlight.Name = "HaleraVXC_ESP_Highlight"
    highlight.Adornee = model
    highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    highlight.FillTransparency = 0.88
    highlight.OutlineTransparency = 0.04
    highlight.Parent = model

    local data = {
        Highlight = highlight,
        Player = player,
        DrawBox = createDrawing("Square"),
        DrawTracer = createDrawing("Line"),
        DrawName = createDrawing("Text"),
        DrawInfo = createDrawing("Text"),
        DrawHealthBG = createDrawing("Square"),
        DrawHealth = createDrawing("Square"),
    }
    local hasDrawing = data.DrawBox ~= nil and data.DrawTracer ~= nil and data.DrawName ~= nil
    if not hasDrawing then
        for _, key in ipairs({"DrawBox", "DrawTracer", "DrawName", "DrawInfo", "DrawHealthBG", "DrawHealth"}) do
            safeRemoveDrawing(data[key]); data[key] = nil
        end
        data.Fallback = makeFallbackOverlay()
    else
        pcall(function()
            data.DrawBox.Filled = false; data.DrawBox.Thickness = 1.5; data.DrawBox.Transparency = 1
            data.DrawTracer.Thickness = 1.5; data.DrawTracer.Transparency = 1
            data.DrawName.Center = true; data.DrawName.Outline = true; data.DrawName.Size = 13
            data.DrawInfo.Center = true; data.DrawInfo.Outline = true; data.DrawInfo.Size = 12
            data.DrawHealthBG.Filled = true; data.DrawHealth.Filled = true
        end)
    end
    ESPObjects[model] = data
    return data
end

local function getScreenBounds(model)
    Camera = Workspace.CurrentCamera
    if not Camera then return nil end
    local ok, boxCF, boxSize = pcall(function() return model:GetBoundingBox() end)
    if not ok then return nil end
    local minX, minY = math.huge, math.huge
    local maxX, maxY = -math.huge, -math.huge
    local visibleCorners = 0
    for _, x in ipairs({-1, 1}) do
        for _, y in ipairs({-1, 1}) do
            for _, z in ipairs({-1, 1}) do
                local worldPoint = boxCF:PointToWorldSpace(Vector3.new(boxSize.X * x / 2, boxSize.Y * y / 2, boxSize.Z * z / 2))
                local point = Camera:WorldToViewportPoint(worldPoint)
                if point.Z > 0 then
                    visibleCorners += 1
                    minX = math.min(minX, point.X); minY = math.min(minY, point.Y)
                    maxX = math.max(maxX, point.X); maxY = math.max(maxY, point.Y)
                end
            end
        end
    end
    if visibleCorners == 0 or maxX <= minX or maxY <= minY then return nil end
    local view = Camera.ViewportSize
    minX = math.clamp(minX, 0, view.X); maxX = math.clamp(maxX, 0, view.X)
    minY = math.clamp(minY, 0, view.Y); maxY = math.clamp(maxY, 0, view.Y)
    if maxX - minX < 3 or maxY - minY < 3 then return nil end
    return minX, minY, maxX, maxY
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
    local humanoid = model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildWhichIsA("Humanoid", true)
    local localRoot = getRoot(LocalPlayer.Character)
    if not root or not localRoot then clearESP(model); return end
    local distance = (root.Position - localRoot.Position).Magnitude
    if distance > Config.ESPMaxDistance then clearESP(model); return end

    local data = ensureESP(model, player)
    local color = espColor(player, model)
    if data.Highlight then
        data.Highlight.Enabled = Config.ESPHighlight
        data.Highlight.Adornee = model
        data.Highlight.FillColor = color
        data.Highlight.OutlineColor = color
    end

    local minX, minY, maxX, maxY = getScreenBounds(model)
    if not minX then hideOverlay(data); return end
    local width, height = maxX - minX, maxY - minY
    local hp = humanoid and math.clamp(humanoid.Health / math.max(humanoid.MaxHealth, 1), 0, 1) or 0
    local displayName = player and (player.DisplayName or player.Name) or model.Name
    local infoParts = {}
    if Config.ESPHealth and humanoid then table.insert(infoParts, string.format("HP %d/%d", math.max(0, math.floor(humanoid.Health + 0.5)), math.floor(humanoid.MaxHealth + 0.5))) end
    if Config.ESPDistance then table.insert(infoParts, string.format("%.0fm", distance)) end
    local infoText = table.concat(infoParts, "  |  ")

    if data.Fallback then
        local f = data.Fallback
        f.Box.Visible = Config.ESPBoxes
        f.Box.Position = UDim2.fromOffset(minX, minY)
        f.Box.Size = UDim2.fromOffset(width, height)
        f.BoxStroke.Color = color
        f.Tracer.Visible = Config.ESPTracers
        local sx, sy = Workspace.CurrentCamera.ViewportSize.X / 2, Workspace.CurrentCamera.ViewportSize.Y - 8
        local ex, ey = (minX + maxX) / 2, maxY
        local dx, dy = ex - sx, ey - sy
        f.Tracer.Position = UDim2.fromOffset((sx + ex) / 2, (sy + ey) / 2)
        f.Tracer.Size = UDim2.fromOffset(math.sqrt(dx * dx + dy * dy), 2)
        f.Tracer.Rotation = math.deg(math.atan2(dy, dx))
        f.Tracer.BackgroundColor3 = color
        f.Name.Visible = Config.ESPNames
        f.Name.Text = displayName
        f.Name.TextColor3 = color
        f.Name.Position = UDim2.fromOffset((minX + maxX) / 2, minY - 19)
        f.Name.Size = UDim2.fromOffset(math.max(width + 40, 100), 17)
        f.Info.Visible = infoText ~= ""
        f.Info.Text = infoText
        f.Info.Position = UDim2.fromOffset((minX + maxX) / 2, maxY + 2)
        f.Info.Size = UDim2.fromOffset(math.max(width + 40, 100), 15)
        f.HealthBG.Visible = Config.ESPHealthBar and humanoid ~= nil
        f.HealthBG.Position = UDim2.fromOffset(minX - 6, minY)
        f.HealthBG.Size = UDim2.fromOffset(3, height)
        f.HealthFill.Size = UDim2.new(1, 0, hp, 0)
        f.HealthFill.BackgroundColor3 = Color3.fromRGB(255 - math.floor(150 * hp), 95 + math.floor(135 * hp), 115)
    else
        local box = data.DrawBox
        local tracer = data.DrawTracer
        local name = data.DrawName
        local info = data.DrawInfo
        local healthBG = data.DrawHealthBG
        local healthFill = data.DrawHealth
        if box then
            box.Visible = Config.ESPBoxes
            box.Position = Vector2.new(minX, minY)
            box.Size = Vector2.new(width, height)
            box.Color = color
        end
        if tracer then
            tracer.Visible = Config.ESPTracers
            tracer.From = Vector2.new(Workspace.CurrentCamera.ViewportSize.X / 2, Workspace.CurrentCamera.ViewportSize.Y - 8)
            tracer.To = Vector2.new((minX + maxX) / 2, maxY)
            tracer.Color = color
        end
        if name then
            name.Visible = Config.ESPNames
            name.Text = displayName
            name.Position = Vector2.new((minX + maxX) / 2, minY - 18)
            name.Color = color
        end
        if info then
            info.Visible = infoText ~= ""
            info.Text = infoText
            info.Position = Vector2.new((minX + maxX) / 2, maxY + 2)
            info.Color = Colors.Text
        end
        if healthBG then
            healthBG.Visible = Config.ESPHealthBar and humanoid ~= nil
            healthBG.Position = Vector2.new(minX - 6, minY)
            healthBG.Size = Vector2.new(3, height)
            healthBG.Color = Color3.fromRGB(18, 15, 25)
        end
        if healthFill then
            healthFill.Visible = Config.ESPHealthBar and humanoid ~= nil
            healthFill.Position = Vector2.new(minX - 6, minY + height * (1 - hp))
            healthFill.Size = Vector2.new(3, height * hp)
            healthFill.Color = Color3.fromRGB(255 - math.floor(150 * hp), 95 + math.floor(135 * hp), 115)
        end
    end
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
        local botFolder = Workspace:FindFirstChild("BotRigs")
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
        if not seen[model] or not model.Parent then clearESP(model) end
    end
end

--// Runtime loop: FOV circle + optional camera aim
local lastESPUpdate = 0
track(RunService.RenderStepped:Connect(function(dt)
    if not Alive then
        return
    end

    local espInterval = Config.PotatoMode and 0.16 or 0.06
    if os.clock() - lastESPUpdate >= espInterval then
        lastESPUpdate = os.clock()
        pcall(updateESP)
    end

    -- FPS / frame-time sampler. A short rolling average avoids noisy single-frame spikes.
    FPSFrames += 1
    FPSElapsed += dt
    if FPSElapsed >= 0.30 then
        local rawFPS = FPSFrames / math.max(FPSElapsed, 0.001)
        FPSSmoothed = FPSSmoothed * 0.62 + rawFPS * 0.38
        local shownFPS = math.floor(FPSSmoothed + 0.5)
        FPSValue.Text = tostring(shownFPS)
        FPSFrameTime.Text = string.format("%.1f ms", 1000 / math.max(FPSSmoothed, 1))
        local fpsColor = shownFPS >= 90 and Colors.Green or (shownFPS >= 45 and Colors.Accent2 or Colors.Red)
        FPSValue.TextColor3 = fpsColor
        FPSAccent.BackgroundColor3 = fpsColor
        FPSPanel.Visible = Config.FPSCounter
        table.insert(FPSHistory, math.clamp(shownFPS / 144, 0.10, 1))
        if #FPSHistory > #FPSBars then table.remove(FPSHistory, 1) end
        for i, bar in ipairs(FPSBars) do
            local value = FPSHistory[i] or 0.10
            bar.Size = UDim2.fromOffset(2, math.max(3, math.floor(18 * value)))
            bar.BackgroundColor3 = fpsColor
        end
        FPSFrames, FPSElapsed = 0, 0
    end

    Camera = workspace.CurrentCamera
    if not Camera then
        return
    end

    if FOVCircle then
        FOVCircle.Position = Camera.ViewportSize / 2
        FOVCircle.Radius = Config.FOV
        FOVCircle.Visible = Config.ShowFOV and (Config.SilentAim or Config.CameraAim)
    end

    if Config.CameraAim then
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

    if Config.PurpleSky then pcall(setPurpleSky, false) end
    if Config.PotatoMode then pcall(setPotatoMode, false) end
    pcall(clearCustomSky)
    for instance, properties in pairs(changedProperties) do
        if instance and instance.Parent then
            for property, oldValue in pairs(properties) do pcall(function() instance[property] = oldValue end) end
        end
    end
    table.clear(changedProperties)

    if FOVCircle then
        pcall(function()
            FOVCircle:Remove()
        end)
        FOVCircle = nil
    end

    if Gui then pcall(function() Gui:Destroy() end) end
    if OverlayGui then pcall(function() OverlayGui:Destroy() end) end
    if GlassBlur then pcall(function() GlassBlur:Destroy() end) end

    if ENV.__HALERAVXC_CLEANUP == cleanup then
        ENV.__HALERAVXC_CLEANUP = nil
    end
end

ENV.__HALERAVXC_CLEANUP = cleanup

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

print("[HaleraVXC v0.9] Loaded. RightShift toggles the Liquid Glass menu. Developer: Halerax67. FPS HUD + Mega Potato + local vehicle tracking enabled; no automated weapon firing.")
