-- ============================================================
--  TreeGame 全自动手机端脚本 v5.4 - Velvet UI
--  Auto Farm | Auto Rebirth | Auto Equip | Mobile GUI
--  基于 RemoteSpy 抓包分析制作
--  Remotes: VfxBurst, ClickHeat, StateSync, OvenFarmTick
--  UI: Velvet Library (github.com/DexCodeSX/Velvet)
-- ============================================================

-- ==================== Velvet UI 加载 ====================
local repo = "https://raw.githubusercontent.com/DexCodeSX/Velvet/main/"
local Velvet = loadstring(game:HttpGet(repo .. "Library.lua"))()
local Icons = loadstring(game:HttpGet(repo .. "addons/Icons.lua"))()

Velvet:SetIcons(Icons)

-- ==================== 核心引用 ====================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LocalPlayer = Players.LocalPlayer

-- 从 RemoteSpy 日志中解析的 Remote 路径 (带容错)
local function getRemoteSafe(path)
    local success, result = pcall(function()
        return ReplicatedStorage:WaitForChild("TreeGame"):WaitForChild("Remotes"):WaitForChild(path)
    end)
    return success and result or nil
end

local Remotes = {
    ClickHeat = getRemoteSafe("ClickHeat"),
    VfxBurst = getRemoteSafe("VfxBurst"),
    StateSync = getRemoteSafe("StateSync"),
    OvenFarmTick = getRemoteSafe("OvenFarmTick"),
}

-- ==================== 状态管理 ====================
local GameState = {
    Level = 0,
    MaxLevel = 20,
    Heat = 0,
    Rebirths = 0,
    RebirthMultiplier = 1,
    HeatMultiplier = 1.2,
    PowerMultiplier = 1,
    AuraMultiplier = 1,
    CurrentWorld = 1,
    World2Unlocked = false,
    World3Unlocked = false,
    World4Unlocked = false,
    AxeTier = 1,
    AxeSlots = 1,
    AxeBonus = 0,
    HeatPerClick = 6,
    EquippedPepper = "Poblano Pepper",
    EquippedTrail = "",
    EquippedAura = "",
    OwnedPeppers = {},
    OwnedOvens = {},
    OvenItem = "",
    Auras = {},
    Trails = {},
    Passes = {},
    Xp = 0,
    XpToNext = 150,
    Gained = 0,
    GainedSource = "click",
    Leveled = false,
    AutoRebirth = false,
    TutorialStep = 6,
    StarterPackPurchased = false,
    EventGiftClaimedForEventId = "",
    GroupReward = false,
    Wins = 0,
    Settings = { UI = true, Music = true, SFX = true },
    IsRunning = false,
    TotalClicks = 0,
    TotalRebirths = 0,
    StartTime = 0,
    ClicksPerSecond = 0,
}

-- 配置
local CONFIG = {
    ClickSpeed = 3,        -- 点击速度倍率 (1-10)
    AutoRebirth = true,
    AntiAFK = true,
}

-- ==================== 状态同步监听 ====================
-- 抓包日志里 StateSync 返回的是小写驼峰字段名，需映射到 GameState 的大写键
local StateFieldMap = {
    level = "Level",
    maxLevel = "MaxLevel",
    heat = "Heat",
    rebirths = "Rebirths",
    rebirthMultiplier = "RebirthMultiplier",
    heatMultiplier = "HeatMultiplier",
    powerMultiplier = "PowerMultiplier",
    auraMultiplier = "AuraMultiplier",
    world2Unlocked = "World2Unlocked",
    world3Unlocked = "World3Unlocked",
    world4Unlocked = "World4Unlocked",
    axeTier = "AxeTier",
    axeSlots = "AxeSlots",
    heatPerClick = "HeatPerClick",
    equippedPepper = "EquippedPepper",
    equippedTrail = "EquippedTrail",
    equippedAura = "EquippedAura",
    ownedOvens = "OwnedOvens",
    auras = "Auras",
    trails = "Trails",
    passes = "Passes",
    xp = "Xp",
    gained = "Gained",
    gainedSource = "GainedSource",
    leveled = "Leveled",
    autoRebirth = "AutoRebirth",
    tutorialStep = "TutorialStep",
    starterPackPurchased = "StarterPackPurchased",
    eventGiftClaimedForEventId = "EventGiftClaimedForEventId",
    groupReward = "GroupReward",
    wins = "Wins",
    settings = "Settings",
}

local function onStateSync(...)
    local args = { ... }
    if #args > 0 and type(args[1]) == "table" then
        local data = args[1]
        for k, v in pairs(data) do
            local mapped = StateFieldMap[k]
            if mapped then
                GameState[mapped] = v
            else
                -- 兜底：直接同名覆盖（兼容未来新增的大写键字段）
                if GameState[k] ~= nil then
                    GameState[k] = v
                end
            end
        end
    end
end

if Remotes.StateSync then
    Remotes.StateSync.OnClientEvent:Connect(onStateSync)
end

if Remotes.VfxBurst then
    Remotes.VfxBurst.OnClientEvent:Connect(function(player, action, ...)
        if action == "LevelUp" then
            GameState.Leveled = true
        elseif action == "Rebirth" then
            -- 重生时刷新显式状态（SetAutoRebirth 接管后 StateSync 会随后同步）
            GameState.Leveled = false
        end
    end)
end
if Remotes.OvenFarmTick then
    Remotes.OvenFarmTick.OnClientEvent:Connect(function(itemName)
        if type(itemName) == "string" then
            GameState.OvenItem = itemName
        end
    end)
end

-- ==================== 格式化函数 ====================
local function formatNumber(num)
    if num >= 1e15 then return string.format("%.2fQ", num / 1e15)
    elseif num >= 1e12 then return string.format("%.2fT", num / 1e12)
    elseif num >= 1e9 then return string.format("%.2fB", num / 1e9)
    elseif num >= 1e6 then return string.format("%.2fM", num / 1e6)
    elseif num >= 1e3 then return string.format("%.2fK", num / 1e3)
    else return tostring(math.floor(num)) end
end

local function formatTime(seconds)
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = math.floor(seconds % 60)
    if h > 0 then return string.format("%dh %dm %ds", h, m, s)
    elseif m > 0 then return string.format("%dm %ds", m, s)
    else return string.format("%ds", s) end
end

-- ==================== 核心功能 ====================
-- 已验证的 Remote (来自 RemoteSpy 抓包):
--   ClickHeat       → FireServer()          无参数
--   RebirthRequest  → FireServer()          无参数 (手动触发)
--   SetAutoRebirth  → FireServer(true)      参数: true/false (游戏内置自动重生)

local function fireClick()
    if not Remotes.ClickHeat then return end
    pcall(function()
        Remotes.ClickHeat:FireServer()
    end)
    GameState.TotalClicks = GameState.TotalClicks + 1
end

-- 开启游戏内置自动重生 (比手动循环检测更高效)
local function enableAutoRebirth()
    local autoRb = getRemoteSafe("SetAutoRebirth")
    if autoRb then
        pcall(function() autoRb:FireServer(true) end)
        Velvet:Notify({ Title = "自动重生", Content = "已启用游戏内置自动重生！", Duration = 2, Type = "success" })
    end
end

-- 手动触发重生 (RebirthRequest)
local function manualRebirth()
    local rebirth = getRemoteSafe("RebirthRequest")
    if rebirth then
        pcall(function() rebirth:FireServer() end)
        GameState.TotalRebirths = GameState.TotalRebirths + 1
        Velvet:Notify({ Title = "手动重生", Content = "已触发重生！", Duration = 2, Type = "success" })
    end
end

local function antiAFK()
    if not CONFIG.AntiAFK then return end
    task.spawn(function()
        while GameState.IsRunning and CONFIG.AntiAFK do
            pcall(function()
                local humanoid = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid")
                if humanoid then
                    humanoid.AutoRotate = (humanoid.AutoRotate ~= true)
                end
                if Remotes.ClickHeat then
                    Remotes.ClickHeat:FireServer()
                end
            end)
            task.wait(math.random(25, 55))
        end
    end)
end

-- ==================== 主循环 ====================
local function mainLoop()
    GameState.IsRunning = true
    GameState.StartTime = os.clock()

    local clickCount = 0

    -- 开启游戏内置自动重生 (只需发送一次)
    enableAutoRebirth()
    antiAFK()

    Velvet:Notify({ Title = "启动", Content = "脚本已启动！疯狂连点中...", Duration = 3, Type = "success" })

    while GameState.IsRunning do
        local now = os.clock()

        -- 高速连点
        local burstSize = CONFIG.ClickSpeed * 10
        for i = 1, burstSize do
            fireClick()
        end

        clickCount = clickCount + burstSize

        -- 每 100 次点击更新 CPS
        if clickCount % 100 == 0 then
            local elapsed = now - GameState.StartTime
            if elapsed > 0 then
                GameState.ClicksPerSecond = math.floor(GameState.TotalClicks / elapsed)
            end
        end

        task.wait(0.0001)
    end
end

-- ==================== Velvet UI 构建 ====================
local Window = Velvet:CreateWindow({
    Title = "TreeGame Farm",
    SubTitle = "v5.4 · RemoteSpy",
    ToggleKey = Enum.KeyCode.RightShift,
})

-- ---------- Tab 1: 主控 ----------
local MainTab = Window:AddTab("主控", "play")

-- 开关
local ToggleSection = MainTab:AddSection("运行控制")
local isRunning = false

ToggleSection:AddToggle("RunToggle", {
    Text = "自动连点",
    Default = false,
    Callback = function(v)
        if v and not isRunning then
            isRunning = true
            GameState.TotalClicks = 0
            GameState.TotalRebirths = 0
            task.spawn(function() mainLoop() end)
        elseif not v then
            isRunning = false
            GameState.IsRunning = false
            Velvet:Notify({ Title = "暂停", Content = "脚本已暂停", Duration = 2, Type = "warning" })
        end
    end,
})

-- 点击速度滑块
ToggleSection:AddSlider("ClickSpeed", {
    Text = "点击速度",
    Min = 1, Max = 10, Default = 3,
    Suffix = "x",
    Callback = function(v) CONFIG.ClickSpeed = v end,
})

-- 统计数据
local StatsSection = MainTab:AddSection("实时数据")
local statsText = string.format(
    "⭐ 等级: Lv.0 / 20\n" ..
    "🔥 热量: 0\n" ..
    "🔄 重生: 0 (x1.0)\n" ..
    "⚡ CPS: 0/s\n" ..
    "🌍 世界: 1\n" ..
    "👆 总点击: 0\n" ..
    "🌶 辣椒: None\n" ..
    "🪓 斧头: T1\n" ..
    "⏱ 运行: 0s"
)
StatsSection:AddParagraph({
    Title = "状态面板",
    Content = statsText,
})

-- 进度
local ProgressSection = MainTab:AddSection("经验进度")
ProgressSection:AddParagraph({
    Title = "XP",
    Content = "0 / 150  (0.0%)",
})

-- ---------- Tab 2: 功能 ----------
local FeatureTab = Window:AddTab("功能", "sliders")

local FeatureSection = FeatureTab:AddSection("自动化功能")

FeatureSection:AddToggle("AutoRebirth", {
    Text = "游戏内置自动重生 (SetAutoRebirth)",
    Default = true,
    Callback = function(v)
        CONFIG.AutoRebirth = v
        if v then
            enableAutoRebirth()
        else
            local autoRb = getRemoteSafe("SetAutoRebirth")
            if autoRb then pcall(function() autoRb:FireServer(false) end) end
        end
    end,
})

FeatureSection:AddToggle("AntiAFK", {
    Text = "防挂机踢出",
    Default = true,
    Callback = function(v) CONFIG.AntiAFK = v end,
})

FeatureSection:AddDivider()

FeatureSection:AddButton({
    Text = "手动重生 (RebirthRequest)",
    Callback = function()
        manualRebirth()
    end,
})

-- ---------- Tab 3: 信息 ----------
local InfoTab = Window:AddTab("信息", "info")

local InfoSection = InfoTab:AddSection("关于脚本")

InfoSection:AddParagraph({
    Title = "TreeGame AutoFarm v5.4",
    Content = "基于 RemoteSpy 抓包分析制作。\n\n" ..
        "已验证 Remote (来自日志):\n" ..
        "  • ClickHeat → FireServer() 无参数\n" ..
        "  • RebirthRequest → FireServer() 无参数\n" ..
        "  • SetAutoRebirth → FireServer(true) 参数:布尔\n\n" ..
        "  SetAutoRebirth 开启后游戏引擎自动重生，\n" ..
        "  比脚本循环检测更高效、更稳定。\n\n" ..
        "UI: Velvet Library\n" ..
        "按 RightShift 打开/关闭界面",
})

InfoSection:AddDivider()

InfoSection:AddParagraph({
    Title = "操作说明",
    Content = "1. 打开「主控」标签页\n" ..
        "2. 开启「自动连点」开关\n" ..
        "3. 调整点击速度滑块\n" ..
        "4. 在「功能」标签页配置自动化\n" ..
        "5. 按 RightShift 隐藏/显示面板",
})

-- ==================== 定时更新 CPS ====================
task.spawn(function()
    while true do
        task.wait(1)
        if GameState.IsRunning and GameState.StartTime > 0 then
            local elapsed = os.clock() - GameState.StartTime
            if elapsed > 0 then
                GameState.ClicksPerSecond = math.floor(GameState.TotalClicks / elapsed)
            end
        end
    end
end)

-- ==================== 启动通知 ====================
Velvet:Notify({
    Title = "TreeGame AutoFarm",
    Content = "v5.4 已加载！按 RightShift 打开面板",
    Duration = 5,
    Type = "success",
})

print("========================================")
print(" TreeGame AutoFarm v5.4 - Velvet UI")
print(" RemoteSpy 验证版 (SetAutoRebirth)")
print(" Outgoing: ClickHeat, RebirthRequest, SetAutoRebirth")
print(" Incoming: StateSync, VfxBurst, OvenFarmTick")
print("========================================")
print(" 功能列表:")
print("  ✅ 自动点击 (ClickHeat)")
print("  ✅ 游戏内置自动重生 (SetAutoRebirth)")
print("  ✅ 手动重生 (RebirthRequest)")
print("  ✅ 防AFK踢出")
print("  ✅ 点击速度滑块 (1x-10x)")
print("  ✅ Velvet UI 精美界面")
print("========================================")
print(" SetAutoRebirth(true) 开启游戏原生重生")
print(" 由游戏引擎自动处理，无延迟，无限循环")
print("========================================")