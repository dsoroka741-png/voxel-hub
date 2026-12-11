--[[
    ABILITY NEXUS v0.3 - NEXUS EDITION
    By Halerax67

    Executor-oriented client automation prototype for Roblox Ability Wars.

    Core principles:
      * normal client movement and normal mouse input only;
      * no remote-event reward spoofing;
      * no fake server-side Punches;
      * no teleporting to targets;
      * no target selection near map edges;
      * no chase when the local player is surrounded;
      * defensive disengage and stuck recovery are optional.

    This is a best-effort client script. Roblox experiences can change at any
    time, and executor input APIs differ. The script does not claim that every
    mode awards Punches or that simulated mouse input is accepted by every
    client/game version.
]]

-- ============================================================================
-- 01. BOOTSTRAP AND SERVICES
-- ============================================================================

if not game:IsLoaded() then
    game.Loaded:Wait()
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local PathfindingService = game:GetService("PathfindingService")
local HttpService = game:GetService("HttpService")
local StatsService = game:GetService("Stats")
local Lighting = game:GetService("Lighting")
local CoreGui = game:GetService("CoreGui")
local VirtualInputManager = nil
local VirtualUser = nil

pcall(function()
    VirtualInputManager = game:GetService("VirtualInputManager")
end)

pcall(function()
    VirtualUser = game:GetService("VirtualUser")
end)

local LocalPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local SCRIPT_NAME = "AbilityNexus"
local SCRIPT_VERSION = "0.3.0"
local SCRIPT_AUTHOR = "Halerax67"
local PLACE_ID = game.PlaceId
local SESSION_STARTED_AT = os.clock()

local SUPPORTED_PLACE_IDS = {
    [8260276694] = true,
}

-- ============================================================================
-- 02. EXECUTOR CAPABILITIES
-- ============================================================================

local Capabilities = {
    GetHui = type(gethui) == "function",
    GetGenv = type(getgenv) == "function",
    WriteFile = type(writefile) == "function",
    ReadFile = type(readfile) == "function",
    IsFile = type(isfile) == "function",
    MakeFolder = type(makefolder) == "function",
    Mouse1Click = type(mouse1click) == "function",
    Mouse1Press = type(mouse1press) == "function",
    Mouse1Release = type(mouse1release) == "function",
    MouseMoveAbs = type(mousemoveabs) == "function",
    GetMousePos = type(getmousepos) == "function",
    QueueOnTeleport = type(queue_on_teleport) == "function",
}

local function getEnvironment()
    if Capabilities.GetGenv then
        local ok, env = pcall(getgenv)
        if ok and type(env) == "table" then
            return env
        end
    end
    return _G
end

local Environment = getEnvironment()

-- Remove an earlier copy cleanly before building a new one.
if type(Environment.AbilityNexusCleanup) == "function" then
    pcall(Environment.AbilityNexusCleanup)
end

-- ============================================================================
-- 03. DEFAULT SETTINGS AND THEMES
-- ============================================================================

local Defaults = {
    Enabled = false,
    AutoChase = true,
    AutoPunch = true,
    TeamCheck = true,
    IgnoreFriends = false,
    RequireLineOfSight = false,
    EdgeGuard = true,
    AntiCrowd = true,
    AutoEvade = true,
    HealthGuard = true,
    AntiStuck = true,
    UsePathfinding = true,
    ShowTargetMarkers = true,
    ShowStatusHud = true,
    ShowRadar = true,
    ShowCrosshair = false,
    ShowEventFeed = true,
    ShowDebug = false,
    AdaptivePerformance = true,
    PotatoMode = false,
    SaveConfig = true,
    SaveHistory = true,

    ScanRadius = 140,
    MaxChaseDistance = 105,
    PunchRange = 7,
    ClickInterval = 0.32,
    MoveRefresh = 0.45,
    TargetLockSeconds = 1.15,
    EdgeSampleRadius = 6.0,
    EdgeGroundDepth = 16,
    EdgeCacheSeconds = 0.12,
    LocalEdgeMargin = 5.0,
    MaxSlopeAngle = 48,
    MaxThreats = 2,
    ThreatRadius = 22,
    EmergencyRadius = 11,
    HealthWaitPercent = 0.35,
    RetreatDistance = 28,
    RetreatCooldown = 2.0,
    MaxPathWaypoints = 30,
    StuckSeconds = 4.5,
    StuckMinTravel = 2.0,
    RespawnWait = 1.0,
    UiScale = 1.0,
    HudScale = 1.0,
    HudOpacity = 0.15,
    Theme = "Violet",
    FarmKey = "F6",
    DefenseKey = "F7",
    PauseKey = "F8",
    MenuKey = "RightShift",
    GoalAbility = "Glue",
    GoalPunches = 100,
    UpdateRate = 0.16,
    StatsRate = 0.60,
    HudRate = 0.25,
    NotificationDuration = 3.2,
}

local Settings = {}
for key, value in pairs(Defaults) do
    Settings[key] = value
end

local Themes = {
    Violet = {
        Background = Color3.fromRGB(17, 13, 27),
        Panel = Color3.fromRGB(33, 24, 48),
        Card = Color3.fromRGB(48, 34, 67),
        Accent = Color3.fromRGB(174, 123, 255),
        Accent2 = Color3.fromRGB(116, 94, 220),
        Text = Color3.fromRGB(244, 235, 255),
        Muted = Color3.fromRGB(174, 157, 196),
        Success = Color3.fromRGB(117, 230, 171),
        Warning = Color3.fromRGB(255, 197, 110),
        Danger = Color3.fromRGB(255, 110, 142),
    },
    Blue = {
        Background = Color3.fromRGB(10, 17, 29),
        Panel = Color3.fromRGB(19, 34, 56),
        Card = Color3.fromRGB(29, 49, 77),
        Accent = Color3.fromRGB(111, 190, 255),
        Accent2 = Color3.fromRGB(79, 132, 220),
        Text = Color3.fromRGB(235, 246, 255),
        Muted = Color3.fromRGB(153, 183, 210),
        Success = Color3.fromRGB(117, 230, 171),
        Warning = Color3.fromRGB(255, 197, 110),
        Danger = Color3.fromRGB(255, 110, 142),
    },
    Emerald = {
        Background = Color3.fromRGB(10, 22, 21),
        Panel = Color3.fromRGB(17, 43, 38),
        Card = Color3.fromRGB(27, 62, 53),
        Accent = Color3.fromRGB(95, 220, 174),
        Accent2 = Color3.fromRGB(56, 165, 133),
        Text = Color3.fromRGB(231, 255, 248),
        Muted = Color3.fromRGB(151, 196, 181),
        Success = Color3.fromRGB(117, 230, 171),
        Warning = Color3.fromRGB(255, 197, 110),
        Danger = Color3.fromRGB(255, 110, 142),
    },
    Crimson = {
        Background = Color3.fromRGB(25, 12, 19),
        Panel = Color3.fromRGB(49, 21, 34),
        Card = Color3.fromRGB(69, 31, 47),
        Accent = Color3.fromRGB(255, 113, 150),
        Accent2 = Color3.fromRGB(198, 71, 115),
        Text = Color3.fromRGB(255, 239, 245),
        Muted = Color3.fromRGB(202, 158, 174),
        Success = Color3.fromRGB(117, 230, 171),
        Warning = Color3.fromRGB(255, 197, 110),
        Danger = Color3.fromRGB(255, 110, 142),
    },
    AMOLED = {
        Background = Color3.fromRGB(3, 3, 5),
        Panel = Color3.fromRGB(12, 12, 17),
        Card = Color3.fromRGB(24, 23, 31),
        Accent = Color3.fromRGB(198, 152, 255),
        Accent2 = Color3.fromRGB(127, 92, 190),
        Text = Color3.fromRGB(250, 247, 255),
        Muted = Color3.fromRGB(164, 157, 177),
        Success = Color3.fromRGB(117, 230, 171),
        Warning = Color3.fromRGB(255, 197, 110),
        Danger = Color3.fromRGB(255, 110, 142),
    },
}

local Theme = Themes[Settings.Theme] or Themes.Violet

-- ============================================================================
-- 04. RUNTIME STATE
-- ============================================================================

local State = {
    Alive = true,
    FarmEnabled = false,
    DefenseEnabled = true,
    Paused = false,
    CurrentTarget = nil,
    CurrentTargetDistance = math.huge,
    Status = "Idle",
    InputMethod = "Not checked",
    LastClickAt = 0,
    LastMoveAt = 0,
    LastTargetAt = 0,
    LastRetreatAt = 0,
    LastPathAt = 0,
    LastStatsAt = 0,
    LastHudAt = 0,
    LastUpdateAt = 0,
    LastPunches = nil,
    SessionGain = 0,
    SessionClicks = 0,
    SessionKills = 0,
    SessionDeaths = 0,
    FilteredEdgeTargets = 0,
    FilteredCrowdTargets = 0,
    FilteredDistanceTargets = 0,
    FilteredBlockedTargets = 0,
    RetreatedCount = 0,
    StuckCount = 0,
    PathFailures = 0,
    TargetChanges = 0,
    LastKnownPosition = nil,
    LastProgressAt = os.clock(),
    LastHealth = nil,
    LastDeathAt = 0,
    FPS = 0,
    FrameTime = 0,
    Ping = 0,
    CurrentPunches = nil,
    Kills = nil,
    Deaths = nil,
    Events = {},
    Logs = {},
    EdgeCache = {},
    PathCache = {},
    ThreatCache = {},
    LastEvadePosition = nil,
    LastSafePosition = nil,
    ConfigLoaded = false,
    ConfigDirty = false,
    SessionId = tostring(os.time()) .. "_" .. tostring(LocalPlayer.UserId),
    LastHistorySave = 0,
    SessionHistory = {},
    ActivePage = "Overview",
    UiVisible = true,
    LastToastAt = 0,
    ClicksPerMinute = 0,
    PunchesPerMinute = 0,
    AbilityCatalog = {},
}

local Main = nil
local setFarmEnabled = nil
local Connections = {}
local Threads = {}
local UiObjects = {}
local ToastQueue = {}
local ActiveTweens = {}
local MenuPages = {}
local MenuButtons = {}
local MenuControls = {}

-- ============================================================================
-- 05. GENERAL UTILITIES
-- ============================================================================

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function round(value, places)
    local multiplier = 10 ^ (places or 0)
    return math.floor(value * multiplier + 0.5) / multiplier
end

local function safeString(value, maximum)
    local text = tostring(value)
    if maximum and #text > maximum then
        text = text:sub(1, maximum)
    end
    return text
end

local function disconnect(connection)
    if connection then
        pcall(function()
            connection:Disconnect()
        end)
    end
end

local function safeCall(callback, ...)
    if type(callback) ~= "function" then
        return false, "callback unavailable"
    end
    local arguments = table.pack(...)
    local results = table.pack(pcall(function()
        return callback(table.unpack(arguments, 1, arguments.n))
    end))
    if not results[1] then
        return false, tostring(results[2])
    end
    return true, table.unpack(results, 2, results.n)
end

local function makeConnection(signal, callback)
    local ok, connection = pcall(function()
        return signal:Connect(callback)
    end)
    if ok and connection then
        table.insert(Connections, connection)
        return connection
    end
    return nil
end

local function addThread(thread)
    table.insert(Threads, thread)
    return thread
end

local function formatDuration(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local remaining = seconds % 60
    if hours > 0 then
        return string.format("%02d:%02d:%02d", hours, minutes, remaining)
    end
    return string.format("%02d:%02d", minutes, remaining)
end

local function formatNumber(value)
    if value == nil then
        return "—"
    end
    local number = math.floor(tonumber(value) or 0)
    local sign = number < 0 and "-" or ""
    local raw = tostring(math.abs(number))
    local result = raw:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    result = result:gsub("^,", "")
    return sign .. result
end

local function parseNumber(text)
    if type(text) ~= "string" then
        return nil
    end
    local compact = text:gsub(",", ""):gsub("%s", "")
    local digits = compact:match("(%d+)")
    return digits and tonumber(digits) or nil
end

local function safeLower(value)
    return tostring(value or ""):lower()
end

local function tableCount(source)
    local count = 0
    for _ in pairs(source or {}) do
        count = count + 1
    end
    return count
end

local function shallowCopy(source)
    local result = {}
    for key, value in pairs(source or {}) do
        result[key] = value
    end
    return result
end

local function deepCopy(source, seen)
    if type(source) ~= "table" then
        return source
    end
    seen = seen or {}
    if seen[source] then
        return seen[source]
    end
    local copy = {}
    seen[source] = copy
    for key, value in pairs(source) do
        copy[deepCopy(key, seen)] = deepCopy(value, seen)
    end
    return copy
end

local function mergeDefaults(source, defaults)
    local result = deepCopy(defaults)
    for key, value in pairs(source or {}) do
        if result[key] ~= nil and type(result[key]) == type(value) then
            result[key] = value
        end
    end
    return result
end

local function colorToHex(color)
    if typeof(color) ~= "Color3" then
        return "#FFFFFF"
    end
    return string.format("#%02X%02X%02X", math.floor(color.R * 255), math.floor(color.G * 255), math.floor(color.B * 255))
end

local function getRoot(player)
    local character = player and player.Character
    if not character then
        return nil
    end
    return character:FindFirstChild("HumanoidRootPart")
end

local function getHumanoid(player)
    local character = player and player.Character
    if not character then
        return nil
    end
    return character:FindFirstChildOfClass("Humanoid")
end

local function getCharacterInfo(player)
    local character = player and player.Character
    if not character then
        return nil, nil, nil
    end
    local humanoid = character:FindFirstChildOfClass("Humanoid")
    local root = character:FindFirstChild("HumanoidRootPart")
    if not humanoid or not root or humanoid.Health <= 0 then
        return nil, nil, nil
    end
    return character, humanoid, root
end

local function getLocalInfo()
    return getCharacterInfo(LocalPlayer)
end

local function isAlivePlayer(player)
    local _, humanoid, root = getCharacterInfo(player)
    return humanoid ~= nil and root ~= nil
end

-- ============================================================================
-- 06. EVENT LOG AND NOTIFICATIONS
-- ============================================================================

local function addEvent(category, message)
    local record = {
        Time = os.clock(),
        Clock = os.date("%H:%M:%S"),
        Category = tostring(category or "INFO"),
        Message = safeString(message, 180),
    }
    table.insert(State.Events, 1, record)
    while #State.Events > 80 do
        table.remove(State.Events)
    end
    table.insert(State.Logs, 1, record)
    while #State.Logs > 250 do
        table.remove(State.Logs)
    end
end

local function notify(title, message, duration, severity)
    addEvent(severity or "INFO", tostring(title) .. ": " .. tostring(message))
    if not State.Alive then
        return
    end
    State.LastToastAt = os.clock()
    table.insert(ToastQueue, {
        Title = safeString(title, 42),
        Message = safeString(message, 110),
        Duration = duration or Settings.NotificationDuration,
        Severity = severity or "INFO",
    })
end

-- ============================================================================
-- 07. CONFIGURATION STORAGE
-- ============================================================================

local CONFIG_FOLDER = "AbilityNexus"
local CONFIG_FILE = CONFIG_FOLDER .. "/config.json"

local function ensureConfigFolder()
    if not Capabilities.MakeFolder then
        return false
    end
    local ok = pcall(function()
        if Capabilities.IsFile and type(isfolder) == "function" then
            if not isfolder(CONFIG_FOLDER) then
                makefolder(CONFIG_FOLDER)
            end
        else
            makefolder(CONFIG_FOLDER)
        end
    end)
    return ok
end

local function saveConfig()
    if not Settings.SaveConfig or not Capabilities.WriteFile then
        return false, "filesystem unavailable or saving disabled"
    end
    ensureConfigFolder()
    local payload = {
        Version = SCRIPT_VERSION,
        Author = SCRIPT_AUTHOR,
        SavedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Settings = Settings,
    }
    local ok, encoded = pcall(function()
        return HttpService:JSONEncode(payload)
    end)
    if not ok then
        return false, "JSON encode failed"
    end
    local writeOk, err = pcall(function()
        writefile(CONFIG_FILE, encoded)
    end)
    if writeOk then
        State.ConfigDirty = false
        addEvent("CONFIG", "Settings saved")
        return true
    end
    return false, tostring(err)
end

local function loadConfig()
    if not Capabilities.ReadFile or not Capabilities.IsFile then
        return false, "filesystem unavailable"
    end
    local exists = false
    pcall(function()
        exists = isfile(CONFIG_FILE)
    end)
    if not exists then
        return false, "no saved config"
    end
    local ok, raw = pcall(function()
        return readfile(CONFIG_FILE)
    end)
    if not ok or type(raw) ~= "string" then
        return false, "could not read config"
    end
    local decodeOk, decoded = pcall(function()
        return HttpService:JSONDecode(raw)
    end)
    if not decodeOk or type(decoded) ~= "table" or type(decoded.Settings) ~= "table" then
        return false, "invalid config format"
    end
    Settings = mergeDefaults(decoded.Settings, Defaults)
    Theme = Themes[Settings.Theme] or Themes.Violet
    State.ConfigLoaded = true
    State.ConfigDirty = false
    addEvent("CONFIG", "Loaded saved settings")
    return true
end

-- Load persisted options before constructing the interface so the saved theme
-- and default control states are reflected in the first rendered frame.
local InitialConfigLoaded, InitialConfigReason = loadConfig()
Settings.Enabled = false
if not InitialConfigLoaded and Settings.ShowDebug then
    addEvent("CONFIG", InitialConfigReason)
end

local function markConfigDirty()
    State.ConfigDirty = true
end

-- Session archive stores only local progress snapshots. It does not read or
-- write any server-owned gameplay state.
local HISTORY_FILE = CONFIG_FOLDER .. "/sessions.json"

local function loadSessionHistory()
    if not Capabilities.ReadFile or not Capabilities.IsFile then
        return false, "filesystem unavailable"
    end
    local exists = false
    pcall(function() exists = isfile(HISTORY_FILE) end)
    if not exists then
        return true, "new archive"
    end
    local ok, raw = pcall(function() return readfile(HISTORY_FILE) end)
    if not ok or type(raw) ~= "string" then
        return false, "history read failed"
    end
    local decodedOk, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
    if not decodedOk or type(decoded) ~= "table" then
        return false, "history JSON invalid"
    end
    State.SessionHistory = decoded
    return true
end

local function buildSessionRecord()
    return {
        Id = State.SessionId,
        PlaceId = PLACE_ID,
        User = LocalPlayer.Name,
        SavedAt = os.date("!%Y-%m-%dT%H:%M:%SZ"),
        Duration = math.floor(os.clock() - SESSION_STARTED_AT),
        CurrentPunches = State.CurrentPunches,
        PunchesGained = State.SessionGain,
        ClicksSent = State.SessionClicks,
        Kills = State.SessionKills,
        Deaths = State.SessionDeaths,
        Retreats = State.RetreatedCount,
        EdgeSkips = State.FilteredEdgeTargets,
        PunchesPerMinute = State.PunchesPerMinute,
    }
end

local function saveSessionSnapshot(finalSnapshot)
    if not Settings.SaveHistory then
        return false, "session history disabled"
    end
    local record = buildSessionRecord()
    local replaced = false
    for index, previous in ipairs(State.SessionHistory) do
        if previous.Id == State.SessionId then
            State.SessionHistory[index] = record
            replaced = true
            break
        end
    end
    if not replaced then
        table.insert(State.SessionHistory, 1, record)
    end
    while #State.SessionHistory > 30 do
        table.remove(State.SessionHistory)
    end
    if not Capabilities.WriteFile then
        return false, "writefile unavailable"
    end
    ensureConfigFolder()
    local encodedOk, encoded = pcall(function() return HttpService:JSONEncode(State.SessionHistory) end)
    if not encodedOk then
        return false, "history JSON encode failed"
    end
    local writeOk, err = pcall(function() writefile(HISTORY_FILE, encoded) end)
    if writeOk then
        State.LastHistorySave = os.clock()
        if finalSnapshot then
            addEvent("HISTORY", "Final session snapshot saved")
        end
        return true
    end
    return false, tostring(err)
end

local getGoalInfo

local function estimateGoalEtaMinutes()
    local _, _, remaining = getGoalInfo()
    if State.PunchesPerMinute <= 0 then
        return nil
    end
    return math.ceil(remaining / State.PunchesPerMinute)
end

-- ============================================================================
-- 08. PLAYER FILTERS
-- ============================================================================

local function isFriend(player)
    if not Settings.IgnoreFriends then
        return false
    end
    local ok, result = pcall(function()
        return LocalPlayer:IsFriendsWith(player.UserId)
    end)
    return ok and result == true
end

local function isSameTeam(player)
    if not Settings.TeamCheck then
        return false
    end
    if LocalPlayer.Team == nil or player.Team == nil then
        return false
    end
    return LocalPlayer.Team == player.Team
end

local function isValidEnemy(player)
    if not player or player == LocalPlayer then
        return false
    end
    if isFriend(player) or isSameTeam(player) then
        return false
    end
    return isAlivePlayer(player)
end

local function getDisplayName(player)
    if not player then
        return "Unknown"
    end
    return player.DisplayName or player.Name or "Unknown"
end

-- ============================================================================
-- 09. RAYCAST AND GROUND SAFETY
-- ============================================================================

local function buildRaycastParams(extraExclusions)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.IgnoreWater = true
    local excluded = {}
    if LocalPlayer.Character then
        table.insert(excluded, LocalPlayer.Character)
    end
    for _, player in ipairs(Players:GetPlayers()) do
        if player.Character then
            table.insert(excluded, player.Character)
        end
    end
    for _, object in ipairs(extraExclusions or {}) do
        if object then
            table.insert(excluded, object)
        end
    end
    params.FilterDescendantsInstances = excluded
    return params
end

local function raycast(origin, direction, params)
    local ok, result = pcall(function()
        return workspace:Raycast(origin, direction, params)
    end)
    if ok then
        return result
    end
    return nil
end

local function hasGroundAt(position, params)
    local origin = position + Vector3.new(0, 3.5, 0)
    local depth = Settings.EdgeGroundDepth + 4
    local hit = raycast(origin, Vector3.new(0, -depth, 0), params)
    if not hit then
        return false, nil
    end
    local normal = hit.Normal
    local upDot = clamp(normal:Dot(Vector3.new(0, 1, 0)), -1, 1)
    local slopeAngle = math.deg(math.acos(upDot))
    if slopeAngle > Settings.MaxSlopeAngle then
        return false, hit
    end
    if hit.Distance > Settings.EdgeGroundDepth then
        return false, hit
    end
    return true, hit
end

local EDGE_DIRECTIONS = {
    Vector3.new(1, 0, 0),
    Vector3.new(-1, 0, 0),
    Vector3.new(0, 0, 1),
    Vector3.new(0, 0, -1),
    Vector3.new(0.707, 0, 0.707),
    Vector3.new(-0.707, 0, 0.707),
    Vector3.new(0.707, 0, -0.707),
    Vector3.new(-0.707, 0, -0.707),
    Vector3.new(0.924, 0, 0.383),
    Vector3.new(-0.924, 0, 0.383),
    Vector3.new(0.924, 0, -0.383),
    Vector3.new(-0.924, 0, -0.383),
}

local function inspectGround(position, radius, params)
    local centerOk = hasGroundAt(position, params)
    if not centerOk then
        return false, "no ground under center"
    end
    local unsupported = 0
    local supported = 0
    for _, direction in ipairs(EDGE_DIRECTIONS) do
        local sample = position + direction * radius
        local ok = hasGroundAt(sample, params)
        if ok then
            supported = supported + 1
        else
            unsupported = unsupported + 1
        end
    end
    if unsupported >= 2 then
        return false, "edge samples missing"
    end
    if supported < 8 then
        return false, "insufficient ground support"
    end
    return true, "safe ground"
end

local function isNearEdge(player, character, root)
    if not Settings.EdgeGuard then
        return false, "edge guard disabled"
    end
    if not root then
        return true, "missing root"
    end
    local now = os.clock()
    local cached = State.EdgeCache[player]
    if cached and cached.Character == character and now - cached.At < Settings.EdgeCacheSeconds then
        return cached.Near, cached.Reason
    end
    local params = buildRaycastParams()
    local safe, reason = inspectGround(root.Position, Settings.EdgeSampleRadius, params)
    local near = not safe
    State.EdgeCache[player] = {
        Character = character,
        At = now,
        Near = near,
        Reason = reason,
    }
    return near, reason
end

local function isSafeLocalPosition(position)
    local params = buildRaycastParams()
    local safe = inspectGround(position, Settings.LocalEdgeMargin, params)
    return safe == true
end

local function hasLineOfSight(fromPosition, targetCharacter, targetRoot)
    if not Settings.RequireLineOfSight then
        return true
    end
    if not targetCharacter or not targetRoot then
        return false
    end
    local direction = targetRoot.Position - fromPosition
    local params = buildRaycastParams({LocalPlayer.Character})
    params.FilterDescendantsInstances = {LocalPlayer.Character}
    local result = raycast(fromPosition + Vector3.new(0, 2, 0), direction, params)
    return result ~= nil and result.Instance:IsDescendantOf(targetCharacter)
end

-- ============================================================================
-- 10. THREAT SCANNER AND CROWD AVOIDANCE
-- ============================================================================

local function getThreatSnapshot(origin, radius)
    local threats = {}
    local nearestDistance = math.huge
    local nearestPlayer = nil
    for _, player in ipairs(Players:GetPlayers()) do
        if isValidEnemy(player) then
            local _, humanoid, root = getCharacterInfo(player)
            if root and humanoid then
                local distance = (root.Position - origin).Magnitude
                if distance <= radius then
                    table.insert(threats, {
                        Player = player,
                        Distance = distance,
                        Root = root,
                        Humanoid = humanoid,
                    })
                    if distance < nearestDistance then
                        nearestDistance = distance
                        nearestPlayer = player
                    end
                end
            end
        end
    end
    table.sort(threats, function(a, b)
        return a.Distance < b.Distance
    end)
    return threats, nearestPlayer, nearestDistance
end

local function isFacingLocal(player, root, localPosition)
    if not root then
        return false
    end
    local look = root.CFrame.LookVector
    local direction = localPosition - root.Position
    if direction.Magnitude < 0.01 then
        return true
    end
    local dot = look:Dot(direction.Unit)
    return dot > 0.48
end

local function estimateThreat(player, distance, localPosition)
    local _, humanoid, root = getCharacterInfo(player)
    if not humanoid or not root then
        return 0
    end
    local score = 0
    if distance <= Settings.EmergencyRadius then
        score = score + 5
    elseif distance <= Settings.ThreatRadius then
        score = score + 2
    end
    if isFacingLocal(player, root, localPosition) then
        score = score + 1.5
    end
    if root.AssemblyLinearVelocity.Magnitude > 8 then
        score = score + 0.5
    end
    if humanoid.Health < humanoid.MaxHealth * 0.35 then
        score = score - 0.5
    end
    return score
end

local function getThreatLevel(localRoot)
    if not localRoot then
        return 0, {}, nil
    end
    local threats, nearest = getThreatSnapshot(localRoot.Position, Settings.ThreatRadius)
    local score = 0
    for _, entry in ipairs(threats) do
        score = score + estimateThreat(entry.Player, entry.Distance, localRoot.Position)
    end
    return score, threats, nearest
end

local function computeRetreatCandidates(localRoot, threats)
    local candidates = {}
    if not localRoot then
        return candidates
    end
    local away = Vector3.zero
    for _, entry in ipairs(threats) do
        local delta = localRoot.Position - entry.Root.Position
        if delta.Magnitude > 0.01 then
            away = away + delta.Unit / math.max(entry.Distance, 1)
        end
    end
    if away.Magnitude < 0.01 then
        away = -localRoot.CFrame.LookVector
    end
    away = away.Unit
    local right = Vector3.new(-away.Z, 0, away.X)
    local directions = {
        away,
        (away + right * 0.5).Unit,
        (away - right * 0.5).Unit,
        (away + right).Unit,
        (away - right).Unit,
        -right,
        right,
    }
    local params = buildRaycastParams()
    for index, direction in ipairs(directions) do
        local position = localRoot.Position + direction * Settings.RetreatDistance
        local safe = inspectGround(position, Settings.LocalEdgeMargin, params)
        if safe then
            local nearestDistance = math.huge
            for _, entry in ipairs(threats) do
                local distance = (position - entry.Root.Position).Magnitude
                nearestDistance = math.min(nearestDistance, distance)
            end
            table.insert(candidates, {
                Position = position,
                Score = nearestDistance - index * 0.01,
                Direction = direction,
            })
        end
    end
    table.sort(candidates, function(a, b)
        return a.Score > b.Score
    end)
    return candidates
end

local function retreatFromCrowd(localHumanoid, localRoot, threats)
    if not Settings.AutoEvade or not localHumanoid or not localRoot then
        return false
    end
    if os.clock() - State.LastRetreatAt < Settings.RetreatCooldown then
        return true
    end
    local candidates = computeRetreatCandidates(localRoot, threats)
    if #candidates == 0 then
        State.Status = "Crowd alert · no safe retreat route"
        return false
    end
    local selected = candidates[1]
    State.LastRetreatAt = os.clock()
    State.LastEvadePosition = selected.Position
    State.RetreatedCount = State.RetreatedCount + 1
    pcall(function()
        localHumanoid:MoveTo(selected.Position)
    end)
    State.Status = "Disengaging · crowd nearby"
    addEvent("DEFENSE", "Retreating from nearby players")
    return true
end

-- ============================================================================
-- 11. PATHFINDING AND SAFE APPROACH
-- ============================================================================

local function validateWaypoint(waypoint)
    if not waypoint or not waypoint.Position then
        return false
    end
    local params = buildRaycastParams()
    local safe = inspectGround(waypoint.Position, Settings.LocalEdgeMargin, params)
    return safe == true
end

local function computeSafePath(startPosition, goalPosition)
    local now = os.clock()
    local key = string.format("%d:%d:%d", math.floor(goalPosition.X / 8), math.floor(goalPosition.Y / 8), math.floor(goalPosition.Z / 8))
    local cached = State.PathCache[key]
    if cached and now - cached.At < 1.0 and cached.Valid then
        return cached.Path
    end
    if not Settings.UsePathfinding then
        return nil
    end
    local path = PathfindingService:CreatePath({
        AgentRadius = 2,
        AgentHeight = 5,
        AgentCanJump = true,
        AgentCanClimb = false,
        WaypointSpacing = 5,
    })
    local ok = pcall(function()
        path:ComputeAsync(startPosition, goalPosition)
    end)
    if not ok or path.Status ~= Enum.PathStatus.Success then
        State.PathFailures = State.PathFailures + 1
        State.PathCache[key] = {At = now, Valid = false}
        return nil
    end
    local waypoints = path:GetWaypoints()
    if #waypoints == 0 or #waypoints > Settings.MaxPathWaypoints then
        State.PathFailures = State.PathFailures + 1
        State.PathCache[key] = {At = now, Valid = false}
        return nil
    end
    for _, waypoint in ipairs(waypoints) do
        if not validateWaypoint(waypoint) then
            State.PathFailures = State.PathFailures + 1
            State.PathCache[key] = {At = now, Valid = false}
            return nil
        end
    end
    State.PathCache[key] = {At = now, Valid = true, Path = waypoints}
    return waypoints
end

local function safeApproachPoint(localRoot, targetRoot)
    local direction = localRoot.Position - targetRoot.Position
    if direction.Magnitude < 0.1 then
        direction = -targetRoot.CFrame.LookVector
    end
    direction = direction.Unit
    local point = targetRoot.Position + direction * math.max(3, Settings.PunchRange - 1.5)
    local safe = isSafeLocalPosition(point)
    if not safe then
        return nil
    end
    return point
end

local function safeStepToward(humanoid, root, goal)
    if not humanoid or not root or not goal then
        return false
    end
    local delta = Vector3.new(goal.X - root.Position.X, 0, goal.Z - root.Position.Z)
    if delta.Magnitude < 0.1 then
        return false
    end
    local direction = delta.Unit
    local stepDistance = math.min(12, delta.Magnitude)
    local candidate = root.Position + direction * stepDistance
    local safe = isSafeLocalPosition(candidate)
    if not safe then
        State.Status = "Safe step rejected · unsupported ground"
        return false
    end
    local middle = root.Position + direction * math.min(stepDistance * 0.5, 6)
    if not isSafeLocalPosition(middle) then
        State.Status = "Safe step rejected · unsafe midpoint"
        return false
    end
    pcall(function()
        humanoid:MoveTo(candidate)
    end)
    State.Status = "Walking in validated short steps"
    return true
end

local function moveToSafeGoal(humanoid, root, goal)
    if not humanoid or not root or not goal then
        return false
    end
    if not isSafeLocalPosition(goal) then
        State.Status = "Safe route rejected · edge proximity"
        return false
    end
    if os.clock() - State.LastMoveAt < Settings.MoveRefresh then
        return true
    end
    State.LastMoveAt = os.clock()
    local path = computeSafePath(root.Position, goal)
    if path and #path >= 2 then
        local waypoint = path[2]
        if waypoint.Action == Enum.PathWaypointAction.Jump then
            pcall(function()
                humanoid.Jump = true
            end)
        end
        pcall(function()
            humanoid:MoveTo(waypoint.Position)
        end)
        State.LastPathAt = os.clock()
        State.Status = "Following safe path"
        return true
    end
    -- Fallback advances in validated short segments. It never issues one long
    -- MoveTo across the map when pathfinding is unavailable or rejects a route.
    local moved = safeStepToward(humanoid, root, goal)
    if not moved then
        State.Status = "No safe path · waiting for a better route"
    end
    return moved
end

-- ============================================================================
-- 12. TARGET SCORING
-- ============================================================================

local function targetRisk(player, character, humanoid, root, localRoot)
    local risk = 0
    local distance = (root.Position - localRoot.Position).Magnitude
    local nearEdge, edgeReason = isNearEdge(player, character, root)
    if nearEdge then
        return math.huge, "edge: " .. tostring(edgeReason)
    end
    if distance > Settings.MaxChaseDistance then
        return math.huge, "outside chase limit"
    end
    if Settings.RequireLineOfSight and not hasLineOfSight(localRoot.Position, character, root) then
        return math.huge, "blocked line of sight"
    end
    local threats, _, _ = getThreatSnapshot(root.Position, 18)
    if #threats >= 3 then
        risk = risk + 5
    elseif #threats == 2 then
        risk = risk + 2
    end
    if isFacingLocal(player, root, localRoot.Position) and distance < 20 then
        risk = risk + 2.5
    end
    if root.AssemblyLinearVelocity.Magnitude > 24 then
        risk = risk + 1.5
    end
    if humanoid.Health < humanoid.MaxHealth * 0.25 then
        risk = risk - 0.8
    end
    return risk, "risk " .. tostring(round(risk, 1))
end

local function getBestTarget()
    local _, _, localRoot = getLocalInfo()
    if not localRoot then
        return nil, math.huge, "local character unavailable"
    end
    local bestPlayer = nil
    local bestDistance = math.huge
    local bestScore = math.huge
    local edgeCount = 0
    local distanceCount = 0
    local blockedCount = 0
    local crowdCount = 0
    for _, player in ipairs(Players:GetPlayers()) do
        if isValidEnemy(player) then
            local character, humanoid, root = getCharacterInfo(player)
            if character and humanoid and root then
                local distance = (root.Position - localRoot.Position).Magnitude
                if distance > Settings.ScanRadius then
                    distanceCount = distanceCount + 1
                else
                    local risk, reason = targetRisk(player, character, humanoid, root, localRoot)
                    if risk == math.huge then
                        if reason:find("edge") then
                            edgeCount = edgeCount + 1
                        elseif reason:find("blocked") then
                            blockedCount = blockedCount + 1
                        else
                            distanceCount = distanceCount + 1
                        end
                    else
                        local score = distance + risk * 8
                        if score < bestScore then
                            bestScore = score
                            bestPlayer = player
                            bestDistance = distance
                        end
                    end
                end
            end
        end
    end
    State.FilteredEdgeTargets = edgeCount
    State.FilteredDistanceTargets = distanceCount
    State.FilteredBlockedTargets = blockedCount
    State.FilteredCrowdTargets = crowdCount
    return bestPlayer, bestDistance, "scored"
end

local function setCurrentTarget(player, distance)
    if State.CurrentTarget ~= player then
        State.TargetChanges = State.TargetChanges + 1
        State.LastTargetAt = os.clock()
        if player then
            addEvent("TARGET", "Target selected: " .. getDisplayName(player))
        elseif State.CurrentTarget then
            addEvent("TARGET", "Target released")
        end
    end
    State.CurrentTarget = player
    State.CurrentTargetDistance = distance or math.huge
end

-- ============================================================================
-- 13. INPUT ADAPTER
-- ============================================================================

local function getScreenCenter()
    local viewport = Camera and Camera.ViewportSize or Vector2.new(800, 600)
    return math.floor(viewport.X * 0.5), math.floor(viewport.Y * 0.5)
end

local function sendVirtualClick()
    if not VirtualInputManager then
        return false
    end
    local x, y = getScreenCenter()
    local ok = pcall(function()
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, game, 0)
        task.wait(0.035)
        VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, game, 0)
    end)
    if ok then
        State.InputMethod = "VirtualInputManager"
        return true
    end
    return false
end

local function sendMouseClick()
    if Capabilities.Mouse1Click and Capabilities.MouseMoveAbs then
        local x, y = getScreenCenter()
        local oldX, oldY
        if Capabilities.GetMousePos then
            pcall(function()
                oldX, oldY = getmousepos()
            end)
        end
        local ok = pcall(function()
            mousemoveabs(x, y)
            task.wait(0.02)
            mouse1click()
            task.wait(0.02)
            if oldX and oldY then
                mousemoveabs(oldX, oldY)
            end
        end)
        if ok then
            State.InputMethod = "mouse1click"
            return true
        end
    end
    if Capabilities.Mouse1Press and Capabilities.Mouse1Release then
        local ok = pcall(function()
            mouse1press()
            task.wait(0.04)
            mouse1release()
        end)
        if ok then
            State.InputMethod = "mouse1press/release"
            return true
        end
    end
    return sendVirtualClick()
end

local function punchOnce()
    -- The glass panel is centered, so it can intercept a synthetic click at
    -- the screen center. Hide only the main panel for the short click window;
    -- the compact HUD remains visible and the panel is immediately restored.
    local wasVisible = Main and Main.Visible and State.UiVisible
    if wasVisible then
        Main.Visible = false
    end
    local ok = sendMouseClick()
    task.delay(0.08, function()
        if State.Alive and Main and Main.Parent and wasVisible and State.UiVisible then
            Main.Visible = true
        end
    end)
    if ok then
        State.SessionClicks = State.SessionClicks + 1
        return true
    end
    State.InputMethod = "No supported input API"
    return false
end

-- ============================================================================
-- 14. MOVEMENT AND ANTI-STUCK
-- ============================================================================

local function stopMovement(humanoid, root)
    if humanoid then
        pcall(function()
            humanoid:Move(Vector3.zero, true)
        end)
        if root then
            pcall(function()
                humanoid:MoveTo(root.Position)
            end)
        end
    end
end

local function faceTarget(localRoot, targetRoot)
    if not localRoot or not targetRoot then
        return
    end
    local origin = localRoot.Position
    local destination = Vector3.new(targetRoot.Position.X, origin.Y, targetRoot.Position.Z)
    if (destination - origin).Magnitude > 0.05 then
        pcall(function()
            localRoot.CFrame = CFrame.lookAt(origin, destination)
        end)
    end
end

local function checkStuck(root)
    if not Settings.AntiStuck or not root then
        return false
    end
    local now = os.clock()
    local position = root.Position
    if not State.LastKnownPosition then
        State.LastKnownPosition = position
        State.LastProgressAt = now
        return false
    end
    local moved = (position - State.LastKnownPosition).Magnitude
    if moved >= Settings.StuckMinTravel then
        State.LastKnownPosition = position
        State.LastProgressAt = now
        return false
    end
    if now - State.LastProgressAt >= Settings.StuckSeconds then
        State.LastKnownPosition = position
        State.LastProgressAt = now
        State.StuckCount = State.StuckCount + 1
        State.PathCache = {}
        addEvent("MOVEMENT", "Stuck detected · recalculating route")
        return true
    end
    return false
end

local function resetMovementState()
    State.LastKnownPosition = nil
    State.LastProgressAt = os.clock()
    State.PathCache = {}
end

-- ============================================================================
-- 15. FARM STATE MACHINE
-- ============================================================================

local function waitForCharacter()
    local started = os.clock()
    while State.Alive and os.clock() - started < 12 do
        local character, humanoid, root = getLocalInfo()
        if character and humanoid and root then
            return character, humanoid, root
        end
        task.wait(0.25)
    end
    return nil, nil, nil
end

local function runDefenseCheck(humanoid, root)
    if not State.DefenseEnabled then
        return false
    end
    local threatScore, threats = getThreatLevel(root)
    local lowHealth = Settings.HealthGuard and humanoid and humanoid.MaxHealth > 0
        and (humanoid.Health / humanoid.MaxHealth) <= Settings.HealthWaitPercent
    if lowHealth then
        if #threats > 0 then
            State.Status = "Health guard · disengaging to recover"
            if Settings.AutoEvade then
                return retreatFromCrowd(humanoid, root, threats)
            end
            stopMovement(humanoid, root)
            return true
        end
        stopMovement(humanoid, root)
        State.Status = "Health guard · waiting for recovery"
        return true
    end
    if Settings.AntiCrowd and (#threats >= Settings.MaxThreats or threatScore >= 8) then
        if Settings.AutoEvade then
            return retreatFromCrowd(humanoid, root, threats)
        end
        stopMovement(humanoid, root)
        State.Status = "Crowd alert · farming paused"
        return true
    end
    return false
end

local function validateTargetBeforeAction(player)
    if not player or not player.Parent or not isValidEnemy(player) then
        return false, "target unavailable"
    end
    local character, humanoid, root = getCharacterInfo(player)
    if not character or not humanoid or not root then
        return false, "target respawning"
    end
    local _, _, localRoot = getLocalInfo()
    if not localRoot then
        return false, "local character unavailable"
    end
    local distance = (root.Position - localRoot.Position).Magnitude
    if distance > Settings.MaxChaseDistance then
        return false, "target outside max chase distance"
    end
    if Settings.EdgeGuard and isNearEdge(player, character, root) then
        return false, "target near edge"
    end
    if not isSafeLocalPosition(localRoot.Position) then
        return false, "local player near edge"
    end
    return true, "valid", character, humanoid, root, distance
end

local function runFarmStep()
    local _, localHumanoid, localRoot = getLocalInfo()
    if not localRoot or not localHumanoid then
        setCurrentTarget(nil, math.huge)
        State.Status = "Waiting for character"
        return
    end

    if localHumanoid.Health <= 0 then
        setCurrentTarget(nil, math.huge)
        State.Status = "Respawning"
        return
    end

    if runDefenseCheck(localHumanoid, localRoot) then
        setCurrentTarget(nil, math.huge)
        return
    end

    if checkStuck(localRoot) then
        stopMovement(localHumanoid, localRoot)
        State.Status = "Recalculating after stuck state"
        return
    end

    local target = State.CurrentTarget
    local targetDistance = math.huge
    local targetCharacter, targetHumanoid, targetRoot
    local valid, reason
    if target then
        valid, reason, targetCharacter, targetHumanoid, targetRoot, targetDistance = validateTargetBeforeAction(target)
        if not valid then
            if reason == "target near edge" then
                State.FilteredEdgeTargets = State.FilteredEdgeTargets + 1
            end
            setCurrentTarget(nil, math.huge)
            State.Status = "Target released · " .. reason
            stopMovement(localHumanoid, localRoot)
            return
        end
        if os.clock() - State.LastTargetAt > Settings.TargetLockSeconds then
            local nextTarget, nextDistance = getBestTarget()
            if nextTarget and nextTarget ~= target and nextDistance + 8 < targetDistance then
                target = nextTarget
                setCurrentTarget(target, nextDistance)
                valid, reason, targetCharacter, targetHumanoid, targetRoot, targetDistance = validateTargetBeforeAction(target)
            end
        end
    else
        local found, distance = getBestTarget()
        if not found then
            State.Status = "Searching for safe targets"
            stopMovement(localHumanoid, localRoot)
            return
        end
        target = found
        targetDistance = distance
        setCurrentTarget(target, distance)
        valid, reason, targetCharacter, targetHumanoid, targetRoot, targetDistance = validateTargetBeforeAction(target)
        if not valid then
            setCurrentTarget(nil, math.huge)
            State.Status = "Target rejected · " .. reason
            return
        end
    end

    if not targetRoot then
        setCurrentTarget(nil, math.huge)
        State.Status = "Target disappeared"
        return
    end

    -- Validate a safe stopping point close to the target, rather than blindly
    -- MoveTo-ing the target's root and following them to a map boundary.
    local approach = safeApproachPoint(localRoot, targetRoot)
    if not approach then
        State.FilteredEdgeTargets = State.FilteredEdgeTargets + 1
        setCurrentTarget(nil, math.huge)
        State.Status = "No safe approach point · target skipped"
        stopMovement(localHumanoid, localRoot)
        return
    end

    faceTarget(localRoot, targetRoot)
    targetDistance = (targetRoot.Position - localRoot.Position).Magnitude
    State.CurrentTargetDistance = targetDistance

    if targetDistance > Settings.PunchRange then
        if Settings.AutoChase then
            moveToSafeGoal(localHumanoid, localRoot, approach)
            State.Status = string.format("Approaching %s · %.1f studs", getDisplayName(target), targetDistance)
        else
            stopMovement(localHumanoid, localRoot)
            State.Status = string.format("Target out of range · %.1f studs", targetDistance)
        end
        return
    end

    stopMovement(localHumanoid, localRoot)
    if Settings.AutoPunch and os.clock() - State.LastClickAt >= Settings.ClickInterval then
        State.LastClickAt = os.clock()
        if punchOnce() then
            State.Status = "Punch input · " .. getDisplayName(target)
        else
            State.Status = "Input unavailable · manual M1 required"
        end
    else
        State.Status = "In range · waiting for click interval"
    end
end

-- ============================================================================
-- 16. STATS READER
-- ============================================================================

local function findNumericStat(container, nameTokens)
    if not container then
        return nil
    end
    for _, object in ipairs(container:GetDescendants()) do
        if object:IsA("IntValue") or object:IsA("NumberValue") then
            local name = safeLower(object.Name)
            for _, token in ipairs(nameTokens) do
                if name:find(token, 1, true) then
                    return math.floor(object.Value)
                end
            end
        end
    end
    return nil
end

local function findTextStat(container, nameTokens)
    if not container then
        return nil
    end
    for _, object in ipairs(container:GetDescendants()) do
        if object:IsA("TextLabel") or object:IsA("TextButton") then
            local text = safeLower(object.Text)
            for _, token in ipairs(nameTokens) do
                if text:find(token, 1, true) then
                    local number = parseNumber(object.Text)
                    if number then
                        return number
                    end
                end
            end
        end
    end
    return nil
end

local function readPunches()
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    local value = findNumericStat(leaderstats, {"punch"})
    if value ~= nil then
        return value
    end
    local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    return findTextStat(playerGui, {"punch"})
end

local function readKills()
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    local value = findNumericStat(leaderstats, {"kill", "elimination"})
    if value ~= nil then
        return value
    end
    local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    return findTextStat(playerGui, {"kill", "elimination"})
end

local function readDeaths()
    local leaderstats = LocalPlayer:FindFirstChild("leaderstats")
    local value = findNumericStat(leaderstats, {"death"})
    if value ~= nil then
        return value
    end
    local playerGui = LocalPlayer:FindFirstChildOfClass("PlayerGui")
    return findTextStat(playerGui, {"death"})
end

local function updateStats()
    local punches = readPunches()
    local kills = readKills()
    local deaths = readDeaths()
    if punches ~= nil then
        if State.LastPunches ~= nil then
            local delta = punches - State.LastPunches
            if delta > 0 then
                State.SessionGain = State.SessionGain + delta
                addEvent("PUNCHES", "+" .. tostring(delta) .. " Punches")
            end
        end
        State.LastPunches = punches
        State.CurrentPunches = punches
    end
    if kills ~= nil then
        if State.Kills ~= nil and kills > State.Kills then
            State.SessionKills = State.SessionKills + (kills - State.Kills)
            addEvent("COMBAT", "Kill stat increased")
        end
        State.Kills = kills
    end
    if deaths ~= nil then
        if State.Deaths ~= nil and deaths > State.Deaths then
            State.SessionDeaths = State.SessionDeaths + (deaths - State.Deaths)
            addEvent("COMBAT", "Death stat increased")
        end
        State.Deaths = deaths
    end
    local elapsed = math.max(1, os.clock() - SESSION_STARTED_AT)
    State.PunchesPerMinute = round(State.SessionGain / elapsed * 60, 1)
    State.ClicksPerMinute = round(State.SessionClicks / elapsed * 60, 1)
end

-- ============================================================================
-- 17. PERFORMANCE MONITOR
-- ============================================================================

local FrameSamples = {}
local LastFrameSample = os.clock()
local function updateFrameStats(deltaTime)
    local now = os.clock()
    local dt = deltaTime or (now - LastFrameSample)
    LastFrameSample = now
    if dt > 0 then
        local fps = 1 / dt
        table.insert(FrameSamples, fps)
        while #FrameSamples > 30 do
            table.remove(FrameSamples, 1)
        end
        local total = 0
        for _, sample in ipairs(FrameSamples) do
            total = total + sample
        end
        State.FPS = round(total / math.max(1, #FrameSamples), 0)
        State.FrameTime = round(dt * 1000, 1)
    end
end

local function readPing()
    local ping = nil
    pcall(function()
        local network = StatsService:FindFirstChild("Network")
        if not network then
            return
        end
        local serverStats = network:FindFirstChild("ServerStatsItem")
        if not serverStats then
            return
        end
        local item = serverStats:FindFirstChild("Data Ping")
        if item then
            ping = tonumber(item:GetValue())
        end
    end)
    return ping and round(ping, 0) or nil
end

local function updatePerformance()
    local ping = readPing()
    if ping ~= nil then
        State.Ping = ping
    end
    if Settings.AdaptivePerformance then
        if State.FPS > 0 and State.FPS < 30 then
            Settings.UpdateRate = 0.28
            Settings.StatsRate = 0.9
        elseif State.FPS > 55 then
            Settings.UpdateRate = 0.16
            Settings.StatsRate = 0.6
        end
    end
end

-- ============================================================================
-- 18. ABILITY GOAL PLANNER
-- ============================================================================

local AbilityGoals = {
    {Name = "Glue", Cost = 100},
    {Name = "Boomerang", Cost = 150},
    {Name = "Soap", Cost = 200},
    {Name = "Grapple", Cost = 300},
    {Name = "Robot", Cost = 1000},
    {Name = "Mushroom", Cost = 1300},
    {Name = "Buff", Cost = 1500},
    {Name = "Bounty Hunter", Cost = 2000},
    {Name = "Deflect", Cost = 3000},
    {Name = "Overcharge", Cost = 2500},
    {Name = "Barrier", Cost = 3500},
    {Name = "Magnet", Cost = 4000},
    {Name = "Stone", Cost = 5000},
    {Name = "Snow", Cost = 6000},
    {Name = "Cards", Cost = 7000},
    {Name = "Meteor", Cost = 8000},
    {Name = "Plant", Cost = 9000},
    {Name = "Lava", Cost = 10000},
    {Name = "Blood God", Cost = 11000},
    {Name = "Bone", Cost = 12000},
    {Name = "Mage", Cost = 13000},
    {Name = "Nuclear", Cost = 14000},
    {Name = "Time", Cost = 15000},
    {Name = "Cyborg", Cost = 16000},
    {Name = "Storm", Cost = 25000},
    {Name = "Paladin", Cost = 30000},
    {Name = "Dice", Cost = 35000},
    {Name = "Freeze", Cost = 40000},
    {Name = "Pirate", Cost = 45000},
    {Name = "Cosmos", Cost = 50000},
    {Name = "Quantum", Cost = 60000},
    {Name = "Berserker", Cost = 70000},
    {Name = "Railgun", Cost = 75000},
    {Name = "Stardust", Cost = 80000},
    {Name = "Plasma", Cost = 100000},
    {Name = "Midas", Cost = 150000},
}

State.AbilityCatalog = AbilityGoals

getGoalInfo = function()
    local current = State.CurrentPunches or 0
    local target = tonumber(Settings.GoalPunches) or 0
    local remaining = math.max(0, target - current)
    local progress = target > 0 and clamp(current / target, 0, 1) or 0
    return current, target, remaining, progress
end

local HistoryLoaded, HistoryReason = loadSessionHistory()
if not HistoryLoaded and Settings.ShowDebug then
    addEvent("HISTORY", HistoryReason)
end

local function setGoal(name, cost)
    Settings.GoalAbility = tostring(name)
    Settings.GoalPunches = tonumber(cost) or Settings.GoalPunches
    markConfigDirty()
    notify("Goal updated", Settings.GoalAbility .. " · " .. formatNumber(Settings.GoalPunches) .. " Punches", 2.4, "GOAL")
end

-- ============================================================================
-- 19. UI HELPERS
-- ============================================================================

local function getGuiParent()
    if Capabilities.GetHui then
        local ok, result = pcall(gethui)
        if ok and result then
            return result
        end
    end
    return CoreGui
end

local GuiParent = getGuiParent()
local ExistingGui = GuiParent:FindFirstChild("AbilityNexusNexus")
if ExistingGui then
    pcall(function()
        ExistingGui:Destroy()
    end)
end

local function create(className, properties, parent)
    local object = Instance.new(className)
    for key, value in pairs(properties or {}) do
        pcall(function()
            object[key] = value
        end)
    end
    object.Parent = parent
    table.insert(UiObjects, object)
    return object
end

local function addCorner(parent, radius)
    return create("UICorner", {CornerRadius = UDim.new(0, radius or 10)}, parent)
end

local function addStroke(parent, color, transparency, thickness)
    return create("UIStroke", {
        Color = color or Theme.Accent,
        Transparency = transparency or 0.65,
        Thickness = thickness or 1,
    }, parent)
end

local function addGradient(parent, colorA, colorB, rotation)
    return create("UIGradient", {
        Rotation = rotation or 0,
        Color = ColorSequence.new(colorA or Theme.Accent, colorB or Theme.Accent2),
    }, parent)
end

local function tween(object, duration, properties, style, direction)
    if not object or not object.Parent then
        return nil
    end
    local info = TweenInfo.new(duration or 0.18, style or Enum.EasingStyle.Quart, direction or Enum.EasingDirection.Out)
    local ok, result = pcall(function()
        return TweenService:Create(object, info, properties)
    end)
    if ok and result then
        table.insert(ActiveTweens, result)
        result:Play()
        return result
    end
    return nil
end

local function label(parent, text, position, size, textSize, color, font)
    return create("TextLabel", {
        BackgroundTransparency = 1,
        Position = position or UDim2.new(),
        Size = size or UDim2.new(1, 0, 0, 22),
        Font = font or Enum.Font.Gotham,
        Text = text or "",
        TextColor3 = color or Theme.Text,
        TextSize = textSize or 12,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextYAlignment = Enum.TextYAlignment.Center,
        TextWrapped = true,
    }, parent)
end

local function button(parent, text, position, size, callback, style)
    style = style or {}
    local object = create("TextButton", {
        Position = position,
        Size = size,
        BackgroundColor3 = style.Color or Theme.Card,
        BackgroundTransparency = style.Transparency or 0.12,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamSemibold,
        Text = text,
        TextColor3 = style.TextColor or Theme.Text,
        TextSize = style.TextSize or 11,
        AutoButtonColor = false,
    }, parent)
    addCorner(object, style.Radius or 10)
    if style.Stroke ~= false then
        addStroke(object, style.StrokeColor or Theme.Accent, 0.82, 1)
    end
    object.MouseEnter:Connect(function()
        tween(object, 0.12, {BackgroundTransparency = math.max(0, (style.Transparency or 0.12) - 0.08)})
    end)
    object.MouseLeave:Connect(function()
        tween(object, 0.12, {BackgroundTransparency = style.Transparency or 0.12})
    end)
    object.MouseButton1Click:Connect(function()
        if callback then
            local ok, err = pcall(callback)
            if not ok then
                addEvent("UI", "Button callback: " .. tostring(err))
            end
        end
    end)
    return object
end

local function card(parent, title, subtitle, y, height)
    local frame = create("Frame", {
        Position = UDim2.fromOffset(0, y or 0),
        Size = UDim2.new(1, 0, 0, height or 82),
        BackgroundColor3 = Theme.Card,
        BackgroundTransparency = 0.32,
        BorderSizePixel = 0,
    }, parent)
    addCorner(frame, 14)
    addStroke(frame, Theme.Accent, 0.88, 1)
    label(frame, title, UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 19), 12, Theme.Text, Enum.Font.GothamBold)
    if subtitle then
        label(frame, subtitle, UDim2.fromOffset(14, 29), UDim2.new(1, -28, 0, 17), 9, Theme.Muted)
    end
    return frame
end

local function createToggle(parent, title, description, initial, callback, y)
    local row = create("Frame", {
        Position = UDim2.fromOffset(0, y or 0),
        Size = UDim2.new(1, 0, 0, 48),
        BackgroundTransparency = 1,
    }, parent)
    label(row, title, UDim2.fromOffset(4, 2), UDim2.new(1, -98, 0, 20), 11, Theme.Text, Enum.Font.GothamSemibold)
    if description then
        label(row, description, UDim2.fromOffset(4, 22), UDim2.new(1, -100, 0, 17), 8, Theme.Muted)
    end
    local track = create("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -4, 0.5, 0),
        Size = UDim2.fromOffset(48, 25),
        BackgroundColor3 = initial and Theme.Accent2 or Color3.fromRGB(67, 61, 77),
        BorderSizePixel = 0,
        Text = "",
        AutoButtonColor = false,
    }, row)
    addCorner(track, 13)
    local knob = create("Frame", {
        Position = initial and UDim2.fromOffset(25, 3) or UDim2.fromOffset(3, 3),
        Size = UDim2.fromOffset(19, 19),
        BackgroundColor3 = Color3.fromRGB(255, 255, 255),
        BorderSizePixel = 0,
    }, track)
    addCorner(knob, 10)
    local value = initial == true
    local function render()
        tween(track, 0.14, {BackgroundColor3 = value and Theme.Accent2 or Color3.fromRGB(67, 61, 77)})
        tween(knob, 0.14, {Position = value and UDim2.fromOffset(25, 3) or UDim2.fromOffset(3, 3)})
    end
    track.MouseButton1Click:Connect(function()
        value = not value
        render()
        if callback then
            callback(value)
        end
        markConfigDirty()
    end)
    MenuControls[title] = {Set = function(newValue) value = newValue == true render() end, Get = function() return value end}
    return row
end

local function createCycle(parent, title, description, values, initial, callback, y)
    local row = create("Frame", {
        Position = UDim2.fromOffset(0, y or 0),
        Size = UDim2.new(1, 0, 0, 44),
        BackgroundTransparency = 1,
    }, parent)
    label(row, title, UDim2.fromOffset(4, 1), UDim2.new(1, -142, 0, 20), 11, Theme.Text, Enum.Font.GothamSemibold)
    if description then
        label(row, description, UDim2.fromOffset(4, 22), UDim2.new(1, -145, 0, 15), 8, Theme.Muted)
    end
    local index = 1
    for i, value in ipairs(values) do
        if tostring(value) == tostring(initial) then
            index = i
            break
        end
    end
    local control
    control = button(row, tostring(values[index]), UDim2.new(1, -130, 0, 5), UDim2.fromOffset(126, 32), function()
        index = index + 1
        if index > #values then
            index = 1
        end
        if control then
            control.Text = tostring(values[index])
        end
        if callback then
            callback(values[index])
        end
        markConfigDirty()
    end)
    MenuControls[title] = {Get = function() return values[index] end}
    return row
end

local function createSlider(parent, title, description, minimum, maximum, initial, callback, y)
    local row = create("Frame", {
        Position = UDim2.fromOffset(0, y or 0),
        Size = UDim2.new(1, 0, 0, 58),
        BackgroundTransparency = 1,
    }, parent)
    local titleLabel = label(row, title, UDim2.fromOffset(4, 0), UDim2.new(1, -80, 0, 20), 11, Theme.Text, Enum.Font.GothamSemibold)
    local valueLabel = label(row, tostring(initial), UDim2.new(1, -72, 0, 0), UDim2.fromOffset(68, 20), 10, Theme.Accent)
    valueLabel.TextXAlignment = Enum.TextXAlignment.Right
    if description then
        label(row, description, UDim2.fromOffset(4, 20), UDim2.new(1, -8, 0, 13), 8, Theme.Muted)
    end
    local bar = create("Frame", {
        Position = UDim2.fromOffset(4, 42),
        Size = UDim2.new(1, -8, 0, 6),
        BackgroundColor3 = Color3.fromRGB(75, 65, 91),
        BorderSizePixel = 0,
    }, row)
    addCorner(bar, 5)
    local fill = create("Frame", {
        Size = UDim2.new((initial - minimum) / (maximum - minimum), 0, 1, 0),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
    }, bar)
    addCorner(fill, 5)
    local draggingSlider = false
    local value = initial
    local function setValue(nextValue)
        value = clamp(nextValue, minimum, maximum)
        local alpha = (value - minimum) / (maximum - minimum)
        fill.Size = UDim2.new(alpha, 0, 1, 0)
        valueLabel.Text = tostring(round(value, 2))
        if callback then
            callback(value)
        end
        markConfigDirty()
    end
    bar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            draggingSlider = true
            local alpha = clamp((input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
            setValue(minimum + (maximum - minimum) * alpha)
        end
    end)
    makeConnection(UserInputService.InputChanged, function(input)
        if draggingSlider and input.UserInputType == Enum.UserInputType.MouseMovement then
            local alpha = clamp((input.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
            setValue(minimum + (maximum - minimum) * alpha)
        end
    end)
    makeConnection(UserInputService.InputEnded, function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            draggingSlider = false
        end
    end)
    MenuControls[title] = {Get = function() return value end, Set = setValue}
    return row
end

-- ============================================================================
-- 20. MAIN GUI ROOT
-- ============================================================================

local ScreenGui = create("ScreenGui", {
    Name = "AbilityNexusNexus",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, GuiParent)

Main = create("Frame", {
    Name = "Main",
    Size = UDim2.fromOffset(780, 620),
    Position = UDim2.new(0.5, -390, 0.5, -310),
    BackgroundColor3 = Theme.Background,
    BackgroundTransparency = 0.10,
    BorderSizePixel = 0,
}, ScreenGui)
addCorner(Main, 22)
addStroke(Main, Theme.Accent, 0.48, 1.35)
addGradient(Main, Theme.Panel, Theme.Background, 28)

local TopBar = create("Frame", {
    Name = "TopBar",
    Size = UDim2.new(1, 0, 0, 76),
    BackgroundColor3 = Color3.fromRGB(255, 255, 255),
    BackgroundTransparency = 0.93,
    BorderSizePixel = 0,
}, Main)
addCorner(TopBar, 22)

local BrandMark = create("Frame", {
    Position = UDim2.fromOffset(18, 17),
    Size = UDim2.fromOffset(42, 42),
    BackgroundColor3 = Theme.Accent2,
    BackgroundTransparency = 0.05,
    BorderSizePixel = 0,
}, TopBar)
addCorner(BrandMark, 13)
label(BrandMark, "A", UDim2.new(0, 0, 0, -1), UDim2.new(1, 0, 1, 0), 22, Color3.new(1, 1, 1), Enum.Font.GothamBlack).TextXAlignment = Enum.TextXAlignment.Center

label(TopBar, "ABILITY NEXUS", UDim2.fromOffset(72, 13), UDim2.fromOffset(300, 30), 20, Theme.Text, Enum.Font.GothamBlack)
label(TopBar, "NEXUS EDITION  ·  BY HALERAX67", UDim2.fromOffset(73, 43), UDim2.fromOffset(310, 18), 9, Theme.Muted, Enum.Font.GothamMedium)

local TopStatus = create("Frame", {
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -66, 0.5, 0),
    Size = UDim2.fromOffset(112, 30),
    BackgroundColor3 = Theme.Card,
    BackgroundTransparency = 0.24,
    BorderSizePixel = 0,
}, TopBar)
addCorner(TopStatus, 10)
local TopStatusDot = create("Frame", {
    Position = UDim2.fromOffset(11, 11),
    Size = UDim2.fromOffset(8, 8),
    BackgroundColor3 = Theme.Warning,
    BorderSizePixel = 0,
}, TopStatus)
addCorner(TopStatusDot, 6)
label(TopStatus, "IDLE", UDim2.fromOffset(26, 0), UDim2.new(1, -32, 1, 0), 9, Theme.Text, Enum.Font.GothamBold)

local CloseButton = button(TopBar, "×", UDim2.new(1, -48, 0, 19), UDim2.fromOffset(32, 32), function()
    State.UiVisible = false
    Main.Visible = false
end, {Color = Theme.Danger, Transparency = 0.35, TextSize = 20, Radius = 9})

local Sidebar = create("Frame", {
    Name = "Sidebar",
    Position = UDim2.fromOffset(14, 90),
    Size = UDim2.new(0, 174, 1, -105),
    BackgroundColor3 = Theme.Panel,
    BackgroundTransparency = 0.30,
    BorderSizePixel = 0,
}, Main)
addCorner(Sidebar, 16)
addStroke(Sidebar, Theme.Accent, 0.9, 1)

local Content = create("Frame", {
    Name = "PageContent",
    Position = UDim2.fromOffset(202, 90),
    Size = UDim2.new(1, -216, 1, -105),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
}, Main)

local SidebarTitle = label(Sidebar, "WORKSPACE", UDim2.fromOffset(13, 14), UDim2.new(1, -26, 0, 18), 9, Theme.Muted, Enum.Font.GothamBold)

local PageDefinitions = {
    {Name = "Overview", Icon = "◈", Caption = "CONTROL CENTER"},
    {Name = "Farm", Icon = "✦", Caption = "PUNCH AUTOMATION"},
    {Name = "Defense", Icon = "⬡", Caption = "SURVIVAL SYSTEM"},
    {Name = "Progress", Icon = "↗", Caption = "GOAL TRACKER"},
    {Name = "Settings", Icon = "⚙", Caption = "CONFIGURATION"},
    {Name = "Diagnostics", Icon = "⌘", Caption = "SYSTEM STATUS"},
}

local PageFrames = {}
local PageNavButtons = {}

local function createPage(name)
    local page = create("ScrollingFrame", {
        Name = name,
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        ScrollBarThickness = 3,
        ScrollBarImageColor3 = Theme.Accent,
        CanvasSize = UDim2.new(0, 0, 0, 0),
        AutomaticCanvasSize = Enum.AutomaticSize.Y,
    }, Content)
    local layout = create("UIListLayout", {
        Padding = UDim.new(0, 10),
        SortOrder = Enum.SortOrder.LayoutOrder,
    }, page)
    local padding = create("UIPadding", {
        PaddingTop = UDim.new(0, 4),
        PaddingBottom = UDim.new(0, 12),
        PaddingLeft = UDim.new(0, 2),
        PaddingRight = UDim.new(0, 8),
    }, page)
    PageFrames[name] = page
    return page
end

local function createPageHeader(parent, title, subtitle)
    local frame = create("Frame", {
        Size = UDim2.new(1, -4, 0, 52),
        BackgroundTransparency = 1,
        LayoutOrder = -100,
    }, parent)
    label(frame, title, UDim2.fromOffset(2, 0), UDim2.new(1, -4, 0, 28), 18, Theme.Text, Enum.Font.GothamBlack)
    label(frame, subtitle, UDim2.fromOffset(3, 29), UDim2.new(1, -4, 0, 18), 9, Theme.Muted)
    return frame
end

local function selectPage(name)
    State.ActivePage = name
    for pageName, page in pairs(PageFrames) do
        page.Visible = pageName == name
    end
    for pageName, nav in pairs(PageNavButtons) do
        local selected = pageName == name
        nav.BackgroundTransparency = selected and 0.12 or 1
        nav.TextColor3 = selected and Theme.Text or Theme.Muted
        if nav:FindFirstChild("AccentBar") then
            nav.AccentBar.Visible = selected
        end
    end
end

for index, definition in ipairs(PageDefinitions) do
    local nav = create("TextButton", {
        Position = UDim2.fromOffset(8, 39 + (index - 1) * 43),
        Size = UDim2.new(1, -16, 0, 37),
        BackgroundColor3 = Theme.Accent2,
        BackgroundTransparency = index == 1 and 0.12 or 1,
        BorderSizePixel = 0,
        Font = Enum.Font.GothamSemibold,
        Text = "  " .. definition.Icon .. "   " .. definition.Name,
        TextColor3 = index == 1 and Theme.Text or Theme.Muted,
        TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Left,
        AutoButtonColor = false,
    }, Sidebar)
    addCorner(nav, 10)
    local bar = create("Frame", {
        Name = "AccentBar",
        Position = UDim2.fromOffset(0, 7),
        Size = UDim2.fromOffset(3, 23),
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
        Visible = index == 1,
    }, nav)
    addCorner(bar, 3)
    nav.MouseButton1Click:Connect(function()
        selectPage(definition.Name)
    end)
    PageNavButtons[definition.Name] = nav
    createPage(definition.Name)
end

local SidebarFooter = label(Sidebar, "HALERAX67  ·  v" .. SCRIPT_VERSION, UDim2.new(0, 12, 1, -28), UDim2.new(1, -24, 0, 16), 8, Theme.Muted, Enum.Font.GothamMedium)

-- ============================================================================
-- 21. PAGE: OVERVIEW
-- ============================================================================

local OverviewPage = PageFrames.Overview
createPageHeader(OverviewPage, "Control Center", "Your session at a glance. Safe farming, stats and system health.")

local OverviewHero = card(OverviewPage, "WELCOME BACK, " .. safeString(LocalPlayer.DisplayName or LocalPlayer.Name, 22), "ABILITY NEXUS · PUNCHES FARM · HALERAX67", 0, 104)
OverviewHero.LayoutOrder = 1
local HeroStatus = label(OverviewHero, "●  SYSTEM STANDBY", UDim2.fromOffset(14, 59), UDim2.new(1, -28, 0, 19), 10, Theme.Success, Enum.Font.GothamBold)

local OverviewGrid = create("Frame", {
    Size = UDim2.new(1, -4, 0, 90),
    BackgroundTransparency = 1,
    LayoutOrder = 2,
}, OverviewPage)
local gridLayout = create("UIGridLayout", {
    CellSize = UDim2.new(0.48, 0, 1, 0),
    CellPadding = UDim2.new(0.025, 0, 0, 0),
    FillDirectionMaxCells = 2,
    SortOrder = Enum.SortOrder.LayoutOrder,
}, OverviewGrid)

local function metricCard(parent, title, initial, order)
    local frame = create("Frame", {
        BackgroundColor3 = Theme.Card,
        BackgroundTransparency = 0.25,
        BorderSizePixel = 0,
        LayoutOrder = order or 1,
    }, parent)
    addCorner(frame, 13)
    addStroke(frame, Theme.Accent, 0.9, 1)
    label(frame, title, UDim2.fromOffset(12, 10), UDim2.new(1, -24, 0, 16), 8, Theme.Muted, Enum.Font.GothamBold)
    local value = label(frame, initial or "—", UDim2.fromOffset(12, 31), UDim2.new(1, -24, 0, 31), 21, Theme.Text, Enum.Font.GothamBlack)
    return value
end

local MetricPunches = metricCard(OverviewGrid, "CURRENT PUNCHES", "—", 1)
local MetricGain = metricCard(OverviewGrid, "SESSION GAIN", "+0", 2)
local MetricFps = metricCard(OverviewGrid, "FPS", "—", 3)
local MetricPing = metricCard(OverviewGrid, "PING", "—", 4)

local OverviewStatusCard = card(OverviewPage, "FARM STATUS", "Live activity and selected target.", 0, 78)
OverviewStatusCard.LayoutOrder = 3
local OverviewStatus = label(OverviewStatusCard, "Idle · Press Start Farm", UDim2.fromOffset(14, 51), UDim2.new(1, -28, 0, 18), 10, Theme.Text)

local StartOverviewButton = button(OverviewPage, "START PUNCHES FARM", UDim2.new(), UDim2.new(1, -4, 0, 43), function()
    if setFarmEnabled then
        setFarmEnabled(not State.FarmEnabled)
    end
end, {Color = Theme.Accent2, Transparency = 0.05, Radius = 12, TextSize = 12})
StartOverviewButton.LayoutOrder = 4
addGradient(StartOverviewButton, Theme.Accent, Theme.Accent2, 0)

local OverviewEventCard = card(OverviewPage, "LATEST EVENT", "Most recent event from this session.", 0, 70)
OverviewEventCard.LayoutOrder = 5
local LatestEvent = label(OverviewEventCard, "No events yet.", UDim2.fromOffset(14, 48), UDim2.new(1, -28, 0, 17), 9, Theme.Muted)

-- ============================================================================
-- 22. PAGE: FARM
-- ============================================================================

local FarmPage = PageFrames.Farm
createPageHeader(FarmPage, "Punches Automation", "Normal client inputs with safe target selection.")

local FarmControlsCard = card(FarmPage, "FARM CONTROLS", "Enable automation and tune target selection.", 0, 80)
FarmControlsCard.LayoutOrder = 1
local FarmStateText = label(FarmControlsCard, "Farm: OFF", UDim2.fromOffset(14, 50), UDim2.new(1, -28, 0, 18), 10, Theme.Warning, Enum.Font.GothamBold)

local FarmToggleRow = create("Frame", {
    Size = UDim2.new(1, -4, 0, 49),
    BackgroundTransparency = 1,
    LayoutOrder = 2,
}, FarmPage)
createToggle(FarmToggleRow, "Auto Chase", "Walk toward a safe approach point.", Settings.AutoChase, function(value)
    Settings.AutoChase = value
end, 0)

local AutoPunchRow = create("Frame", {
    Size = UDim2.new(1, -4, 0, 49),
    BackgroundTransparency = 1,
    LayoutOrder = 3,
}, FarmPage)
createToggle(AutoPunchRow, "Auto Punch", "Send regular M1 input when close enough.", Settings.AutoPunch, function(value)
    Settings.AutoPunch = value
end, 0)

local TeamRow = create("Frame", {
    Size = UDim2.new(1, -4, 0, 49),
    BackgroundTransparency = 1,
    LayoutOrder = 4,
}, FarmPage)
createToggle(TeamRow, "Team Check", "Skip players on your team.", Settings.TeamCheck, function(value)
    Settings.TeamCheck = value
end, 0)

local FriendRow = create("Frame", {
    Size = UDim2.new(1, -4, 0, 49),
    BackgroundTransparency = 1,
    LayoutOrder = 5,
}, FarmPage)
createToggle(FriendRow, "Ignore Friends", "Do not select Roblox friends.", Settings.IgnoreFriends, function(value)
    Settings.IgnoreFriends = value
end, 0)

local SightRow = create("Frame", {
    Size = UDim2.new(1, -4, 0, 49),
    BackgroundTransparency = 1,
    LayoutOrder = 6,
}, FarmPage)
createToggle(SightRow, "Line of Sight", "Skip targets behind solid obstacles.", Settings.RequireLineOfSight, function(value)
    Settings.RequireLineOfSight = value
end, 0)

local FarmSliderCard = card(FarmPage, "TARGET TUNING", "Conservative ranges reduce pointless chasing.", 0, 56)
FarmSliderCard.LayoutOrder = 7

local ScanSliderHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 58), BackgroundTransparency = 1, LayoutOrder = 8}, FarmPage)
createSlider(ScanSliderHolder, "Scan Radius", "How far the target scanner looks.", 40, 220, Settings.ScanRadius, function(value) Settings.ScanRadius = math.floor(value) end, 0)

local ChaseSliderHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 58), BackgroundTransparency = 1, LayoutOrder = 9}, FarmPage)
createSlider(ChaseSliderHolder, "Max Chase Distance", "Hard limit; targets beyond it are ignored.", 25, 160, Settings.MaxChaseDistance, function(value) Settings.MaxChaseDistance = math.floor(value) end, 0)

local RangeSliderHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 58), BackgroundTransparency = 1, LayoutOrder = 10}, FarmPage)
createSlider(RangeSliderHolder, "Punch Range", "Stop moving before reaching the target.", 4, 12, Settings.PunchRange, function(value) Settings.PunchRange = round(value, 1) end, 0)

local IntervalSliderHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 58), BackgroundTransparency = 1, LayoutOrder = 11}, FarmPage)
createSlider(IntervalSliderHolder, "Click Interval", "Client input pacing; server cooldown still applies.", 0.27, 0.75, Settings.ClickInterval, function(value) Settings.ClickInterval = round(value, 2) end, 0)

local MovementSliderHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 58), BackgroundTransparency = 1, LayoutOrder = 12}, FarmPage)
createSlider(MovementSliderHolder, "Target Lock", "Seconds before evaluating a better target.", 0.3, 3.0, Settings.TargetLockSeconds, function(value) Settings.TargetLockSeconds = round(value, 2) end, 0)

-- ============================================================================
-- 23. PAGE: DEFENSE
-- ============================================================================

local DefensePage = PageFrames.Defense
createPageHeader(DefensePage, "Defense System", "Avoid edge chases, crowded fights and stuck movement.")

local DefenseSummary = card(DefensePage, "SAFE FARM STATUS", "The farm disengages when the local area becomes too dangerous.", 0, 80)
DefenseSummary.LayoutOrder = 1
local DefenseStateLabel = label(DefenseSummary, "Defense: ACTIVE", UDim2.fromOffset(14, 51), UDim2.new(1, -28, 0, 18), 10, Theme.Success, Enum.Font.GothamBold)

local function defenseToggle(title, description, key, order)
    local holder = create("Frame", {Size = UDim2.new(1, -4, 0, 49), BackgroundTransparency = 1, LayoutOrder = order}, DefensePage)
    createToggle(holder, title, description, Settings[key], function(value) Settings[key] = value end, 0)
end

defenseToggle("Edge Guard", "Reject targets and approach points without safe ground.", "EdgeGuard", 2)
defenseToggle("Anti-Crowd", "Pause farming when multiple opponents close in.", "AntiCrowd", 3)
defenseToggle("Auto Evade", "Move away from a nearby group using safe ground probes.", "AutoEvade", 4)
defenseToggle("Health Guard", "Stop farming at low health and retreat if enemies are close.", "HealthGuard", 5)
defenseToggle("Anti-Stuck", "Detect stalled movement and clear the path cache.", "AntiStuck", 6)
defenseToggle("Pathfinding", "Use Roblox pathfinding and validate each waypoint.", "UsePathfinding", 7)

local HealthSliderHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 58), BackgroundTransparency = 1, LayoutOrder = 8}, DefensePage)
createSlider(HealthSliderHolder, "Health Recovery Threshold", "Pause farm below this percentage of max health.", 0.15, 0.65, Settings.HealthWaitPercent, function(value) Settings.HealthWaitPercent = round(value, 2) end, 0)

local DefenseThreatSlider = create("Frame", {Size = UDim2.new(1, -4, 0, 58), BackgroundTransparency = 1, LayoutOrder = 9}, DefensePage)
createSlider(DefenseThreatSlider, "Threat Radius", "Distance used for nearby-enemy detection.", 10, 45, Settings.ThreatRadius, function(value) Settings.ThreatRadius = math.floor(value) end, 0)

local DefenseCountSlider = create("Frame", {Size = UDim2.new(1, -4, 0, 58), BackgroundTransparency = 1, LayoutOrder = 10}, DefensePage)
createSlider(DefenseCountSlider, "Crowd Threshold", "Enemies required before disengaging.", 1, 4, Settings.MaxThreats, function(value) Settings.MaxThreats = math.floor(value) end, 0)

local DefenseRetreatSlider = create("Frame", {Size = UDim2.new(1, -4, 0, 58), BackgroundTransparency = 1, LayoutOrder = 11}, DefensePage)
createSlider(DefenseRetreatSlider, "Retreat Distance", "How far to move away from a dangerous group.", 12, 55, Settings.RetreatDistance, function(value) Settings.RetreatDistance = math.floor(value) end, 0)

local DefenseCooldownSlider = create("Frame", {Size = UDim2.new(1, -4, 0, 58), BackgroundTransparency = 1, LayoutOrder = 12}, DefensePage)
createSlider(DefenseCooldownSlider, "Retreat Cooldown", "Minimum time between automatic retreats.", 0.5, 5, Settings.RetreatCooldown, function(value) Settings.RetreatCooldown = round(value, 1) end, 0)

local DefenseStatsCard = card(DefensePage, "DEFENSE COUNTERS", "How often the safety system intervened.", 0, 78)
DefenseStatsCard.LayoutOrder = 13
local DefenseCounters = label(DefenseStatsCard, "Retreats: 0  ·  Edge skips: 0  ·  Stuck recoveries: 0", UDim2.fromOffset(14, 49), UDim2.new(1, -28, 0, 20), 9, Theme.Text)

-- ============================================================================
-- 24. PAGE: PROGRESS
-- ============================================================================

local ProgressPage = PageFrames.Progress
createPageHeader(ProgressPage, "Progress Tracker", "Track Punch gain and your next ability goal.")

local ProgressCard = card(ProgressPage, "NEXT ABILITY", "Choose a target unlock and monitor the remaining Punches.", 0, 110)
ProgressCard.LayoutOrder = 1
local GoalNameLabel = label(ProgressCard, Settings.GoalAbility, UDim2.fromOffset(14, 51), UDim2.new(1, -28, 0, 23), 17, Theme.Accent, Enum.Font.GothamBlack)
local GoalProgressLabel = label(ProgressCard, "0 / " .. formatNumber(Settings.GoalPunches), UDim2.fromOffset(14, 78), UDim2.new(1, -28, 0, 17), 9, Theme.Muted)
local GoalEtaLabel = label(ProgressCard, "ETA: waiting for Punch data", UDim2.fromOffset(14, 119), UDim2.new(1, -28, 0, 15), 8, Theme.Muted)
ProgressCard.Size = UDim2.new(1, -4, 0, 137)
local GoalBar = create("Frame", {Position = UDim2.fromOffset(14, 99), Size = UDim2.new(1, -28, 0, 5), BackgroundColor3 = Color3.fromRGB(75, 64, 90), BorderSizePixel = 0}, ProgressCard)
addCorner(GoalBar, 5)
local GoalFill = create("Frame", {Size = UDim2.new(0, 0, 1, 0), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0}, GoalBar)
addCorner(GoalFill, 5)

local GoalSelectCard = card(ProgressPage, "QUICK GOALS", "Choose from common Punch abilities.", 0, 60)
GoalSelectCard.LayoutOrder = 2
local GoalButtonsHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 200), BackgroundTransparency = 1, LayoutOrder = 3}, ProgressPage)
local GoalGrid = create("UIGridLayout", {CellSize = UDim2.new(0.31, 0, 0, 36), CellPadding = UDim2.new(0.025, 0, 0, 7), SortOrder = Enum.SortOrder.LayoutOrder}, GoalButtonsHolder)
for index, goal in ipairs({AbilityGoals[1], AbilityGoals[2], AbilityGoals[3], AbilityGoals[4], AbilityGoals[5], AbilityGoals[6], AbilityGoals[7], AbilityGoals[8], AbilityGoals[9], AbilityGoals[10], AbilityGoals[11], AbilityGoals[12]}) do
    button(GoalButtonsHolder, goal.Name, UDim2.new(), UDim2.new(), function()
        setGoal(goal.Name, goal.Cost)
    end, {TextSize = 9, Radius = 8})
end

local SessionStatsCard = card(ProgressPage, "SESSION STATISTICS", "Values are read from visible player stats when available.", 0, 100)
SessionStatsCard.LayoutOrder = 4
local SessionStatsLabel = label(SessionStatsCard, "Punches gained: +0\nKills: 0  ·  Deaths: 0\nPunches per minute: 0", UDim2.fromOffset(14, 48), UDim2.new(1, -28, 0, 45), 10, Theme.Text)

local HistoryCard = card(ProgressPage, "RECENT SESSIONS", "Up to 30 local session snapshots.", 0, 60)
HistoryCard.LayoutOrder = 5
HistoryCard.Size = UDim2.new(1, -4, 0, 142)
local HistoryText = label(HistoryCard, "Session archive unavailable.", UDim2.fromOffset(14, 48), UDim2.new(1, -28, 0, 82), 8, Theme.Muted)
HistoryText.TextYAlignment = Enum.TextYAlignment.Top

-- ============================================================================
-- 25. PAGE: SETTINGS
-- ============================================================================

local SettingsPage = PageFrames.Settings
createPageHeader(SettingsPage, "Configuration", "Themes, performance, hotkeys and saved settings.")

local ThemeCard = card(SettingsPage, "THEME STUDIO", "Switch the glass palette.", 0, 60)
ThemeCard.LayoutOrder = 1
local ThemeHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 76), BackgroundTransparency = 1, LayoutOrder = 2}, SettingsPage)
local ThemeGrid = create("UIGridLayout", {CellSize = UDim2.new(0.19, 0, 0, 34), CellPadding = UDim2.new(0.012, 0, 0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, ThemeHolder)

local function applyTheme(name)
    local selected = Themes[name]
    if not selected then
        return false
    end
    Settings.Theme = name
    Theme = selected
    markConfigDirty()
    notify("Theme Studio", name .. " theme selected", 2, "SUCCESS")
    -- Update the most visible shared surfaces. Full reload applies every nested color.
    Main.BackgroundColor3 = Theme.Background
    Main:FindFirstChildOfClass("UIStroke").Color = Theme.Accent
    return true
end

for themeName in pairs(Themes) do
    button(ThemeHolder, themeName, UDim2.new(), UDim2.new(), function()
        applyTheme(themeName)
    end, {Color = Themes[themeName].Card, TextSize = 8, Radius = 8})
end

local PerformanceCard = card(SettingsPage, "PERFORMANCE", "Reduce local visual load; original values are restored on cleanup.", 0, 60)
PerformanceCard.LayoutOrder = 3
local AdaptiveHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 49), BackgroundTransparency = 1, LayoutOrder = 4}, SettingsPage)
createToggle(AdaptiveHolder, "Adaptive Performance", "Adjust scan and stats frequency based on FPS.", Settings.AdaptivePerformance, function(value) Settings.AdaptivePerformance = value end, 0)

local PotatoHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 49), BackgroundTransparency = 1, LayoutOrder = 5}, SettingsPage)
createToggle(PotatoHolder, "Potato Mode", "Disable selected local visual effects, with restore support.", Settings.PotatoMode, function(value) Settings.PotatoMode = value end, 0)

local HistoryHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 49), BackgroundTransparency = 1, LayoutOrder = 6}, SettingsPage)
createToggle(HistoryHolder, "Save Session History", "Store local performance snapshots between executions.", Settings.SaveHistory, function(value) Settings.SaveHistory = value end, 0)

local RadarHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 49), BackgroundTransparency = 1, LayoutOrder = 7}, SettingsPage)
createToggle(RadarHolder, "Mini Radar", "Show nearby players relative to your character.", Settings.ShowRadar, function(value) Settings.ShowRadar = value end, 0)

local CrosshairHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 49), BackgroundTransparency = 1, LayoutOrder = 8}, SettingsPage)
createToggle(CrosshairHolder, "Custom Crosshair", "Display a small center-screen indicator.", Settings.ShowCrosshair, function(value) Settings.ShowCrosshair = value end, 0)

local HudHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 49), BackgroundTransparency = 1, LayoutOrder = 9}, SettingsPage)
createToggle(HudHolder, "Status HUD", "Show the compact top-right session overlay.", Settings.ShowStatusHud, function(value) Settings.ShowStatusHud = value end, 0)

local DebugHolder = create("Frame", {Size = UDim2.new(1, -4, 0, 49), BackgroundTransparency = 1, LayoutOrder = 10}, SettingsPage)
createToggle(DebugHolder, "Debug Events", "Write detailed module status into the event log.", Settings.ShowDebug, function(value) Settings.ShowDebug = value end, 0)

local SaveButton = button(SettingsPage, "SAVE CONFIG", UDim2.new(), UDim2.new(1, -4, 0, 40), function()
    local ok, reason = saveConfig()
    notify("Configuration", ok and "Saved successfully" or reason, 2.5, ok and "SUCCESS" or "WARNING")
end, {Color = Theme.Accent2, TextSize = 11})
SaveButton.LayoutOrder = 11

local LoadButton = button(SettingsPage, "LOAD CONFIG", UDim2.new(), UDim2.new(1, -4, 0, 40), function()
    local ok, reason = loadConfig()
    notify("Configuration", ok and "Loaded; some UI controls may require reload" or reason, 2.8, ok and "SUCCESS" or "WARNING")
end, {TextSize = 11})
LoadButton.LayoutOrder = 12

local ResetButton = button(SettingsPage, "RESET DEFAULTS", UDim2.new(), UDim2.new(1, -4, 0, 40), function()
    Settings = deepCopy(Defaults)
    Theme = Themes[Settings.Theme] or Themes.Violet
    markConfigDirty()
    notify("Configuration", "Defaults restored; re-execute to refresh all controls", 2.8, "WARNING")
end, {Color = Theme.Danger, Transparency = 0.3, TextSize = 11})
ResetButton.LayoutOrder = 13

local HotkeyCard = card(SettingsPage, "HOTKEYS", "Global hotkeys; they do not depend on the menu being visible.", 0, 84)
HotkeyCard.LayoutOrder = 14
local HotkeyText = label(HotkeyCard, "Menu: RightShift\nFarm: F6  ·  Defense: F7  ·  Pause: F8", UDim2.fromOffset(14, 48), UDim2.new(1, -28, 0, 32), 9, Theme.Text)

-- ============================================================================
-- 26. PAGE: DIAGNOSTICS
-- ============================================================================

local DiagnosticsPage = PageFrames.Diagnostics
createPageHeader(DiagnosticsPage, "Diagnostics", "Runtime capability checks and recent event history.")

local CapabilityCard = card(DiagnosticsPage, "EXECUTOR CAPABILITIES", "A missing input API means the farm can move but cannot send M1.", 0, 60)
CapabilityCard.LayoutOrder = 1
local CapabilityText = label(CapabilityCard, "Checking...", UDim2.fromOffset(14, 48), UDim2.new(1, -28, 0, 95), 9, Theme.Text)
CapabilityCard.Size = UDim2.new(1, -4, 0, 150)

local RuntimeCard = card(DiagnosticsPage, "RUNTIME", "Live state of the main automation modules.", 0, 60)
RuntimeCard.LayoutOrder = 2
local RuntimeText = label(RuntimeCard, "Initializing...", UDim2.fromOffset(14, 48), UDim2.new(1, -28, 0, 105), 9, Theme.Text)
RuntimeCard.Size = UDim2.new(1, -4, 0, 160)

local EventCard = card(DiagnosticsPage, "EVENT LOG", "Recent events from the current session.", 0, 60)
EventCard.LayoutOrder = 3
local EventText = label(EventCard, "No events yet.", UDim2.fromOffset(14, 48), UDim2.new(1, -28, 0, 170), 8, Theme.Muted)
EventText.TextYAlignment = Enum.TextYAlignment.Top
EventCard.Size = UDim2.new(1, -4, 0, 230)

local CopyDiagnosticsButton = button(DiagnosticsPage, "COPY DIAGNOSTICS", UDim2.new(), UDim2.new(1, -4, 0, 38), function()
    local text = string.format("Ability Nexus %s\nPlaceId: %s\nInput: %s\nFPS: %s\nPing: %s\nStatus: %s\nEdge skips: %s\nPath failures: %s", SCRIPT_VERSION, tostring(PLACE_ID), State.InputMethod, tostring(State.FPS), tostring(State.Ping), State.Status, tostring(State.FilteredEdgeTargets), tostring(State.PathFailures))
    if type(setclipboard) == "function" then
        pcall(setclipboard, text)
        notify("Diagnostics", "Copied to clipboard", 2, "SUCCESS")
    else
        notify("Diagnostics", "Clipboard API unavailable; see console", 2, "WARNING")
        print(text)
    end
end, {TextSize = 10})
CopyDiagnosticsButton.LayoutOrder = 4

-- ============================================================================
-- 27. HUD AND TOAST SYSTEM
-- ============================================================================

local Hud = create("Frame", {
    Name = "NexusHUD",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -18, 0, 18),
    Size = UDim2.fromOffset(220, 88),
    BackgroundColor3 = Theme.Background,
    BackgroundTransparency = Settings.HudOpacity,
    BorderSizePixel = 0,
    Visible = Settings.ShowStatusHud,
}, ScreenGui)
addCorner(Hud, 14)
addStroke(Hud, Theme.Accent, 0.55, 1.1)
addGradient(Hud, Theme.Panel, Theme.Background, 20)
label(Hud, "ABILITY NEXUS  ·  LIVE", UDim2.fromOffset(12, 7), UDim2.new(1, -24, 0, 17), 8, Theme.Accent, Enum.Font.GothamBold)
local HudStats = label(Hud, "FPS  —     PING  —\nPUNCHES  —     GAIN  +0", UDim2.fromOffset(12, 28), UDim2.new(1, -24, 0, 34), 10, Theme.Text, Enum.Font.GothamSemibold)
local HudStatus = label(Hud, "IDLE", UDim2.fromOffset(12, 64), UDim2.new(1, -24, 0, 15), 8, Theme.Muted, Enum.Font.GothamBold)

local RadarFrame = create("Frame", {
    Name = "NexusRadar",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -18, 0, 118),
    Size = UDim2.fromOffset(142, 142),
    BackgroundColor3 = Theme.Background,
    BackgroundTransparency = 0.18,
    BorderSizePixel = 0,
    Visible = Settings.ShowRadar,
}, ScreenGui)
addCorner(RadarFrame, 15)
addStroke(RadarFrame, Theme.Accent, 0.58, 1)
label(RadarFrame, "NEARBY RADAR", UDim2.fromOffset(9, 6), UDim2.new(1, -18, 0, 13), 7, Theme.Accent, Enum.Font.GothamBold)
local RadarField = create("Frame", {
    Position = UDim2.fromOffset(11, 24),
    Size = UDim2.fromOffset(120, 108),
    BackgroundColor3 = Theme.Panel,
    BackgroundTransparency = 0.40,
    BorderSizePixel = 0,
    ClipsDescendants = true,
}, RadarFrame)
addCorner(RadarField, 55)
local RadarRingOuter = create("Frame", {Position = UDim2.fromOffset(18, 12), Size = UDim2.fromOffset(84, 84), BackgroundTransparency = 1, BorderSizePixel = 0}, RadarField)
addCorner(RadarRingOuter, 45)
addStroke(RadarRingOuter, Theme.Muted, 0.78, 1)
local RadarRingInner = create("Frame", {Position = UDim2.fromOffset(39, 33), Size = UDim2.fromOffset(42, 42), BackgroundTransparency = 1, BorderSizePixel = 0}, RadarField)
addCorner(RadarRingInner, 22)
addStroke(RadarRingInner, Theme.Muted, 0.84, 1)
local RadarCenter = create("Frame", {Position = UDim2.fromOffset(56, 50), Size = UDim2.fromOffset(8, 8), BackgroundColor3 = Theme.Accent, BorderSizePixel = 0}, RadarField)
addCorner(RadarCenter, 5)
local RadarDots = {}
local RadarRange = 95

local Crosshair = create("Frame", {
    Name = "NexusCrosshair",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromOffset(2, 2),
    BackgroundTransparency = 1,
    Visible = Settings.ShowCrosshair,
}, ScreenGui)
local CrosshairPieces = {}
for index = 1, 4 do
    local piece = create("Frame", {
        BackgroundColor3 = Theme.Accent,
        BorderSizePixel = 0,
        Size = (index <= 2) and UDim2.fromOffset(2, 8) or UDim2.fromOffset(8, 2),
        Position = index == 1 and UDim2.fromOffset(-1, -13)
            or index == 2 and UDim2.fromOffset(-1, 5)
            or index == 3 and UDim2.fromOffset(-13, -1)
            or UDim2.fromOffset(5, -1),
    }, Crosshair)
    table.insert(CrosshairPieces, piece)
end

local function updateRadar()
    RadarFrame.Visible = Settings.ShowRadar
    Crosshair.Visible = Settings.ShowCrosshair
    local _, _, localRoot = getLocalInfo()
    if not localRoot then
        return
    end
    local activeIds = {}
    local center = Vector2.new(56, 50)
    for _, player in ipairs(Players:GetPlayers()) do
        if player ~= LocalPlayer and isAlivePlayer(player) then
            local targetRoot = getRoot(player)
            if targetRoot then
                local worldDelta = targetRoot.Position - localRoot.Position
                local distance = worldDelta.Magnitude
                if distance <= RadarRange then
                    local localX = worldDelta:Dot(localRoot.CFrame.RightVector)
                    local localZ = worldDelta:Dot(localRoot.CFrame.LookVector)
                    local scale = 45 / RadarRange
                    local x = clamp(center.X + localX * scale, 4, 108)
                    local y = clamp(center.Y - localZ * scale, 4, 96)
                    local id = player.UserId
                    activeIds[id] = true
                    local dot = RadarDots[id]
                    if not dot or not dot.Parent then
                        dot = create("Frame", {Size = UDim2.fromOffset(6, 6), BorderSizePixel = 0, ZIndex = 5}, RadarField)
                        addCorner(dot, 5)
                        RadarDots[id] = dot
                    end
                    local teammate = LocalPlayer.Team ~= nil and player.Team ~= nil and LocalPlayer.Team == player.Team
                    local color = teammate and Color3.fromRGB(100, 177, 255) or Theme.Danger
                    if player == State.CurrentTarget then
                        color = Theme.Warning
                    end
                    dot.BackgroundColor3 = color
                    dot.Position = UDim2.fromOffset(x - 3, y - 3)
                end
            end
        end
    end
    for id, dot in pairs(RadarDots) do
        if not activeIds[id] then
            pcall(function() dot:Destroy() end)
            RadarDots[id] = nil
        end
    end
    local targetColor = State.CurrentTarget and Theme.Warning or Theme.Accent
    for _, piece in ipairs(CrosshairPieces) do
        piece.BackgroundColor3 = targetColor
    end
end

local ToastHolder = create("Frame", {
    Name = "ToastHolder",
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -18, 1, -18),
    Size = UDim2.fromOffset(300, 180),
    BackgroundTransparency = 1,
}, ScreenGui)
local ToastLayout = create("UIListLayout", {
    Padding = UDim.new(0, 7),
    SortOrder = Enum.SortOrder.LayoutOrder,
    VerticalAlignment = Enum.VerticalAlignment.Bottom,
}, ToastHolder)

local function showToast(item)
    local color = Theme.Accent
    if item.Severity == "SUCCESS" then color = Theme.Success end
    if item.Severity == "WARNING" then color = Theme.Warning end
    if item.Severity == "ERROR" then color = Theme.Danger end
    local frame = create("Frame", {
        Size = UDim2.fromOffset(292, 55),
        BackgroundColor3 = Theme.Panel,
        BackgroundTransparency = 0.12,
        BorderSizePixel = 0,
    }, ToastHolder)
    addCorner(frame, 12)
    addStroke(frame, color, 0.42, 1)
    local stripe = create("Frame", {Size = UDim2.new(0, 3, 1, -16), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = color, BorderSizePixel = 0}, frame)
    addCorner(stripe, 3)
    label(frame, item.Title, UDim2.fromOffset(19, 6), UDim2.new(1, -28, 0, 17), 10, Theme.Text, Enum.Font.GothamBold)
    label(frame, item.Message, UDim2.fromOffset(19, 25), UDim2.new(1, -28, 0, 22), 8, Theme.Muted)
    frame.Position = UDim2.new(1, 22, 0, 0)
    tween(frame, 0.24, {Position = UDim2.new(0, 0, 0, 0)}, Enum.EasingStyle.Quart)
    task.delay(item.Duration, function()
        if frame and frame.Parent then
            tween(frame, 0.2, {BackgroundTransparency = 1, Position = UDim2.new(1, 20, 0, 0)})
            task.wait(0.22)
            pcall(function() frame:Destroy() end)
        end
    end)
end

-- ============================================================================
-- 28. UI STATE REFRESH
-- ============================================================================

local function refreshUi()
    if not State.Alive then
        return
    end
    local active = State.FarmEnabled
    StartOverviewButton.Text = active and "STOP PUNCHES FARM" or "START PUNCHES FARM"
    FarmStateText.Text = active and "Farm: ACTIVE" or "Farm: OFF"
    FarmStateText.TextColor3 = active and Theme.Success or Theme.Warning
    TopStatusDot.BackgroundColor3 = active and Theme.Success or Theme.Warning
    local statusText = active and "ACTIVE" or "IDLE"
    local topLabel = TopStatus:FindFirstChildWhichIsA("TextLabel")
    if topLabel then
        topLabel.Text = statusText
    end
    HeroStatus.Text = active and "●  FARM AUTOMATION RUNNING" or "●  SYSTEM STANDBY"
    HeroStatus.TextColor3 = active and Theme.Success or Theme.Muted
    local punchText = State.CurrentPunches and formatNumber(State.CurrentPunches) or "Not found"
    MetricPunches.Text = punchText
    MetricGain.Text = "+" .. formatNumber(State.SessionGain)
    MetricFps.Text = tostring(State.FPS)
    MetricPing.Text = State.Ping > 0 and tostring(State.Ping) .. " ms" or "—"
    OverviewStatus.Text = State.Status
    FarmStateText.Text = active and ("Farm: ACTIVE  ·  " .. State.Status) or "Farm: OFF"
    local current, target, remaining, progress = getGoalInfo()
    GoalNameLabel.Text = Settings.GoalAbility
    GoalProgressLabel.Text = formatNumber(current) .. " / " .. formatNumber(target) .. "  ·  " .. formatNumber(remaining) .. " remaining"
    local eta = estimateGoalEtaMinutes()
    GoalEtaLabel.Text = eta and ("Estimated time at current pace: " .. tostring(eta) .. " min") or "ETA: waiting for Punch gain data"
    GoalFill.Size = UDim2.new(progress, 0, 1, 0)
    SessionStatsLabel.Text = "Punches gained: +" .. formatNumber(State.SessionGain)
        .. "\nKills: " .. tostring(State.SessionKills) .. "  ·  Deaths: " .. tostring(State.SessionDeaths)
        .. "\nPunches per minute: " .. tostring(State.PunchesPerMinute)
    local historyLines = {}
    for index = 1, math.min(4, #State.SessionHistory) do
        local record = State.SessionHistory[index]
        table.insert(historyLines, string.format("%s  +%s Punches  ·  %s min  ·  %s K / %s D", tostring(record.SavedAt or "Unknown"), formatNumber(record.PunchesGained or 0), tostring(math.floor((record.Duration or 0) / 60)), tostring(record.Kills or 0), tostring(record.Deaths or 0)))
    end
    HistoryText.Text = #historyLines > 0 and table.concat(historyLines, "\n") or "No saved sessions yet."
    DefenseStateLabel.Text = State.DefenseEnabled and "Defense: ACTIVE" or "Defense: PAUSED"
    DefenseCounters.Text = "Retreats: " .. State.RetreatedCount .. "  ·  Edge skips: " .. State.FilteredEdgeTargets .. "  ·  Stuck recoveries: " .. State.StuckCount
    Hud.Visible = Settings.ShowStatusHud
    RadarFrame.Visible = Settings.ShowRadar
    Crosshair.Visible = Settings.ShowCrosshair
    pcall(updateRadar)
    HudStats.Text = "FPS  " .. tostring(State.FPS) .. "     PING  " .. (State.Ping > 0 and tostring(State.Ping) or "—")
        .. "\nPUNCHES  " .. (State.CurrentPunches and formatNumber(State.CurrentPunches) or "—") .. "     GAIN  +" .. formatNumber(State.SessionGain)
    HudStatus.Text = active and safeString(State.Status, 31) or "IDLE"
    LatestEvent.Text = State.Events[1] and (State.Events[1].Clock .. "  " .. State.Events[1].Category .. "  " .. State.Events[1].Message) or "No events yet."
    local capabilitiesText = "VirtualInputManager: " .. tostring(VirtualInputManager ~= nil)
        .. "\nmouse1click: " .. tostring(Capabilities.Mouse1Click)
        .. "\nmouse1press/release: " .. tostring(Capabilities.Mouse1Press and Capabilities.Mouse1Release)
        .. "\nFilesystem: " .. tostring(Capabilities.WriteFile and Capabilities.ReadFile)
        .. "\nActive input: " .. State.InputMethod
    CapabilityText.Text = capabilitiesText
    RuntimeText.Text = "Farm: " .. tostring(State.FarmEnabled)
        .. "\nDefense: " .. tostring(State.DefenseEnabled)
        .. "\nCurrent target: " .. (State.CurrentTarget and getDisplayName(State.CurrentTarget) or "none")
        .. "\nTarget distance: " .. (State.CurrentTargetDistance < math.huge and tostring(round(State.CurrentTargetDistance, 1)) or "—")
        .. "\nPath failures: " .. State.PathFailures
        .. "\nFPS: " .. State.FPS .. "  ·  Ping: " .. (State.Ping > 0 and State.Ping or "—")
    local lines = {}
    for index = 1, math.min(8, #State.Events) do
        local event = State.Events[index]
        table.insert(lines, event.Clock .. "  " .. event.Category .. "\n    " .. event.Message)
    end
    EventText.Text = #lines > 0 and table.concat(lines, "\n\n") or "No events yet."
end

-- ============================================================================
-- 29. HOTKEYS, DRAGGING AND VISIBILITY
-- ============================================================================

local dragging = false
local dragInput = nil
local dragStart = nil
local frameStart = nil

makeConnection(TopBar.InputBegan, function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = true
        dragStart = input.Position
        frameStart = Main.Position
        input.Changed:Connect(function()
            if input.UserInputState == Enum.UserInputState.End then
                dragging = false
            end
        end)
    end
end)

makeConnection(UserInputService.InputChanged, function(input)
    if dragging and input.UserInputType == Enum.UserInputType.MouseMovement and dragStart and frameStart then
        local delta = input.Position - dragStart
        Main.Position = UDim2.new(frameStart.X.Scale, frameStart.X.Offset + delta.X, frameStart.Y.Scale, frameStart.Y.Offset + delta.Y)
    end
end)

setFarmEnabled = function(value)
    State.FarmEnabled = value == true
    Settings.Enabled = State.FarmEnabled
    markConfigDirty()
    if State.FarmEnabled then
        State.Paused = false
        resetMovementState()
        notify("Punches Farm", "Started · safe target scan active", 2.2, "SUCCESS")
    else
        setCurrentTarget(nil, math.huge)
        local _, humanoid, root = getLocalInfo()
        stopMovement(humanoid, root)
        State.Status = "Stopped"
        notify("Punches Farm", "Stopped", 1.8, "INFO")
    end
end

local function setDefenseEnabled(value)
    State.DefenseEnabled = value == true
    notify("Defense", State.DefenseEnabled and "Safety system enabled" or "Safety system disabled", 2.0, State.DefenseEnabled and "SUCCESS" or "WARNING")
end

makeConnection(UserInputService.InputBegan, function(input, processed)
    if processed then
        return
    end
    if input.KeyCode == Enum.KeyCode.RightShift then
        State.UiVisible = not State.UiVisible
        Main.Visible = State.UiVisible
        if State.UiVisible then
            tween(Main, 0.18, {BackgroundTransparency = 0.10})
        end
    elseif input.KeyCode == Enum.KeyCode.F6 then
        setFarmEnabled(not State.FarmEnabled)
    elseif input.KeyCode == Enum.KeyCode.F7 then
        setDefenseEnabled(not State.DefenseEnabled)
    elseif input.KeyCode == Enum.KeyCode.F8 then
        State.Paused = not State.Paused
        if State.Paused then
            State.Status = "Paused by hotkey"
            local _, humanoid, root = getLocalInfo()
            stopMovement(humanoid, root)
            notify("System", "Farm paused · F8 to resume", 2, "WARNING")
        else
            notify("System", "Farm resumed", 2, "SUCCESS")
        end
    end
end)

-- ============================================================================
-- 30. POTATO MODE WITH RESTORE SNAPSHOTS
-- ============================================================================

local PotatoSnapshot = {}
local PotatoActive = false

local function rememberProperty(object, property)
    if not object then
        return
    end
    PotatoSnapshot[object] = PotatoSnapshot[object] or {}
    if PotatoSnapshot[object][property] == nil then
        local ok, value = pcall(function()
            return object[property]
        end)
        if ok then
            PotatoSnapshot[object][property] = value
        end
    end
end

local function applyPotatoMode()
    if PotatoActive then
        return
    end
    PotatoActive = true
    for _, object in ipairs(workspace:GetDescendants()) do
        if object:IsA("BasePart") then
            rememberProperty(object, "Material")
            rememberProperty(object, "Reflectance")
            rememberProperty(object, "CastShadow")
            pcall(function()
                object.Material = Enum.Material.Plastic
                object.Reflectance = 0
                object.CastShadow = false
            end)
        elseif object:IsA("Decal") or object:IsA("Texture") then
            rememberProperty(object, "Transparency")
            pcall(function()
                object.Transparency = 1
            end)
        elseif object:IsA("ParticleEmitter") or object:IsA("Trail") or object:IsA("Beam") then
            rememberProperty(object, "Enabled")
            pcall(function()
                object.Enabled = false
            end)
        elseif object:IsA("Fire") or object:IsA("Smoke") or object:IsA("Sparkles") then
            rememberProperty(object, "Enabled")
            pcall(function()
                object.Enabled = false
            end)
        end
    end
    rememberProperty(Lighting, "GlobalShadows")
    rememberProperty(Lighting, "FogEnd")
    pcall(function()
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 100000
    end)
    notify("Potato Mode", "Local visual effects reduced", 2.2, "SUCCESS")
end

local function restorePotatoMode()
    if not PotatoActive then
        return
    end
    for object, properties in pairs(PotatoSnapshot) do
        if object and object.Parent then
            for property, value in pairs(properties) do
                pcall(function()
                    object[property] = value
                end)
            end
        end
    end
    PotatoSnapshot = {}
    PotatoActive = false
    notify("Potato Mode", "Original visual properties restored", 2.2, "SUCCESS")
end

local function updatePotatoMode()
    if Settings.PotatoMode and not PotatoActive then
        applyPotatoMode()
    elseif not Settings.PotatoMode and PotatoActive then
        restorePotatoMode()
    end
end

makeConnection(workspace.DescendantAdded, function(object)
    if not PotatoActive then
        return
    end
    task.defer(function()
        if not object or not object.Parent then
            return
        end
        if object:IsA("ParticleEmitter") or object:IsA("Trail") or object:IsA("Beam") or object:IsA("Fire") or object:IsA("Smoke") then
            rememberProperty(object, "Enabled")
            pcall(function() object.Enabled = false end)
        elseif object:IsA("BasePart") then
            rememberProperty(object, "CastShadow")
            pcall(function() object.CastShadow = false end)
        end
    end)
end)

-- ============================================================================
-- 31. CHARACTER AND PLAYER LIFECYCLE
-- ============================================================================

makeConnection(LocalPlayer.CharacterAdded, function()
    setCurrentTarget(nil, math.huge)
    State.Status = "Character spawned · stabilizing"
    resetMovementState()
    task.wait(Settings.RespawnWait)
    if State.Alive then
        addEvent("PLAYER", "Local character ready")
    end
end)

makeConnection(LocalPlayer.CharacterRemoving, function()
    setCurrentTarget(nil, math.huge)
    State.Status = "Character removing"
end)

makeConnection(Players.PlayerRemoving, function(player)
    State.EdgeCache[player] = nil
    if State.CurrentTarget == player then
        setCurrentTarget(nil, math.huge)
    end
end)

makeConnection(Players.PlayerAdded, function(player)
    addEvent("PLAYER", "Player joined: " .. getDisplayName(player))
end)

-- ============================================================================
-- 32. BACKGROUND WORKERS
-- ============================================================================

addThread(task.spawn(function()
    while State.Alive do
        local delta = Settings.UpdateRate
        if State.FarmEnabled and not State.Paused then
            local ok, err = pcall(runFarmStep)
            if not ok then
                State.Status = "Farm error: " .. safeString(err, 80)
                addEvent("ERROR", State.Status)
            end
        elseif State.Paused then
            State.Status = "Paused"
        else
            State.Status = "Idle · press F6 to start"
        end
        if State.FarmEnabled and not State.Paused then
            updatePotatoMode()
        else
            updatePotatoMode()
        end
        task.wait(delta)
    end
end))

addThread(task.spawn(function()
    while State.Alive do
        local now = os.clock()
        if now - State.LastStatsAt >= Settings.StatsRate then
            State.LastStatsAt = now
            pcall(updateStats)
            pcall(updatePerformance)
        end
        task.wait(0.15)
    end
end))

addThread(task.spawn(function()
    while State.Alive do
        local now = os.clock()
        if now - State.LastHudAt >= Settings.HudRate then
            State.LastHudAt = now
            pcall(refreshUi)
            if #ToastQueue > 0 then
                local item = table.remove(ToastQueue, 1)
                pcall(showToast, item)
            end
        end
        task.wait(0.12)
    end
end))

addThread(task.spawn(function()
    while State.Alive do
        task.wait(30)
        if not State.Alive then
            break
        end
        if Settings.SaveConfig and State.ConfigDirty then
            pcall(saveConfig)
        end
        if Settings.SaveHistory and os.clock() - State.LastHistorySave >= 55 then
            pcall(saveSessionSnapshot, false)
        end
    end
end))

makeConnection(RunService.RenderStepped, function(deltaTime)
    if State.Alive then
        updateFrameStats(deltaTime)
    end
end)

-- ============================================================================
-- 33. CLEANUP AND RE-EXECUTION SAFETY
-- ============================================================================

local function cleanup()
    if not State.Alive then
        return
    end
    pcall(saveSessionSnapshot, true)
    if Settings.SaveConfig and State.ConfigDirty then
        pcall(saveConfig)
    end
    State.Alive = false
    State.FarmEnabled = false
    Settings.Enabled = false
    pcall(restorePotatoMode)
    local _, humanoid, root = getLocalInfo()
    stopMovement(humanoid, root)
    for _, connection in ipairs(Connections) do
        disconnect(connection)
    end
    for _, activeTween in ipairs(ActiveTweens) do
        pcall(function()
            activeTween:Cancel()
        end)
    end
    for _, thread in ipairs(Threads) do
        pcall(function()
            task.cancel(thread)
        end)
    end
    pcall(function()
        ScreenGui:Destroy()
    end)
    addEvent("SYSTEM", "Ability Nexus cleaned up")
end

Environment.AbilityNexusCleanup = cleanup

-- ============================================================================
-- 34. INITIALIZATION
-- ============================================================================

State.FarmEnabled = false
State.LastPunches = readPunches()
State.CurrentPunches = State.LastPunches
State.Kills = readKills()
State.Deaths = readDeaths()

selectPage("Overview")
updatePotatoMode()
refreshUi()

Main.Size = UDim2.fromOffset(730, 580)
Main.BackgroundTransparency = 1
tween(Main, 0.24, {
    Size = UDim2.fromOffset(780, 620),
    BackgroundTransparency = 0.10,
}, Enum.EasingStyle.Quart)

notify("Ability Nexus", "Nexus Edition loaded · F6 farm · F7 defense · F8 pause", 3.5, "SUCCESS")
print(string.format("[Ability Nexus v%s] Loaded for PlaceId %s. RightShift=Menu, F6=Farm, F7=Defense, F8=Pause.", SCRIPT_VERSION, tostring(PLACE_ID)))





-- ============================================================================
-- 35. EXTENDED OPERATOR MANUAL AND MAINTENANCE REFERENCE
-- ============================================================================
-- ------------------------------------------------------------------------
-- MANUAL: QUICK START
-- Execute the file only after the Ability Wars client has finished loading.
-- The interface opens on the Overview page and starts with farming disabled.
-- Press F6 to start or stop the Punches Farm state machine.
-- Press F7 to enable or disable the defensive decision layer.
-- Press F8 to pause movement and automatic input without unloading the GUI.
-- Press RightShift to hide or show the main glass window.
-- The compact HUD and radar have independent visibility settings.
-- The close button hides the menu; it does not destroy the running script.
-- Re-executing the script first calls the previous cleanup callback.
-- ------------------------------------------------------------------------
-- MANUAL: SUPPORTED EXPERIENCE
-- The script targets the public Ability Wars root place identifier.
-- The place identifier is checked for information, not used to invoke remotes.
-- Private servers and alternate places may expose different UI layouts.
-- The script does not join a game mode automatically.
-- The script does not purchase, equip, unlock, or grant an ability.
-- The script does not modify server-owned Punches or leaderstats values.
-- The script reads visible local statistics when the experience exposes them.
-- Missing statistics are reported as unavailable instead of guessed.
-- A future Ability Wars update may change UI names and input behavior.
-- ------------------------------------------------------------------------
-- MANUAL: EXECUTOR COMPATIBILITY
-- Input support differs between executor products and executor versions.
-- VirtualInputManager may be unavailable or restricted in some environments.
-- mouse1click is preferred when the executor exposes cursor movement helpers.
-- mouse1press and mouse1release are treated as a secondary input route.
-- The script reports the input method detected during the first successful click.
-- A missing input API does not prevent the menu, radar, or statistics from loading.
-- Filesystem APIs are optional and are used only for local JSON configuration.
-- Clipboard support is optional and is used only by the diagnostics copy button.
-- No remote executor API is required for target scanning or ground checks.
-- ------------------------------------------------------------------------
-- MANUAL: FARM STATE MACHINE
-- The farm has an explicit enabled state, pause state, target state, and status text.
-- When disabled, the farm releases the selected target and stops local movement.
-- When paused, the farm does not scan targets or send automatic clicks.
-- When enabled, the engine first validates the local character and health state.
-- The defense layer runs before target selection and before every approach step.
-- A selected target is revalidated before movement and before an M1 input.
-- Invalid targets are released instead of being chased indefinitely.
-- A new target can replace the current target when it is meaningfully closer.
-- The status label explains the current state or the latest rejection reason.
-- ------------------------------------------------------------------------
-- MANUAL: TARGET SCAN
-- Target scanning iterates the current Players service roster.
-- The local player is always excluded from target selection.
-- Characters without a living Humanoid and HumanoidRootPart are excluded.
-- Team filtering is optional and compares Roblox Team values when available.
-- Friend filtering is optional and uses the platform friend check when available.
-- Targets outside Scan Radius are ignored before risk scoring.
-- Targets beyond Max Chase Distance are never selected for a long pursuit.
-- The nearest safe target is not always the lowest-risk target.
-- Risk score can penalize crowding, facing direction, and very high movement speed.
-- ------------------------------------------------------------------------
-- MANUAL: TARGET STICKINESS
-- Target Lock Seconds controls how long a valid target remains preferred.
-- A short lock reduces rapid target switching when several players cluster.
-- A longer lock may keep attention on one target while they move around.
-- A target is never kept solely because the lock timer has not expired.
-- Edge rejection overrides the target lock immediately.
-- Character death and PlayerRemoving events release the current target.
-- A target leaving the safe radius is released on the next validation pass.
-- A target behind a wall can be rejected when Line of Sight is enabled.
-- Target changes are counted for diagnostics and session analysis.
-- ------------------------------------------------------------------------
-- MANUAL: SCAN RADIUS SETTING
-- Scan Radius limits how far the selector searches around the local character.
-- A small radius focuses on nearby players and reduces repeated path calculations.
-- A large radius discovers more players but can select distant targets.
-- Scan Radius does not override the separate Max Chase Distance limit.
-- The default is intentionally smaller than the full maximum chase limit.
-- If the server is crowded, reduce Scan Radius to lower target churn.
-- If the map is open and populated, a moderate increase may find more targets.
-- Values are clamped by the Settings page slider.
-- The scanner uses world-space distance between HumanoidRootPart positions.
-- ------------------------------------------------------------------------
-- MANUAL: MAX CHASE DISTANCE
-- Max Chase Distance is a hard stop for the pursuit system.
-- A target outside this distance is rejected even when it is the only player.
-- This prevents long cross-map chases and unnecessary exposure to groups.
-- The value is evaluated again immediately before movement.
-- Max Chase Distance and Scan Radius serve different purposes.
-- Scan Radius discovers potential targets; Max Chase Distance limits pursuit.
-- A very large value can increase pathfinding work and danger.
-- The default value favors short local engagements rather than map-wide pursuit.
-- Use a conservative value on maps with narrow bridges or several ledges.
-- ------------------------------------------------------------------------
-- MANUAL: PUNCH RANGE
-- Punch Range is the distance at which movement stops and M1 input may be sent.
-- The farm uses a small approach offset so it does not aim for the exact target root.
-- A range below the game's melee reach can cause missed input attempts.
-- A range above the game's real reach can cause clicks that do not connect.
-- The default is a conservative client-side estimate, not a server guarantee.
-- The distance is checked again after the target root is refreshed.
-- The farm does not force the target into a position or alter their character.
-- The selected range can be tuned in the Farm page.
-- Server hit validation and game cooldowns remain authoritative.
-- ------------------------------------------------------------------------
-- MANUAL: CLICK INTERVAL
-- Click Interval controls how often a normal client M1 input is attempted.
-- The lower bound is intentionally conservative to avoid input flooding.
-- Faster local clicks do not guarantee faster Punch awards.
-- Server cooldowns, range checks, and hit registration still apply.
-- If clicks fail to register, increase the interval and test manually.
-- The interval timer is reset on each successful input attempt.
-- The session click counter records attempts, not confirmed hits.
-- Punches gained is read from the visible stat value when possible.
-- The difference between clicks and Punch gain is useful for diagnosing misses.
-- ------------------------------------------------------------------------
-- MANUAL: EDGE GUARD OVERVIEW
-- Edge Guard rejects targets standing on unsupported ground or near drop-offs.
-- It uses short downward raycasts around the target's current position.
-- It does not depend on names of map parts or hard-coded map coordinates.
-- The center point must have ground before surrounding points are considered.
-- Multiple unsupported samples indicate a ledge or an incomplete platform.
-- The target is checked again before an approach is issued.
-- The approach point is checked independently of the target position.
-- The local player's own proposed movement points are also checked.
-- This is a geometric heuristic and can reject unusual but safe platforms.
-- ------------------------------------------------------------------------
-- MANUAL: GROUND PROBE DIRECTIONS
-- Ground sampling uses cardinal directions around the candidate position.
-- Diagonal probes help detect corners where a straight probe would miss a gap.
-- Additional angled probes make the edge test less dependent on map orientation.
-- All sample directions are normalized horizontal vectors.
-- The sample radius controls how far from the center each probe is placed.
-- A larger radius offers more conservative edge detection.
-- A smaller radius permits tighter movement near narrow but safe walkways.
-- Unsupported counts are interpreted together rather than individually.
-- The check uses the current world geometry instead of a static map outline.
-- ------------------------------------------------------------------------
-- MANUAL: RAYCAST PARAMETERS
-- Ground raycasts exclude live player characters to avoid treating avatars as floor.
-- The local character is also excluded from movement and line-of-sight queries.
-- Water is ignored for ground support so water surfaces are not treated as platforms.
-- A ground hit must be within the configured maximum depth.
-- The hit normal is used to estimate slope angle.
-- Steep surfaces are treated as unsupported for conservative routing.
-- The filter is rebuilt from the current player roster when required.
-- Raycast failures are handled as missing support rather than forced movement.
-- This approach is intentionally conservative on maps with transparent collision.
-- ------------------------------------------------------------------------
-- MANUAL: SLOPE LIMIT
-- Max Slope Angle filters surfaces that are too steep for reliable movement.
-- The check compares a raycast normal with the world up direction.
-- A larger angle admits more steep surfaces and increases route risk.
-- A smaller angle rejects ramps that may actually be walkable.
-- The default is chosen for ordinary flat arena floors and modest ramps.
-- The slope limit applies to sampled ground and path waypoints.
-- A slope rejection is reported as an unsupported ground result.
-- No custom physics forces are added to climb rejected surfaces.
-- The local Humanoid remains responsible for ordinary walking physics.
-- ------------------------------------------------------------------------
-- MANUAL: EDGE CACHE
-- Edge Cache Seconds avoids repeating twelve probes for the same target every frame.
-- The cache is associated with both a Player and their current Character model.
-- A respawn changes the Character reference and naturally invalidates the entry.
-- PlayerRemoving clears cache data for the departing player.
-- A short cache interval balances CPU usage and changing target positions.
-- The target is checked again before the final movement decision.
-- Cache data is local and is not written to the configuration file.
-- If a map has moving platforms, lower the cache interval further.
-- If performance is poor, a slightly longer cache can reduce raycast load.
-- ------------------------------------------------------------------------
-- MANUAL: SAFE APPROACH POINT
-- The approach point is offset from the target toward the local player.
-- It aims to stop near melee range without overlapping the target root.
-- The point is tested for safe ground before it can become a MoveTo goal.
-- An unsafe approach point releases the target and resumes scanning.
-- The point is recalculated from current positions rather than cached permanently.
-- This matters when targets strafe or move toward a ledge.
-- The system never directly teleports the local character to the approach point.
-- Normal Humanoid movement is used for each validated segment.
-- If no safe point exists, waiting is preferred to blindly following the target.
-- ------------------------------------------------------------------------
-- MANUAL: PATHFINDING
-- Roblox PathfindingService is used when the setting is enabled.
-- Agent radius and height are conservative default character dimensions.
-- AgentCanJump is enabled so valid jump waypoints can be followed normally.
-- AgentCanClimb is disabled to avoid relying on ladders or custom climb systems.
-- The computed path is checked before the first waypoint is followed.
-- A path with zero or excessive waypoints is rejected.
-- A non-success path status is treated as an unavailable route.
-- Pathfinding does not guarantee a route through moving players or dynamic doors.
-- When a route is rejected, the short-step fallback is considered instead.
-- ------------------------------------------------------------------------
-- MANUAL: WAYPOINT VALIDATION
-- Every returned waypoint is checked for supporting ground.
-- Waypoints beside gaps are rejected even if the path service returned them.
-- The validator samples nearby ground rather than relying only on a waypoint flag.
-- Jump waypoints request the Humanoid Jump property before MoveTo.
-- A waypoint is never followed after a failed ground validation.
-- The next path calculation can try again after the cache interval.
-- Path failures increment a diagnostic counter.
-- The route is not assumed safe merely because PathStatus was Success.
-- This extra check reduces the chance of following a path around a cliff edge.
-- ------------------------------------------------------------------------
-- MANUAL: SAFE SHORT-STEP FALLBACK
-- If pathfinding is unavailable, the farm advances in short validated segments.
-- Each segment is capped at twelve studs instead of one long MoveTo.
-- A midpoint is checked as well as the segment endpoint.
-- If either check fails, the movement command is rejected.
-- The next update can choose another target or wait for a better route.
-- The fallback uses Humanoid:MoveTo and does not change WalkSpeed.
-- The fallback cannot guarantee navigation through every obstacle.
-- Narrow passages and moving platforms can still confuse the route heuristic.
-- When in doubt, disable Auto Chase and use the system as a local punch helper.
-- ------------------------------------------------------------------------
-- MANUAL: LINE OF SIGHT
-- Line of Sight is optional and disabled by default.
-- When enabled, a ray is cast from near the local root toward the target root.
-- The local character is excluded from that ray.
-- The first hit must belong to the selected target character.
-- An intervening wall or unrelated character blocks the target.
-- Transparent parts may still block the ray if they have query collision enabled.
-- The ray does not infer a game's own melee hitbox implementation.
-- If Line of Sight rejects legitimate targets, turn the option off.
-- A blocked target is skipped rather than chased around an unknown obstacle.
-- ------------------------------------------------------------------------
-- MANUAL: TARGET RISK SCORE
-- Risk scoring is a local heuristic and does not predict player intent with certainty.
-- Crowded targets receive a higher risk score.
-- Players facing toward the local character at close range add a small risk amount.
-- Very high root velocity can add a small risk penalty.
-- A low-health target may receive a small selection preference.
-- Edge targets and targets beyond the pursuit cap are rejected outright.
-- The score is added to geometric distance to choose a safer nearby candidate.
-- The score never reads hidden server data or game-specific combat remotes.
-- Risk scoring can be imperfect when players spin, jump, or move unpredictably.
-- ------------------------------------------------------------------------
-- MANUAL: ANTI-CROWD
-- Anti-Crowd counts opponents around the local player inside Threat Radius.
-- The selected target itself contributes to the nearby opponent count.
-- A group of two or more nearby opponents can pause an active farm.
-- Threat score also considers distance, facing direction, and movement speed.
-- Anti-Crowd runs before scanning or approaching a target.
-- The setting can be disabled from the Defense page.
-- With Auto Evade disabled, the farm still pauses rather than charging the group.
-- This avoids turning a safety toggle into an accidental rush mode.
-- The threshold can be adjusted for crowded or quiet servers.
-- ------------------------------------------------------------------------
-- MANUAL: THREAT RADIUS
-- Threat Radius defines how far around the local player opponents are scanned.
-- A smaller value focuses on immediate threats.
-- A larger value creates earlier warnings but may pause farming too often.
-- The radius is measured in world studs.
-- Players outside the radius do not contribute to the current local threat snapshot.
-- Threat scanning is repeated at the farm update rate.
-- The script does not assume that every nearby player is hostile.
-- The threshold and threat score are both considered before disengaging.
-- Tuning should favor avoiding repeated multi-player rushes.
-- ------------------------------------------------------------------------
-- MANUAL: AUTO EVADE
-- Auto Evade generates several retreat directions away from nearby opponents.
-- The average away vector is weighted more strongly by closer opponents.
-- Candidate positions are tested before a MoveTo request is sent.
-- The candidate with the greatest nearest-opponent distance is preferred.
-- A retreat cooldown prevents the movement goal from being rewritten constantly.
-- If no safe retreat candidate exists, the farm reports that condition.
-- Auto Evade uses ordinary Humanoid movement and does not teleport.
-- The retreat point can still be blocked by a dynamic obstacle.
-- The system retries after the retreat cooldown expires.
-- ------------------------------------------------------------------------
-- MANUAL: HEALTH GUARD
-- Health Guard pauses farming when health falls below the configured percentage.
-- The default threshold is thirty-five percent of maximum Humanoid health.
-- If enemies are close, the guard tries to disengage to a safe retreat point.
-- If no nearby enemy is detected, the guard waits for health recovery.
-- The farm resumes automatically after the health ratio rises above the threshold.
-- Health Guard reads the local Humanoid Health and MaxHealth values.
-- The module does not use healing remotes or hidden game state.
-- The threshold can be changed on the Defense page.
-- Disable Health Guard only when you intentionally accept low-health farming risk.
-- ------------------------------------------------------------------------
-- MANUAL: RETREAT COOLDOWN
-- Retreat Cooldown limits how often a new retreat destination is issued.
-- A very short cooldown can cause repeated path changes and jitter.
-- A longer cooldown gives the Humanoid time to follow an existing destination.
-- The cooldown is independent of the farm click interval.
-- A missing safe candidate does not reset the player's position.
-- Retreat count increases only when a retreat command is actually issued.
-- The event log records each disengage event.
-- The default value aims to avoid rapid oscillation between targets and retreat points.
-- The setting can be tuned if the map has many narrow corridors.
-- ------------------------------------------------------------------------
-- MANUAL: ANTI-STUCK
-- Anti-Stuck compares the local root position across several farm updates.
-- A lack of movement for Stuck Seconds is treated as stalled movement.
-- A movement threshold avoids treating tiny physics corrections as progress.
-- When stuck, the path cache is cleared so a new route can be computed.
-- The farm does not force a large velocity or alter the Humanoid WalkSpeed.
-- A blocked route may remain blocked after one retry.
-- The status panel identifies when a stuck state was detected.
-- Stuck recoveries are counted for the session summary.
-- Disable Auto Chase if the map has many custom moving obstacles.
-- ------------------------------------------------------------------------
-- MANUAL: RESPAWN HANDLING
-- CharacterAdded clears the selected target and resets movement tracking.
-- A short wait allows the character root and Humanoid to appear.
-- CharacterRemoving releases the selected target before respawn completes.
-- A dead Humanoid is never treated as a valid target or local character.
-- The farm waits instead of issuing MoveTo while the local character is missing.
-- Current Punches are read again during the next stats update.
-- Cached edge data is tied to the Character object and therefore expires on respawn.
-- Path caches are cleared after stuck recovery and character lifecycle changes.
-- Respawn handling cannot change the game's own spawn protection rules.
-- ------------------------------------------------------------------------
-- MANUAL: M1 INPUT ADAPTER
-- The input adapter attempts ordinary client mouse input through available APIs.
-- The adapter does not invoke a game-specific RemoteEvent.
-- VirtualInputManager is attempted as a client input method when available.
-- mouse1click is supported when the executor exposes it.
-- mouse1press and mouse1release are supported as another fallback.
-- The selected method is shown on the Diagnostics page.
-- A successful API call is counted as a click attempt, not a confirmed hit.
-- The game server decides whether the attack reaches a valid target.
-- Input methods can be removed or restricted by future executor releases.
-- ------------------------------------------------------------------------
-- MANUAL: CENTER CLICK AND MENU
-- The synthetic click is sent at the center of the current camera viewport.
-- The glass menu is centered and could otherwise cover the click position.
-- The main panel is temporarily hidden for the brief input window.
-- The menu is restored only if it was visible before the click.
-- The mini HUD and radar remain independent of the main panel visibility.
-- The click helper attempts to return the user's cursor to its prior position.
-- Cursor restoration is attempted only when the executor exposes mouse position.
-- If an executor does not expose cursor movement, it uses its click API directly.
-- The temporary hide interval is short and does not alter game state.
-- ------------------------------------------------------------------------
-- MANUAL: INPUT FAILURE DIAGNOSIS
-- If the input label says No supported input API, check executor compatibility.
-- If clicks are counted but Punches do not change, the clicks may be missing targets.
-- If the target is too far, confirm Punch Range and target root distance.
-- If a GUI remains over the center, test with the main menu hidden.
-- If the game has a custom M1 tool, normal mouse input may not activate it.
-- Do not replace the input adapter with guessed remote calls.
-- Compare session click count with the visible Punches gain.
-- Increase Click Interval if the experience applies an attack cooldown.
-- Use manual M1 as a fallback when a client input API is unavailable.
-- ------------------------------------------------------------------------
-- MANUAL: STAT READER
-- The reader checks leaderstats first for numeric values containing Punch.
-- It also checks visible GUI text labels and buttons for readable numbers.
-- Kills and Deaths are parsed using similar visible-name matching.
-- Text parsing removes thousands separators and surrounding spaces.
-- The first matching numeric value is used as the current visible stat.
-- A missing stat is represented as nil and displayed as unavailable.
-- The reader does not search for hidden server storage or inaccessible containers.
-- UI updates do not assume that a missing value is zero.
-- The stat names can vary if the game creator changes the interface.
-- ------------------------------------------------------------------------
-- MANUAL: SESSION GAIN
-- Session Gain is calculated from positive changes in the visible Punches count.
-- A negative change does not subtract from session gain.
-- Spending Punches in a shop can therefore leave gain as a gross earned total.
-- The counter is reset when this local script starts a new session.
-- The initial Punches value becomes the baseline instead of being counted as gain.
-- If the UI stat disappears, the last known value is retained.
-- The session record saves current balance separately from earned Punches.
-- This is an estimate based on displayed values rather than server event logs.
-- It is useful for a local pace estimate and not an official leaderboard result.
-- ------------------------------------------------------------------------
-- MANUAL: PUNCHES PER MINUTE
-- Punches per Minute divides observed session gain by elapsed session time.
-- The elapsed time has a one-second minimum to avoid division by zero.
-- The value is rounded to one decimal place.
-- The rate can be zero when no Punch increase has been observed.
-- The first stat sample establishes the baseline and does not count as gain.
-- The rate is not a forecast of the server's future reward rate.
-- It can fluctuate when a match has idle periods or long respawns.
-- The Progress page uses the rate to estimate an unlock time.
-- A new session resets the local pace estimate.
-- ------------------------------------------------------------------------
-- MANUAL: KILL AND DEATH COUNTERS
-- Kills and Deaths are read only when visible numeric stats can be identified.
-- Session Kills and Session Deaths track increases after the first sample.
-- The game may use different labels or may not expose these values at all.
-- A missing stat is not replaced with a guessed value.
-- The session summary distinguishes total game stats from local session changes.
-- Respawn does not automatically count as a death unless the visible stat changes.
-- The script does not inspect another player's private statistics.
-- The counters are intended for personal progress review.
-- The archive stores only the local values observed by the current client.
-- ------------------------------------------------------------------------
-- MANUAL: ABILITY GOAL PLANNER
-- The goal planner offers a small list of common Punch-unlocked abilities.
-- Each preset stores a display name and a target Punch cost.
-- The list is informational and is not a direct unlock button.
-- Ability costs can be changed by game updates or alternate unlock systems.
-- A selected goal changes only the local progress display.
-- The current Punch balance is compared with the selected target.
-- Remaining Punches are clamped to zero when the goal is reached.
-- Progress is capped between zero and one hundred percent.
-- The planner never attempts a shop purchase or a developer product transaction.
-- ------------------------------------------------------------------------
-- MANUAL: GOAL ETA
-- ETA uses observed Punches per Minute and the remaining goal amount.
-- No ETA is displayed until a positive gain rate exists.
-- ETA is rounded upward to a whole minute.
-- A pause, death streak, or empty server can make the estimate inaccurate.
-- The estimate is recalculated as session gain changes.
-- It is a planning aid rather than a promise of a completion time.
-- If Punch balance falls after a purchase, the remaining goal can increase.
-- The display will show the newly observed balance and recompute the estimate.
-- The ETA does not assume any multiplier or gamepass unless it is reflected in actual gain.
-- ------------------------------------------------------------------------
-- MANUAL: SESSION ARCHIVE
-- The archive stores up to thirty local session snapshots.
-- Each snapshot has a local session identifier and the current PlaceId.
-- The archive includes duration, Punches gain, click attempts, and counters.
-- The current session record is replaced rather than duplicated on each save.
-- Snapshots are written to a JSON file in the executor's local filesystem.
-- If file APIs are unavailable, no persistent archive can be created.
-- The archive is local to the executor environment and does not sync to Roblox.
-- The final snapshot is attempted during cleanup.
-- Periodic snapshots reduce data loss if the executor closes unexpectedly.
-- ------------------------------------------------------------------------
-- MANUAL: CONFIG FILE
-- Configuration is stored as JSON under the AbilityNexus folder.
-- Only known settings with matching value types are loaded.
-- Unknown keys from older builds are ignored during default merging.
-- Missing keys take their current default values.
-- Invalid JSON is ignored and reported when debug logging is enabled.
-- The Theme setting selects a palette at the next script execution.
-- Farm Enabled is always forced off during bootstrap for safety.
-- Config files contain local preferences and no authentication secrets.
-- Deleting the local JSON file restores the built-in default values.
-- ------------------------------------------------------------------------
-- MANUAL: AUTO SAVE
-- Configuration is saved periodically when it has changed.
-- Session history is saved on a slower periodic interval.
-- Auto-save uses only local executor filesystem functions.
-- A failed write is caught and does not stop the farm loop.
-- The Save Config button requests an immediate manual save.
-- The Load Config button reloads preferences but may require re-execution for every UI color.
-- The Reset Defaults button changes local settings in memory.
-- A reset is not automatically written until a later save or explicit save action.
-- Filesystem permissions are controlled by the executor environment.
-- ------------------------------------------------------------------------
-- MANUAL: THEME STUDIO
-- Theme Studio contains Violet, Blue, Emerald, Crimson, and AMOLED palettes.
-- The palette is used for the main panels, cards, text, borders, and status colors.
-- Theme selection updates the main panel and accent selection immediately.
-- Some already-created child controls retain their original colors until re-execution.
-- The selected theme name is stored in configuration.
-- The default Violet palette is optimized for the purple Nexus identity.
-- AMOLED uses darker surfaces for low-light displays.
-- Blue and Emerald offer alternatives for users who prefer less purple.
-- Theme selection has no effect on game world lighting or server rendering.
-- ------------------------------------------------------------------------
-- MANUAL: MINI RADAR
-- The mini radar plots nearby visible player characters around the local character.
-- Radar dots are based on HumanoidRootPart world positions.
-- Player positions are projected onto the local character's right and look axes.
-- The radar range is a local display range, not a target selection range.
-- Teammates use a blue marker when Team values are available.
-- Opponents use the active theme's danger color.
-- The selected target uses the warning color.
-- Dots disappear when players leave radar range or their character is unavailable.
-- The radar does not reveal invisible or unloaded server entities.
-- ------------------------------------------------------------------------
-- MANUAL: CUSTOM CROSSHAIR
-- The optional crosshair is a small four-piece overlay at viewport center.
-- The center overlay is visual only and does not change aim or hit registration.
-- Crosshair color changes when a target is selected.
-- The crosshair can be hidden from the Settings page.
-- Crosshair pieces do not contain active buttons or input handlers.
-- The overlay remains separate from the main menu visibility state.
-- If a game cursor is locked, the crosshair provides a stable visual center.
-- The crosshair is not a wallhack, target lock, or automatic aim module.
-- Its purpose is only visual consistency during ordinary gameplay.
-- ------------------------------------------------------------------------
-- MANUAL: STATUS HUD
-- The compact HUD is anchored near the upper-right screen edge.
-- It displays local FPS, estimated ping, current Punches, and session gain.
-- It also shows a short status string from the farm state machine.
-- The HUD can be hidden without disabling farming.
-- The HUD has no buttons and does not intercept the center-screen M1 click.
-- Values update on the HUD refresh interval rather than every rendered frame.
-- Missing ping is shown as a dash instead of a false zero.
-- The panel uses the active theme palette when the UI is first created.
-- The HUD is destroyed during full cleanup.
-- ------------------------------------------------------------------------
-- MANUAL: FPS MONITOR
-- FPS is estimated from RenderStepped delta time samples.
-- A rolling window of recent samples smooths short frame-time spikes.
-- The displayed value is a client-side estimate, not a server statistic.
-- FrameTime stores the latest frame interval in milliseconds.
-- A background worker does not need to poll the RenderStepped signal.
-- The monitor runs only while this local script remains alive.
-- The FPS value may vary when the window is unfocused or throttled.
-- Very low FPS can reduce the responsiveness of target scanning.
-- Adaptive Performance can slow background polling when FPS drops.
-- ------------------------------------------------------------------------
-- MANUAL: PING MONITOR
-- Ping is read from the client Stats Network Data Ping item when available.
-- The value is converted to a rounded millisecond number.
-- Some client builds do not expose this Stats child to local scripts.
-- Missing Ping is represented as unavailable rather than a fabricated value.
-- Network ping can fluctuate independently from the player's FPS.
-- High ping can delay hit confirmation even when a local click is sent.
-- The script does not attempt to alter or fake network latency.
-- The ping display is informational and does not affect target selection.
-- The value is refreshed alongside the visible progress statistics.
-- ------------------------------------------------------------------------
-- MANUAL: ADAPTIVE PERFORMANCE
-- Adaptive Performance changes background polling intervals based on FPS.
-- Low FPS increases the interval to reduce script-side processing work.
-- Healthy FPS restores a faster refresh interval.
-- It does not change Roblox graphics quality automatically.
-- It does not change the local character's speed or physics properties.
-- It does not reduce server-side replication or server simulation cost.
-- The update interval is clamped by fixed defaults and runtime checks.
-- Disabling the option keeps the user-selected update intervals.
-- The setting is best used alongside Potato Mode on weak devices.
-- ------------------------------------------------------------------------
-- MANUAL: POTATO MODE
-- Potato Mode reduces selected client-visible effects and decorative rendering.
-- It snapshots original properties before applying local changes.
-- Part materials are simplified and reflectance is reduced where supported.
-- CastShadow is disabled on existing BaseParts.
-- Decals and Textures are made transparent while the mode is active.
-- ParticleEmitters, Trails, Beams, Fire, Smoke, and Sparkles are disabled.
-- Lighting shadows and fog distance are changed locally.
-- Newly added effects are handled while Potato Mode is active.
-- These changes can make the world look very plain until they are restored.
-- ------------------------------------------------------------------------
-- MANUAL: POTATO RESTORE
-- Original values are stored per Instance and property before the first change.
-- Restore skips destroyed objects and objects without a parent.
-- Each property is restored through a protected assignment.
-- The snapshot table is cleared after restoration.
-- Cleanup attempts to restore Potato Mode before destroying the GUI.
-- Some properties may be overwritten by the game while Potato Mode is active.
-- The snapshot restores the value seen when the script changed that property.
-- Newly created objects are handled by the descendant-added listener.
-- A game update may introduce visual classes that are not in the current list.
-- ------------------------------------------------------------------------
-- MANUAL: NOTIFICATIONS
-- Notifications are queued and rendered as small glass cards.
-- Each card has a title, message, severity, and expiry time.
-- Success, warning, error, and informational events use different accent colors.
-- A toast is animated into the lower-right corner.
-- Notifications do not interrupt movement or target scanning.
-- The queue prevents several events from creating too many panels at once.
-- The event log stores a longer history than the visible toast stack.
-- Messages are shortened before they are displayed.
-- Toast cards are destroyed after their configured duration.
-- ------------------------------------------------------------------------
-- MANUAL: EVENT LOG
-- Event history records target selection, retreat, Punch changes, and errors.
-- Each event stores local clock time, category, and a short message.
-- The in-memory event list is capped to avoid unbounded growth.
-- Session history is separate and stores aggregate statistics.
-- The Diagnostics page renders the most recent event entries.
-- The log does not capture chat messages or private player information.
-- Events are for troubleshooting and session review.
-- The log is cleared when a new script session is created.
-- The latest event is also summarized on the Overview page.
-- ------------------------------------------------------------------------
-- MANUAL: DIAGNOSTICS PAGE
-- Diagnostics lists available executor input APIs.
-- It displays the detected input method used for M1 attempts.
-- It displays current farm and defense states.
-- It displays selected target name and approximate distance.
-- Path failures and edge rejections are exposed as local counters.
-- A clipboard button copies a compact text diagnostic when supported.
-- Clipboard failure does not interrupt the main interface.
-- The page is intended to collect useful information when a module fails.
-- It does not expose hidden game remotes or internal server source code.
-- ------------------------------------------------------------------------
-- MANUAL: UI LAYOUT
-- The main window uses a left navigation rail and a right content region.
-- Each page is a ScrollingFrame so controls remain accessible on smaller screens.
-- The top bar can be dragged to reposition the panel.
-- RightShift toggles main window visibility without stopping the farm.
-- The close button hides the window but leaves background modules active.
-- The ScreenGui uses sibling Z-index behavior for predictable layering.
-- Rounded cards and translucent panels provide the Liquid Glass look.
-- The panel is built locally and is not replicated to other players.
-- GUI objects are destroyed during cleanup to prevent duplicate windows.
-- ------------------------------------------------------------------------
-- MANUAL: UI ANIMATIONS
-- Hover transitions use short TweenService animations.
-- The opening animation expands the main panel from a smaller size.
-- Toast notifications slide in and fade out.
-- Toggle knobs animate between their on and off positions.
-- Slider fills update as the user drags the handle area.
-- Animation objects are tracked so cleanup can cancel active tweens.
-- If a tween fails, the UI keeps its current visible state.
-- The script avoids a permanent RenderStepped animation loop for decorative effects.
-- UI motion is intentionally short to keep the panel responsive.
-- ------------------------------------------------------------------------
-- MANUAL: TOGGLE CONTROLS
-- Toggle rows update their visual track and knob on each click.
-- Toggle callbacks receive the new boolean value.
-- Settings are marked dirty after the value changes.
-- A toggle does not directly start or stop the whole farm unless documented.
-- Farm enable is controlled by the Overview button or F6 hotkey.
-- Defense enable is controlled by F7 and gates the safety decisions.
-- UI control values are initialized from loaded settings.
-- A script restart is required to rebuild the whole layout after some theme changes.
-- Toggle states are local preferences rather than server game settings.
-- ------------------------------------------------------------------------
-- MANUAL: SLIDER CONTROLS
-- Sliders clamp pointer positions to the track width.
-- The resulting value is mapped to the configured minimum and maximum.
-- Integer settings are rounded inside their callbacks.
-- Fractional settings are rounded to the displayed precision.
-- Slider drag state ends when the left mouse button is released.
-- Slider controls use InputChanged and InputEnded listeners.
-- Those listeners are registered in the global cleanup connection list.
-- Changing a slider marks the configuration as dirty.
-- Invalid external values are clamped when set through the control callback.
-- ------------------------------------------------------------------------
-- MANUAL: PAGE NAVIGATION
-- Overview contains session status and quick start controls.
-- Farm contains target selection and input pacing controls.
-- Defense contains edge, crowd, retreat, health, and stuck safeguards.
-- Progress contains ability goals and the local session archive.
-- Settings contains themes, performance, HUD, and storage options.
-- Diagnostics contains runtime capabilities and event history.
-- Selecting a page hides every other page frame.
-- Navigation does not reset farm state or target selection.
-- The selected page name is kept in local runtime state.
-- ------------------------------------------------------------------------
-- MANUAL: HOTKEY REFERENCE
-- RightShift: show or hide the main menu.
-- F6: toggle Punches Farm on or off.
-- F7: toggle the Defense decision layer on or off.
-- F8: pause or resume the farm loop.
-- Hotkeys ignore keyboard events already processed by Roblox UI.
-- Hotkeys are handled locally and are not sent to the server.
-- The compact HUD remains visible when the main window is hidden.
-- The hotkeys are fixed in this build and are shown in the Settings page.
-- A future keybind editor can replace these fixed defaults.
-- ------------------------------------------------------------------------
-- MANUAL: CONFIG PRESETS
-- The built-in palettes are visual themes rather than farm presets.
-- Saved JSON settings can be copied to back up the local configuration.
-- A conservative setup uses Edge Guard, Anti-Crowd, Health Guard, and Pathfinding.
-- A low-load setup can reduce Scan Radius and increase Update Rate.
-- A short-session setup can disable Save History when filesystem writes are unwanted.
-- The script always forces farm Enabled off when it loads configuration.
-- The user must press F6 or click Start after each fresh execution.
-- This avoids an unattended start after the previous session crashed.
-- Config version is included so later builds can migrate settings safely.
-- ------------------------------------------------------------------------
-- MANUAL: RECOMMENDED CONSERVATIVE PROFILE
-- Keep Edge Guard enabled for all maps with ledges or open voids.
-- Keep Auto-Crowd enabled when servers are populated.
-- Keep Health Guard enabled until you know the local map's danger areas.
-- Keep Auto Evade enabled so a crowd event has a retreat response.
-- Keep Max Chase Distance near the default for short local encounters.
-- Keep Line of Sight off if the arena has many transparent query parts.
-- Start with a moderate Click Interval and compare observed Punch gain.
-- Use a small Scan Radius when only nearby targets are desirable.
-- Prefer stopping over forcing a route when the map geometry is uncertain.
-- ------------------------------------------------------------------------
-- MANUAL: LOW PERFORMANCE PROFILE
-- Reduce Scan Radius to reduce per-cycle player scoring.
-- Increase Click Interval if local input becomes jittery.
-- Increase Stats Rate to reduce repeated GUI scans.
-- Enable Adaptive Performance to slow polling under low FPS.
-- Enable Potato Mode only when you accept simplified local visuals.
-- Hide the radar if the player roster is very large.
-- Hide the crosshair if you do not need the center indicator.
-- Avoid unnecessarily high path refresh rates.
-- Re-enable effects after a session by toggling Potato Mode off.
-- ------------------------------------------------------------------------
-- MANUAL: FAST BUT CONTROLLED PROFILE
-- Use a moderate scan range rather than the largest possible value.
-- Keep the click interval at or above the local control's minimum value.
-- Keep Max Chase Distance conservative to avoid cross-map routes.
-- Allow target selection to switch when a closer safe target appears.
-- Use Auto Punch only when the selected target is within the configured range.
-- Do not assume faster local clicks increase server reward frequency.
-- Watch Punches per Minute after a few minutes of play.
-- Compare click attempts with actual Punch gain to identify missed attacks.
-- Keep the safety layer active even when seeking a faster local pace.
-- ------------------------------------------------------------------------
-- MANUAL: SERVER COOLDOWNS
-- Ability Wars controls reward registration on the server.
-- A client click can be ignored if the game cooldown has not elapsed.
-- A click attempt is not equivalent to a registered hit.
-- Repeated local input cannot bypass server validation.
-- The script does not try to call hidden combat remotes.
-- The script does not fake damage or alter server-owned health values.
-- If the server rate-limits attacks, the visible Punches rate will remain limited.
-- Increase Click Interval if the server or input system becomes inconsistent.
-- Use legitimate game multipliers only if they are already owned by the account.
-- ------------------------------------------------------------------------
-- MANUAL: NO TARGETS TROUBLESHOOTING
-- Confirm that the server currently contains other live players.
-- Confirm that Scan Radius is large enough for the local area.
-- Confirm that Max Chase Distance is not too small.
-- Confirm that Team Check has not excluded every nearby player.
-- Confirm that Ignore Friends is not filtering the only available targets.
-- Inspect edge skip counters if the map has narrow platforms.
-- Turn Line of Sight off if walls or transparent parts block every ray.
-- Check the status string for the latest target rejection reason.
-- NPCs are not selected by this player-only farm prototype.
-- ------------------------------------------------------------------------
-- MANUAL: NO PUNCHES TROUBLESHOOTING
-- Confirm that the selected game mode awards normal Punches for player hits.
-- Confirm that the target is within the configured melee reach.
-- Confirm that the input method is not reported as unavailable.
-- Try manual M1 to verify the game's own attack input still works.
-- Increase the click interval if the game ignores rapid attempts.
-- Check whether the game's own attack cooldown is active.
-- Compare click attempts with the visible Punches balance.
-- The script does not manufacture Punches or write leaderstats values.
-- If no gain occurs during manual play, investigate game mode reward rules first.
-- ------------------------------------------------------------------------
-- MANUAL: EDGE FALSE POSITIVES
-- Narrow bridges may be rejected because sample points extend beyond their width.
-- Reduce Edge Sample Radius only if the walkway has a reliable safety margin.
-- A low Max Slope Angle may reject a legitimate ramp.
-- Terrain edges can produce irregular raycast support results.
-- Moving platforms may require a shorter Edge Cache Seconds value.
-- A target jumping over a gap may be temporarily classified as unsupported.
-- The safest response to an uncertain sample is to skip the target.
-- The edge check is heuristic and cannot fully understand custom game geometry.
-- Test settings in an empty server before using them in a crowded match.
-- ------------------------------------------------------------------------
-- MANUAL: PATHFINDING FAILURES
-- A path may fail when the goal is outside the navigation mesh.
-- A player can move while a route is being computed.
-- Moving platforms and one-way passages may not be represented well.
-- A waypoint may be rejected if the local ground probe finds a nearby drop-off.
-- The safe short-step fallback is used only after endpoint and midpoint checks.
-- Reduce Max Chase Distance when path calculations repeatedly fail.
-- Disable Auto Chase when the map contains complicated custom movement mechanics.
-- Path failures are counted in Diagnostics.
-- A rejected path is not a reason to teleport or modify WalkSpeed.
-- ------------------------------------------------------------------------
-- MANUAL: CROWD RETREAT FAILURES
-- Retreat requires at least one candidate position with enough ground support.
-- Tight arenas may have no safe retreat point within the configured distance.
-- If no candidate is safe, the script pauses and reports the failure.
-- Increase Retreat Distance only when the map has room to move away.
-- Reduce Threat Radius if distant players trigger unnecessary pauses.
-- Increase Crowd Threshold if the server's layout naturally clusters teammates and opponents.
-- The teammate filter is used by threat scanning when Team Check is enabled.
-- When Auto Evade is disabled, Anti-Crowd still pauses the farm.
-- Manual movement may be preferable when trapped against a wall.
-- ------------------------------------------------------------------------
-- MANUAL: HEALTH GUARD TROUBLESHOOTING
-- Health Guard waits until the Humanoid health ratio exceeds the threshold.
-- A low-health player may remain idle even when no opponents are nearby.
-- Disable Health Guard only when you do not want automatic recovery pauses.
-- Increase the threshold to stop farming earlier in dangerous sessions.
-- Decrease it to tolerate more damage before pausing.
-- The setting uses current health divided by maximum health.
-- It does not inspect custom game shields or temporary damage absorption.
-- A server-side death or knockback can still happen before the next update.
-- The guard is a reaction heuristic, not guaranteed invulnerability.
-- ------------------------------------------------------------------------
-- MANUAL: MENU DOES NOT APPEAR
-- Confirm that the executor successfully ran the full file without truncation.
-- Confirm that the executor supports Instance creation and CoreGui or gethui parenting.
-- Press RightShift once to toggle visibility.
-- Re-execute after closing a previous instance if the UI was destroyed.
-- Check the executor console for the printed Ability Nexus load line.
-- Some executor builds restrict CoreGui parenting or gethui access.
-- The script tries gethui first and CoreGui as a fallback.
-- A UI parenting restriction may stop the interface while gameplay APIs still work.
-- Send the exact console error when diagnosing an environment-specific issue.
-- MAINTENANCE CHECK 001: Target safety is checked before selection, before movement, and before input.
-- MAINTENANCE CHECK 002: A target rejected for edge proximity is not retained by the lock timer.
-- MAINTENANCE CHECK 003: A safe destination is validated independently of the target root position.
-- MAINTENANCE CHECK 004: Short-step fallback checks both the midpoint and endpoint before MoveTo.
-- MAINTENANCE CHECK 005: Crowd retreat is evaluated before the target scanner begins a new approach.
-- MAINTENANCE CHECK 006: Health Guard can pause even when the nearby threat list is empty.
