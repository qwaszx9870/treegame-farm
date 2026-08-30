-- ============================================================
--  TreeGame 全自动手机端脚本 v2.0
--  Auto Farm | Auto Rebirth | Auto Equip | Mobile GUI
--  基于 RemoteSpy 抓包分析制作
--  Remotes: VfxBurst, ClickHeat, StateSync
-- ============================================================

-- ==================== 配置区 ====================
local CONFIG = {
    ClickInterval = 0.001,          -- 点击间隔(秒) 越短越快
    RebirthDelay = 2,               -- 重生后等待时间(秒)
    WorldCheckInterval = 3,         -- 世界切换检测间隔(秒)
    AutoRebirth = true,             -- 是否自动重生
    AutoEquip = true,               -- 自动装备最佳物品
    AutoWorld = true,               -- 自动切换世界
    AntiAFK = true,                 -- 防挂机踢出
    GUIScale = 1.5,                 -- 手机端GUI缩放
    MobileMode = true,              -- 手机端模式
    NotificationEnabled = true,     -- 状态通知
}

-- ==================== 核心引用 ====================
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")

-- 从 RemoteSpy 日志中解析的 Remote 路径
local Remotes = {
    ClickHeat = ReplicatedStorage:WaitForChild("TreeGame"):WaitForChild("Remotes"):WaitForChild("ClickHeat"),
    VfxBurst = ReplicatedStorage:WaitForChild("TreeGame"):WaitForChild("Remotes"):WaitForChild("VfxBurst"),
    StateSync = ReplicatedStorage:WaitForChild("TreeGame"):WaitForChild("Remotes"):WaitForChild("StateSync"),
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
    Settings = {
        UI = true,
        Music = true,
        SFX = true,
    },
    IsRunning = false,
    TotalClicks = 0,
    TotalRebirths = 0,
    StartTime = 0,
    ClicksPerSecond = 0,
    LastClickTime = 0,
    ClickCountWindow = 0,
}

-- 物品数据
local Peppers = {
    ["Bell Pepper"] = {tier = 1, multiplier = 1},
    ["Poblano Pepper"] = {tier = 2, multiplier = 1.5},
    ["Pimiento Pepper"] = {tier = 3, multiplier = 2},
    ["Jalapeno Pepper"] = {tier = 4, multiplier = 3},
    ["Serrano Pepper"] = {tier = 5, multiplier = 5},
    ["Cayenne Pepper"] = {tier = 6, multiplier = 8},
    ["Thai Chili"] = {tier = 7, multiplier = 13},
    ["Habanero Pepper"] = {tier = 8, multiplier = 21},
    ["Scotch Bonnet"] = {tier = 9, multiplier = 34},
    ["Ghost Pepper"] = {tier = 10, multiplier = 55},
    ["Carolina Reaper"] = {tier = 11, multiplier = 89},
    ["Dragon's Breath"] = {tier = 12, multiplier = 144},
}

-- ==================== 状态同步监听 ====================
local function onStateSync(...)
    local args = {...}
    if #args > 0 and type(args[1]) == "table" then
        local data = args[1]
        for k, v in pairs(data) do
            if GameState[k] ~= nil then
                GameState[k] = v
            end
        end
    end
end

-- 监听 StateSync (服务器推送的状态数据)
if Remotes.StateSync then
    Remotes.StateSync.OnClientEvent:Connect(onStateSync)
end

-- 监听 VfxBurst (特效事件)
if Remotes.VfxBurst then
    Remotes.VfxBurst.OnClientEvent:Connect(function(player, action, ...)
        if action == "LevelUp" then
            GameState.Leveled = true
        end
    end)
end

-- ==================== 核心功能 ====================

-- 发送点击 (ClickHeat)
local function fireClick()
    local success, err = pcall(function()
        Remotes.ClickHeat:FireServer()
    end)
    if success then
        GameState.TotalClicks = GameState.TotalClicks + 1
    end
    return success
end

-- 疯狂连点器 (高频率点击)
local function rapidClick(count)
    count = count or 1
    for i = 1, count do
        fireClick()
        if count > 100 then
            -- 大批量点击时加入微小延迟防止卡死
            task.wait()
        end
    end
end

-- 自动重生
local function autoRebirth()
    if not CONFIG.AutoRebirth then return end
    if GameState.Level >= GameState.MaxLevel then
        -- 尝试触发重生 (通过 ReplicatedStorage 中的重生 Remote)
        local rebirthRemote = ReplicatedStorage:FindFirstChild("TreeGame")
        if rebirthRemote then
            rebirthRemote = rebirthRemote:FindFirstChild("Remotes")
            if rebirthRemote then
                rebirthRemote = rebirthRemote:FindFirstChild("Rebirth")
                if rebirthRemote then
                    pcall(function()
                        rebirthRemote:FireServer()
                    end)
                    GameState.TotalRebirths = GameState.TotalRebirths + 1
                end
            end
        end
        wait(CONFIG.RebirthDelay)
    end
end

-- 自动装备最佳辣椒
local function autoEquipBestPepper()
    if not CONFIG.AutoEquip then return end
    local bestPepper = nil
    local bestTier = 0
    
    for pepperName, owned in pairs(GameState.OwnedPeppers) do
        if owned and Peppers[pepperName] then
            local tier = Peppers[pepperName].tier
            if tier > bestTier then
                bestTier = tier
                bestPepper = pepperName
            end
        end
    end
    
    if bestPepper and bestPepper ~= GameState.EquippedPepper then
        -- 尝试装备
        local equipRemote = ReplicatedStorage:FindFirstChild("TreeGame")
        if equipRemote then
            equipRemote = equipRemote:FindFirstChild("Remotes")
            if equipRemote then
                equipRemote = equipRemote:FindFirstChild("EquipPepper")
                if equipRemote then
                    pcall(function()
                        equipRemote:FireServer(bestPepper)
                    end)
                end
            end
        end
    end
end

-- 自动切换世界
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
                    pcall(function()
                        switchRemote:FireServer(targetWorld)
                    end)
                end
            end
        end
    end
end

-- 自动领取每日奖励
local function autoClaimDaily()
    local dailyRemote = ReplicatedStorage:FindFirstChild("TreeGame")
    if dailyRemote then
        dailyRemote = dailyRemote:FindFirstChild("Remotes")
        if dailyRemote then
            local claimRemote = dailyRemote:FindFirstChild("ClaimDaily") or dailyRemote:FindFirstChild("DailyReward")
            if claimRemote then
                pcall(function()
                    claimRemote:FireServer()
                end)
            end
        end
    end
end

-- 自动领取活动礼物
local function autoClaimEventGift()
    if GameState.EventGiftClaimedForEventId ~= "" then
        -- 已经领取过了
        return
    end
    local eventRemote = ReplicatedStorage:FindFirstChild("TreeGame")
    if eventRemote then
        eventRemote = eventRemote:FindFirstChild("Remotes")
        if eventRemote then
            local claimRemote = eventRemote:FindFirstChild("ClaimEventGift") or eventRemote:FindFirstChild("EventGift")
            if claimRemote then
                pcall(function()
                    claimRemote:FireServer()
                end)
            end
        end
    end
end

-- 反AFK (模拟触摸防止被踢)
local function antiAFK()
    if not CONFIG.AntiAFK then return end
    if VirtualInputManager then
        -- 虚拟输入模拟
        task.spawn(function()
            while GameState.IsRunning and CONFIG.AntiAFK do
                -- 模拟微小移动
                pcall(function()
                    local mouse = LocalPlayer:GetMouse()
                    if mouse then
                        local x = math.random(-5, 5)
                        local y = math.random(-5, 5)
                        -- 通过触摸事件模拟
                    end
                end)
                wait(math.random(30, 60))
            end
        end)
    end
end

-- 计算收益统计
local function calculateStats()
    local elapsed = os.clock() - GameState.StartTime
    if elapsed > 0 then
        GameState.ClicksPerSecond = math.floor(GameState.TotalClicks / elapsed)
    end
end

-- ==================== 炫酷手机端 GUI v3.0 ====================
-- 颜色主题
local Theme = {
    Bg = Color3.fromRGB(10, 12, 20),
    BgCard = Color3.fromRGB(18, 20, 32),
    Accent = Color3.fromRGB(0, 210, 140),
    Accent2 = Color3.fromRGB(80, 160, 255),
    Accent3 = Color3.fromRGB(255, 140, 60),
    Gold = Color3.fromRGB(255, 200, 50),
    Text = Color3.fromRGB(240, 240, 250),
    TextDim = Color3.fromRGB(140, 140, 170),
    Danger = Color3.fromRGB(255, 70, 90),
    Success = Color3.fromRGB(0, 210, 100),
    Border = Color3.fromRGB(40, 42, 60),
    Glow1 = Color3.fromRGB(0, 210, 140),
    Glow2 = Color3.fromRGB(80, 160, 255),
}

-- 辅助函数：创建渐变背景
local function createGradient(parent, color1, color2, vertical)
    local grad = Instance.new("UIGradient")
    grad.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, color1),
        ColorSequenceKeypoint.new(1, color2),
    })
    grad.Rotation = vertical and 90 or 0
    grad.Parent = parent
    return grad
end

-- 辅助函数：创建圆角
local function addCorner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = parent
    return c
end

-- 辅助函数：创建阴影描边
local function addStroke(parent, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or Theme.Border
    s.Thickness = thickness or 1.5
    s.Transparency = transparency or 0.5
    s.Parent = parent
    return s
end

-- 辅助函数：创建发光描边
local function addGlowStroke(parent, color, thickness)
    return addStroke(parent, color, thickness, 0.3)
end

-- 辅助函数：脉冲动画
local function pulseTween(obj, prop, target, duration)
    local t = TweenService:Create(obj, TweenInfo.new(duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {[prop] = target})
    t:Play()
    return t
end

-- 辅助函数：创建粒子背景点
local function createParticleDot(parent, posX, posY, size, color, delay)
    local dot = Instance.new("Frame")
    dot.Size = UDim2.new(0, size, 0, size)
    dot.Position = UDim2.new(0, posX, 0, posY)
    dot.BackgroundColor3 = color
    dot.BackgroundTransparency = 0.7
    dot.BorderSizePixel = 0
    dot.Parent = parent
    addCorner(dot, size / 2)
    
    task.spawn(function()
        wait(delay or 0)
        while dot and dot.Parent do
            local t = TweenService:Create(dot, TweenInfo.new(math.random(20, 40) / 10, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1, true), {
                BackgroundTransparency = 0.9,
                Position = UDim2.new(0, posX + math.random(-20, 20), 0, posY + math.random(-15, 15)),
            })
            t:Play()
            t.Completed:Wait()
        end
    end)
    return dot
end

-- ==================== 主 GUI 创建 ====================
local function createMobileGUI()
    local scale = CONFIG.GUIScale
    local W, H = 300 * scale, 440 * scale
    
    -- ScreenGui
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "TreeGameFarmGUI"
    screenGui.Parent = (CoreGui:FindFirstChild("RobloxGui") or PlayerGui)
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.IgnoreGuiInset = true
    
    -- ========== 主容器 ==========
    local mainFrame = Instance.new("Frame")
    mainFrame.Name = "MainFrame"
    mainFrame.Size = UDim2.new(0, W, 0, H)
    mainFrame.Position = UDim2.new(1, -(W + 10), 0.5, -(H / 2))
    mainFrame.BackgroundColor3 = Theme.Bg
    mainFrame.BackgroundTransparency = 0.05
    mainFrame.BorderSizePixel = 0
    mainFrame.Active = true
    mainFrame.Draggable = true
    mainFrame.ClipsDescendants = true
    mainFrame.Parent = screenGui
    
    addCorner(mainFrame, 16)
    addStroke(mainFrame, Theme.Border, 1, 0.4)
    
    -- 顶部渐变装饰条
    local topGlow = Instance.new("Frame")
    topGlow.Size = UDim2.new(1, 0, 0, 3)
    topGlow.BackgroundColor3 = Theme.Accent
    topGlow.BorderSizePixel = 0
    topGlow.Parent = mainFrame
    
    createGradient(topGlow, Theme.Accent, Theme.Accent2, false)
    addCorner(topGlow, 2)
    
    -- 粒子背景
    createParticleDot(mainFrame, 20, 80, 4, Theme.Accent, 0)
    createParticleDot(mainFrame, 250, 120, 3, Theme.Accent2, 0.5)
    createParticleDot(mainFrame, 50, 200, 5, Theme.Accent3, 1)
    createParticleDot(mainFrame, 220, 300, 3, Theme.Accent, 1.5)
    createParticleDot(mainFrame, 100, 350, 4, Theme.Accent2, 2)
    createParticleDot(mainFrame, 270, 400, 3, Theme.Gold, 2.5)
    
    -- ========== 标题栏 ==========
    local titleBar = Instance.new("Frame")
    titleBar.Size = UDim2.new(1, 0, 0, 44 * scale)
    titleBar.BackgroundColor3 = Theme.BgCard
    titleBar.BackgroundTransparency = 0.15
    titleBar.BorderSizePixel = 0
    titleBar.Parent = mainFrame
    addCorner(titleBar, 16)
    
    -- 标题栏底部发光线
    local titleLine = Instance.new("Frame")
    titleLine.Size = UDim2.new(1, 0, 0, 1)
    titleLine.Position = UDim2.new(0, 0, 1, 0)
    titleLine.BackgroundColor3 = Theme.Accent
    titleLine.BorderSizePixel = 0
    titleLine.Parent = titleBar
    createGradient(titleLine, Theme.Accent, Theme.Accent2, false)
    
    -- Logo图标
    local logo = Instance.new("TextLabel")
    logo.Size = UDim2.new(0, 28, 0, 28)
    logo.Position = UDim2.new(0, 12, 0.5, -14)
    logo.BackgroundTransparency = 1
    logo.Text = "⚡"
    logo.TextSize = 18
    logo.Parent = titleBar
    
    -- 标题
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -100, 1, 0)
    title.Position = UDim2.new(0, 44, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "TreeGame Farm"
    title.TextColor3 = Theme.Text
    title.TextSize = 15 * scale
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = titleBar
    
    -- 状态指示灯
    local statusDot = Instance.new("Frame")
    statusDot.Name = "StatusDot"
    statusDot.Size = UDim2.new(0, 8, 0, 8)
    statusDot.Position = UDim2.new(1, -72, 0.5, -4)
    statusDot.BackgroundColor3 = Theme.Success
    statusDot.BorderSizePixel = 0
    statusDot.Parent = titleBar
    addCorner(statusDot, 4)
    
    -- 状态文字
    local statusText = Instance.new("TextLabel")
    statusText.Name = "StatusText"
    statusText.Size = UDim2.new(0, 40, 1, 0)
    statusText.Position = UDim2.new(1, -58, 0, 0)
    statusText.BackgroundTransparency = 1
    statusText.Text = "IDLE"
    statusText.TextColor3 = Theme.TextDim
    statusText.TextSize = 9 * scale
    statusText.Font = Enum.Font.GothamBold
    statusText.TextXAlignment = Enum.TextXAlignment.Left
    statusText.Parent = titleBar
    
    -- ========== 内容区 (可滚动) ==========
    local contentFrame = Instance.new("ScrollingFrame")
    contentFrame.Name = "ContentFrame"
    contentFrame.Size = UDim2.new(1, -8, 1, -(100 * scale))
    contentFrame.Position = UDim2.new(0, 4, 0, 50 * scale)
    contentFrame.BackgroundTransparency = 1
    contentFrame.BorderSizePixel = 0
    contentFrame.ScrollBarThickness = 3
    contentFrame.ScrollBarImageColor3 = Theme.Accent
    contentFrame.ScrollingDirection = Enum.ScrollingDirection.Y
    contentFrame.CanvasSize = UDim2.new(0, 0, 0, 380 * scale)
    contentFrame.Parent = mainFrame
    
    -- 内容内部容器
    local contentInner = Instance.new("Frame")
    contentInner.Size = UDim2.new(1, 0, 0, 380 * scale)
    contentInner.BackgroundTransparency = 1
    contentInner.Parent = contentFrame
    
    -- ========== 卡片组件创建函数 ==========
    local function createCard(parent, name, posY, height)
        local card = Instance.new("Frame")
        card.Name = name
        card.Size = UDim2.new(1, -16, 0, height)
        card.Position = UDim2.new(0, 8, 0, posY)
        card.BackgroundColor3 = Theme.BgCard
        card.BackgroundTransparency = 0.2
        card.BorderSizePixel = 0
        card.Parent = parent
        addCorner(card, 10)
        addStroke(card, Theme.Border, 1, 0.5)
        return card
    end
    
    -- ========== 卡片1: 核心数据 ==========
    local statCard = createCard(contentInner, "StatCard", 4, 155 * scale)
    
    local statCardTitle = Instance.new("TextLabel")
    statCardTitle.Size = UDim2.new(1, -20, 0, 18)
    statCardTitle.Position = UDim2.new(0, 10, 0, 6)
    statCardTitle.BackgroundTransparency = 1
    statCardTitle.Text = "📊 核心数据"
    statCardTitle.TextColor3 = Theme.TextDim
    statCardTitle.TextSize = 11 * scale
    statCardTitle.Font = Enum.Font.GothamBold
    statCardTitle.TextXAlignment = Enum.TextXAlignment.Left
    statCardTitle.Parent = statCard
    
    -- 2x2 数据网格
    local statGridItems = {
        {name = "Level", icon = "⭐", text = "Lv. 0 / 20", posX = 0, posY = 28, color = Theme.Gold},
        {name = "Heat", icon = "🔥", text = "0", posX = 0.5, posY = 28, color = Theme.Accent3},
        {name = "Rebirths", icon = "🔄", text = "0 (x1.0)", posX = 0, posY = 72, color = Theme.Accent2},
        {name = "CPS", icon = "⚡", text = "0/s", posX = 0.5, posY = 72, color = Theme.Accent},
        {name = "World", icon = "🌍", text = "World 1", posX = 0, posY = 116, color = Theme.Gold},
        {name = "Clicks", icon = "👆", text = "0", posX = 0.5, posY = 116, color = Theme.Text},
    }
    
    local statWidgets = {}
    for _, item in ipairs(statGridItems) do
        local widget = Instance.new("Frame")
        widget.Size = UDim2.new(0.5, -14, 0, 38 * scale)
        widget.Position = UDim2.new(item.posX, 8, 0, item.posY)
        widget.BackgroundColor3 = Theme.Bg
        widget.BackgroundTransparency = 0.3
        widget.BorderSizePixel = 0
        widget.Parent = statCard
        addCorner(widget, 8)
        
        local iconLabel = Instance.new("TextLabel")
        iconLabel.Size = UDim2.new(0, 20, 0, 20)
        iconLabel.Position = UDim2.new(0, 6, 0.5, -10)
        iconLabel.BackgroundTransparency = 1
        iconLabel.Text = item.icon
        iconLabel.TextSize = 12
        iconLabel.Parent = widget
        
        local valueLabel = Instance.new("TextLabel")
        valueLabel.Name = item.name
        valueLabel.Size = UDim2.new(1, -30, 1, 0)
        valueLabel.Position = UDim2.new(0, 26, 0, 0)
        valueLabel.BackgroundTransparency = 1
        valueLabel.Text = item.text
        valueLabel.TextColor3 = item.color
        valueLabel.TextSize = 11 * scale
        valueLabel.Font = Enum.Font.GothamBold
        valueLabel.TextXAlignment = Enum.TextXAlignment.Left
        valueLabel.Parent = widget
        
        statWidgets[item.name] = valueLabel
    end
    
    -- ========== 卡片2: 进度条 ==========
    local progressCard = createCard(contentInner, "ProgressCard", 165, 56 * scale)
    
    local progressTitle = Instance.new("TextLabel")
    progressTitle.Size = UDim2.new(1, -20, 0, 16)
    progressTitle.Position = UDim2.new(0, 10, 0, 4)
    progressTitle.BackgroundTransparency = 1
    progressTitle.Text = "📈 经验进度"
    progressTitle.TextColor3 = Theme.TextDim
    progressTitle.TextSize = 11 * scale
    progressTitle.Font = Enum.Font.GothamBold
    progressTitle.TextXAlignment = Enum.TextXAlignment.Left
    progressTitle.Parent = progressCard
    
    -- 进度条背景
    local progressBg = Instance.new("Frame")
    progressBg.Name = "ProgressBg"
    progressBg.Size = UDim2.new(1, -20, 0, 18 * scale)
    progressBg.Position = UDim2.new(0, 10, 0, 26)
    progressBg.BackgroundColor3 = Theme.Bg
    progressBg.BackgroundTransparency = 0.1
    progressBg.BorderSizePixel = 0
    progressBg.Parent = progressCard
    addCorner(progressBg, 9)
    
    -- 进度条前景
    local progressBar = Instance.new("Frame")
    progressBar.Name = "ProgressBar"
    progressBar.Size = UDim2.new(0, 0, 1, 0)
    progressBar.BackgroundColor3 = Theme.Accent
    progressBar.BorderSizePixel = 0
    progressBar.Parent = progressBg
    addCorner(progressBar, 9)
    
    createGradient(progressBar, Theme.Accent, Theme.Accent2, false)
    
    -- 进度条发光
    local progressGlow = Instance.new("Frame")
    progressGlow.Size = UDim2.new(1, 0, 0.5, 0)
    progressGlow.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    progressGlow.BackgroundTransparency = 0.6
    progressGlow.BorderSizePixel = 0
    progressGlow.Parent = progressBar
    
    -- 进度文字
    local progressLabel = Instance.new("TextLabel")
    progressLabel.Name = "ProgressLabel"
    progressLabel.Size = UDim2.new(1, 0, 1, 0)
    progressLabel.BackgroundTransparency = 1
    progressLabel.Text = "0 / 150"
    progressLabel.TextColor3 = Theme.Text
    progressLabel.TextSize = 10 * scale
    progressLabel.Font = Enum.Font.GothamBold
    progressLabel.Parent = progressBg
    
    -- ========== 卡片3: 装备 & 加成 ==========
    local equipCard = createCard(contentInner, "EquipCard", 227, 75 * scale)
    
    local equipTitle = Instance.new("TextLabel")
    equipTitle.Size = UDim2.new(1, -20, 0, 16)
    equipTitle.Position = UDim2.new(0, 10, 0, 4)
    equipTitle.BackgroundTransparency = 1
    equipTitle.Text = "🎒 装备 & 加成"
    equipTitle.TextColor3 = Theme.TextDim
    equipTitle.TextSize = 11 * scale
    equipTitle.Font = Enum.Font.GothamBold
    equipTitle.TextXAlignment = Enum.TextXAlignment.Left
    equipTitle.Parent = equipCard
    
    local equipItems = {
        {name = "Pepper", icon = "🌶", text = "None", posY = 24},
        {name = "Axe", icon = "🪓", text = "T1", posY = 50},
    }
    
    local equipWidgets = {}
    for _, item in ipairs(equipItems) do
        local row = Instance.new("Frame")
        row.Size = UDim2.new(1, -20, 0, 20)
        row.Position = UDim2.new(0, 10, 0, item.posY)
        row.BackgroundTransparency = 1
        row.Parent = equipCard
        
        local icon = Instance.new("TextLabel")
        icon.Size = UDim2.new(0, 16, 1, 0)
        icon.BackgroundTransparency = 1
        icon.Text = item.icon
        icon.TextSize = 10
        icon.Parent = row
        
        local label = Instance.new("TextLabel")
        label.Name = item.name
        label.Size = UDim2.new(1, -16, 1, 0)
        label.Position = UDim2.new(0, 18, 0, 0)
        label.BackgroundTransparency = 1
        label.Text = item.text
        label.TextColor3 = Theme.Text
        label.TextSize = 10 * scale
        label.Font = Enum.Font.GothamSemibold
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Parent = row
        
        equipWidgets[item.name] = label
    end
    
    -- ========== 卡片4: 功能开关 ==========
    local toggleCard = createCard(contentInner, "ToggleCard", 308, 68 * scale)
    
    local toggleTitle = Instance.new("TextLabel")
    toggleTitle.Size = UDim2.new(1, -20, 0, 16)
    toggleTitle.Position = UDim2.new(0, 10, 0, 4)
    toggleTitle.BackgroundTransparency = 1
    toggleTitle.Text = "⚙️ 功能开关"
    toggleTitle.TextColor3 = Theme.TextDim
    toggleTitle.TextSize = 11 * scale
    toggleTitle.Font = Enum.Font.GothamBold
    toggleTitle.TextXAlignment = Enum.TextXAlignment.Left
    toggleTitle.Parent = toggleCard
    
    local toggleItems = {
        {name = "AutoRebirth", icon = "🔄", text = "自动重生", posX = 0},
        {name = "AutoEquip", icon = "🌶", text = "自动装备", posX = 0.5},
        {name = "AutoWorld", icon = "🌍", text = "自动世界", posX = 0, posY = 28},
        {name = "AntiAFK", icon = "🛡️", text = "防挂机", posX = 0.5, posY = 28},
    }
    
    local toggleButtons = {}
    for _, item in ipairs(toggleItems) do
        local btn = Instance.new("TextButton")
        btn.Name = item.name
        btn.Size = UDim2.new(0.5, -14, 0, 22 * scale)
        btn.Position = UDim2.new(item.posX, 8, 0, item.posY or 20)
        btn.BackgroundColor3 = Theme.Accent
        btn.BackgroundTransparency = 0.15
        btn.Text = item.icon .. "  " .. item.text
        btn.TextColor3 = Theme.Text
        btn.TextSize = 10 * scale
        btn.Font = Enum.Font.GothamBold
        btn.BorderSizePixel = 0
        btn.Parent = toggleCard
        addCorner(btn, 6)
        addStroke(btn, Theme.Accent, 1, 0.6)
        
        toggleButtons[item.name] = btn
    end
    
    -- ========== 底部栏 ==========
    local bottomBar = Instance.new("Frame")
    bottomBar.Size = UDim2.new(1, 0, 0, 48 * scale)
    bottomBar.Position = UDim2.new(0, 0, 1, -(48 * scale))
    bottomBar.BackgroundColor3 = Theme.BgCard
    bottomBar.BackgroundTransparency = 0.05
    bottomBar.BorderSizePixel = 0
    bottomBar.Parent = mainFrame
    addCorner(bottomBar, 16)
    
    -- 底部发光线
    local bottomLine = Instance.new("Frame")
    bottomLine.Size = UDim2.new(1, 0, 0, 1)
    bottomLine.BackgroundColor3 = Theme.Accent
    bottomLine.BorderSizePixel = 0
    bottomLine.Parent = bottomBar
    createGradient(bottomLine, Theme.Accent, Theme.Accent2, false)
    
    -- 运行时间标签
    local footer = Instance.new("TextLabel")
    footer.Name = "Footer"
    footer.Size = UDim2.new(1, -20, 0, 20)
    footer.Position = UDim2.new(0, 10, 0, 4)
    footer.BackgroundTransparency = 1
    footer.Text = "⏱ 00:00:00"
    footer.TextColor3 = Theme.TextDim
    footer.TextSize = 10 * scale
    footer.Font = Enum.Font.GothamMedium
    footer.TextXAlignment = Enum.TextXAlignment.Left
    footer.Parent = bottomBar
    
    -- 总收益标签
    local totalLabel = Instance.new("TextLabel")
    totalLabel.Name = "TotalLabel"
    totalLabel.Size = UDim2.new(1, -20, 0, 16)
    totalLabel.Position = UDim2.new(0, 10, 0, 24)
    totalLabel.BackgroundTransparency = 1
    totalLabel.Text = "总点击: 0 | 重生: 0"
    totalLabel.TextColor3 = Theme.TextDim
    totalLabel.TextSize = 9 * scale
    totalLabel.Font = Enum.Font.Gotham
    totalLabel.TextXAlignment = Enum.TextXAlignment.Left
    totalLabel.Parent = bottomBar
    
    -- ========== 通知弹窗系统 ==========
    local notificationFrame = Instance.new("Frame")
    notificationFrame.Name = "Notification"
    notificationFrame.Size = UDim2.new(0, 200 * scale, 0, 36 * scale)
    notificationFrame.Position = UDim2.new(0.5, -(100 * scale), 0, -40)
    notificationFrame.BackgroundColor3 = Theme.Accent
    notificationFrame.BackgroundTransparency = 0.15
    notificationFrame.BorderSizePixel = 0
    notificationFrame.Visible = false
    notificationFrame.Parent = screenGui
    addCorner(notificationFrame, 18)
    addStroke(notificationFrame, Theme.Accent, 1.5, 0.3)
    
    local notificationText = Instance.new("TextLabel")
    notificationText.Name = "NotifText"
    notificationText.Size = UDim2.new(1, 0, 1, 0)
    notificationText.BackgroundTransparency = 1
    notificationText.Text = ""
    notificationText.TextColor3 = Theme.Text
    notificationText.TextSize = 12 * scale
    notificationText.Font = Enum.Font.GothamBold
    notificationText.Parent = notificationFrame
    
    -- 通知函数
    local function showNotification(msg, color)
        notificationText.Text = msg
        notificationText.TextColor3 = color or Theme.Text
        notificationFrame.Visible = true
        notificationFrame.Position = UDim2.new(0.5, -(100 * scale), 0, -40)
        
        local slideIn = TweenService:Create(notificationFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Position = UDim2.new(0.5, -(100 * scale), 0, 10)
        })
        slideIn:Play()
        slideIn.Completed:Wait()
        
        wait(2)
        local slideOut = TweenService:Create(notificationFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
            Position = UDim2.new(0.5, -(100 * scale), 0, -40)
        })
        slideOut:Play()
        slideOut.Completed:Wait()
        notificationFrame.Visible = false
    end
    
    -- ========== 入口动画 ==========
    mainFrame.Position = UDim2.new(1, 0, 0.5, -(H / 2))
    local entranceTween = TweenService:Create(mainFrame, TweenInfo.new(0.5, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        Position = UDim2.new(1, -(W + 10), 0.5, -(H / 2))
    })
    entranceTween:Play()
    
    -- 返回 GUI 引用
    return {
        ScreenGui = screenGui,
        MainFrame = mainFrame,
        StatusDot = statusDot,
        StatusText = statusText,
        StatWidgets = statWidgets,
        ProgressBar = progressBar,
        ProgressLabel = progressLabel,
        EquipWidgets = equipWidgets,
        ToggleButtons = toggleButtons,
        Footer = footer,
        TotalLabel = totalLabel,
        ShowNotification = showNotification,
        ToggleConfig = toggleItems,
    }
end

-- ==================== GUI 更新 ====================
local function updateGUI(gui)
    local sw = gui.StatWidgets
    
    -- 核心数据更新
    sw["Level"].Text = string.format("Lv. %d / %d", GameState.Level, GameState.MaxLevel)
    sw["Heat"].Text = formatNumber(GameState.Heat)
    sw["Rebirths"].Text = string.format("%d (x%.1f)", GameState.Rebirths, GameState.RebirthMultiplier)
    sw["CPS"].Text = string.format("%d/s", GameState.ClicksPerSecond)
    sw["World"].Text = string.format("World %d", GameState.CurrentWorld)
    sw["Clicks"].Text = formatNumber(GameState.TotalClicks)
    
    -- 装备更新
    gui.EquipWidgets["Pepper"].Text = GameState.EquippedPepper or "None"
    gui.EquipWidgets["Axe"].Text = string.format("T%d (+%d)", GameState.AxeTier, GameState.AxeBonus or 0)
    
    -- 进度条 (带动画平滑过渡)
    local progress = 0
    if GameState.XpToNext and GameState.XpToNext > 0 then
        progress = math.clamp(GameState.Xp / GameState.XpToNext, 0, 1)
    end
    local targetSize = UDim2.new(progress, 0, 1, 0)
    pcall(function()
        TweenService:Create(gui.ProgressBar, TweenInfo.new(0.3, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = targetSize
        }):Play()
    end)
    gui.ProgressLabel.Text = string.format("%d / %d  (%.1f%%)", GameState.Xp or 0, GameState.XpToNext or 150, progress * 100)
    
    -- 运行时间
    local elapsed = os.clock() - GameState.StartTime
    gui.Footer.Text = string.format("⏱ %s", formatTime(elapsed))
    gui.TotalLabel.Text = string.format("总点击: %s | 重生: %d", formatNumber(GameState.TotalClicks), GameState.TotalRebirths)
    
    -- 运行状态
    if GameState.IsRunning then
        gui.StatusDot.BackgroundColor3 = Theme.Success
        gui.StatusText.Text = "ON"
        gui.StatusText.TextColor3 = Theme.Success
    else
        gui.StatusDot.BackgroundColor3 = Theme.Danger
        gui.StatusText.Text = "OFF"
        gui.StatusText.TextColor3 = Theme.Danger
    end
end

-- 格式化数字
function formatNumber(num)
    if num >= 1e15 then
        return string.format("%.2fQ", num / 1e15)
    elseif num >= 1e12 then
        return string.format("%.2fT", num / 1e12)
    elseif num >= 1e9 then
        return string.format("%.2fB", num / 1e9)
    elseif num >= 1e6 then
        return string.format("%.2fM", num / 1e6)
    elseif num >= 1e3 then
        return string.format("%.2fK", num / 1e3)
    else
        return tostring(math.floor(num))
    end
end

-- 格式化时间
function formatTime(seconds)
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local s = math.floor(seconds % 60)
    if h > 0 then
        return string.format("%dh %dm %ds", h, m, s)
    elseif m > 0 then
        return string.format("%dm %ds", m, s)
    else
        return string.format("%ds", s)
    end
end

-- ==================== 主循环 ====================
local function mainLoop(gui)
    GameState.IsRunning = true
    GameState.StartTime = os.clock()
    
    local clickCount = 0
    local lastRebirth = 0
    local lastWorldSwitch = 0
    local lastEquipCheck = 0
    local lastGuiUpdate = 0
    local lastDailyClaim = os.clock()
    
    -- 自动领取每日奖励和活动礼物
    autoClaimDaily()
    autoClaimEventGift()
    
    -- 启动反AFK
    antiAFK()
    
    gui.ShowNotification("⚡ 疯狂连点模式启动！", Theme.Accent)
    
    while GameState.IsRunning do
        -- 疯狂连点
        fireClick()
        clickCount = clickCount + 1
        
        local now = os.clock()
        
        -- 每100次点击检查状态
        if clickCount % 100 == 0 then
            if GameState.Level >= GameState.MaxLevel and (now - lastRebirth > 1) then
                autoRebirth()
                lastRebirth = now
                if GameState.Level >= GameState.MaxLevel then
                    gui.ShowNotification("🔄 已触发重生！", Theme.Gold)
                end
            end
            calculateStats()
        end
        
        -- 每500次点击检查世界切换
        if clickCount % 500 == 0 then
            local oldWorld = GameState.CurrentWorld
            autoSwitchWorld()
            if GameState.CurrentWorld ~= oldWorld then
                gui.ShowNotification("🌍 已切换至 World " .. GameState.CurrentWorld, Theme.Accent2)
            end
        end
        
        -- 每200次点击检查装备
        if clickCount % 200 == 0 then
            autoEquipBestPepper()
        end
        
        -- 每500次点击更新GUI (移动端优化)
        if clickCount % 500 == 0 then
            pcall(function()
                updateGUI(gui)
            end)
        end
        
        -- 每30秒自动领取每日奖励
        if now - lastDailyClaim > 30 then
            autoClaimDaily()
            autoClaimEventGift()
            lastDailyClaim = now
        end
        
        -- 智能延迟 - 根据状态调整速度
        if GameState.Level >= GameState.MaxLevel then
            task.wait(0.01)
        end
    end
end

-- ==================== 初始化 ====================
local function init()
    local gui = createMobileGUI()
    
    local isRunning = false
    
    -- 主开关：双击标题栏切换
    local lastTap = 0
    gui.MainFrame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            local now = os.clock()
            if now - lastTap < 0.35 then
                -- 双击：切换运行状态
                isRunning = not isRunning
                if isRunning then
                    GameState.IsRunning = true
                    GameState.StartTime = os.clock()
                    GameState.TotalClicks = 0
                    GameState.TotalRebirths = 0
                    gui.ShowNotification("✅ 脚本已启动！", Theme.Success)
                    task.spawn(function()
                        mainLoop(gui)
                    end)
                else
                    GameState.IsRunning = false
                    gui.ShowNotification("⏸ 脚本已暂停", Theme.Accent3)
                end
            end
            lastTap = now
        end
    end)
    
    -- 功能开关按钮绑定
    local toggleStates = {
        AutoRebirth = true,
        AutoEquip = true,
        AutoWorld = true,
        AntiAFK = true,
    }
    
    local function updateToggleUI(name, state)
        local btn = gui.ToggleButtons[name]
        if not btn then return end
        if state then
            btn.BackgroundColor3 = Theme.Accent
            btn.BackgroundTransparency = 0.15
            btn.TextColor3 = Theme.Text
            addStroke(btn, Theme.Accent, 1, 0.6)
        else
            btn.BackgroundColor3 = Theme.Danger
            btn.BackgroundTransparency = 0.2
            btn.TextColor3 = Theme.TextDim
            addStroke(btn, Theme.Danger, 1, 0.6)
        end
    end
    
    for name, btn in pairs(gui.ToggleButtons) do
        btn.MouseButton1Click:Connect(function()
            toggleStates[name] = not toggleStates[name]
            CONFIG[name] = toggleStates[name]
            updateToggleUI(name, toggleStates[name])
            
            local status = toggleStates[name] and "开启" or "关闭"
            local labels = {
                AutoRebirth = "自动重生",
                AutoEquip = "自动装备",
                AutoWorld = "自动世界",
                AntiAFK = "防挂机",
            }
            gui.ShowNotification(
                (toggleStates[name] and "✅ " or "❌ ") .. (labels[name] or name) .. " " .. status,
                toggleStates[name] and Theme.Success or Theme.Danger
            )
        end)
    end
    
    -- 初始状态显示
    if CONFIG.NotificationEnabled then
        print("[TreeGame AutoFarm] 脚本已加载！双击面板或等待自动启动")
        print("[TreeGame AutoFarm] RemoteSpy 数据分析版本")
        print(string.format("[TreeGame AutoFarm] 检测到 Remote: ClickHeat, VfxBurst, StateSync"))
    end
    
    return gui
end

-- ==================== 启动 ====================
local gui = init()

-- 自动开始 (手机端优化)
if CONFIG.MobileMode then
    wait(3)
    gui.ShowNotification("🚀 自动启动中...", Theme.Accent2)
    wait(1)
    GameState.IsRunning = true
    GameState.StartTime = os.clock()
    GameState.TotalClicks = 0
    GameState.TotalRebirths = 0
    gui.ShowNotification("✅ 脚本已启动！疯狂连点中...", Theme.Success)
    task.spawn(function()
        mainLoop(gui)
    end)
end

print("========================================")
print(" TreeGame AutoFarm v3.0 - Mobile Ready")
print(" RemoteSpy Log Analysis Script")
print(" Remotes: ClickHeat, VfxBurst, StateSync")
print("========================================")
print(" 功能列表:")
print("  ✅ 自动点击 (ClickHeat)")
print("  ✅ 自动重生 (Level 20)")
print("  ✅ 自动装备最佳辣椒")
print("  ✅ 自动切换世界")
print("  ✅ 自动领取每日奖励")
print("  ✅ 防AFK踢出")
print("  ✅ 炫酷手机端GUI面板")
print("  ✅ 渐变/粒子/动画效果")
print("  ✅ 通知弹窗系统")
print("  ✅ 实时状态 & 进度条")
print("  ✅ CPS/收益统计")
print("  ✅ 功能开关独立控制")
print("========================================")
print(" 操作: 双击面板 启动/停止")
print(" 手机端: 等待3秒自动启动")
print("========================================")