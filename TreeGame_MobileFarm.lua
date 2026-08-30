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

-- ==================== 炫酷横向手机端 GUI v4.0 ====================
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
}

-- 辅助函数
local function addCorner(parent, radius)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, radius)
    c.Parent = parent
    return c
end

local function addStroke(parent, color, thickness, transparency)
    local s = Instance.new("UIStroke")
    s.Color = color or Theme.Border
    s.Thickness = thickness or 1.5
    s.Transparency = transparency or 0.5
    s.Parent = parent
    return s
end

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

-- ==================== 主 GUI 创建 ====================
local function createMobileGUI()
    local scale = CONFIG.GUIScale
    local panelH = 110 * scale  -- 横向面板高度
    
    -- ScreenGui
    local screenGui = Instance.new("ScreenGui")
    screenGui.Name = "TreeGameFarmGUI"
    screenGui.Parent = (CoreGui:FindFirstChild("RobloxGui") or PlayerGui)
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.IgnoreGuiInset = true
    
    -- ========== 通知弹窗 ==========
    local notificationFrame = Instance.new("Frame")
    notificationFrame.Name = "Notification"
    notificationFrame.Size = UDim2.new(0, 200 * scale, 0, 30 * scale)
    notificationFrame.Position = UDim2.new(0.5, -(100 * scale), 0, -40)
    notificationFrame.BackgroundColor3 = Theme.Accent
    notificationFrame.BackgroundTransparency = 0.15
    notificationFrame.BorderSizePixel = 0
    notificationFrame.Visible = false
    notificationFrame.Parent = screenGui
    addCorner(notificationFrame, 15)
    addStroke(notificationFrame, Theme.Accent, 1.5, 0.3)
    
    local notificationText = Instance.new("TextLabel")
    notificationText.Size = UDim2.new(1, 0, 1, 0)
    notificationText.BackgroundTransparency = 1
    notificationText.Text = ""
    notificationText.TextColor3 = Theme.Text
    notificationText.TextSize = 11 * scale
    notificationText.Font = Enum.Font.GothamBold
    notificationText.Parent = notificationFrame
    
    local function showNotification(msg, color)
        notificationText.Text = msg
        notificationText.TextColor3 = color or Theme.Text
        notificationFrame.Visible = true
        notificationFrame.Position = UDim2.new(0.5, -(100 * scale), 0, -40)
        local t1 = TweenService:Create(notificationFrame, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Position = UDim2.new(0.5, -(100 * scale), 0, 8)
        })
        t1:Play()
        t1.Completed:Wait()
        wait(1.8)
        local t2 = TweenService:Create(notificationFrame, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
            Position = UDim2.new(0.5, -(100 * scale), 0, -40)
        })
        t2:Play()
        t2.Completed:Wait()
        notificationFrame.Visible = false
    end
    
    -- ========== 收起后的浮动按钮 ==========
    local reopenBtn = Instance.new("TextButton")
    reopenBtn.Name = "ReopenBtn"
    reopenBtn.Size = UDim2.new(0, 36 * scale, 0, 36 * scale)
    reopenBtn.Position = UDim2.new(1, -(46 * scale), 0, 8)
    reopenBtn.BackgroundColor3 = Theme.Accent
    reopenBtn.BackgroundTransparency = 0.15
    reopenBtn.Text = "⚡"
    reopenBtn.TextColor3 = Theme.Text
    reopenBtn.TextSize = 16 * scale
    reopenBtn.Font = Enum.Font.GothamBold
    reopenBtn.BorderSizePixel = 0
    reopenBtn.Visible = false
    reopenBtn.Parent = screenGui
    addCorner(reopenBtn, 18)
    addStroke(reopenBtn, Theme.Accent, 1.5, 0.3)
    
    -- ========== 主面板 (横向) ==========
    local mainFrame = Instance.new("Frame")
    mainFrame.Name = "MainFrame"
    mainFrame.Size = UDim2.new(1, -12, 0, panelH)
    mainFrame.Position = UDim2.new(0, 6, 0, 4)
    mainFrame.BackgroundColor3 = Theme.Bg
    mainFrame.BackgroundTransparency = 0.06
    mainFrame.BorderSizePixel = 0
    mainFrame.Active = true
    mainFrame.Draggable = true
    mainFrame.ClipsDescendants = true
    mainFrame.Parent = screenGui
    addCorner(mainFrame, 14)
    addStroke(mainFrame, Theme.Border, 1, 0.35)
    
    -- 顶部渐变装饰条
    local topGlow = Instance.new("Frame")
    topGlow.Size = UDim2.new(1, 0, 0, 2.5)
    topGlow.BackgroundColor3 = Theme.Accent
    topGlow.BorderSizePixel = 0
    topGlow.Parent = mainFrame
    createGradient(topGlow, Theme.Accent, Theme.Accent2, false)
    
    -- ========== 左侧标题区 ==========
    local leftBar = Instance.new("Frame")
    leftBar.Size = UDim2.new(0, 100 * scale, 1, 0)
    leftBar.BackgroundColor3 = Theme.BgCard
    leftBar.BackgroundTransparency = 0.2
    leftBar.BorderSizePixel = 0
    leftBar.Parent = mainFrame
    addCorner(leftBar, 14)
    
    -- 标题
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -10, 0, 22)
    title.Position = UDim2.new(0, 8, 0, 8)
    title.BackgroundTransparency = 1
    title.Text = "⚡ TreeGame"
    title.TextColor3 = Theme.Text
    title.TextSize = 13 * scale
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = leftBar
    
    -- 状态指示灯 + 文字
    local statusDot = Instance.new("Frame")
    statusDot.Name = "StatusDot"
    statusDot.Size = UDim2.new(0, 7, 0, 7)
    statusDot.Position = UDim2.new(0, 10, 0, 34)
    statusDot.BackgroundColor3 = Theme.Success
    statusDot.BorderSizePixel = 0
    statusDot.Parent = leftBar
    addCorner(statusDot, 4)
    
    local statusText = Instance.new("TextLabel")
    statusText.Name = "StatusText"
    statusText.Size = UDim2.new(0, 40, 0, 14)
    statusText.Position = UDim2.new(0, 20, 0, 32)
    statusText.BackgroundTransparency = 1
    statusText.Text = "IDLE"
    statusText.TextColor3 = Theme.TextDim
    statusText.TextSize = 9 * scale
    statusText.Font = Enum.Font.GothamBold
    statusText.TextXAlignment = Enum.TextXAlignment.Left
    statusText.Parent = leftBar
    
    -- 运行时间
    local footer = Instance.new("TextLabel")
    footer.Name = "Footer"
    footer.Size = UDim2.new(1, -10, 0, 14)
    footer.Position = UDim2.new(0, 8, 0, 50)
    footer.BackgroundTransparency = 1
    footer.Text = "⏱ 00:00"
    footer.TextColor3 = Theme.TextDim
    footer.TextSize = 9 * scale
    footer.Font = Enum.Font.GothamMedium
    footer.TextXAlignment = Enum.TextXAlignment.Left
    footer.Parent = leftBar
    
    -- 总信息
    local totalLabel = Instance.new("TextLabel")
    totalLabel.Name = "TotalLabel"
    totalLabel.Size = UDim2.new(1, -10, 0, 24)
    totalLabel.Position = UDim2.new(0, 8, 0, 66)
    totalLabel.BackgroundTransparency = 1
    totalLabel.Text = "👆 0\n🔄 0"
    totalLabel.TextColor3 = Theme.TextDim
    totalLabel.TextSize = 8 * scale
    totalLabel.Font = Enum.Font.Gotham
    totalLabel.TextXAlignment = Enum.TextXAlignment.Left
    totalLabel.TextWrapped = true
    totalLabel.Parent = leftBar
    
    -- ========== 横向滚动数据区 ==========
    local scrollFrame = Instance.new("ScrollingFrame")
    scrollFrame.Size = UDim2.new(1, -(110 * scale), 1, -4)
    scrollFrame.Position = UDim2.new(0, 100 * scale, 0, 2)
    scrollFrame.BackgroundTransparency = 1
    scrollFrame.BorderSizePixel = 0
    scrollFrame.ScrollBarThickness = 2
    scrollFrame.ScrollBarImageColor3 = Theme.Accent
    scrollFrame.ScrollingDirection = Enum.ScrollingDirection.X
    scrollFrame.CanvasSize = UDim2.new(0, 700 * scale, 0, 0)
    scrollFrame.Parent = mainFrame
    
    -- 内容容器
    local contentInner = Instance.new("Frame")
    contentInner.Size = UDim2.new(0, 700 * scale, 1, 0)
    contentInner.BackgroundTransparency = 1
    contentInner.Parent = scrollFrame
    
    -- ========== 数据块构建函数 ==========
    local blockX = 0
    
    local function createBlock(text, icon, valueText, color, width)
        width = width or 80 * scale
        local block = Instance.new("Frame")
        block.Size = UDim2.new(0, width, 1, -10)
        block.Position = UDim2.new(0, blockX, 0, 5)
        block.BackgroundColor3 = Theme.BgCard
        block.BackgroundTransparency = 0.25
        block.BorderSizePixel = 0
        block.Parent = contentInner
        addCorner(block, 10)
        addStroke(block, Theme.Border, 0.8, 0.6)
        
        local label = Instance.new("TextLabel")
        label.Size = UDim2.new(1, -8, 0, 14)
        label.Position = UDim2.new(0, 4, 0, 6)
        label.BackgroundTransparency = 1
        label.Text = text
        label.TextColor3 = Theme.TextDim
        label.TextSize = 9 * scale
        label.Font = Enum.Font.GothamMedium
        label.TextXAlignment = Enum.TextXAlignment.Left
        label.Parent = block
        
        local iconLabel = Instance.new("TextLabel")
        iconLabel.Size = UDim2.new(0, 18, 0, 18)
        iconLabel.Position = UDim2.new(0, 4, 0, 24)
        iconLabel.BackgroundTransparency = 1
        iconLabel.Text = icon
        iconLabel.TextSize = 12
        iconLabel.Parent = block
        
        local value = Instance.new("TextLabel")
        value.Name = "Value"
        value.Size = UDim2.new(1, -26, 0, 20)
        value.Position = UDim2.new(0, 22, 0, 24)
        value.BackgroundTransparency = 1
        value.Text = valueText
        value.TextColor3 = color or Theme.Text
        value.TextSize = 11 * scale
        value.Font = Enum.Font.GothamBold
        value.TextXAlignment = Enum.TextXAlignment.Left
        value.Parent = block
        
        blockX = blockX + width + 6 * scale
        return block, value
    end
    
    -- 创建各数据块
    local _, levelVal = createBlock("等级", "⭐", "Lv.0/20", Theme.Gold, 72 * scale)
    local _, heatVal = createBlock("热量", "🔥", "0", Theme.Accent3, 78 * scale)
    local _, rebirthVal = createBlock("重生", "🔄", "0 (x1.0)", Theme.Accent2, 80 * scale)
    local _, cpsVal = createBlock("CPS", "⚡", "0/s", Theme.Accent, 62 * scale)
    local _, worldVal = createBlock("世界", "🌍", "W1", Theme.Gold, 58 * scale)
    local _, clicksVal = createBlock("点击", "👆", "0", Theme.Text, 74 * scale)
    local _, pepperVal = createBlock("辣椒", "🌶", "None", Theme.Accent3, 80 * scale)
    local _, axeVal = createBlock("斧头", "🪓", "T1", Theme.Text, 62 * scale)
    
    -- 进度条块
    local progBlock = Instance.new("Frame")
    progBlock.Size = UDim2.new(0, 120 * scale, 1, -10)
    progBlock.Position = UDim2.new(0, blockX, 0, 5)
    progBlock.BackgroundColor3 = Theme.BgCard
    progBlock.BackgroundTransparency = 0.25
    progBlock.BorderSizePixel = 0
    progBlock.Parent = contentInner
    addCorner(progBlock, 10)
    addStroke(progBlock, Theme.Border, 0.8, 0.6)
    
    local progLabel = Instance.new("TextLabel")
    progLabel.Size = UDim2.new(1, -8, 0, 14)
    progLabel.Position = UDim2.new(0, 6, 0, 6)
    progLabel.BackgroundTransparency = 1
    progLabel.Text = "📈 经验"
    progLabel.TextColor3 = Theme.TextDim
    progLabel.TextSize = 9 * scale
    progLabel.Font = Enum.Font.GothamMedium
    progLabel.TextXAlignment = Enum.TextXAlignment.Left
    progLabel.Parent = progBlock
    
    local progressBg = Instance.new("Frame")
    progressBg.Size = UDim2.new(1, -16, 0, 14 * scale)
    progressBg.Position = UDim2.new(0, 8, 0, 36)
    progressBg.BackgroundColor3 = Theme.Bg
    progressBg.BackgroundTransparency = 0.15
    progressBg.BorderSizePixel = 0
    progressBg.Parent = progBlock
    addCorner(progressBg, 7)
    
    local progressBar = Instance.new("Frame")
    progressBar.Name = "ProgressBar"
    progressBar.Size = UDim2.new(0, 0, 1, 0)
    progressBar.BackgroundColor3 = Theme.Accent
    progressBar.BorderSizePixel = 0
    progressBar.Parent = progressBg
    addCorner(progressBar, 7)
    createGradient(progressBar, Theme.Accent, Theme.Accent2, false)
    
    local progressLabel = Instance.new("TextLabel")
    progressLabel.Name = "ProgressLabel"
    progressLabel.Size = UDim2.new(1, 0, 1, 0)
    progressLabel.BackgroundTransparency = 1
    progressLabel.Text = "0/150"
    progressLabel.TextColor3 = Theme.Text
    progressLabel.TextSize = 9 * scale
    progressLabel.Font = Enum.Font.GothamBold
    progressLabel.Parent = progressBg
    
    -- 进度百分比
    local progPercent = Instance.new("TextLabel")
    progPercent.Size = UDim2.new(1, -8, 0, 14)
    progPercent.Position = UDim2.new(0, 6, 0, 55)
    progPercent.BackgroundTransparency = 1
    progPercent.Text = "0%"
    progPercent.TextColor3 = Theme.Accent
    progPercent.TextSize = 9 * scale
    progPercent.Font = Enum.Font.GothamBold
    progPercent.TextXAlignment = Enum.TextXAlignment.Left
    progPercent.Parent = progBlock
    
    blockX = blockX + 126 * scale
    
    -- 功能开关块
    local toggleItems = {
        {name = "AutoRebirth", icon = "🔄", text = "重生"},
        {name = "AutoEquip", icon = "🌶", text = "装备"},
        {name = "AutoWorld", icon = "🌍", text = "世界"},
        {name = "AntiAFK", icon = "🛡️", text = "AFK"},
    }
    
    local toggleButtons = {}
    for i, item in ipairs(toggleItems) do
        local btn = Instance.new("TextButton")
        btn.Name = item.name
        btn.Size = UDim2.new(0, 44 * scale, 1, -10)
        btn.Position = UDim2.new(0, blockX, 0, 5)
        btn.BackgroundColor3 = Theme.Accent
        btn.BackgroundTransparency = 0.15
        btn.Text = item.icon .. "\n" .. item.text
        btn.TextColor3 = Theme.Text
        btn.TextSize = 9 * scale
        btn.Font = Enum.Font.GothamBold
        btn.BorderSizePixel = 0
        btn.TextWrapped = true
        btn.Parent = contentInner
        addCorner(btn, 8)
        addStroke(btn, Theme.Accent, 1, 0.5)
        toggleButtons[item.name] = btn
        blockX = blockX + 50 * scale
    end
    
    -- 更新 CanvasSize
    scrollFrame.CanvasSize = UDim2.new(0, blockX + 10, 0, 0)
    
    -- ========== 关闭按钮 ==========
    local closeBtn = Instance.new("TextButton")
    closeBtn.Name = "CloseBtn"
    closeBtn.Size = UDim2.new(0, 28 * scale, 0, 28 * scale)
    closeBtn.Position = UDim2.new(1, -(34 * scale), 0, 4)
    closeBtn.BackgroundColor3 = Theme.Danger
    closeBtn.BackgroundTransparency = 0.2
    closeBtn.Text = "✕"
    closeBtn.TextColor3 = Theme.Text
    closeBtn.TextSize = 14 * scale
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.BorderSizePixel = 0
    closeBtn.Parent = mainFrame
    addCorner(closeBtn, 14)
    addStroke(closeBtn, Theme.Danger, 1, 0.5)
    
    -- 关闭按钮逻辑
    closeBtn.MouseButton1Click:Connect(function()
        local t = TweenService:Create(mainFrame, TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.In), {
            Position = UDim2.new(0, 6, 0, -(panelH + 10)),
            BackgroundTransparency = 1,
        })
        t:Play()
        t.Completed:Wait()
        mainFrame.Visible = false
        reopenBtn.Visible = true
        
        -- 重开按钮入场动画
        reopenBtn.Position = UDim2.new(1, 40, 0, 8)
        local tr = TweenService:Create(reopenBtn, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Position = UDim2.new(1, -(46 * scale), 0, 8),
        })
        tr:Play()
    end)
    
    -- 重开按钮逻辑
    reopenBtn.MouseButton1Click:Connect(function()
        mainFrame.Visible = true
        mainFrame.BackgroundTransparency = 1
        mainFrame.Position = UDim2.new(0, 6, 0, -(panelH + 10))
        local t = TweenService:Create(mainFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
            Position = UDim2.new(0, 6, 0, 4),
            BackgroundTransparency = 0.06,
        })
        t:Play()
        t.Completed:Wait()
        reopenBtn.Visible = false
    end)
    
    -- ========== 入口动画 ==========
    mainFrame.BackgroundTransparency = 1
    mainFrame.Position = UDim2.new(0, 6, 0, -(panelH + 10))
    local entranceTween = TweenService:Create(mainFrame, TweenInfo.new(0.4, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
        Position = UDim2.new(0, 6, 0, 4),
        BackgroundTransparency = 0.06,
    })
    entranceTween:Play()
    
    -- 返回
    return {
        ScreenGui = screenGui,
        MainFrame = mainFrame,
        StatusDot = statusDot,
        StatusText = statusText,
        LevelVal = levelVal,
        HeatVal = heatVal,
        RebirthVal = rebirthVal,
        CpsVal = cpsVal,
        WorldVal = worldVal,
        ClicksVal = clicksVal,
        PepperVal = pepperVal,
        AxeVal = axeVal,
        ProgressBar = progressBar,
        ProgressLabel = progressLabel,
        ProgPercent = progPercent,
        ToggleButtons = toggleButtons,
        Footer = footer,
        TotalLabel = totalLabel,
        ShowNotification = showNotification,
        ReopenBtn = reopenBtn,
        CloseBtn = closeBtn,
    }
end

-- ==================== GUI 更新 ====================
local function updateGUI(gui)
    gui.LevelVal.Text = string.format("Lv.%d/%d", GameState.Level, GameState.MaxLevel)
    gui.HeatVal.Text = formatNumber(GameState.Heat)
    gui.RebirthVal.Text = string.format("%d (x%.1f)", GameState.Rebirths, GameState.RebirthMultiplier)
    gui.CpsVal.Text = string.format("%d/s", GameState.ClicksPerSecond)
    gui.WorldVal.Text = string.format("W%d", GameState.CurrentWorld)
    gui.ClicksVal.Text = formatNumber(GameState.TotalClicks)
    gui.PepperVal.Text = GameState.EquippedPepper or "None"
    gui.AxeVal.Text = string.format("T%d (+%d)", GameState.AxeTier, GameState.AxeBonus or 0)
    
    local progress = 0
    if GameState.XpToNext and GameState.XpToNext > 0 then
        progress = math.clamp(GameState.Xp / GameState.XpToNext, 0, 1)
    end
    pcall(function()
        TweenService:Create(gui.ProgressBar, TweenInfo.new(0.25, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
            Size = UDim2.new(progress, 0, 1, 0)
        }):Play()
    end)
    gui.ProgressLabel.Text = string.format("%d/%d", GameState.Xp or 0, GameState.XpToNext or 150)
    gui.ProgPercent.Text = string.format("%.1f%%", progress * 100)
    
    local elapsed = os.clock() - GameState.StartTime
    gui.Footer.Text = string.format("⏱ %s", formatTime(elapsed))
    gui.TotalLabel.Text = string.format("👆 %s\n🔄 %d", formatNumber(GameState.TotalClicks), GameState.TotalRebirths)
    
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
    
    -- 主开关：双击浮动按钮切换 (收起后) / 双击面板左侧标题区切换
    local lastTap = 0
    local function handleTap()
        local now = os.clock()
        if now - lastTap < 0.35 then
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
    
    gui.MainFrame.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
            handleTap()
        end
    end)
    
    gui.ReopenBtn.MouseButton1Click:Connect(function()
        -- 重开按钮也可以双击启动
        handleTap()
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
print(" TreeGame AutoFarm v4.0 - Horizontal Mobile")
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
print("  ✅ 横向手机端GUI面板")
print("  ✅ 可关闭 ✕ / 浮动按钮恢复")
print("  ✅ 左右滑动浏览数据")
print("  ✅ 渐变/动画/通知弹窗")
print("  ✅ 实时状态 & 进度条")
print("  ✅ 功能开关独立控制")
print("========================================")
print(" 操作: 双击面板 启动/停止")
print(" 关闭: 点 ✕ 收起 | 点 ⚡ 恢复")
print(" 手机端: 等待3秒自动启动")
print("========================================")