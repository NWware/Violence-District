local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Teams = game:GetService("Teams")
local ContextActionService = game:GetService("ContextActionService")

local Camera = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer
local _Tick = tick

if not Drawing then
    warn("[NeverWare] Drawing API not found")
    return
end

local Settings = {
    ESP = true,
    Highlights = true,
    Fullbright = false,
    AntiAFK = true,
    ShowHealth = true,
    ShowDistance = true,
    ShowRole = true,
    Watermark = true,
    Freecam = false,
    FreecamSpeed = 1,
    FreecamSensitivity = 0.3,
    
    Filter = {
        Players = true,
        Generators = true,
        Hooks = true,
        Exits = true,
        Pallets = true,
        Items = true,
        Windows = true,
    },
    
    FontSize = 14,
    HealthFontSize = 15,
    GeneratorFontSize = 22,
    MaxRenderDist = 600,
    
    Colors = {
        Survivor = {Fill = Color3.fromRGB(30, 180, 80), Outline = Color3.fromRGB(120, 255, 150)},
        Killer = {Fill = Color3.fromRGB(220, 20, 20), Outline = Color3.fromRGB(255, 80, 80)},
        Generator = {Fill = Color3.fromRGB(150, 70, 220), Outline = Color3.fromRGB(200, 140, 255)},
        Hook = {Fill = Color3.fromRGB(200, 40, 40), Outline = Color3.fromRGB(255, 100, 100)},
        Exit = {Fill = Color3.fromRGB(50, 220, 100), Outline = Color3.fromRGB(120, 255, 150)},
        Pallet = {Fill = Color3.fromRGB(220, 150, 50), Outline = Color3.fromRGB(255, 210, 120)},
        Item = {Fill = Color3.fromRGB(80, 255, 180), Outline = Color3.fromRGB(180, 255, 220)},
        Window = {Fill = Color3.fromRGB(255, 255, 255), Outline = Color3.fromRGB(255, 255, 255)},
    }
}

local ESP_Cache = {}
local Highlight_Cache = {}
local Generator_Data = {}
local Connections = {}
local ScriptUnloaded = false

local HL_TAG = "nw_" .. tostring(math.random(100000, 999999))

local Freecam = {
    Active = false,
    Connection = nil,
    SavedCameraType = nil,
    SavedCameraSubject = nil,
    SavedWalkSpeed = nil,
    SavedJumpPower = nil,
    Keys = {W = false, A = false, S = false, D = false, E = false, Q = false},
    RotX = 0,
    RotY = 0,
}

local FC_ACTION = "NW_FreecamSink_" .. tostring(math.random(10000, 99999))

local function IsAlive(character)
    if not character then return false end
    local hum = character:FindFirstChildOfClass("Humanoid")
    return hum and hum.Health > 0
end

local function GetRootPart(character)
    return character and (character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Torso") or character.PrimaryPart)
end

local function GetHumanoid(character)
    return character and character:FindFirstChildOfClass("Humanoid")
end

local function DistanceFrom(pos)
    local root = GetRootPart(LocalPlayer.Character)
    if not root then return math.huge end
    return (root.Position - pos).Magnitude
end

local function IsInLobby(obj)
    local lobby = Workspace:FindFirstChild("Lobby") or Workspace:FindFirstChild("lobby")
    return lobby and obj:IsDescendantOf(lobby)
end

local function GetModelCenter(model)
    if model:IsA("Model") then
        if model.PrimaryPart then
            return model.PrimaryPart.Position
        end
        local cf = model:GetBoundingBox()
        return cf.Position
    elseif model:IsA("BasePart") then
        return model.Position
    end
    return nil
end

local function GetCharacterBottom(character)
    if not character then return nil end
    local root = GetRootPart(character)
    if not root then return nil end
    local hum = GetHumanoid(character)
    local hipHeight = 2
    if hum then hipHeight = hum.HipHeight end
    return root.Position - Vector3.new(0, hipHeight + 1, 0)
end

local function GetCharacterTop(character)
    if not character then return nil end
    local head = character:FindFirstChild("Head")
    local root = GetRootPart(character)
    if head then
        return head.Position + Vector3.new(0, 1, 0)
    elseif root then
        return root.Position + Vector3.new(0, 3, 0)
    end
    return nil
end

local function RandomID()
    return HttpService:GenerateGUID(false)
end

local function GetSafeGui()
    local s, r = pcall(function() return gethui() end)
    if s and r then return r end
    if LocalPlayer:FindFirstChild("PlayerGui") then return LocalPlayer.PlayerGui end
    return game:GetService("CoreGui")
end

local function IsKiller(player)
    if not player then return false end
    local killerTeam = Teams:FindFirstChild("Killer")
    if killerTeam and player.Team == killerTeam then
        return true
    end
    if player.Team then
        local teamName = player.Team.Name:lower()
        if teamName == "killer" or teamName:find("killer") then
            return true
        end
    end
    return false
end

local function CreateTextLabel(size)
    local text = Drawing.new("Text")
    text.Visible = false
    text.Center = true
    text.Outline = true
    text.Font = 2
    text.Size = size or Settings.FontSize
    text.Color = Color3.new(1, 1, 1)
    return text
end

local function FreezeCharacter()
    local char = LocalPlayer.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hum then
        Freecam.SavedWalkSpeed = hum.WalkSpeed
        Freecam.SavedJumpPower = hum.JumpPower
        hum.WalkSpeed = 0
        hum.JumpPower = 0
    end
    
    ContextActionService:BindAction(FC_ACTION, function()
        return Enum.ContextActionResult.Sink
    end, false,
        Enum.PlayerActions.CharacterForward,
        Enum.PlayerActions.CharacterBackward,
        Enum.PlayerActions.CharacterLeft,
        Enum.PlayerActions.CharacterRight,
        Enum.PlayerActions.CharacterJump,
        Enum.KeyCode.W,
        Enum.KeyCode.A,
        Enum.KeyCode.S,
        Enum.KeyCode.D,
        Enum.KeyCode.Space
    )
end

local function UnfreezeCharacter()
    local char = LocalPlayer.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then
            if Freecam.SavedWalkSpeed then
                hum.WalkSpeed = Freecam.SavedWalkSpeed
            else
                hum.WalkSpeed = 16
            end
            if Freecam.SavedJumpPower then
                hum.JumpPower = Freecam.SavedJumpPower
            else
                hum.JumpPower = 50
            end
        end
    end
    
    pcall(function()
        ContextActionService:UnbindAction(FC_ACTION)
    end)
end

local function StartFreecam()
    if Freecam.Active then return end
    Freecam.Active = true
    
    Freecam.SavedCameraType = Camera.CameraType
    Freecam.SavedCameraSubject = Camera.CameraSubject
    
    local look = Camera.CFrame.LookVector
    Freecam.RotY = math.asin(-look.Y)
    Freecam.RotX = math.atan2(look.X, look.Z)
    
    Camera.CameraType = Enum.CameraType.Scriptable
    Camera.CameraSubject = nil
    UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
    UserInputService.MouseIconEnabled = false
    
    FreezeCharacter()
    
    Freecam.Keys = {W = false, A = false, S = false, D = false, E = false, Q = false}
    
    Freecam.Connection = RunService.RenderStepped:Connect(function()
        if not Freecam.Active then return end
        
        local delta = UserInputService:GetMouseDelta()
        Freecam.RotX = Freecam.RotX - delta.X * Settings.FreecamSensitivity * 0.01
        Freecam.RotY = math.clamp(Freecam.RotY - delta.Y * Settings.FreecamSensitivity * 0.01, -math.rad(89), math.rad(89))
        
        local rotation = CFrame.fromEulerAnglesYXZ(Freecam.RotY, Freecam.RotX, 0)
        
        local speed = Settings.FreecamSpeed
        local move = Vector3.new(0, 0, 0)
        local camCF = CFrame.new(Camera.CFrame.Position) * rotation
        
        if Freecam.Keys.W then move = move + camCF.LookVector * speed end
        if Freecam.Keys.S then move = move - camCF.LookVector * speed end
        if Freecam.Keys.D then move = move + camCF.RightVector * speed end
        if Freecam.Keys.A then move = move - camCF.RightVector * speed end
        if Freecam.Keys.E then move = move + Vector3.new(0, speed, 0) end
        if Freecam.Keys.Q then move = move - Vector3.new(0, speed, 0) end
        
        Camera.CFrame = CFrame.new(Camera.CFrame.Position + move) * rotation
        Camera.CameraType = Enum.CameraType.Scriptable
        UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
    end)
end

local function StopFreecam()
    if not Freecam.Active then return end
    Freecam.Active = false
    
    if Freecam.Connection then
        Freecam.Connection:Disconnect()
        Freecam.Connection = nil
    end
    
    Freecam.Keys = {W = false, A = false, S = false, D = false, E = false, Q = false}
    
    UnfreezeCharacter()
    
    Camera.CameraType = Enum.CameraType.Custom
    
    local hum = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
    if hum then
        Camera.CameraSubject = hum
    end
    
    UserInputService.MouseBehavior = Enum.MouseBehavior.Default
    UserInputService.MouseIconEnabled = true
    
    task.delay(0.1, function()
        if not Freecam.Active then
            UserInputService.MouseBehavior = Enum.MouseBehavior.Default
            UserInputService.MouseIconEnabled = true
        end
    end)
end

local function ToggleFreecam()
    if Freecam.Active then
        StopFreecam()
    else
        StartFreecam()
    end
end

table.insert(Connections, UserInputService.InputBegan:Connect(function(input, processed)
    if processed and not Freecam.Active then return end
    
    if input.KeyCode == Enum.KeyCode.Z and Settings.Freecam then
        ToggleFreecam()
        return
    end
    
    if Freecam.Active then
        if input.KeyCode == Enum.KeyCode.W then Freecam.Keys.W = true end
        if input.KeyCode == Enum.KeyCode.A then Freecam.Keys.A = true end
        if input.KeyCode == Enum.KeyCode.S then Freecam.Keys.S = true end
        if input.KeyCode == Enum.KeyCode.D then Freecam.Keys.D = true end
        if input.KeyCode == Enum.KeyCode.E then Freecam.Keys.E = true end
        if input.KeyCode == Enum.KeyCode.Q then Freecam.Keys.Q = true end
    end
end))

table.insert(Connections, UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.W then Freecam.Keys.W = false end
    if input.KeyCode == Enum.KeyCode.A then Freecam.Keys.A = false end
    if input.KeyCode == Enum.KeyCode.S then Freecam.Keys.S = false end
    if input.KeyCode == Enum.KeyCode.D then Freecam.Keys.D = false end
    if input.KeyCode == Enum.KeyCode.E then Freecam.Keys.E = false end
    if input.KeyCode == Enum.KeyCode.Q then Freecam.Keys.Q = false end
end))

local WM = {
    Bg = Drawing.new("Square"),
    Accent = Drawing.new("Square"),
    L1 = Drawing.new("Text"),
    L2 = Drawing.new("Text"),
    L3 = Drawing.new("Text"),
}

WM.Bg.Filled = true
WM.Bg.Color = Color3.fromRGB(15, 15, 20)
WM.Bg.Transparency = 0.15

WM.Accent.Filled = true
WM.Accent.Color = Color3.fromRGB(255, 150, 200)
WM.Accent.Transparency = 0

for _, key in ipairs({"L1", "L2", "L3"}) do
    WM[key].Size = 16
    WM[key].Font = Drawing.Fonts.Plex
    WM[key].Outline = true
    WM[key].OutlineColor = Color3.new(0, 0, 0)
end
WM.L1.Color = Color3.new(1, 1, 1)
WM.L2.Color = Color3.fromRGB(255, 150, 200)
WM.L3.Color = Color3.fromRGB(150, 150, 160)

task.spawn(function()
    while not ScriptUnloaded do
        if Settings.Watermark then
            WM.L1.Text = "Never"
            WM.L1.Position = Vector2.new(18, 18)
            
            local w1 = WM.L1.TextBounds.X
            WM.L2.Text = "Ware VD"
            WM.L2.Position = Vector2.new(18 + w1, 18)
            
            local w2 = WM.L2.TextBounds.X
            
            local ping = "?"
            pcall(function()
                ping = tostring(math.floor(LocalPlayer:GetNetworkPing() * 1000))
            end)
            
            local fps = math.floor(1 / RunService.RenderStepped:Wait())
            local freecamStatus = Freecam.Active and " | FREECAM" or ""
            
            WM.L3.Text = " | " .. os.date("%H:%M:%S") .. " | " .. fps .. " FPS | " .. ping .. "ms" .. freecamStatus
            WM.L3.Position = Vector2.new(18 + w1 + w2, 18)
            
            local totalW = w1 + w2 + WM.L3.TextBounds.X + 16
            WM.Bg.Size = Vector2.new(totalW, 26)
            WM.Bg.Position = Vector2.new(10, 10)
            WM.Accent.Size = Vector2.new(totalW, 2)
            WM.Accent.Position = Vector2.new(10, 10)
            
            for _, v in pairs(WM) do v.Visible = true end
        else
            for _, v in pairs(WM) do v.Visible = false end
        end
        task.wait(0.5)
    end
end)

local function SetupPlayerESP(player)
    if player == LocalPlayer then return end
    if ESP_Cache[player] then return end
    
    local esp = {
        NameTag = CreateTextLabel(Settings.FontSize),
        HealthText = CreateTextLabel(Settings.HealthFontSize),
        DistanceTag = CreateTextLabel(11),
        Highlight = Instance.new("Highlight"),
    }
    
    esp.Highlight.Name = HL_TAG
    esp.Highlight.FillTransparency = 0.55
    esp.Highlight.OutlineTransparency = 0
    esp.Highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    esp.Highlight.Enabled = false
    
    ESP_Cache[player] = esp
end

local function CleanupPlayerESP(player)
    local esp = ESP_Cache[player]
    if not esp then return end
    pcall(function()
        esp.NameTag:Remove()
        esp.HealthText:Remove()
        esp.DistanceTag:Remove()
        esp.Highlight:Destroy()
    end)
    ESP_Cache[player] = nil
end

local function UpdatePlayerESP()
    if not Settings.ESP or not Settings.Filter.Players then
        for _, esp in pairs(ESP_Cache) do
            esp.NameTag.Visible = false
            esp.HealthText.Visible = false
            esp.DistanceTag.Visible = false
            esp.Highlight.Enabled = false
        end
        return
    end
    
    for player, esp in pairs(ESP_Cache) do
        local char = player.Character
        local root = GetRootPart(char)
        local hum = GetHumanoid(char)
        
        if not IsAlive(char) or not root then
            esp.NameTag.Visible = false
            esp.HealthText.Visible = false
            esp.DistanceTag.Visible = false
            esp.Highlight.Enabled = false
            continue
        end
        
        local topPos = GetCharacterTop(char)
        local bottomPos = GetCharacterBottom(char)
        if not topPos or not bottomPos then
            esp.NameTag.Visible = false
            esp.HealthText.Visible = false
            esp.DistanceTag.Visible = false
            esp.Highlight.Enabled = false
            continue
        end
        
        local dist = DistanceFrom(root.Position)
        if dist > Settings.MaxRenderDist then
            esp.NameTag.Visible = false
            esp.HealthText.Visible = false
            esp.DistanceTag.Visible = false
            esp.Highlight.Enabled = false
            continue
        end
        
        local topScreen, topOn = Camera:WorldToViewportPoint(topPos)
        local bottomScreen, bottomOn = Camera:WorldToViewportPoint(bottomPos)
        
        local isKiller = IsKiller(player)
        local colors = isKiller and Settings.Colors.Killer or Settings.Colors.Survivor
        
        if esp.Highlight.Parent ~= char then
            esp.Highlight.Parent = char
        end
        esp.Highlight.FillColor = colors.Fill
        esp.Highlight.OutlineColor = colors.Outline
        esp.Highlight.Enabled = Settings.Highlights
        
        if topOn or bottomOn then
            local roleSuffix = ""
            if Settings.ShowRole and isKiller then
                roleSuffix = " [KILLER]"
            end
            esp.NameTag.Text = player.DisplayName .. roleSuffix
            esp.NameTag.Position = Vector2.new(topScreen.X, topScreen.Y - 18)
            esp.NameTag.Color = isKiller and Color3.fromRGB(255, 100, 100) or Color3.new(1, 1, 1)
            esp.NameTag.Visible = true
            
            if Settings.ShowHealth and hum then
                local hp = math.floor(hum.Health)
                local maxHp = math.floor(hum.MaxHealth)
                local hpPct = hum.Health / hum.MaxHealth
                
                esp.HealthText.Text = string.format("%d/%d HP", hp, maxHp)
                esp.HealthText.Position = Vector2.new(bottomScreen.X, bottomScreen.Y + 6)
                
                if hpPct > 0.6 then
                    esp.HealthText.Color = Color3.fromRGB(100, 255, 100)
                elseif hpPct > 0.3 then
                    esp.HealthText.Color = Color3.fromRGB(255, 220, 50)
                else
                    esp.HealthText.Color = Color3.fromRGB(255, 80, 80)
                end
                esp.HealthText.Visible = true
            else
                esp.HealthText.Visible = false
            end
            
            if Settings.ShowDistance then
                local yOffset = Settings.ShowHealth and 22 or 6
                esp.DistanceTag.Text = string.format("[%dm]", math.floor(dist))
                esp.DistanceTag.Position = Vector2.new(bottomScreen.X, bottomScreen.Y + yOffset)
                esp.DistanceTag.Color = Color3.fromRGB(180, 180, 180)
                esp.DistanceTag.Visible = true
            else
                esp.DistanceTag.Visible = false
            end
        else
            esp.NameTag.Visible = false
            esp.HealthText.Visible = false
            esp.DistanceTag.Visible = false
        end
    end
end

local function CreateHighlight(target, colorSet)
    if not target or Highlight_Cache[target] then return end
    if IsInLobby(target) then return end
    
    for _, child in ipairs(target:GetChildren()) do
        if child:IsA("Highlight") and child.Name ~= HL_TAG then
            child:Destroy()
        end
    end
    
    local hl = Instance.new("Highlight")
    hl.Name = HL_TAG
    hl.FillColor = colorSet.Fill
    hl.OutlineColor = colorSet.Outline
    hl.FillTransparency = 0.5
    hl.OutlineTransparency = 0
    hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
    hl.Adornee = target
    hl.Parent = target
    
    Highlight_Cache[target] = {Highlight = hl, ColorSet = colorSet}
end

local function SetupGeneratorTracker(generatorModel)
    if not Settings.Filter.Generators then return end
    if Generator_Data[generatorModel] then return end
    
    local progress = generatorModel:GetAttribute("RepairProgress")
    if progress == nil then return end
    
    local label = CreateTextLabel(Settings.GeneratorFontSize)
    
    Generator_Data[generatorModel] = {
        Label = label,
        Model = generatorModel,
        Progress = progress,
    }
    
    Generator_Data[generatorModel].Listener = generatorModel:GetAttributeChangedSignal("RepairProgress"):Connect(function()
        local data = Generator_Data[generatorModel]
        if data then
            data.Progress = generatorModel:GetAttribute("RepairProgress") or 0
        end
    end)
end

local function UpdateGeneratorLabels()
    if not Settings.ESP or not Settings.Filter.Generators then
        for _, data in pairs(Generator_Data) do
            data.Label.Visible = false
        end
        return
    end
    
    for model, data in pairs(Generator_Data) do
        if not data.Model or not data.Model.Parent then
            pcall(function()
                data.Label:Remove()
                if data.Listener then data.Listener:Disconnect() end
            end)
            Generator_Data[model] = nil
            continue
        end
        
        local genPos = GetModelCenter(data.Model)
        if not genPos then
            data.Label.Visible = false
            continue
        end
        
        local dist = DistanceFrom(genPos)
        if dist > Settings.MaxRenderDist then
            data.Label.Visible = false
            continue
        end
        
        local worldPos = genPos + Vector3.new(0, 5, 0)
        local screenPos, onScreen = Camera:WorldToViewportPoint(worldPos)
        
        if onScreen then
            local val = math.floor(data.Progress or 0)
            
            data.Label.Size = Settings.GeneratorFontSize
            data.Label.Position = Vector2.new(screenPos.X, screenPos.Y)
            
            if val >= 100 then
                data.Label.Text = "Done"
                data.Label.Color = Color3.fromRGB(50, 255, 100)
            elseif val >= 41 then
                data.Label.Text = val .. "%"
                data.Label.Color = Color3.fromRGB(255, 230, 50)
            else
                data.Label.Text = val .. "%"
                data.Label.Color = Color3.fromRGB(255, 80, 80)
            end
            
            data.Label.Visible = true
        else
            data.Label.Visible = false
        end
    end
end

local function HighlightGateModel(gateModel)
    if Highlight_Cache[gateModel] then return end
    CreateHighlight(gateModel, Settings.Colors.Exit)
end

local function ScanWorldObjects()
    if not Settings.Highlights then return end
    
    for _, obj in ipairs(Workspace:GetDescendants()) do
        local name = obj.Name
        local nameLower = name:lower()
        
        if nameLower:find("crate") or nameLower:find("wood") or nameLower:find("locker") or nameLower:find("closet") then
            continue
        end
        
        if Settings.Filter.Generators and obj:GetAttribute("RepairProgress") ~= nil then
            SetupGeneratorTracker(obj)
            CreateHighlight(obj, Settings.Colors.Generator)
            continue
        end
        
        if Settings.Filter.Generators and nameLower:find("generator") and (obj:IsA("Model") or obj:IsA("BasePart")) then
            if obj:GetAttribute("RepairProgress") ~= nil then
                SetupGeneratorTracker(obj)
            end
            CreateHighlight(obj, Settings.Colors.Generator)
            continue
        end
        
        if Settings.Filter.Hooks and nameLower:find("hook") and not nameLower:find("hooksmeat") then
            if obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("MeshPart") then
                CreateHighlight(obj, Settings.Colors.Hook)
                continue
            end
        end
        
        if Settings.Filter.Exits then
            if name == "Gate" and obj:IsA("Model") then
                HighlightGateModel(obj)
                continue
            end
        end
        
        if Settings.Filter.Windows then
            if name == "Window" and obj:IsA("Model") then
                CreateHighlight(obj, Settings.Colors.Window)
                continue
            end
        end
        
        if Settings.Filter.Pallets then
            if name == "Palletwrong" and obj:IsA("Model") then
                CreateHighlight(obj, Settings.Colors.Pallet)
                continue
            end
        end
        
        if Settings.Filter.Items then
            if name == "Key" or name == "Medkit" or name == "Flashlight" or name == "Toolbox" or
               name == "key" or name == "medkit" or name == "flashlight" or name == "toolbox" then
                if obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("MeshPart") then
                    CreateHighlight(obj, Settings.Colors.Item)
                    continue
                end
            end
        end
    end
end

local OriginalLighting = {}

local function EnableFullbright()
    OriginalLighting.Ambient = Lighting.Ambient
    OriginalLighting.Brightness = Lighting.Brightness
    OriginalLighting.FogEnd = Lighting.FogEnd
    OriginalLighting.FogStart = Lighting.FogStart
    OriginalLighting.GlobalShadows = Lighting.GlobalShadows
    OriginalLighting.OutdoorAmbient = Lighting.OutdoorAmbient
    
    Lighting.Ambient = Color3.new(1, 1, 1)
    Lighting.Brightness = 2
    Lighting.FogEnd = 100000
    Lighting.FogStart = 100000
    Lighting.GlobalShadows = false
    Lighting.OutdoorAmbient = Color3.new(1, 1, 1)
    
    for _, effect in ipairs(Lighting:GetDescendants()) do
        if effect:IsA("BlurEffect") or effect:IsA("ColorCorrectionEffect") or effect:IsA("AtmosphereEffect") then
            if not effect:GetAttribute("nw_orig") then
                effect:SetAttribute("nw_orig", effect.Enabled)
            end
            effect.Enabled = false
        end
    end
end

local function DisableFullbright()
    for prop, val in pairs(OriginalLighting) do
        pcall(function() Lighting[prop] = val end)
    end
    for _, effect in ipairs(Lighting:GetDescendants()) do
        if effect:IsA("BlurEffect") or effect:IsA("ColorCorrectionEffect") or effect:IsA("AtmosphereEffect") then
            local orig = effect:GetAttribute("nw_orig")
            if orig ~= nil then effect.Enabled = orig end
        end
    end
end

local function SetupAntiAFK()
    local VirtualUser = game:GetService("VirtualUser")
    table.insert(Connections, LocalPlayer.Idled:Connect(function()
        if Settings.AntiAFK then
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end
    end))
end

local Library = {}
local MainScreen

do
    local Theme = {
        Glass = Color3.fromRGB(20, 20, 30),
        GlassLight = Color3.fromRGB(35, 35, 50),
        GlassBorder = Color3.fromRGB(60, 60, 80),
        Pink = Color3.fromRGB(255, 150, 200),
        Text = Color3.fromRGB(255, 255, 255),
        TextDim = Color3.fromRGB(160, 160, 180),
        TextMuted = Color3.fromRGB(100, 100, 120),
        Success = Color3.fromRGB(100, 255, 160),
        Error = Color3.fromRGB(255, 100, 120),
    }

    local Screen = Instance.new("ScreenGui")
    Screen.Name = RandomID()
    Screen.Parent = GetSafeGui()
    Screen.IgnoreGuiInset = true
    Screen.ResetOnSpawn = false
    Screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    MainScreen = Screen

    function Library:CreateWindow(Name)
        local Win = {}

        local Main = Instance.new("Frame", Screen)
        Main.Size = UDim2.new(0, 520, 0, 380)
        Main.Position = UDim2.fromScale(0.5, 0.5)
        Main.AnchorPoint = Vector2.new(0.5, 0.5)
        Main.BackgroundColor3 = Theme.Glass
        Main.BackgroundTransparency = 0.08
        Main.BorderSizePixel = 0
        Instance.new("UICorner", Main).CornerRadius = UDim.new(0, 16)

        local MainStroke = Instance.new("UIStroke", Main)
        MainStroke.Color = Theme.GlassBorder
        MainStroke.Thickness = 1
        MainStroke.Transparency = 0.3

        local TopBar = Instance.new("Frame", Main)
        TopBar.Size = UDim2.new(1, 0, 0, 48)
        TopBar.BackgroundColor3 = Theme.GlassLight
        TopBar.BackgroundTransparency = 0.4
        TopBar.BorderSizePixel = 0
        Instance.new("UICorner", TopBar).CornerRadius = UDim.new(0, 16)

        local TopFix = Instance.new("Frame", TopBar)
        TopFix.Size = UDim2.new(1, 0, 0, 16)
        TopFix.Position = UDim2.new(0, 0, 1, -16)
        TopFix.BackgroundColor3 = Theme.GlassLight
        TopFix.BackgroundTransparency = 0.4
        TopFix.BorderSizePixel = 0

        local AccentLine = Instance.new("Frame", TopBar)
        AccentLine.Size = UDim2.new(1, 0, 0, 1)
        AccentLine.Position = UDim2.new(0, 0, 1, -1)
        AccentLine.BorderSizePixel = 0
        AccentLine.BackgroundColor3 = Theme.Pink
        AccentLine.BackgroundTransparency = 0.5

        local TitleContainer = Instance.new("Frame", TopBar)
        TitleContainer.Size = UDim2.new(0, 160, 0, 48)
        TitleContainer.Position = UDim2.new(0, 16, 0, 0)
        TitleContainer.BackgroundTransparency = 1

        local TitleNever = Instance.new("TextLabel", TitleContainer)
        TitleNever.Size = UDim2.new(0, 55, 1, 0)
        TitleNever.BackgroundTransparency = 1
        TitleNever.Text = "Never"
        TitleNever.Font = Enum.Font.GothamBlack
        TitleNever.TextSize = 18
        TitleNever.TextColor3 = Theme.Text
        TitleNever.TextXAlignment = Enum.TextXAlignment.Left

        local TitleWare = Instance.new("TextLabel", TitleContainer)
        TitleWare.Size = UDim2.new(0, 80, 1, 0)
        TitleWare.Position = UDim2.new(0, 55, 0, 0)
        TitleWare.BackgroundTransparency = 1
        TitleWare.Text = "Ware VD"
        TitleWare.Font = Enum.Font.GothamBlack
        TitleWare.TextSize = 18
        TitleWare.TextColor3 = Theme.Pink
        TitleWare.TextXAlignment = Enum.TextXAlignment.Left

        local UserPanel = Instance.new("Frame", TopBar)
        UserPanel.Size = UDim2.new(0, 180, 0, 34)
        UserPanel.Position = UDim2.new(1, -230, 0.5, 0)
        UserPanel.AnchorPoint = Vector2.new(0, 0.5)
        UserPanel.BackgroundColor3 = Theme.Glass
        UserPanel.BackgroundTransparency = 0.5
        UserPanel.BorderSizePixel = 0
        Instance.new("UICorner", UserPanel).CornerRadius = UDim.new(0, 10)
        Instance.new("UIStroke", UserPanel).Color = Theme.GlassBorder

        local AvatarContainer = Instance.new("Frame", UserPanel)
        AvatarContainer.Size = UDim2.new(0, 26, 0, 26)
        AvatarContainer.Position = UDim2.new(0, 4, 0.5, 0)
        AvatarContainer.AnchorPoint = Vector2.new(0, 0.5)
        AvatarContainer.BackgroundTransparency = 1
        Instance.new("UICorner", AvatarContainer).CornerRadius = UDim.new(1, 0)

        local AvatarImage = Instance.new("ImageLabel", AvatarContainer)
        AvatarImage.Size = UDim2.new(1, 0, 1, 0)
        AvatarImage.BackgroundTransparency = 1
        AvatarImage.Image = "rbxthumb://type=AvatarHeadShot&id=" .. LocalPlayer.UserId .. "&w=150&h=150"
        Instance.new("UICorner", AvatarImage).CornerRadius = UDim.new(1, 0)

        local DisplayName = Instance.new("TextLabel", UserPanel)
        DisplayName.Size = UDim2.new(0, 140, 1, 0)
        DisplayName.Position = UDim2.new(0, 36, 0, 0)
        DisplayName.BackgroundTransparency = 1
        DisplayName.Text = LocalPlayer.DisplayName
        DisplayName.Font = Enum.Font.GothamBold
        DisplayName.TextSize = 12
        DisplayName.TextColor3 = Theme.Text
        DisplayName.TextXAlignment = Enum.TextXAlignment.Left

        local CloseBtn = Instance.new("TextButton", TopBar)
        CloseBtn.Size = UDim2.new(0, 32, 0, 32)
        CloseBtn.Position = UDim2.new(1, -44, 0.5, 0)
        CloseBtn.AnchorPoint = Vector2.new(0, 0.5)
        CloseBtn.BackgroundColor3 = Theme.Error
        CloseBtn.BackgroundTransparency = 0.8
        CloseBtn.Text = "×"
        CloseBtn.TextColor3 = Theme.Error
        CloseBtn.Font = Enum.Font.GothamBold
        CloseBtn.TextSize = 20
        CloseBtn.AutoButtonColor = false
        Instance.new("UICorner", CloseBtn).CornerRadius = UDim.new(0, 8)
        
        CloseBtn.MouseEnter:Connect(function() TweenService:Create(CloseBtn, TweenInfo.new(0.15), {BackgroundTransparency = 0.5}):Play() end)
        CloseBtn.MouseLeave:Connect(function() TweenService:Create(CloseBtn, TweenInfo.new(0.15), {BackgroundTransparency = 0.8}):Play() end)
        CloseBtn.MouseButton1Click:Connect(function() Main.Visible = false end)

        local d, s, p
        TopBar.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then d = true; s = i.Position; p = Main.Position end end)
        UserInputService.InputChanged:Connect(function(i) if d and i.UserInputType == Enum.UserInputType.MouseMovement then Main.Position = UDim2.new(p.X.Scale, p.X.Offset + i.Position.X - s.X, p.Y.Scale, p.Y.Offset + i.Position.Y - s.Y) end end)
        UserInputService.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then d = false end end)

        local Side = Instance.new("Frame", Main)
        Side.Size = UDim2.new(0, 130, 1, -58)
        Side.Position = UDim2.new(0, 8, 0, 52)
        Side.BackgroundColor3 = Theme.GlassLight
        Side.BackgroundTransparency = 0.6
        Side.BorderSizePixel = 0
        Instance.new("UICorner", Side).CornerRadius = UDim.new(0, 12)

        local TabBox = Instance.new("Frame", Side)
        TabBox.Position = UDim2.new(0, 0, 0, 8)
        TabBox.Size = UDim2.new(1, 0, 1, -8)
        TabBox.BackgroundTransparency = 1
        local TBLayout = Instance.new("UIListLayout", TabBox)
        TBLayout.Padding = UDim.new(0, 4)
        TBLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
        Instance.new("UIPadding", TabBox).PaddingTop = UDim.new(0, 4)

        local Content = Instance.new("Frame", Main)
        Content.Name = "Content"
        Content.Position = UDim2.new(0, 146, 0, 56)
        Content.Size = UDim2.new(1, -156, 1, -66)
        Content.BackgroundTransparency = 1

        local Open = true
        table.insert(Connections, UserInputService.InputBegan:Connect(function(i, pr)
            if not pr and i.KeyCode == Enum.KeyCode.End then
                Open = not Open
                Main.Visible = Open
            end
        end))
        
        function Win:Destroy() Screen:Destroy() end

        local firstPage = nil

        function Win:Tab(tabName)
            local t = {}

            local Btn = Instance.new("TextButton", TabBox)
            Btn.Size = UDim2.new(0, 116, 0, 32)
            Btn.BackgroundColor3 = Theme.Glass
            Btn.BackgroundTransparency = 0.7
            Btn.Text = tabName
            Btn.TextColor3 = Theme.TextDim
            Btn.Font = Enum.Font.GothamMedium
            Btn.TextSize = 12
            Btn.AutoButtonColor = false
            Instance.new("UICorner", Btn).CornerRadius = UDim.new(0, 8)

            local Indicator = Instance.new("Frame", Btn)
            Indicator.Name = "Indicator"
            Indicator.Size = UDim2.new(0, 3, 0.6, 0)
            Indicator.Position = UDim2.new(0, 0, 0.2, 0)
            Indicator.BackgroundColor3 = Theme.Pink
            Indicator.BackgroundTransparency = 1
            Indicator.BorderSizePixel = 0
            Instance.new("UICorner", Indicator).CornerRadius = UDim.new(0, 2)

            Btn.MouseEnter:Connect(function()
                if not Btn:GetAttribute("Active") then TweenService:Create(Btn, TweenInfo.new(0.12), {BackgroundTransparency = 0.5}):Play() end
            end)
            Btn.MouseLeave:Connect(function()
                if not Btn:GetAttribute("Active") then TweenService:Create(Btn, TweenInfo.new(0.12), {BackgroundTransparency = 0.7}):Play() end
            end)

            local Page = Instance.new("ScrollingFrame", Content)
            Page.Size = UDim2.fromScale(1, 1)
            Page.Visible = false
            Page.BackgroundTransparency = 1
            Page.ScrollBarThickness = 3
            Page.ScrollBarImageColor3 = Theme.Pink
            Page.ScrollBarImageTransparency = 0.3
            Page.AutomaticCanvasSize = Enum.AutomaticSize.Y
            Page.CanvasSize = UDim2.new(0, 0, 0, 0)
            Instance.new("UIListLayout", Page).Padding = UDim.new(0, 4)
            Instance.new("UIPadding", Page).PaddingRight = UDim.new(0, 8)

            if not firstPage then
                firstPage = true
                Page.Visible = true
                Btn:SetAttribute("Active", true)
                Btn.BackgroundTransparency = 0.4
                Btn.TextColor3 = Theme.Text
                Indicator.BackgroundTransparency = 0
            end

            Btn.MouseButton1Click:Connect(function()
                for _, v in pairs(TabBox:GetChildren()) do
                    if v:IsA("TextButton") then
                        v:SetAttribute("Active", false)
                        TweenService:Create(v, TweenInfo.new(0.12), {BackgroundTransparency = 0.7, TextColor3 = Theme.TextDim}):Play()
                        local ind = v:FindFirstChild("Indicator")
                        if ind then TweenService:Create(ind, TweenInfo.new(0.12), {BackgroundTransparency = 1}):Play() end
                    end
                end
                for _, v in pairs(Content:GetChildren()) do
                    if v:IsA("ScrollingFrame") then v.Visible = false end
                end
                Btn:SetAttribute("Active", true)
                TweenService:Create(Btn, TweenInfo.new(0.12), {BackgroundTransparency = 0.4, TextColor3 = Theme.Text}):Play()
                TweenService:Create(Indicator, TweenInfo.new(0.12), {BackgroundTransparency = 0}):Play()
                Page.Visible = true
            end)

            function t:Toggle(txt, cb, def)
                local on = def or false
                local B = Instance.new("TextButton", Page)
                B.Size = UDim2.new(1, 0, 0, 36)
                B.BackgroundColor3 = Theme.GlassLight
                B.BackgroundTransparency = 0.6
                B.Text = ""
                B.AutoButtonColor = false
                Instance.new("UICorner", B).CornerRadius = UDim.new(0, 8)
                B.MouseEnter:Connect(function() TweenService:Create(B, TweenInfo.new(0.1), {BackgroundTransparency = 0.4}):Play() end)
                B.MouseLeave:Connect(function() TweenService:Create(B, TweenInfo.new(0.1), {BackgroundTransparency = 0.6}):Play() end)
                local L = Instance.new("TextLabel", B)
                L.Text = txt
                L.Size = UDim2.new(1, -70, 1, 0)
                L.Position = UDim2.new(0, 12, 0, 0)
                L.BackgroundTransparency = 1
                L.TextColor3 = Theme.Text
                L.Font = Enum.Font.Gotham
                L.TextSize = 12
                L.TextXAlignment = Enum.TextXAlignment.Left
                local S = Instance.new("Frame", B)
                S.Size = UDim2.new(0, 40, 0, 20)
                S.Position = UDim2.new(1, -52, 0.5, 0)
                S.AnchorPoint = Vector2.new(0, 0.5)
                S.BackgroundColor3 = on and Theme.Pink or Theme.Glass
                S.BackgroundTransparency = 0.3
                Instance.new("UICorner", S).CornerRadius = UDim.new(1, 0)
                local D = Instance.new("Frame", S)
                D.Size = UDim2.new(0, 14, 0, 14)
                D.Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)
                D.AnchorPoint = Vector2.new(0, 0.5)
                D.BackgroundColor3 = Color3.new(1, 1, 1)
                Instance.new("UICorner", D).CornerRadius = UDim.new(1, 0)
                B.MouseButton1Click:Connect(function()
                    on = not on
                    TweenService:Create(D, TweenInfo.new(0.15), {Position = on and UDim2.new(1, -17, 0.5, 0) or UDim2.new(0, 3, 0.5, 0)}):Play()
                    TweenService:Create(S, TweenInfo.new(0.15), {BackgroundColor3 = on and Theme.Pink or Theme.Glass}):Play()
                    cb(on)
                end)
                if def then cb(true) end
            end

            function t:Slider(txt, min, max, def, cb)
                local F = Instance.new("Frame", Page)
                F.Size = UDim2.new(1, 0, 0, 50)
                F.BackgroundColor3 = Theme.GlassLight
                F.BackgroundTransparency = 0.6
                Instance.new("UICorner", F).CornerRadius = UDim.new(0, 8)
                local L = Instance.new("TextLabel", F)
                L.Text = txt
                L.Size = UDim2.new(1, -60, 0, 20)
                L.Position = UDim2.new(0, 12, 0, 6)
                L.BackgroundTransparency = 1
                L.TextColor3 = Theme.Text
                L.Font = Enum.Font.Gotham
                L.TextSize = 12
                L.TextXAlignment = Enum.TextXAlignment.Left
                local V = Instance.new("TextLabel", F)
                V.Text = tostring(def)
                V.Size = UDim2.new(0, 45, 0, 20)
                V.Position = UDim2.new(1, -55, 0, 6)
                V.BackgroundTransparency = 1
                V.TextColor3 = Theme.Pink
                V.Font = Enum.Font.GothamBold
                V.TextSize = 12
                V.TextXAlignment = Enum.TextXAlignment.Right
                local Bar = Instance.new("Frame", F)
                Bar.Size = UDim2.new(1, -24, 0, 6)
                Bar.Position = UDim2.new(0, 12, 0, 34)
                Bar.BackgroundColor3 = Theme.Glass
                Bar.BackgroundTransparency = 0.3
                Instance.new("UICorner", Bar).CornerRadius = UDim.new(1, 0)
                local Fill = Instance.new("Frame", Bar)
                Fill.Size = UDim2.new(math.clamp((def - min) / (max - min), 0, 1), 0, 1, 0)
                Fill.BackgroundColor3 = Theme.Pink
                Fill.BackgroundTransparency = 0.2
                Instance.new("UICorner", Fill).CornerRadius = UDim.new(1, 0)
                local Knob = Instance.new("Frame", Fill)
                Knob.Size = UDim2.new(0, 12, 0, 12)
                Knob.Position = UDim2.new(1, -6, 0.5, 0)
                Knob.AnchorPoint = Vector2.new(0, 0.5)
                Knob.BackgroundColor3 = Color3.new(1, 1, 1)
                Instance.new("UICorner", Knob).CornerRadius = UDim.new(1, 0)
                local T = Instance.new("TextButton", Bar)
                T.Size = UDim2.fromScale(1, 1)
                T.BackgroundTransparency = 1
                T.Text = ""
                local drag = false
                T.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = true end end)
                UserInputService.InputEnded:Connect(function(i) if i.UserInputType == Enum.UserInputType.MouseButton1 then drag = false end end)
                UserInputService.InputChanged:Connect(function(i)
                    if drag and i.UserInputType == Enum.UserInputType.MouseMovement then
                        local pct = math.clamp((i.Position.X - Bar.AbsolutePosition.X) / Bar.AbsoluteSize.X, 0, 1)
                        Fill.Size = UDim2.new(pct, 0, 1, 0)
                        local val = math.floor(min + (max - min) * pct)
                        V.Text = tostring(val)
                        cb(val)
                    end
                end)
                cb(def)
            end

            function t:Label(txt, color)
                local L = Instance.new("TextLabel", Page)
                L.Size = UDim2.new(1, 0, 0, 18)
                L.BackgroundTransparency = 1
                L.Text = "  " .. txt
                L.TextColor3 = color or Theme.TextDim
                L.Font = Enum.Font.GothamMedium
                L.TextSize = 11
                L.TextXAlignment = Enum.TextXAlignment.Left
            end

            function t:Button(txt, cb)
                local B = Instance.new("TextButton", Page)
                B.Size = UDim2.new(1, 0, 0, 34)
                B.BackgroundColor3 = Theme.Pink
                B.BackgroundTransparency = 0.7
                B.Text = txt
                B.TextColor3 = Theme.Text
                B.Font = Enum.Font.GothamMedium
                B.TextSize = 12
                B.AutoButtonColor = false
                Instance.new("UICorner", B).CornerRadius = UDim.new(0, 8)
                B.MouseEnter:Connect(function() TweenService:Create(B, TweenInfo.new(0.1), {BackgroundTransparency = 0.4}):Play() end)
                B.MouseLeave:Connect(function() TweenService:Create(B, TweenInfo.new(0.1), {BackgroundTransparency = 0.7}):Play() end)
                B.MouseButton1Click:Connect(function()
                    TweenService:Create(B, TweenInfo.new(0.05), {BackgroundTransparency = 0.2}):Play()
                    task.wait(0.05)
                    TweenService:Create(B, TweenInfo.new(0.1), {BackgroundTransparency = 0.7}):Play()
                    pcall(cb)
                end)
            end
            
            function t:Separator()
                local Sep = Instance.new("Frame", Page)
                Sep.Size = UDim2.new(1, -16, 0, 1)
                Sep.BackgroundColor3 = Theme.GlassBorder
                Sep.BackgroundTransparency = 0.5
                Sep.BorderSizePixel = 0
            end

            return t
        end
        return Win
    end
end

local Win = Library:CreateWindow("NeverWare VD")

local ESPTab = Win:Tab("ESP")
ESPTab:Label("Player ESP")
ESPTab:Toggle("Enable ESP", function(v) Settings.ESP = v end, true)
ESPTab:Toggle("Player Highlights", function(v)
    Settings.Highlights = v
    if not v then
        for _, esp in pairs(ESP_Cache) do esp.Highlight.Enabled = false end
    end
end, true)
ESPTab:Toggle("Show Health", function(v) Settings.ShowHealth = v end, true)
ESPTab:Toggle("Show Distance", function(v) Settings.ShowDistance = v end, true)
ESPTab:Toggle("Show Role Tag", function(v) Settings.ShowRole = v end, true)
ESPTab:Separator()
ESPTab:Label("Render Settings")
ESPTab:Slider("Max Distance", 100, 1000, 600, function(v) Settings.MaxRenderDist = v end)
ESPTab:Slider("Gen Font Size", 14, 32, 22, function(v) Settings.GeneratorFontSize = v end)

local FilterTab = Win:Tab("Filters")
FilterTab:Label("Object Filters")
FilterTab:Toggle("Players", function(v) Settings.Filter.Players = v end, true)
FilterTab:Toggle("Generators", function(v) Settings.Filter.Generators = v; if v then ScanWorldObjects() end end, true)
FilterTab:Toggle("Hooks", function(v) Settings.Filter.Hooks = v; if v then ScanWorldObjects() end end, true)
FilterTab:Toggle("Exit Gates", function(v) Settings.Filter.Exits = v; if v then ScanWorldObjects() end end, true)
FilterTab:Toggle("Windows", function(v) Settings.Filter.Windows = v; if v then ScanWorldObjects() end end, true)
FilterTab:Toggle("Pallets", function(v) Settings.Filter.Pallets = v; if v then ScanWorldObjects() end end, true)
FilterTab:Toggle("Items", function(v) Settings.Filter.Items = v; if v then ScanWorldObjects() end end, true)
FilterTab:Separator()
FilterTab:Toggle("Object Highlights", function(v)
    Settings.Highlights = v
    if not v then
        for _, data in pairs(Highlight_Cache) do pcall(function() data.Highlight:Destroy() end) end
        Highlight_Cache = {}
    else
        ScanWorldObjects()
    end
end, true)

local MiscTab = Win:Tab("Misc")
MiscTab:Label("Visual")
MiscTab:Toggle("Fullbright", function(v)
    Settings.Fullbright = v
    if v then EnableFullbright() else DisableFullbright() end
end)
MiscTab:Toggle("Watermark", function(v) Settings.Watermark = v end, true)
MiscTab:Separator()
MiscTab:Label("Camera")
MiscTab:Toggle("Freecam [Z]", function(v)
    Settings.Freecam = v
    if not v and Freecam.Active then StopFreecam() end
end)
MiscTab:Slider("Freecam Speed", 1, 5, 1, function(v) Settings.FreecamSpeed = v end)
MiscTab:Separator()
MiscTab:Label("Utility")
MiscTab:Toggle("Anti-AFK", function(v) Settings.AntiAFK = v end, true)
MiscTab:Separator()
MiscTab:Label("Actions")
MiscTab:Button("Rescan World", function()
    for _, data in pairs(Highlight_Cache) do pcall(function() data.Highlight:Destroy() end) end
    Highlight_Cache = {}
    ScanWorldObjects()
end)
MiscTab:Button("Clear All ESP", function()
    for _, data in pairs(Highlight_Cache) do pcall(function() data.Highlight:Destroy() end) end
    Highlight_Cache = {}
    for _, data in pairs(Generator_Data) do
        pcall(function() data.Label:Remove(); if data.Listener then data.Listener:Disconnect() end end)
    end
    Generator_Data = {}
end)
MiscTab:Button("Unload Script", function() Cleanup() end)

local InfoTab = Win:Tab("Info")
InfoTab:Label("NeverWare VD", Color3.fromRGB(255, 150, 200))
InfoTab:Label("Toggle UI: END key")
InfoTab:Label("Freecam: Z key (toggle)")
InfoTab:Label("Freecam Move: WASD + Q/E")
InfoTab:Separator()
InfoTab:Label("ESP Colors:")
InfoTab:Label("  Survivor = Green", Color3.fromRGB(100, 255, 100))
InfoTab:Label("  Killer = Red", Color3.fromRGB(255, 100, 100))
InfoTab:Label("  Generator = Purple", Color3.fromRGB(200, 140, 255))
InfoTab:Label("  Exit Gate = Green", Color3.fromRGB(100, 255, 150))
InfoTab:Label("  Window = White", Color3.fromRGB(255, 255, 255))
InfoTab:Label("  Hook = Red", Color3.fromRGB(255, 100, 100))
InfoTab:Label("  Pallet = Orange", Color3.fromRGB(255, 210, 120))
InfoTab:Label("  Item = Cyan", Color3.fromRGB(100, 255, 200))

function Cleanup()
    ScriptUnloaded = true
    if Freecam.Active then StopFreecam() end
    pcall(function() Win:Destroy() end)
    for player, _ in pairs(ESP_Cache) do CleanupPlayerESP(player) end
    for _, data in pairs(Highlight_Cache) do pcall(function() data.Highlight:Destroy() end) end
    for _, data in pairs(Generator_Data) do
        pcall(function() data.Label:Remove(); if data.Listener then data.Listener:Disconnect() end end)
    end
    pcall(function() for _, v in pairs(WM) do v:Remove() end end)
    for _, conn in ipairs(Connections) do pcall(function() conn:Disconnect() end) end
    if Settings.Fullbright then DisableFullbright() end
end

for _, player in ipairs(Players:GetPlayers()) do SetupPlayerESP(player) end

table.insert(Connections, Players.PlayerAdded:Connect(SetupPlayerESP))
table.insert(Connections, Players.PlayerRemoving:Connect(CleanupPlayerESP))

task.wait(1)
ScanWorldObjects()
SetupAntiAFK()

table.insert(Connections, RunService.RenderStepped:Connect(function()
    if ScriptUnloaded then return end
    UpdatePlayerESP()
    UpdateGeneratorLabels()
end))

local lastScan = 0
table.insert(Connections, RunService.Heartbeat:Connect(function()
    if ScriptUnloaded then return end
    if _Tick() - lastScan >= 5 then
        ScanWorldObjects()
        lastScan = _Tick()
    end
end))

table.insert(Connections, Workspace.DescendantAdded:Connect(function(obj)
    if ScriptUnloaded or not Settings.Highlights then return end
    task.defer(function()
        if not obj or not obj.Parent then return end
        local name = obj.Name
        local nameLower = name:lower()
        if nameLower:find("crate") or nameLower:find("wood") or nameLower:find("locker") then return end
        if obj:GetAttribute("RepairProgress") ~= nil and Settings.Filter.Generators then
            SetupGeneratorTracker(obj)
            CreateHighlight(obj, Settings.Colors.Generator)
        elseif name == "Window" and obj:IsA("Model") and Settings.Filter.Windows then
            CreateHighlight(obj, Settings.Colors.Window)
        elseif name == "Palletwrong" and obj:IsA("Model") and Settings.Filter.Pallets then
            CreateHighlight(obj, Settings.Colors.Pallet)
        elseif nameLower:find("hook") and not nameLower:find("hooksmeat") and Settings.Filter.Hooks then
            CreateHighlight(obj, Settings.Colors.Hook)
        elseif name == "Gate" and obj:IsA("Model") and Settings.Filter.Exits then
            HighlightGateModel(obj)
        end
    end)
end))
