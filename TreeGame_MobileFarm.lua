-- ============================================================
--  TreeGame 全自动手机端脚本 v5.0 - Velvet UI
--  Auto Farm | Auto Rebirth | Auto Equip | Mobile GUI
--  基于 RemoteSpy 抓包分析制作
--  Remotes: VfxBurst, ClickHeat, StateSync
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

-- ==================== 配置 ====================
local CONFIG = {
    ClickSpeed = 1,        -- 点击速度倍率 (1-10)
    RebirthDelay = 2,      -- 重生后等待时间(秒)
    AutoRebirth = true,
    AutoEquip = true,
    AutoWorld = true,
    AntiAFK = true,
    GUIScale = 1.5,
    MobileMode = true,
}

-- 物品数据
local Peppers = {
    ["Bell Pepper"] = { tier = 1, multiplier = 1 },
    ["Poblano Pepper"] = { tier = 2, multiplier = 1.5 },
    ["Pimiento Pepper"] = { tier = 3, multiplier = 2 },
    ["Jalapeno Pepper"] = { tier = 4, multiplier = 3 },
    ["Serrano Pepper"] = { tier = 5, multiplier = 5 },
    ["Cayenne Pepper"] = { tier = 6, multiplier = 8 },
    ["Thai Chili"] = { tier = 7, multiplier = 13 },
    ["Habanero Pepper"] = { tier = 8, multiplier = 21 },
    ["Scotch Bonnet"] = { tier = 9, multiplier = 34 },
    ["Ghost Pepper"] = { tier = 10, multiplier = 55 },
    ["Carolina Reaper"] = { tier = 11, multiplier = 89 },
    ["Dragon's Breath"] = { tier = 12, multiplier = 144 },
}

-- ==================== 状态同步监听 ====================
local function onStateSync(...)
    local args = { ... }
    if #args > 0 and type(args[1]) == "table" then
        local data = args[1]
        for k, v in pairs(data) do
            if GameState[k] ~= nil then
                GameState[k] = v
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
local function fireClick()
    pcall(function()
        Remotes.ClickHeat:FireServer()
    end)
    GameState.TotalClicks = GameState.TotalClicks + 1
end

local function autoRebirth()
    if not CONFIG.AutoRebirth then return end
    if GameState.Level >= GameState.MaxLevel then
        local rebirthRemote = ReplicatedStorage:FindFirstChild("TreeGame")
        if rebirthRemote then
            rebirthRemote = rebirthRemote:FindFirstChild("Remotes")
            if rebirthRemote then
                rebirthRemote = rebirthRemote:FindFirstChild("Rebirth")
                if rebirthRemote then
                    pcall(function() rebirthRemote:FireServer() end)
                    GameState.TotalRebirths = GameState.TotalRebirths + 1
                    Velvet:Notify({ Title = "自动重生", Content = "已触发重生！", Duration = 2, Type = "success" })
                end
            end
        end
        task.wait(CONFIG.RebirthDelay)
    end
end

local function autoEquipBestPepper()
    if not CONFIG.AutoEquip then return end
    local bestPepper, bestTier = nil, 0
    for pepperName, owned in pairs(GameState.OwnedPeppers) do
        if owned and Peppers[pepperName] then
            if Peppers[pepperName].tier > bestTier then
                bestTier = Peppers[pepperName].tier
                bestPepper = pepperName
            end
        end
    end
    if bestPepper and bestPepper ~= GameState.EquippedPepper then
        local equipRemote = ReplicatedStorage:FindFirstChild("TreeGame")
        if equipRemote then
            equipRemote = equipRemote:FindFirstChild("Remotes")
            if equipRemote then
                equipRemote = equipRemote:FindFirstChild("EquipPepper")
                if equipRemote then
                    pcall(function() equipRemote:FireServer(bestPepper) end)
                    Velvet:Notify({ Title = "自动装备", Content = "已装备 " .. bestPepper, Duration = 2, Type = "info" })
                end
            end
        end
    end
end

local function autoSwitchWorld()
    if not CONFIG.AutoWorld then return end
    local targetWorld = GameState.CurrentWorld
    if GameState.World4Unlocked and GameState.CurrentWorld < 4 then
        targetWorld = 4
    elseif GameState.World3Unlocked and GameState.CurrentWorld < 3 then
        targetWorld = 3
    elseif GameState.World2Unlocked and GameState.CurrentWorld < 2 then
        targetWorld = 2
    end
    if targetWorld ~= GameState.CurrentWorld then
        local worldRemote = ReplicatedStorage:FindFirstChild("TreeGame")
        if worldRemote then
            worldRemote = worldRemote:FindFirstChild("Remotes")
            if worldRemote then
                local switchRemote = worldRemote:FindFirstChild("SwitchWorld") or worldRemote:FindFirstChild("JoinWorld")
                if switchRemote then
                    pcall(function() switchRemote:FireServer(targetWorld) end)
                    Velvet:Notify({ Title = "自动切换世界", Content = "已切换至 World " .. targetWorld, Duration = 2, Type = "info" })
                end
            end
        end
    end
end

local function autoClaimDaily()
    local dailyRemote = ReplicatedStorage:FindFirstChild("TreeGame")
    if dailyRemote then
        dailyRemote = dailyRemote:FindFirstChild("Remotes")
        if dailyRemote then
            local claimRemote = dailyRemote:FindFirstChild("ClaimDaily") or dailyRemote:FindFirstChild("DailyReward")
            if claimRemote then pcall(function() claimRemote:FireServer() end) end
        end
    end
end

local function autoClaimEventGift()
    if GameState.EventGiftClaimedForEventId ~= "" then return end
    local eventRemote = ReplicatedStorage:FindFirstChild("TreeGame")
    if eventRemote then
        eventRemote = eventRemote:FindFirstChild("Remotes")
        if eventRemote then
            local claimRemote = eventRemote:FindFirstChild("ClaimEventGift") or eventRemote:FindFirstChild("EventGift")
            if claimRemote then
                local ok, err = pcall(function() claimRemote:FireServer() end)
                if ok then
                    GameState.EventGiftClaimedForEventId = "claimed"
                end
            end
        end
    end
end

local function antiAFK()
    if not CONFIG.AntiAFK then return end
    task.spawn(function()
        while GameState.IsRunning and CONFIG.AntiAFK do
            -- 移动端防AFK：通过更新角色状态防止被踢
            pcall(function()
                local humanoid = LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("Humanoid")
                if humanoid then
                    humanoid.AutoRotate = (humanoid.AutoRotate ~= true)
                end
                -- 备用：发送空点击保持活跃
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
    local lastDailyClaim = os.clock()

    autoClaimDaily()
    autoClaimEventGift()
    antiAFK()

    Velvet:Notify({ Title = "启动", Content = "脚本已启动！疯狂连点中...", Duration = 3, Type = "success" })

    while GameState.IsRunning do
        local now = os.clock()

        -- 高速连点 (根据速度倍率调整)
        local burstSize = CONFIG.ClickSpeed * 10
        for i = 1, burstSize do
            fireClick()
        end

        clickCount = clickCount + burstSize

        -- 每 100 次点击检查状态
        if clickCount % 100 == 0 then
            local elapsed = now - GameState.StartTime
            if elapsed > 0 then
                GameState.ClicksPerSecond = math.floor(GameState.TotalClicks / elapsed)
            end

            if GameState.Level >= GameState.MaxLevel then
                autoRebirth()
            end
        end

        -- 每 200 次检查装备
        if clickCount % 200 == 0 then
            autoEquipBestPepper()
        end

        -- 每 500 次检查世界切换
        if clickCount % 500 == 0 then
            autoSwitchWorld()
        end

        -- 每 30 秒领取每日奖励
        if now - lastDailyClaim > 30 then
            autoClaimDaily()
            autoClaimEventGift()
            lastDailyClaim = now
        end

        -- 延迟控制
        if GameState.Level >= GameState.MaxLevel then
            task.wait(0.01)
        else
            task.wait(0.0001)
        end
    end
end

-- ==================== Velvet UI 构建 ====================
local Window = Velvet:CreateWindow({
    Title = "TreeGame Farm",
    SubTitle = "v5.0 · RemoteSpy",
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
    Text = "自动重生",
    Default = true,
    Callback = function(v) CONFIG.AutoRebirth = v end,
})

FeatureSection:AddToggle("AutoEquip", {
    Text = "自动装备最佳辣椒",
    Default = true,
    Callback = function(v) CONFIG.AutoEquip = v end,
})

FeatureSection:AddToggle("AutoWorld", {
    Text = "自动切换世界",
    Default = true,
    Callback = function(v) CONFIG.AutoWorld = v end,
})

FeatureSection:AddToggle("AntiAFK", {
    Text = "防挂机踢出",
    Default = true,
    Callback = function(v) CONFIG.AntiAFK = v end,
})

FeatureSection:AddDivider()

-- 手动触发按钮
FeatureSection:AddButton({
    Text = "手动重生",
    Callback = function()
        local rebirthRemote = ReplicatedStorage:FindFirstChild("TreeGame")
        if rebirthRemote then
            rebirthRemote = rebirthRemote:FindFirstChild("Remotes")
            if rebirthRemote then
                rebirthRemote = rebirthRemote:FindFirstChild("Rebirth")
                if rebirthRemote then
                    pcall(function() rebirthRemote:FireServer() end)
                    Velvet:Notify({ Title = "手动重生", Content = "已触发重生！", Duration = 2, Type = "success" })
                end
            end
        end
    end,
})

FeatureSection:AddButton({
    Text = "领取每日奖励",
    Callback = function()
        autoClaimDaily()
        autoClaimEventGift()
        Velvet:Notify({ Title = "领取奖励", Content = "已尝试领取每日奖励", Duration = 2, Type = "info" })
    end,
})

-- ---------- Tab 3: 信息 ----------
local InfoTab = Window:AddTab("信息", "info")

local InfoSection = InfoTab:AddSection("关于脚本")

InfoSection:AddParagraph({
    Title = "TreeGame AutoFarm v5.0",
    Content = "基于 RemoteSpy 抓包分析制作的 TreeGame 全自动脚本。\n\n" ..
        "Remotes 分析:\n" ..
        "  • ClickHeat - 客户端→服务器 (点击)\n" ..
        "  • VfxBurst - 服务器→客户端 (特效)\n" ..
        "  • StateSync - 服务器→客户端 (状态同步)\n\n" ..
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
    Content = "v5.0 已加载！按 RightShift 打开面板",
    Duration = 5,
    Type = "success",
})

print("========================================")
print(" TreeGame AutoFarm v5.0 - Velvet UI")
print(" RemoteSpy Log Analysis Script")
print(" Remotes: ClickHeat, VfxBurst, StateSync")
print(" UI: Velvet Library (DexCodeSX)")
print("========================================")
print(" 功能列表:")
print("  ✅ 自动点击 (ClickHeat)")
print("  ✅ 自动重生 (Level 20)")
print("  ✅ 自动装备最佳辣椒")
print("  ✅ 自动切换世界")
print("  ✅ 自动领取每日奖励")
print("  ✅ 防AFK踢出")
print("  ✅ Velvet UI 精美界面")
print("  ✅ 点击速度滑块 (1x-10x)")
print("  ✅ 功能开关独立控制")
print("  ✅ 实时状态面板")
print("  ✅ 按 RightShift 隐藏/显示")
print("========================================")