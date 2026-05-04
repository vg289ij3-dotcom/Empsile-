--[[
    Advanced AutoFarm Script for Kaizen (Roblox)
    Compatível com Delta Executor
    Versão: 2.0.0
    Desenvolvido com foco em performance e estabilidade
]]

-- Inicialização do Script
local Script = {}
Script.Name = "Kaizen AutoFarm Pro"
Script.Version = "2.0.0"
Script.Creator = "Advanced Script Hub"
Script.Discord = "discord.gg/exemplo"

-- Serviços Roblox
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local TeleportService = game:GetService("TeleportService")
local CoreGui = game:GetService("CoreGui")
local Workspace = game:GetService("Workspace")

-- Variáveis principais
local Player = Players.LocalPlayer
local Character = Player.Character or Player.CharacterAdded:Wait()
local HumanoidRootPart = Character:WaitForChild("HumanoidRootPart")
local Humanoid = Character:WaitForChild("Humanoid")

-- Configurações padrão
local Settings = {
    -- Farm
    FarmEnabled = false,
    FarmMethod = "Nearest", -- Nearest, Strongest, Weakest
    FarmRange = 100,
    AutoEquipSkills = true,
    AutoAttack = true,
    
    -- Quest
    QuestEnabled = false,
    AutoComplete = true,
    QuestPriority = "Highest", -- Highest, Nearest, Random
    
    -- Raid
    RaidEnabled = false,
    RaidType = "All", -- All, Specific
    SpecificRaid = "",
    RaidDifficulty = "Normal", -- Easy, Normal, Hard
    
    -- Chest
    ChestEnabled = false,
    ChestRange = 500,
    AutoCollect = true,
    
    -- Anti-AFK
    AntiAFK = true,
    AFKMethod = "Jump", -- Jump, Move, Chat
    
    -- Teleports
    TeleportEnabled = true,
    TeleportDelay = 0.5,
    
    -- UI
    UIVisible = true,
    UIScale = 1,
    Theme = "Dark", -- Dark, Light, Blue
    Minimized = false,
    
    -- Performance
    RenderDistance = 200,
    UpdateRate = 0.1,
    LowGraphics = false
}

-- Sistema de Salvamento
local SaveManager = {}
SaveManager.FileName = "KaizenAutoFarm_Settings.json"

function SaveManager:Save()
    local success, result = pcall(function()
        if writefile and isfile then
            writefile(self.FileName, HttpService:JSONEncode(Settings))
            return true
        end
    end)
    
    if not success then
        warn("Erro ao salvar: " .. tostring(result))
    end
    
    return success
end

function SaveManager:Load()
    local success, result = pcall(function()
        if isfile and readfile and isfile(self.FileName) then
            local data = HttpService:JSONDecode(readfile(self.FileName))
            for key, value in pairs(data) do
                if Settings[key] ~= nil then
                    Settings[key] = value
                end
            end
            return true
        end
    end)
    
    return success
end

-- Sistema de Notificações
local NotificationSystem = {}
local Notifications = {}

function NotificationSystem:Create(title, message, duration, type)
    type = type or "info" -- info, success, warning, error
    duration = duration or 3
    
    local notification = {
        Title = title,
        Message = message,
        Duration = duration,
        Type = type,
        CreatedAt = tick(),
        Id = HttpService:GenerateGUID(false)
    }
    
    table.insert(Notifications, notification)
    
    -- Limpar notificações antigas
    if #Notifications > 5 then
        table.remove(Notifications, 1)
    end
    
    spawn(function()
        wait(duration)
        for i, v in ipairs(Notifications) do
            if v.Id == notification.Id then
                table.remove(Notifications, i)
                break
            end
        end
    end)
end

-- Sistema de Proteção contra Erros
local ProtectionSystem = {}

function ProtectionSystem:SafeCall(func, errorMessage)
    local success, result = pcall(func)
    
    if not success then
        warn(errorMessage or "Erro desconhecido: " .. tostring(result))
        NotificationSystem:Create("Erro", errorMessage or "Erro desconhecido", 3, "error")
    end
    
    return success, result
end

function ProtectionSystem:AntiCrash()
    -- Proteção contra loops infinitos
    local maxIterations = 10000
    local iterations = 0
    
    -- Proteção contra memory leaks
    local maxMemory = 500 -- MB
    local currentMemory = 0
    
    spawn(function()
        while true do
            wait(30)
            
            -- Verificar uso de memória
            local stats = game:GetService("Stats")
            if stats.PerformanceStats then
                currentMemory = stats.PerformanceStats.Memory:GetMemoryUsageMb()
                if currentMemory > maxMemory then
                    warn("Alto uso de memória detectado: " .. currentMemory .. "MB")
                end
            end
        end
    end)
end

-- Sistema de Farm
local FarmSystem = {}
FarmSystem.Enemies = {}
FarmSystem.Target = nil
FarmSystem.Attacking = false

function FarmSystem:UpdateEnemies()
    self.Enemies = {}
    
    for _, object in ipairs(Workspace:GetDescendants()) do
        if object:IsA("Model") and object:FindFirstChild("Humanoid") then
            local humanoid = object:FindFirstChild("Humanoid")
            local humanoidRootPart = object:FindFirstChild("HumanoidRootPart")
            
            if humanoid and humanoidRootPart and humanoid.Health > 0 then
                -- Verificar se não é o próprio player ou aliado
                if object ~= Character then
                    local player = Players:GetPlayerFromCharacter(object)
                    if not player or not player:IsFriendsWith(Player.UserId) then
                        table.insert(self.Enemies, {
                            Model = object,
                            Humanoid = humanoid,
                            RootPart = humanoidRootPart,
                            Name = object.Name,
                            Health = humanoid.Health,
                            MaxHealth = humanoid.MaxHealth
                        })
                    end
                end
            end
        end
    end
end

function FarmSystem:GetTarget()
    if #self.Enemies == 0 then return nil end
    
    table.sort(self.Enemies, function(a, b)
        local aDist = (a.RootPart.Position - HumanoidRootPart.Position).Magnitude
        local bDist = (b.RootPart.Position - HumanoidRootPart.Position).Magnitude
        return aDist < bDist
    end)
    
    return self.Enemies[1]
end

function FarmSystem:AttackTarget(target)
    if not target or not target.Model or not target.Humanoid or target.Humanoid.Health <= 0 then
        self.Attacking = false
        return false
    end
    
    -- Verificar distância
    local distance = (target.RootPart.Position - HumanoidRootPart.Position).Magnitude
    if distance > Settings.FarmRange then
        -- Teleportar para o target
        ProtectionSystem:SafeCall(function()
            HumanoidRootPart.CFrame = target.RootPart.CFrame * CFrame.new(0, 0, -3)
        end, "Erro ao teleportar para inimigo")
    end
    
    -- Atacar (Sistema genérico - ajustar conforme o jogo)
    ProtectionSystem:SafeCall(function()
        -- Simular clique de ataque
        local attackKey = "MouseButton1"
        keypress(attackKey)
        wait(0.1)
        keyrelease(attackKey)
    end, "Erro ao atacar")
    
    self.Attacking = true
    return true
end

function FarmSystem:Start()
    if not Settings.FarmEnabled then return end
    
    spawn(function()
        while Settings.FarmEnabled do
            ProtectionSystem:SafeCall(function()
                -- Atualizar lista de inimigos
                self:UpdateEnemies()
                
                -- Obter alvo
                local target = self:GetTarget()
                
                if target then
                    -- Atacar alvo
                    self:AttackTarget(target)
                else
                    wait(1)
                end
            end, "Erro no sistema de farm")
            
            wait(Settings.UpdateRate)
        end
    end)
end

function FarmSystem:Stop()
    self.Attacking = false
    self.Target = nil
end

-- Sistema de Quests
local QuestSystem = {}
QuestSystem.CurrentQuest = nil
QuestSystem.AvailableQuests = {}

function QuestSystem:UpdateQuests()
    self.AvailableQuests = {}
    
    -- Procurar por NPCs de quest (Ajustar conforme o jogo Kaizen)
    for _, npc in ipairs(Workspace:GetDescendants()) do
        if npc:IsA("Model") and npc.Name:find("Quest") then
            table.insert(self.AvailableQuests, npc)
        end
    end
end

function QuestSystem:AcceptQuest(questNPC)
    ProtectionSystem:SafeCall(function()
        local acceptDistance = 10
        local npcPosition = questNPC:GetPivot().Position
        
        -- Teleportar para NPC
        HumanoidRootPart.CFrame = CFrame.new(npcPosition + Vector3.new(0, 3, 0))
        
        wait(0.5)
        
        -- Interagir com NPC (Sistema genérico)
        fireproximityprompt(questNPC:FindFirstChildWhichIsA("ProximityPrompt") or questNPC)
        
        wait(0.5)
        
        -- Aceitar quest (Pressionar botão)
        -- Este sistema precisa ser adaptado para o jogo específico
    end, "Erro ao aceitar quest")
end

function QuestSystem:CompleteQuest()
    if not self.CurrentQuest then return end
    
    ProtectionSystem:SafeCall(function()
        -- Verificar objetivos completados
        -- Entregar quest
        -- Sistema precisa ser adaptado conforme a UI do Kaizen
    end, "Erro ao completar quest")
end

function QuestSystem:Start()
    if not Settings.QuestEnabled then return end
    
    spawn(function()
        while Settings.QuestEnabled do
            ProtectionSystem:SafeCall(function()
                if not self.CurrentQuest then
                    self:UpdateQuests()
                    
                    if #self.AvailableQuests > 0 then
                        local quest = self.AvailableQuests[1]
                        self:AcceptQuest(quest)
                        self.CurrentQuest = quest
                    end
                else
                    self:CompleteQuest()
                end
            end, "Erro no sistema de quests")
            
            wait(Settings.UpdateRate)
        end
    end)
end

-- Sistema de Raids
local RaidSystem = {}
RaidSystem.CurrentRaid = nil
RaidSystem.InRaid = false

function RaidSystem:FindRaid()
    -- Procurar por portais de raid no mapa
    for _, portal in ipairs(Workspace:GetDescendants()) do
        if portal:IsA("Part") and portal.Name:lower():find("raid") then
            return portal
        end
    end
    return nil
end

function RaidSystem:EnterRaid(portal)
    ProtectionSystem:SafeCall(function()
        -- Teleportar para portal
        HumanoidRootPart.CFrame = portal.CFrame * CFrame.new(0, 3, 0)
        
        wait(0.5)
        
        -- Entrar na raid (Sistema genérico)
        fireproximityprompt(portal:FindFirstChildWhichIsA("ProximityPrompt") or portal)
        
        RaidSystem.InRaid = true
    end, "Erro ao entrar na raid")
end

function RaidSystem:FightBoss()
    if not self.InRaid then return end
    
    ProtectionSystem:SafeCall(function()
        -- Procurar boss na raid
        for _, object in ipairs(Workspace:GetDescendants()) do
            if object:IsA("Model") and object.Name:lower():find("boss") then
                local bossHumanoid = object:FindFirstChild("Humanoid")
                if bossHumanoid and bossHumanoid.Health > 0 then
                    -- Atacar boss
                    FarmSystem:AttackTarget({
                        Model = object,
                        Humanoid = bossHumanoid,
                        RootPart = object:FindFirstChild("HumanoidRootPart")
                    })
                end
            end
        end
    end, "Erro ao lutar contra boss")
end

function RaidSystem:Start()
    if not Settings.RaidEnabled then return end
    
    spawn(function()
        while Settings.RaidEnabled do
            ProtectionSystem:SafeCall(function()
                if not self.InRaid then
                    local portal = self:FindRaid()
                    if portal then
                        self:EnterRaid(portal)
                    end
                else
                    self:FightBoss()
                    
                    -- Verificar se raid acabou
                    if not self:FindRaid() then
                        self.InRaid = false
                    end
                end
            end, "Erro no sistema de raids")
            
            wait(Settings.UpdateRate)
        end
    end)
end

-- Sistema de Chests
local ChestSystem = {}

function ChestSystem:FindChests()
    local chests = {}
    
    for _, object in ipairs(Workspace:GetDescendants()) do
        if object:IsA("Model") or object:IsA("Part") then
            if object.Name:lower():find("chest") or object.Name:lower():find("baú") then
                local position = object:IsA("Model") and object:GetPivot().Position or object.Position
                local distance = (position - HumanoidRootPart.Position).Magnitude
                
                if distance <= Settings.ChestRange then
                    table.insert(chests, {
                        Object = object,
                        Position = position,
                        Distance = distance
                    })
                end
            end
        end
    end
    
    -- Ordenar por distância
    table.sort(chests, function(a, b) return a.Distance < b.Distance end)
    
    return chests
end

function ChestSystem:CollectChest(chest)
    ProtectionSystem:SafeCall(function()
        -- Teleportar para chest
        HumanoidRootPart.CFrame = CFrame.new(chest.Position + Vector3.new(0, 3, 0))
        
        wait(0.3)
        
        -- Coletar chest (Sistema genérico)
        if chest.Object:IsA("Model") then
            fireproximityprompt(chest.Object:FindFirstChildWhichIsA("ProximityPrompt") or chest.Object)
        else
            -- Tentar interagir de outra forma
            fireclickdetector(chest.Object:FindFirstChildWhichIsA("ClickDetector"))
        end
    end, "Erro ao coletar chest")
end

function ChestSystem:Start()
    if not Settings.ChestEnabled then return end
    
    spawn(function()
        while Settings.ChestEnabled do
            ProtectionSystem:SafeCall(function()
                local chests = self:FindChests()
                
                for _, chest in ipairs(chests) do
                    self:CollectChest(chest)
                    wait(0.5)
                    
                    -- Verificar se ainda está habilitado
                    if not Settings.ChestEnabled then break end
                end
            end, "Erro no sistema de chests")
            
            wait(3) -- Verificar a cada 3 segundos
        end
    end)
end

-- Sistema de Teleporte
local TeleportSystem = {}
TeleportSystem.Locations = {
    ["Spawn"] = Vector3.new(0, 0, 0), -- Ajustar coordenadas
    ["Shop"] = Vector3.new(100, 0, 100),
    ["Boss1"] = Vector3.new(200, 0, 200),
    ["Boss2"] = Vector3.new(300, 0, 300),
    ["Raid1"] = Vector3.new(400, 0, 400),
    ["Dungeon"] = Vector3.new(500, 0, 500),
}

function TeleportSystem:TeleportTo(locationName)
    local position = self.Locations[locationName]
    if not position then return false end
    
    ProtectionSystem:SafeCall(function()
        HumanoidRootPart.CFrame = CFrame.new(position + Vector3.new(0, 3, 0))
        NotificationSystem:Create(
            "Teleporte", 
            "Teleportado para " .. locationName, 
            2, 
            "success"
        )
    end, "Erro ao teleportar")
    
    return true
end

-- Sistema Anti-AFK
local AntiAFKSystem = {}
AntiAFKSystem.LastAction = 0

function AntiAFKSystem:Start()
    if not Settings.AntiAFK then return end
    
    spawn(function()
        while Settings.AntiAFK do
            ProtectionSystem:SafeCall(function()
                local currentTime = tick()
                
                if currentTime - self.LastAction > 60 then
                    if Settings.AFKMethod == "Jump" then
                        -- Simular pulo
                        keypress("Space")
                        wait(0.1)
                        keyrelease("Space")
                    elseif Settings.AFKMethod == "Move" then
                        -- Movimentação aleatória
                        local moveDirection = Vector3.new(
                            math.random(-10, 10),
                            0,
                            math.random(-10, 10)
                        )
                        Humanoid:MoveTo(HumanoidRootPart.Position + moveDirection)
                    end
                    
                    self.LastAction = currentTime
                end
            end, "Erro no Anti-AFK")
            
            wait(30)
        end
    end)
end

-- Sistema de Performance
local PerformanceSystem = {}

function PerformanceSystem:OptimizeGraphics()
    if not Settings.LowGraphics then return end
    
    ProtectionSystem:SafeCall(function()
        local Terrain = Workspace:FindFirstChildOfClass("Terrain")
        if Terrain then
            Terrain.WaterWaveSize = 0
            Terrain.WaterWaveSpeed = 0
            Terrain.WaterReflectance = 0
            Terrain.WaterTransparency = 0
        end
        
        local Lighting = game:GetService("Lighting")
        Lighting.GlobalShadows = false
        Lighting.FogEnd = 1000
        Lighting.Brightness = 1
        
        -- Reduzir qualidade de texturas
        settings().Rendering.QualityLevel = 1
        
        -- Desabilitar efeitos
        for _, object in ipairs(Workspace:GetDescendants()) do
            if object:IsA("ParticleEmitter") or object:IsA("Trail") then
                object.Enabled = false
            end
        end
    end, "Erro ao otimizar gráficos")
end

-- Criar Interface Moderna
local function CreateModernUI()
    -- Proteger a UI
    local UIProtection = {}
    
    -- Verificar se já existe UI
    if CoreGui:FindFirstChild("KaizenUI") then
        CoreGui:FindFirstChild("KaizenUI"):Destroy()
    end
    
    -- ScreenGui principal
    local ScreenGui = Instance.new("ScreenGui")
    ScreenGui.Name = "KaizenUI"
    ScreenGui.Parent = CoreGui
    ScreenGui.ResetOnSpawn = false
    ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    
    -- Efeito de blur no fundo
    local Blur = Instance.new("BlurEffect")
    Blur.Name = "BackgroundBlur"
    Blur.Size = 0
    Blur.Parent = game:GetService("Lighting")
    
    -- Container Principal
    local MainFrame = Instance.new("Frame")
    MainFrame.Name = "MainFrame"
    MainFrame.Size = UDim2.new(0, 600, 0, 400)
    MainFrame.Position = UDim2.new(0.5, -300, 0.5, -200)
    MainFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
    MainFrame.BackgroundTransparency = 0.1
    MainFrame.BorderSizePixel = 0
    MainFrame.ClipsDescendants = true
    MainFrame.Parent = ScreenGui
    
    -- Arredondar cantos
    local UICorner = Instance.new("UICorner")
    UICorner.CornerRadius = UDim.new(0, 12)
    UICorner.Parent = MainFrame
    
    -- Sombra
    local Shadow = Instance.new("ImageLabel")
    Shadow.Name = "Shadow"
    Shadow.Size = UDim2.new(1, 40, 1, 40)
    Shadow.Position = UDim2.new(0, -20, 0, -20)
    Shadow.BackgroundTransparency = 1
    Shadow.Image = "rbxassetid://6014261993"
    Shadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
    Shadow.ImageTransparency = 0.5
    Shadow.ScaleType = Enum.ScaleType.Slice
    Shadow.SliceCenter = Rect.new(20, 20, 280, 280)
    Shadow.ZIndex = 0
    Shadow.Parent = MainFrame
    
    -- Barra de Título
    local TitleBar = Instance.new("Frame")
    TitleBar.Name = "TitleBar"
    TitleBar.Size = UDim2.new(1, 0, 0, 40)
    TitleBar.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    TitleBar.BackgroundTransparency = 0.1
    TitleBar.BorderSizePixel = 0
    TitleBar.Parent = MainFrame
    
    local TitleCorner = Instance.new("UICorner")
    TitleCorner.CornerRadius = UDim.new(0, 12)
    TitleCorner.Parent = TitleBar
    
    -- Título
    local TitleText = Instance.new("TextLabel")
    TitleText.Name = "TitleText"
    TitleText.Size = UDim2.new(0, 200, 1, 0)
    TitleText.Position = UDim2.new(0, 20, 0, 0)
    TitleText.BackgroundTransparency = 1
    TitleText.Text = Script.Name .. " v" .. Script.Version
    TitleText.TextColor3 = Color3.fromRGB(255, 255, 255)
    TitleText.TextSize = 16
    TitleText.Font = Enum.Font.GothamBold
    TitleText.TextXAlignment = Enum.TextXAlignment.Left
    TitleText.Parent = TitleBar
    
    -- Botão Minimizar
    local MinimizeButton = Instance.new("TextButton")
    MinimizeButton.Name = "MinimizeButton"
    MinimizeButton.Size = UDim2.new(0, 30, 0, 30)
    MinimizeButton.Position = UDim2.new(1, -75, 0, 5)
    MinimizeButton.BackgroundColor3 = Color3.fromRGB(255, 200, 0)
    MinimizeButton.BackgroundTransparency = 0.2
    MinimizeButton.Text = "—"
    MinimizeButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    MinimizeButton.TextSize = 18
    MinimizeButton.Font = Enum.Font.GothamBold
    MinimizeButton.BorderSizePixel = 0
    MinimizeButton.Parent = TitleBar
    
    local MinCorner = Instance.new("UICorner")
    MinCorner.CornerRadius = UDim.new(0, 6)
    MinCorner.Parent = MinimizeButton
    
    -- Botão Fechar
    local CloseButton = Instance.new("TextButton")
    CloseButton.Name = "CloseButton"
    CloseButton.Size = UDim2.new(0, 30, 0, 30)
    CloseButton.Position = UDim2.new(1, -35, 0, 5)
    CloseButton.BackgroundColor3 = Color3.fromRGB(255, 60, 60)
    CloseButton.BackgroundTransparency = 0.2
    CloseButton.Text = "✕"
    CloseButton.TextColor3 = Color3.fromRGB(255, 255, 255)
    CloseButton.TextSize = 18
    CloseButton.Font = Enum.Font.GothamBold
    CloseButton.BorderSizePixel = 0
    CloseButton.Parent = TitleBar
    
    local CloseCorner = Instance.new("UICorner")
    CloseCorner.CornerRadius = UDim.new(0, 6)
    CloseCorner.Parent = CloseButton
    
    -- Sistema de Abas
    local TabFrame = Instance.new("Frame")
    TabFrame.Name = "TabFrame"
    TabFrame.Size = UDim2.new(0, 140, 1, -80)
    TabFrame.Position = UDim2.new(0, 0, 0, 40)
    TabFrame.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    TabFrame.BackgroundTransparency = 0.1
    TabFrame.BorderSizePixel = 0
    TabFrame.Parent = MainFrame
    
    -- Container das Páginas
    local PagesFrame = Instance.new("Frame")
    PagesFrame.Name = "PagesFrame"
    PagesFrame.Size = UDim2.new(1, -140, 1, -80)
    PagesFrame.Position = UDim2.new(0, 140, 0, 40)
    PagesFrame.BackgroundColor3 = Color3.fromRGB(35, 35, 40)
    PagesFrame.BackgroundTransparency = 0.1
    PagesFrame.BorderSizePixel = 0
    PagesFrame.Parent = MainFrame
    
    local PagesCorner = Instance.new("UICorner")
    PagesCorner.CornerRadius = UDim.new(0, 0)
    PagesCorner.Parent = PagesFrame
    
    -- Footer
    local Footer = Instance.new("Frame")
    Footer.Name = "Footer"
    Footer.Size = UDim2.new(1, 0, 0, 40)
    Footer.Position = UDim2.new(0, 0, 1, -40)
    Footer.BackgroundColor3 = Color3.fromRGB(25, 25, 30)
    Footer.BackgroundTransparency = 0.1
    Footer.BorderSizePixel = 0
    Footer.Parent = MainFrame
    
    local FooterCorner = Instance.new("UICorner")
    FooterCorner.CornerRadius = UDim.new(0, 12)
    FooterCorner.Parent = Footer
    
    local FooterText = Instance.new("TextLabel")
    FooterText.Size = UDim2.new(1, -20, 1, 0)
    FooterText.Position = UDim2.new(0, 10, 0, 0)
    FooterText.BackgroundTransparency = 1
    FooterText.Text = Script.Creator .. " | " .. Script.Discord
    FooterText.TextColor3 = Color3.fromRGB(150, 150, 150)
    FooterText.TextSize = 12
    FooterText.Font = Enum.Font.Gotham
    FooterText.TextXAlignment = Enum.TextXAlignment.Left
    FooterText.Parent = Footer
    
    -- Área de Status
    local StatusLabel = Instance.new("TextLabel")
    StatusLabel.Name = "StatusLabel"
    StatusLabel.Size = UDim2.new(0, 150, 1, 0)
    StatusLabel.Position = UDim2.new(1, -160, 0, 0)
    StatusLabel.BackgroundTransparency = 1
    StatusLabel.Text = "⚙ Pronto"
    StatusLabel.TextColor3 = Color3.fromRGB(0, 255, 100)
    StatusLabel.TextSize = 12
    StatusLabel.Font = Enum.Font.Gotham
    StatusLabel.TextXAlignment = Enum.TextXAlignment.Right
    StatusLabel.Parent = Footer
    
    -- Tabs configuração
    local Tabs = {
        {Name = "Farm", Icon = "⚔️"},
        {Name = "Quest", Icon = "📜"},
        {Name = "Raid", Icon = "🏰"},
        {Name = "Chests", Icon = "📦"},
        {Name = "Teleports", Icon = "🌟"},
        {Name = "Settings", Icon = "⚙"}
    }
    
    local TabButtons = {}
    local Pages = {}
    
    for i, tab in ipairs(Tabs) do
        -- Botão da Tab
        local TabButton = Instance.new("TextButton")
        TabButton.Name = tab.Name .. "Tab"
        TabButton.Size = UDim2.new(1, -10, 0, 35)
        TabButton.Position = UDim2.new(0, 5, 0, (i-1) * 40 + 10)
        TabButton.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
        TabButton.Text = tab.Icon .. " " .. tab.Name
        TabButton.TextColor3 = Color3.fromRGB(255, 255, 255)
        TabButton.TextSize = 14
        TabButton.Font = Enum.Font.GothamBold
        TabButton.BorderSizePixel = 0
        TabButton.AutoButtonColor = false
        TabButton.Parent = TabFrame
        
        local TabCorner = Instance.new("UICorner")
        TabCorner.CornerRadius = UDim.new(0, 8)
        TabCorner.Parent = TabButton
        
        -- Página
        local Page = Instance.new("ScrollingFrame")
        Page.Name = tab.Name .. "Page"
        Page.Size = UDim2.new(1, -20, 1, -20)
        Page.Position = UDim2.new(0, 10, 0, 10)
        Page.BackgroundTransparency = 1
        Page.ScrollBarThickness = 4
        Page.ScrollBarImageColor3 = Color3.fromRGB(80, 80, 85)
        Page.CanvasSize = UDim2.new(0, 0, 1, 0)
        Page.Visible = (i == 1)
        Page.Parent = PagesFrame
        
        local UIListLayout = Instance.new("UIListLayout")
        UIListLayout.Padding = UDim.new(0, 8)
        UIListLayout.Parent = Page
        
        -- Conexão do botão
        TabButton.MouseButton1Click:Connect(function()
            for _, page in ipairs(Pages) do
                page.Visible = false
            end
            Page.Visible = true
            
            for _, btn in ipairs(TabButtons) do
                btn.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
            end
            TabButton.BackgroundColor3 = Color3.fromRGB(70, 130, 255)
        end)
        
        table.insert(TabButtons, TabButton)
        table.insert(Pages, Page)
    end
    
    -- Função para criar elementos da UI
    local function CreateToggle(page, text, setting, callback)
        local ToggleFrame = Instance.new("Frame")
        ToggleFrame.Size = UDim2.new(1, 0, 0, 40)
        ToggleFrame.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
        ToggleFrame.BackgroundTransparency = 0.3
        ToggleFrame.BorderSizePixel = 0
        ToggleFrame.Parent = page
        
        local ToggleCorner = Instance.new("UICorner")
        ToggleCorner.CornerRadius = UDim.new(0, 8)
        ToggleCorner.Parent = ToggleFrame
        
        local ToggleText = Instance.new("TextLabel")
        ToggleText.Size = UDim2.new(0, 200, 1, 0)
        ToggleText.Position = UDim2.new(0, 15, 0, 0)
        ToggleText.BackgroundTransparency = 1
        ToggleText.Text = text
        ToggleText.TextColor3 = Color3.fromRGB(255, 255, 255)
        ToggleText.TextSize = 14
        ToggleText.Font = Enum.Font.Gotham
        ToggleText.TextXAlignment = Enum.TextXAlignment.Left
        ToggleText.Parent = ToggleFrame
        
        local ToggleButton = Instance.new("TextButton")
        ToggleButton.Size = UDim2.new(0, 44, 0, 22)
        ToggleButton.Position = UDim2.new(1, -59, 0.5, -11)
        ToggleButton.BackgroundColor3 = Settings[setting] and Color3.fromRGB(70, 130, 255) or Color3.fromRGB(60, 60, 65)
        ToggleButton.Text = ""
        ToggleButton.BorderSizePixel = 0
        ToggleButton.Parent = ToggleFrame
        
        local ToggleButtonCorner = Instance.new("UICorner")
        ToggleButtonCorner.CornerRadius = UDim.new(1, 0)
        ToggleButtonCorner.Parent = ToggleButton
        
        local ToggleDot = Instance.new("Frame")
        ToggleDot.Size = UDim2.new(0, 16, 0, 16)
        ToggleDot.Position = Settings[setting] and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
        ToggleDot.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        ToggleDot.BorderSizePixel = 0
        ToggleDot.Parent = ToggleButton
        
        local ToggleDotCorner = Instance.new("UICorner")
        ToggleDotCorner.CornerRadius = UDim.new(1, 0)
        ToggleDotCorner.Parent = ToggleDot
        
        -- Animação do toggle
        local toggleTween
        ToggleButton.MouseButton1Click:Connect(function()
            Settings[setting] = not Settings[setting]
            local newState = Settings[setting]
            
            ToggleButton.BackgroundColor3 = newState and Color3.fromRGB(70, 130, 255) or Color3.fromRGB(60, 60, 65)
            
            toggleTween = TweenService:Create(
                ToggleDot,
                TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                {Position = newState and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)}
            )
            toggleTween:Play()
            
            if callback then
                callback(newState)
            end
            
            SaveManager:Save()
        end)
        
        return ToggleFrame
    end
    
    local function CreateSlider(page, text, setting, min, max, default, callback)
        local SliderFrame = Instance.new("Frame")
        SliderFrame.Size = UDim2.new(1, 0, 0, 60)
        SliderFrame.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
        SliderFrame.BackgroundTransparency = 0.3
        SliderFrame.BorderSizePixel = 0
        SliderFrame.Parent = page
        
        local SliderCorner = Instance.new("UICorner")
        SliderCorner.CornerRadius = UDim.new(0, 8)
        SliderCorner.Parent = SliderFrame
        
        local SliderText = Instance.new("TextLabel")
        SliderText.Size = UDim2.new(0, 200, 0, 20)
        SliderText.Position = UDim2.new(0, 15, 0, 8)
        SliderText.BackgroundTransparency = 1
        SliderText.Text = text .. ": " .. Settings[setting]
        SliderText.TextColor3 = Color3.fromRGB(255, 255, 255)
        SliderText.TextSize = 14
        SliderText.Font = Enum.Font.Gotham
        SliderText.TextXAlignment = Enum.TextXAlignment.Left
        SliderText.Parent = SliderFrame
        
        local SliderBar = Instance.new("Frame")
        SliderBar.Size = UDim2.new(1, -30, 0, 6)
        SliderBar.Position = UDim2.new(0, 15, 0, 32)
        SliderBar.BackgroundColor3 = Color3.fromRGB(60, 60, 65)
        SliderBar.BorderSizePixel = 0
        SliderBar.Parent = SliderFrame
        
        local SliderBarCorner = Instance.new("UICorner")
        SliderBarCorner.CornerRadius = UDim.new(0, 3)
        SliderBarCorner.Parent = SliderBar
        
        local SliderFill = Instance.new("Frame")
        local range = max - min
        local percent = ((Settings[setting] or default) - min) / range
        SliderFill.Size = UDim2.new(percent, 0, 1, 0)
        SliderFill.BackgroundColor3 = Color3.fromRGB(70, 130, 255)
        SliderFill.BorderSizePixel = 0
        SliderFill.Parent = SliderBar
        
        local SliderFillCorner = Instance.new("UICorner")
        SliderFillCorner.CornerRadius = UDim.new(0, 3)
        SliderFillCorner.Parent = SliderFill
        
        local SliderButton = Instance.new("TextButton")
        SliderButton.Size = UDim2.new(0, 18, 0, 18)
        SliderButton.Position = UDim2.new(percent, -9, 0.5, -9)
        SliderButton.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
        SliderButton.Text = ""
        SliderButton.BorderSizePixel = 0
        SliderButton.Parent = SliderBar
        
        local SliderButtonCorner = Instance.new("UICorner")
        SliderButtonCorner.CornerRadius = UDim.new(1, 0)
        SliderButtonCorner.Parent = SliderButton
        
        -- Funcionalidade do Slider
        local function updateSlider(input)
            local position = math.clamp((input.Position.X - SliderBar.AbsolutePosition.X) / SliderBar.AbsoluteSize.X, 0, 1)
            local value = min + position * range
            value = math.floor(value * 100) / 100
            Settings[setting] = value
            
            SliderFill.Size = UDim2.new(position, 0, 1, 0)
            SliderButton.Position = UDim2.new(position, -9, 0.5, -9)
            SliderText.Text = text .. ": " .. value
            
            if callback then
                callback(value)
            end
            
            SaveManager:Save()
        end
        
        SliderButton.MouseButton1Down:Connect(function()
            local connection = RunService.Heartbeat:Connect(function()
                if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
                    updateSlider(UserInputService)
                else
                    connection:Disconnect()
                end
            end)
        end)
        
        return SliderFrame
    end
    
    local function CreateDropdown(page, text, setting, options, callback)
        local DropdownFrame = Instance.new("Frame")
        DropdownFrame.Size = UDim2.new(1, 0, 0, 40)
        DropdownFrame.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
        DropdownFrame.BackgroundTransparency = 0.3
        DropdownFrame.BorderSizePixel = 0
        DropdownFrame.Parent = page
        
        local DropdownCorner = Instance.new("UICorner")
        DropdownCorner.CornerRadius = UDim.new(0, 8)
        DropdownCorner.Parent = DropdownFrame
        
        local DropdownLabel = Instance.new("TextLabel")
        DropdownLabel.Size = UDim2.new(0, 100, 1, 0)
        DropdownLabel.Position = UDim2.new(0, 15, 0, 0)
        DropdownLabel.BackgroundTransparency = 1
        DropdownLabel.Text = text
        DropdownLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
        DropdownLabel.TextSize = 14
        DropdownLabel.Font = Enum.Font.Gotham
        DropdownLabel.TextXAlignment = Enum.TextXAlignment.Left
        DropdownLabel.Parent = DropdownFrame
        
        local DropdownButton = Instance.new("TextButton")
        DropdownButton.Size = UDim2.new(0, 180, 0, 30)
        DropdownButton.Position = UDim2.new(1, -195, 0.5, -15)
        DropdownButton.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
        DropdownButton.Text = Settings[setting] or options[1]
        DropdownButton.TextColor3 = Color3.fromRGB(255, 255, 255)
        DropdownButton.TextSize = 13
        DropdownButton.Font = Enum.Font.Gotham
        DropdownButton.BorderSizePixel = 0
        DropdownButton.Parent = DropdownFrame
        
        local DropdownButtonCorner = Instance.new("UICorner")
        DropdownButtonCorner.CornerRadius = UDim.new(0, 6)
        DropdownButtonCorner.Parent = DropdownButton
        
        local DropdownList = Instance.new("Frame")
        DropdownList.Size = UDim2.new(0, 180, 0, 0)
        DropdownList.Position = UDim2.new(0, 0, 1, 2)
        DropdownList.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
        DropdownList.BorderSizePixel = 0
        DropdownList.Visible = false
        DropdownList.ZIndex = 10
        DropdownList.Parent = DropdownButton
        
        local DropdownListCorner = Instance.new("UICorner")
        DropdownListCorner.CornerRadius = UDim.new(0, 6)
        DropdownListCorner.Parent = DropdownList
        
        local UIListLayout = Instance.new("UIListLayout")
        UIListLayout.Parent = DropdownList
        
        -- Adicionar opções
        for _, option in ipairs(options) do
            local OptionButton = Instance.new("TextButton")
            OptionButton.Size = UDim2.new(1, 0, 0, 30)
            OptionButton.BackgroundColor3 = Color3.fromRGB(45, 45, 50)
            OptionButton.BackgroundTransparency = 0.3
            OptionButton.Text = option
            OptionButton.TextColor3 = Color3.fromRGB(255, 255, 255)
            OptionButton.TextSize = 13
            OptionButton.Font = Enum.Font.Gotham
            OptionButton.BorderSizePixel = 0
            OptionButton.Parent = DropdownList
            
            OptionButton.MouseButton1Click:Connect(function()
                Settings[setting] = option
                DropdownButton.Text = option
                DropdownList.Visible = false
                
                if callback then
                    callback(option)
                end
                
                SaveManager:Save()
            end)
        end
        
        DropdownButton.MouseButton1Click:Connect(function()
            DropdownList.Visible = not DropdownList.Visible
            DropdownList.Size = UDim2.new(0, 180, 0, DropdownList.Visible and #options * 30 or 0)
        end)
        
        return DropdownFrame
    end
    
    local function CreateButton(page, text, callback)
        local Button = Instance.new("TextButton")
        Button.Size = UDim2.new(1, 0, 0, 35)
        Button.BackgroundColor3 = Color3.fromRGB(70, 130, 255)
        Button.Text = text
        Button.TextColor3 = Color3.fromRGB(255, 255, 255)
        Button.TextSize = 14
        Button.Font = Enum.Font.GothamBold
        Button.BorderSizePixel = 0
        Button.Parent = page
        
        local ButtonCorner = Instance.new("UICorner")
        ButtonCorner.CornerRadius = UDim.new(0, 8)
        ButtonCorner.Parent = Button
        
        Button.MouseButton1Click:Connect(callback)
        
        return Button
    end
    
    -- Página Farm
    local FarmPage = Pages[1]
    CreateToggle(FarmPage, "Auto Farm", "FarmEnabled", function(enabled)
        if enabled then
            StatusLabel.Text = "⚔ Farm Ativo"
            FarmSystem:Start()
        else
            StatusLabel.Text = "⚙ Pronto"
            FarmSystem:Stop()
        end
    end)
    CreateDropdown(FarmPage, "Método", "FarmMethod", {"Nearest", "Strongest", "Weakest"})
    CreateSlider(FarmPage, "Alcance", "FarmRange", 10, 500, 100)
    CreateToggle(FarmPage, "Equipar Skills", "AutoEquipSkills")
    CreateToggle(FarmPage, "Auto Attack", "AutoAttack")
    
    -- Página Quest
    local QuestPage = Pages[2]
    CreateToggle(QuestPage, "Auto Quest", "QuestEnabled", function(enabled)
        if enabled then
            StatusLabel.Text = "📜 Quests Ativas"
            QuestSystem:Start()
        else
            StatusLabel.Text = "⚙ Pronto"
        end
    end)
    CreateToggle(QuestPage, "Completar Automaticamente", "AutoComplete")
    CreateDropdown(QuestPage, "Prioridade", "QuestPriority", {"Highest", "Nearest", "Random"})
    
    -- Página Raid
    local RaidPage = Pages[3]
    CreateToggle(RaidPage, "Auto Raid", "RaidEnabled", function(enabled)
        if enabled then
            StatusLabel.Text = "🏰 Raids Ativas"
            RaidSystem:Start()
        else
            StatusLabel.Text = "⚙ Pronto"
        end
    end)
    CreateDropdown(RaidPage, "Tipo de Raid", "RaidType", {"All", "Specific"})
    CreateDropdown(RaidPage, "Dificuldade", "RaidDifficulty", {"Easy", "Normal", "Hard"})
    
    -- Página Chests
    local ChestPage = Pages[4]
    CreateToggle(ChestPage, "Auto Chest", "ChestEnabled", function(enabled)
        if enabled then
            StatusLabel.Text = "📦 Coletando Chests"
            ChestSystem:Start()
        else
            StatusLabel.Text = "⚙ Pronto"
        end
    end)
    CreateSlider(ChestPage, "Alcance Chests", "ChestRange", 100, 1000, 500)
    CreateToggle(ChestPage, "Coleta Automática", "AutoCollect")
    
    -- Página Teleports
    local TeleportPage = Pages[5]
    local locations = {}
    for locationName, _ in pairs(TeleportSystem.Locations) do
        table.insert(locations, locationName)
    end
    table.sort(locations)
    
    for _, location in ipairs(locations) do
        CreateButton(TeleportPage, "Teleportar para " .. location, function()
            TeleportSystem:TeleportTo(location)
        end)
    end
    
    -- Página Settings
    local SettingsPage = Pages[6]
    CreateToggle(SettingsPage, "Anti-AFK", "AntiAFK", function(enabled)
        if enabled then
            AntiAFKSystem:Start()
        end
    end)
    CreateDropdown(SettingsPage, "Método AFK", "AFKMethod", {"Jump", "Move", "Chat"})
    CreateSlider(SettingsPage, "Distância de Render", "RenderDistance", 50, 500, 200)
    CreateToggle(SettingsPage, "Gráficos Baixos", "LowGraphics", function(enabled)
        PerformanceSystem:OptimizeGraphics()
    end)
    CreateButton(SettingsPage, "Salvar Configurações", function()
        SaveManager:Save()
        NotificationSystem:Create("Sucesso", "Configurações salvas!", 2, "success")
    end)
    CreateButton(SettingsPage, "Resetar Configurações", function()
        for key, value in pairs(Settings) do
            if typeof(value) == "boolean" then
                Settings[key] = false
            end
        end
        SaveManager:Save()
        NotificationSystem:Create("Reset", "Configurações resetadas!", 2, "warning")
    end)
    
    -- Sistema de arrastar
    local dragging = false
    local dragStart
    local startPos
    
    TitleBar.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = true
            dragStart = input.Position
            startPos = MainFrame.Position
        end
    end)
    
    TitleBar.InputEnded:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1 then
            dragging = false
        end
    end)
    
    UserInputService.InputChanged:Connect(function(input)
        if dragging and input.UserInputType == Enum.UserInputType.MouseMovement then
            local delta = input.Position - dragStart
            MainFrame.Position = UDim2.new(
                startPos.X.Scale,
                startPos.X.Offset + delta.X,
                startPos.Y.Scale,
                startPos.Y.Offset + delta.Y
            )
        end
    end)
    
    -- Botões da barra de título
    MinimizeButton.MouseButton1Click:Connect(function()
        Settings.Minimized = not Settings.Minimized
        
        for _, page in ipairs(Pages) do
            page.Visible = false
        end
        
        if Settings.Minimized then
            MainFrame.Size = UDim2.new(0, 600, 0, 80)
        else
            MainFrame.Size = UDim2.new(0, 600, 0, 400)
            Pages[1].Visible = true
        end
    end)
    
    CloseButton.MouseButton1Click:Connect(function()
        Blur:Destroy()
        ScreenGui:Destroy()
        NotificationSystem:Create("Fechado", "UI fechada com sucesso", 2, "info")
    end)
    
    -- Sistema de Notificações na UI
    spawn(function()
        while ScreenGui.Parent do
            wait(0.5)
            
            -- Remover notificações antigas da UI se existirem
            local notificationFrames = ScreenGui:FindFirstChild("Notifications")
            if notificationFrames then
                notificationFrames:ClearAllChildren()
                
                for _, notification in ipairs(Notifications) do
                    local elapsed = tick() - notification.CreatedAt
                    if elapsed < notification.Duration then
                        local NotifFrame = Instance.new("Frame")
                        NotifFrame.Size = UDim2.new(0, 200, 0, 50)
                        NotifFrame.Position = UDim2.new(1, -210, 1, -100)
                        NotifFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
                        NotifFrame.BackgroundTransparency = 0.1
                        NotifFrame.BorderSizePixel = 0
                        NotifFrame.Parent = notificationFrames
                        
                        local NotifTitle = Instance.new("TextLabel")
                        NotifTitle.Size = UDim2.new(1, -20, 0, 20)
                        NotifTitle.Position = UDim2.new(0, 10, 0, 5)
                        NotifTitle.BackgroundTransparency = 1
                        NotifTitle.Text = notification.Title
                        NotifTitle.TextColor3 = Color3.fromRGB(255, 255, 255)
                        NotifTitle.TextSize = 13
                        NotifTitle.Font = Enum.Font.GothamBold
                        NotifTitle.TextXAlignment = Enum.TextXAlignment.Left
                        NotifTitle.Parent = NotifFrame
                        
                        local NotifMessage = Instance.new("TextLabel")
                        NotifMessage.Size = UDim2.new(1, -20, 0, 15)
                        NotifMessage.Position = UDim2.new(0, 10, 0, 25)
                        NotifMessage.BackgroundTransparency = 1
                        NotifMessage.Text = notification.Message
                        NotifMessage.TextColor3 = Color3.fromRGB(200, 200, 200)
                        NotifMessage.TextSize = 11
                        NotifMessage.Font = Enum.Font.Gotham
                        NotifMessage.TextXAlignment = Enum.TextXAlignment.Left
                        NotifMessage.Parent = NotifFrame
                    end
                end
            end
        end
    end)
    
    return ScreenGui
end

-- Inicialização do Script
local function Initialize()
    print("=":rep(50))
    print(Script.Name .. " v" .. Script.Version)
    print("Carregando sistemas...")
    print("=":rep(50))
    
    -- Carregar configurações salvas
    SaveManager:Load()
    
    -- Iniciar sistemas base
    ProtectionSystem:AntiCrash()
    
    -- Criar UI
    local UI = CreateModernUI()
    
    -- Iniciar sistemas baseados em configurações
    if Settings.AntiAFK then
        AntiAFKSystem:Start()
    end
    
    if Settings.FarmEnabled then
        FarmSystem:Start()
    end
    
    if Settings.QuestEnabled then
        QuestSystem:Start()
    end
    
    if Settings.RaidEnabled then
        RaidSystem:Start()
    end
    
    if Settings.ChestEnabled then
        ChestSystem:Start()
    end
    
    if Settings.LowGraphics then
        PerformanceSystem:OptimizeGraphics()
    end
    
    -- Notificação de carregamento
    NotificationSystem:Create(
        "Carregado",
        Script.Name .. " v" .. Script.Version .. " carregado com sucesso!",
        3,
        "success"
    )
    
    -- Reconectar se o personagem mudar
    Player.CharacterAdded:Connect(function(char)
        Character = char
        HumanoidRootPart = char:WaitForChild("HumanoidRootPart")
        Humanoid = char:WaitForChild("Humanoid")
        
        -- Reiniciar sistemas
        if Settings.FarmEnabled then
            FarmSystem:Stop()
            FarmSystem:Start()
        end
    end)
    
    print("✅ Script carregado com sucesso!")
    print("=":rep(50))
end

-- Executar
Initialize()

-- Gerar loadstring
local loadstring_code = [[
    loadstring(game:HttpGet("https://raw.githubusercontent.com/SEU_USERNAME/SEU_REPOSITORIO/main/KaizenAutoFarm.lua"))()
]]

print("\n📦 Loadstring do Script:")
print("loadstring(game:HttpGet('https://raw.githubusercontent.com/SEU_USERNAME/SEU_REPOSITORIO/main/KaizenAutoFarm.lua'))()")