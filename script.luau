local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Teams = game:GetService("Teams")
local ContextActionService = game:GetService("ContextActionService")
local VIM = game:GetService("VirtualInputManager")

local Camera = Workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer
local _Tick = tick

if not Drawing then return end

local Settings = {
    ESP = true, Highlights = true, Fullbright = false, AntiAFK = true,
    ShowHealth = true, ShowDistance = true, ShowRole = true, Watermark = true,
    Freecam = false, FreecamSpeed = 1, FreecamSensitivity = 0.3,
    Filter = { Players = true, Generators = true, Hooks = true, Exits = true, Pallets = true, Items = true, Windows = true },
    FontSize = 14, HealthFontSize = 15, GeneratorFontSize = 22, MaxRenderDist = 600,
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

local ESP_Cache, Highlight_Cache, Generator_Data, Connections = {}, {}, {}, {}
local ScriptUnloaded = false
local HL_TAG = "nw_" .. tostring(math.random(100000, 999999))

local Freecam = {
    Active = false, Connection = nil, SavedCameraType = nil, SavedCameraSubject = nil,
    SavedWalkSpeed = nil, SavedJumpPower = nil,
    Keys = {W = false, A = false, S = false, D = false, E = false, Q = false},
    RotX = 0, RotY = 0,
}
local FC_ACTION = "NW_FC_" .. tostring(math.random(10000, 99999))

local RageSystem = {
    Active = false, Target = nil, TargetName = "", KillAllActive = false,
    TargetAvatar = nil, TargetLabel = nil, StatusLabel = nil,
}

local function IsAlive(c) if not c then return false end; local h = c:FindFirstChildOfClass("Humanoid"); return h and h.Health > 0 end
local function GetRootPart(c) return c and (c:FindFirstChild("HumanoidRootPart") or c:FindFirstChild("Torso") or c.PrimaryPart) end
local function GetHumanoid(c) return c and c:FindFirstChildOfClass("Humanoid") end
local function DistanceFrom(p) local r = GetRootPart(LocalPlayer.Character); if not r then return math.huge end; return (r.Position - p).Magnitude end
local function IsInLobby(o) local l = Workspace:FindFirstChild("Lobby") or Workspace:FindFirstChild("lobby"); return l and o:IsDescendantOf(l) end
local function GetModelCenter(m) if m:IsA("Model") then if m.PrimaryPart then return m.PrimaryPart.Position end; local cf = m:GetBoundingBox(); return cf.Position elseif m:IsA("BasePart") then return m.Position end; return nil end
local function GetCharacterBottom(c) if not c then return nil end; local r = GetRootPart(c); if not r then return nil end; local h = GetHumanoid(c); local hip = 2; if h then hip = h.HipHeight end; return r.Position - Vector3.new(0, hip + 1, 0) end
local function GetCharacterTop(c) if not c then return nil end; local h = c:FindFirstChild("Head"); local r = GetRootPart(c); if h then return h.Position + Vector3.new(0, 1, 0) elseif r then return r.Position + Vector3.new(0, 3, 0) end; return nil end
local function RandomID() return HttpService:GenerateGUID(false) end
local function GetSafeGui() local s, r = pcall(function() return gethui() end); if s and r then return r end; if LocalPlayer:FindFirstChild("PlayerGui") then return LocalPlayer.PlayerGui end; return game:GetService("CoreGui") end
local function IsKiller(p) if not p then return false end; local kt = Teams:FindFirstChild("Killer"); if kt and p.Team == kt then return true end; if p.Team then local tn = p.Team.Name:lower(); if tn == "killer" or tn:find("killer") then return true end end; return false end
local function CreateTextLabel(s) local t = Drawing.new("Text"); t.Visible = false; t.Center = true; t.Outline = true; t.Font = 2; t.Size = s or Settings.FontSize; t.Color = Color3.new(1,1,1); return t end

local function SimulateClick()
    pcall(function()
        local cx, cy = Camera.ViewportSize.X / 2, Camera.ViewportSize.Y / 2
        VIM:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
        task.wait(0.03)
        VIM:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
        task.wait(0.05)
        VIM:SendMouseButtonEvent(cx, cy, 0, true, game, 1)
        task.wait(0.03)
        VIM:SendMouseButtonEvent(cx, cy, 0, false, game, 1)
    end)
end

local function TeleportTo(targetPlayer)
    local myChar = LocalPlayer.Character
    local targetChar = targetPlayer and targetPlayer.Character
    if not myChar or not targetChar then return false end
    local myRoot = GetRootPart(myChar)
    local targetRoot = GetRootPart(targetChar)
    if not myRoot or not targetRoot then return false end
    if not IsAlive(targetChar) then return false end
    myRoot.CFrame = targetRoot.CFrame * CFrame.new(0, 0, -3)
    return true
end

local function UpdateTargetDisplay(player)
    if RageSystem.TargetAvatar and RageSystem.TargetLabel then
        if player then
            RageSystem.TargetAvatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=150&h=150"
            RageSystem.TargetLabel.Text = player.DisplayName
            RageSystem.TargetAvatar.Visible = true
            RageSystem.TargetLabel.Visible = true
        else
            RageSystem.TargetAvatar.Visible = false
            RageSystem.TargetLabel.Visible = false
        end
    end
    if RageSystem.StatusLabel then
        if player then
            RageSystem.StatusLabel.Text = "  Attacking..."
            RageSystem.StatusLabel.TextColor3 = Color3.fromRGB(255, 100, 100)
        else
            RageSystem.StatusLabel.Text = "  Idle"
            RageSystem.StatusLabel.TextColor3 = Color3.fromRGB(160, 160, 180)
        end
    end
end

local function StartKill(targetPlayer)
    if RageSystem.Active or RageSystem.KillAllActive then return end
    if not targetPlayer or targetPlayer == LocalPlayer then return end
    RageSystem.Active = true
    RageSystem.Target = targetPlayer
    UpdateTargetDisplay(targetPlayer)
    task.spawn(function()
        local startTime = _Tick()
        local lastClick = 0
        while _Tick() - startTime < 7 and RageSystem.Active do
            if not targetPlayer or not targetPlayer.Parent then break end
            if not TeleportTo(targetPlayer) then break end
            if _Tick() - lastClick >= 2 then
                SimulateClick()
                lastClick = _Tick()
            end
            task.wait()
        end
        RageSystem.Active = false
        RageSystem.Target = nil
        UpdateTargetDisplay(nil)
    end)
end

local function StopRage()
    RageSystem.Active = false
    RageSystem.KillAllActive = false
    RageSystem.Target = nil
    UpdateTargetDisplay(nil)
end

local function StartKillAll()
    if RageSystem.Active or RageSystem.KillAllActive then return end
    RageSystem.KillAllActive = true
    task.spawn(function()
        local playerList = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LocalPlayer then
                table.insert(playerList, p)
            end
        end
        for _, targetPlayer in ipairs(playerList) do
            if not RageSystem.KillAllActive then break end
            if not targetPlayer or not targetPlayer.Parent then continue end
            if not IsAlive(targetPlayer.Character) then continue end
            RageSystem.Target = targetPlayer
            UpdateTargetDisplay(targetPlayer)
            local startTime = _Tick()
            local lastClick = 0
            while _Tick() - startTime < 7 and RageSystem.KillAllActive do
                if not targetPlayer or not targetPlayer.Parent then break end
                if not TeleportTo(targetPlayer) then break end
                if _Tick() - lastClick >= 2 then
                    SimulateClick()
                    lastClick = _Tick()
                end
                task.wait()
            end
        end
        RageSystem.KillAllActive = false
        RageSystem.Target = nil
        UpdateTargetDisplay(nil)
    end)
end

local function FreezeCharacter()
    local c = LocalPlayer.Character; if not c then return end
    local h = c:FindFirstChildOfClass("Humanoid"); if not h then return end
    Freecam.SavedWalkSpeed = h.WalkSpeed; Freecam.SavedJumpPower = h.JumpPower
    h.WalkSpeed = 0; h.JumpPower = 0
    ContextActionService:BindAction(FC_ACTION, function() return Enum.ContextActionResult.Sink end, false, Enum.PlayerActions.CharacterForward, Enum.PlayerActions.CharacterBackward, Enum.PlayerActions.CharacterLeft, Enum.PlayerActions.CharacterRight, Enum.PlayerActions.CharacterJump, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Space)
end
local function UnfreezeCharacter()
    local c = LocalPlayer.Character; if c then local h = c:FindFirstChildOfClass("Humanoid"); if h then h.WalkSpeed = Freecam.SavedWalkSpeed or 16; h.JumpPower = Freecam.SavedJumpPower or 50 end end
    pcall(function() ContextActionService:UnbindAction(FC_ACTION) end)
end
local function StartFreecam()
    if Freecam.Active then return end; Freecam.Active = true
    Freecam.SavedCameraType = Camera.CameraType; Freecam.SavedCameraSubject = Camera.CameraSubject
    local look = Camera.CFrame.LookVector; Freecam.RotY = math.asin(-look.Y); Freecam.RotX = math.atan2(look.X, look.Z)
    Camera.CameraType = Enum.CameraType.Scriptable; Camera.CameraSubject = nil
    UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter; UserInputService.MouseIconEnabled = false
    FreezeCharacter(); Freecam.Keys = {W=false,A=false,S=false,D=false,E=false,Q=false}
    Freecam.Connection = RunService.RenderStepped:Connect(function()
        if not Freecam.Active then return end
        local delta = UserInputService:GetMouseDelta()
        Freecam.RotX = Freecam.RotX - delta.X * Settings.FreecamSensitivity * 0.01
        Freecam.RotY = math.clamp(Freecam.RotY - delta.Y * Settings.FreecamSensitivity * 0.01, -math.rad(89), math.rad(89))
        local rot = CFrame.fromEulerAnglesYXZ(Freecam.RotY, Freecam.RotX, 0)
        local spd = Settings.FreecamSpeed; local mv = Vector3.zero
        local cf = CFrame.new(Camera.CFrame.Position) * rot
        if Freecam.Keys.W then mv = mv + cf.LookVector*spd end; if Freecam.Keys.S then mv = mv - cf.LookVector*spd end
        if Freecam.Keys.D then mv = mv + cf.RightVector*spd end; if Freecam.Keys.A then mv = mv - cf.RightVector*spd end
        if Freecam.Keys.E then mv = mv + Vector3.new(0,spd,0) end; if Freecam.Keys.Q then mv = mv - Vector3.new(0,spd,0) end
        Camera.CFrame = CFrame.new(Camera.CFrame.Position + mv) * rot
        Camera.CameraType = Enum.CameraType.Scriptable; UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
    end)
end
local function StopFreecam()
    if not Freecam.Active then return end; Freecam.Active = false
    if Freecam.Connection then Freecam.Connection:Disconnect(); Freecam.Connection = nil end
    Freecam.Keys = {W=false,A=false,S=false,D=false,E=false,Q=false}; UnfreezeCharacter()
    Camera.CameraType = Enum.CameraType.Custom
    local h = LocalPlayer.Character and LocalPlayer.Character:FindFirstChildOfClass("Humanoid"); if h then Camera.CameraSubject = h end
    UserInputService.MouseBehavior = Enum.MouseBehavior.Default; UserInputService.MouseIconEnabled = true
    task.delay(0.1, function() if not Freecam.Active then UserInputService.MouseBehavior = Enum.MouseBehavior.Default; UserInputService.MouseIconEnabled = true end end)
end

table.insert(Connections, UserInputService.InputBegan:Connect(function(input, processed)
    if processed and not Freecam.Active then return end
    if input.KeyCode == Enum.KeyCode.Z and Settings.Freecam then if Freecam.Active then StopFreecam() else StartFreecam() end; return end
    if Freecam.Active then
        if input.KeyCode == Enum.KeyCode.W then Freecam.Keys.W = true end; if input.KeyCode == Enum.KeyCode.A then Freecam.Keys.A = true end
        if input.KeyCode == Enum.KeyCode.S then Freecam.Keys.S = true end; if input.KeyCode == Enum.KeyCode.D then Freecam.Keys.D = true end
        if input.KeyCode == Enum.KeyCode.E then Freecam.Keys.E = true end; if input.KeyCode == Enum.KeyCode.Q then Freecam.Keys.Q = true end
    end
end))
table.insert(Connections, UserInputService.InputEnded:Connect(function(input)
    if input.KeyCode == Enum.KeyCode.W then Freecam.Keys.W = false end; if input.KeyCode == Enum.KeyCode.A then Freecam.Keys.A = false end
    if input.KeyCode == Enum.KeyCode.S then Freecam.Keys.S = false end; if input.KeyCode == Enum.KeyCode.D then Freecam.Keys.D = false end
    if input.KeyCode == Enum.KeyCode.E then Freecam.Keys.E = false end; if input.KeyCode == Enum.KeyCode.Q then Freecam.Keys.Q = false end
end))

local WM = { Bg = Drawing.new("Square"), Accent = Drawing.new("Square"), L1 = Drawing.new("Text"), L2 = Drawing.new("Text"), L3 = Drawing.new("Text") }
WM.Bg.Filled = true; WM.Bg.Color = Color3.fromRGB(15,15,20); WM.Bg.Transparency = 0.15
WM.Accent.Filled = true; WM.Accent.Color = Color3.fromRGB(255,150,200); WM.Accent.Transparency = 0
for _, k in ipairs({"L1","L2","L3"}) do WM[k].Size = 16; WM[k].Font = Drawing.Fonts.Plex; WM[k].Outline = true; WM[k].OutlineColor = Color3.new(0,0,0) end
WM.L1.Color = Color3.new(1,1,1); WM.L2.Color = Color3.fromRGB(255,150,200); WM.L3.Color = Color3.fromRGB(150,150,160)
task.spawn(function()
    while not ScriptUnloaded do
        if Settings.Watermark then
            WM.L1.Text = "Never"; WM.L1.Position = Vector2.new(18,18)
            local w1 = WM.L1.TextBounds.X; WM.L2.Text = "Ware VD"; WM.L2.Position = Vector2.new(18+w1,18)
            local w2 = WM.L2.TextBounds.X; local ping = "?"; pcall(function() ping = tostring(math.floor(LocalPlayer:GetNetworkPing()*1000)) end)
            local fps = math.floor(1/RunService.RenderStepped:Wait()); local fc = Freecam.Active and " | FREECAM" or ""
            local rg = RageSystem.Active and " | KILLING" or (RageSystem.KillAllActive and " | KILL ALL" or "")
            WM.L3.Text = " | " .. os.date("%H:%M:%S") .. " | " .. fps .. " FPS | " .. ping .. "ms" .. fc .. rg; WM.L3.Position = Vector2.new(18+w1+w2,18)
            local tw = w1+w2+WM.L3.TextBounds.X+16; WM.Bg.Size = Vector2.new(tw,26); WM.Bg.Position = Vector2.new(10,10); WM.Accent.Size = Vector2.new(tw,2); WM.Accent.Position = Vector2.new(10,10)
            for _,v in pairs(WM) do v.Visible = true end
        else for _,v in pairs(WM) do v.Visible = false end end
        task.wait(0.5)
    end
end)

local function SetupPlayerESP(player) if player == LocalPlayer or ESP_Cache[player] then return end; local e = { NameTag = CreateTextLabel(Settings.FontSize), HealthText = CreateTextLabel(Settings.HealthFontSize), DistanceTag = CreateTextLabel(11), Highlight = Instance.new("Highlight") }; e.Highlight.Name = HL_TAG; e.Highlight.FillTransparency = 0.55; e.Highlight.OutlineTransparency = 0; e.Highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop; e.Highlight.Enabled = false; ESP_Cache[player] = e end
local function CleanupPlayerESP(player) local e = ESP_Cache[player]; if not e then return end; pcall(function() e.NameTag:Remove(); e.HealthText:Remove(); e.DistanceTag:Remove(); e.Highlight:Destroy() end); ESP_Cache[player] = nil end

local function UpdatePlayerESP()
    if not Settings.ESP or not Settings.Filter.Players then for _,e in pairs(ESP_Cache) do e.NameTag.Visible=false; e.HealthText.Visible=false; e.DistanceTag.Visible=false; e.Highlight.Enabled=false end; return end
    for player, esp in pairs(ESP_Cache) do
        local char,root,hum = player.Character, nil, nil; if char then root = GetRootPart(char); hum = GetHumanoid(char) end
        if not IsAlive(char) or not root then esp.NameTag.Visible=false; esp.HealthText.Visible=false; esp.DistanceTag.Visible=false; esp.Highlight.Enabled=false; continue end
        local topPos,bottomPos = GetCharacterTop(char), GetCharacterBottom(char)
        if not topPos or not bottomPos then esp.NameTag.Visible=false; esp.HealthText.Visible=false; esp.DistanceTag.Visible=false; esp.Highlight.Enabled=false; continue end
        local dist = DistanceFrom(root.Position)
        if dist > Settings.MaxRenderDist then esp.NameTag.Visible=false; esp.HealthText.Visible=false; esp.DistanceTag.Visible=false; esp.Highlight.Enabled=false; continue end
        local topScr,topOn = Camera:WorldToViewportPoint(topPos); local botScr,botOn = Camera:WorldToViewportPoint(bottomPos)
        local ik = IsKiller(player); local col = ik and Settings.Colors.Killer or Settings.Colors.Survivor
        if esp.Highlight.Parent ~= char then esp.Highlight.Parent = char end; esp.Highlight.FillColor = col.Fill; esp.Highlight.OutlineColor = col.Outline; esp.Highlight.Enabled = Settings.Highlights
        if topOn or botOn then
            local rs = ""; if Settings.ShowRole and ik then rs = " [KILLER]" end
            esp.NameTag.Text = player.DisplayName..rs; esp.NameTag.Position = Vector2.new(topScr.X, topScr.Y-18); esp.NameTag.Color = ik and Color3.fromRGB(255,100,100) or Color3.new(1,1,1); esp.NameTag.Visible = true
            if Settings.ShowHealth and hum then local hp,mhp = math.floor(hum.Health), math.floor(hum.MaxHealth); local pct = hum.Health/hum.MaxHealth
                esp.HealthText.Text = string.format("%d/%d HP",hp,mhp); esp.HealthText.Position = Vector2.new(botScr.X, botScr.Y+6)
                if pct>0.6 then esp.HealthText.Color=Color3.fromRGB(100,255,100) elseif pct>0.3 then esp.HealthText.Color=Color3.fromRGB(255,220,50) else esp.HealthText.Color=Color3.fromRGB(255,80,80) end; esp.HealthText.Visible=true
            else esp.HealthText.Visible=false end
            if Settings.ShowDistance then local yo = Settings.ShowHealth and 22 or 6; esp.DistanceTag.Text=string.format("[%dm]",math.floor(dist)); esp.DistanceTag.Position=Vector2.new(botScr.X,botScr.Y+yo); esp.DistanceTag.Color=Color3.fromRGB(180,180,180); esp.DistanceTag.Visible=true else esp.DistanceTag.Visible=false end
        else esp.NameTag.Visible=false; esp.HealthText.Visible=false; esp.DistanceTag.Visible=false end
    end
end

local function CreateHighlight(target, colorSet)
    if not target or Highlight_Cache[target] then return end; if IsInLobby(target) then return end
    for _,c in ipairs(target:GetChildren()) do if c:IsA("Highlight") and c.Name ~= HL_TAG then c:Destroy() end end
    local hl = Instance.new("Highlight"); hl.Name=HL_TAG; hl.FillColor=colorSet.Fill; hl.OutlineColor=colorSet.Outline; hl.FillTransparency=0.5; hl.OutlineTransparency=0; hl.DepthMode=Enum.HighlightDepthMode.AlwaysOnTop; hl.Adornee=target; hl.Parent=target
    Highlight_Cache[target] = {Highlight=hl, ColorSet=colorSet}
end

local function SetupGeneratorTracker(gm) if not Settings.Filter.Generators or Generator_Data[gm] then return end; local p = gm:GetAttribute("RepairProgress"); if p == nil then return end; local l = CreateTextLabel(Settings.GeneratorFontSize); Generator_Data[gm] = {Label=l,Model=gm,Progress=p}; Generator_Data[gm].Listener = gm:GetAttributeChangedSignal("RepairProgress"):Connect(function() local d = Generator_Data[gm]; if d then d.Progress = gm:GetAttribute("RepairProgress") or 0 end end) end

local function UpdateGeneratorLabels()
    if not Settings.ESP or not Settings.Filter.Generators then for _,d in pairs(Generator_Data) do d.Label.Visible=false end; return end
    for m,d in pairs(Generator_Data) do
        if not d.Model or not d.Model.Parent then pcall(function() d.Label:Remove(); if d.Listener then d.Listener:Disconnect() end end); Generator_Data[m]=nil; continue end
        local gp = GetModelCenter(d.Model); if not gp then d.Label.Visible=false; continue end
        if DistanceFrom(gp) > Settings.MaxRenderDist then d.Label.Visible=false; continue end
        local wp = gp + Vector3.new(0,5,0); local sp, on = Camera:WorldToViewportPoint(wp)
        if on then local v = math.floor(d.Progress or 0); d.Label.Size = Settings.GeneratorFontSize; d.Label.Position = Vector2.new(sp.X,sp.Y)
            if v>=100 then d.Label.Text="Done"; d.Label.Color=Color3.fromRGB(50,255,100) elseif v>=41 then d.Label.Text=v.."%"; d.Label.Color=Color3.fromRGB(255,230,50) else d.Label.Text=v.."%"; d.Label.Color=Color3.fromRGB(255,80,80) end; d.Label.Visible=true
        else d.Label.Visible=false end
    end
end

local function ScanWorldObjects()
    if not Settings.Highlights then return end
    for _,obj in ipairs(Workspace:GetDescendants()) do
        local n,nl = obj.Name, obj.Name:lower()
        if nl:find("crate") or nl:find("wood") or nl:find("locker") or nl:find("closet") then continue end
        if Settings.Filter.Generators and obj:GetAttribute("RepairProgress") ~= nil then SetupGeneratorTracker(obj); CreateHighlight(obj, Settings.Colors.Generator); continue end
        if Settings.Filter.Generators and nl:find("generator") and (obj:IsA("Model") or obj:IsA("BasePart")) then if obj:GetAttribute("RepairProgress") ~= nil then SetupGeneratorTracker(obj) end; CreateHighlight(obj, Settings.Colors.Generator); continue end
        if Settings.Filter.Hooks and nl:find("hook") and not nl:find("hooksmeat") then if obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("MeshPart") then CreateHighlight(obj, Settings.Colors.Hook); continue end end
        if Settings.Filter.Exits and n == "Gate" and obj:IsA("Model") then CreateHighlight(obj, Settings.Colors.Exit); continue end
        if Settings.Filter.Windows and n == "Window" and obj:IsA("Model") then CreateHighlight(obj, Settings.Colors.Window); continue end
        if Settings.Filter.Pallets and n == "Palletwrong" and obj:IsA("Model") then CreateHighlight(obj, Settings.Colors.Pallet); continue end
        if Settings.Filter.Items then if n=="Key" or n=="Medkit" or n=="Flashlight" or n=="Toolbox" or n=="key" or n=="medkit" or n=="flashlight" or n=="toolbox" then if obj:IsA("Model") or obj:IsA("BasePart") or obj:IsA("MeshPart") then CreateHighlight(obj, Settings.Colors.Item) end end end
    end
end

local OriginalLighting = {}
local function EnableFullbright() OriginalLighting.Ambient=Lighting.Ambient; OriginalLighting.Brightness=Lighting.Brightness; OriginalLighting.FogEnd=Lighting.FogEnd; OriginalLighting.FogStart=Lighting.FogStart; OriginalLighting.GlobalShadows=Lighting.GlobalShadows; OriginalLighting.OutdoorAmbient=Lighting.OutdoorAmbient; Lighting.Ambient=Color3.new(1,1,1); Lighting.Brightness=2; Lighting.FogEnd=100000; Lighting.FogStart=100000; Lighting.GlobalShadows=false; Lighting.OutdoorAmbient=Color3.new(1,1,1); for _,e in ipairs(Lighting:GetDescendants()) do if e:IsA("BlurEffect") or e:IsA("ColorCorrectionEffect") or e:IsA("AtmosphereEffect") then if not e:GetAttribute("nw_orig") then e:SetAttribute("nw_orig",e.Enabled) end; e.Enabled=false end end end
local function DisableFullbright() for p,v in pairs(OriginalLighting) do pcall(function() Lighting[p]=v end) end; for _,e in ipairs(Lighting:GetDescendants()) do if e:IsA("BlurEffect") or e:IsA("ColorCorrectionEffect") or e:IsA("AtmosphereEffect") then local o=e:GetAttribute("nw_orig"); if o~=nil then e.Enabled=o end end end end
local function SetupAntiAFK() local VU = game:GetService("VirtualUser"); table.insert(Connections, LocalPlayer.Idled:Connect(function() if Settings.AntiAFK then VU:CaptureController(); VU:ClickButton2(Vector2.new()) end end)) end

local Library = {}
local MainScreen
local PlayerListPanel

do
    local T = {
        Glass=Color3.fromRGB(20,20,30), GlassLight=Color3.fromRGB(35,35,50), GlassBorder=Color3.fromRGB(60,60,80),
        Pink=Color3.fromRGB(255,150,200), Text=Color3.fromRGB(255,255,255), TextDim=Color3.fromRGB(160,160,180),
        Error=Color3.fromRGB(255,100,120),
    }
    local Screen = Instance.new("ScreenGui"); Screen.Name=RandomID(); Screen.Parent=GetSafeGui(); Screen.IgnoreGuiInset=true; Screen.ResetOnSpawn=false; Screen.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; MainScreen=Screen

    PlayerListPanel = Instance.new("Frame", Screen)
    PlayerListPanel.Name = "PlayerList"
    PlayerListPanel.Size = UDim2.new(0, 220, 0, 300)
    PlayerListPanel.Position = UDim2.fromScale(0.65, 0.5)
    PlayerListPanel.AnchorPoint = Vector2.new(0.5, 0.5)
    PlayerListPanel.BackgroundColor3 = T.Glass
    PlayerListPanel.BackgroundTransparency = 0.05
    PlayerListPanel.BorderSizePixel = 0
    PlayerListPanel.Visible = false
    PlayerListPanel.ZIndex = 100
    Instance.new("UICorner", PlayerListPanel).CornerRadius = UDim.new(0, 14)
    local plStroke = Instance.new("UIStroke", PlayerListPanel); plStroke.Color = T.GlassBorder; plStroke.Thickness = 1

    local plTitle = Instance.new("TextLabel", PlayerListPanel)
    plTitle.Size = UDim2.new(1,0,0,36); plTitle.BackgroundColor3 = T.GlassLight; plTitle.BackgroundTransparency = 0.4; plTitle.BorderSizePixel = 0
    plTitle.Text = "Select Target"; plTitle.Font = Enum.Font.GothamBold; plTitle.TextSize = 14; plTitle.TextColor3 = T.Pink; plTitle.ZIndex = 101
    Instance.new("UICorner", plTitle).CornerRadius = UDim.new(0, 14)
    local plTitleFix = Instance.new("Frame", plTitle); plTitleFix.Size = UDim2.new(1,0,0,14); plTitleFix.Position = UDim2.new(0,0,1,-14); plTitleFix.BackgroundColor3 = T.GlassLight; plTitleFix.BackgroundTransparency = 0.4; plTitleFix.BorderSizePixel = 0; plTitleFix.ZIndex = 101

    local plScroll = Instance.new("ScrollingFrame", PlayerListPanel)
    plScroll.Size = UDim2.new(1,-8,1,-44); plScroll.Position = UDim2.new(0,4,0,40); plScroll.BackgroundTransparency = 1
    plScroll.ScrollBarThickness = 3; plScroll.ScrollBarImageColor3 = T.Pink; plScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y; plScroll.CanvasSize = UDim2.new(0,0,0,0); plScroll.ZIndex = 101
    Instance.new("UIListLayout", plScroll).Padding = UDim.new(0, 3)
    Instance.new("UIPadding", plScroll).PaddingTop = UDim.new(0, 2)

    local function PopulatePlayerList(callback)
        for _, c in ipairs(plScroll:GetChildren()) do if c:IsA("TextButton") then c:Destroy() end end
        for _, player in ipairs(Players:GetPlayers()) do
            if player == LocalPlayer then continue end
            local entry = Instance.new("TextButton", plScroll)
            entry.Size = UDim2.new(1,-4,0,38); entry.BackgroundColor3 = T.GlassLight; entry.BackgroundTransparency = 0.5
            entry.Text = ""; entry.AutoButtonColor = false; entry.ZIndex = 102
            Instance.new("UICorner", entry).CornerRadius = UDim.new(0, 8)

            local avCont = Instance.new("Frame", entry)
            avCont.Size = UDim2.new(0,28,0,28); avCont.Position = UDim2.new(0,5,0.5,0); avCont.AnchorPoint = Vector2.new(0,0.5)
            avCont.BackgroundTransparency = 1; avCont.ZIndex = 103
            Instance.new("UICorner", avCont).CornerRadius = UDim.new(1,0)
            local avImg = Instance.new("ImageLabel", avCont)
            avImg.Size = UDim2.fromScale(1,1); avImg.BackgroundTransparency = 1; avImg.ZIndex = 103
            avImg.Image = "rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=150&h=150"
            Instance.new("UICorner", avImg).CornerRadius = UDim.new(1,0)

            local nm = Instance.new("TextLabel", entry)
            nm.Size = UDim2.new(1,-44,1,0); nm.Position = UDim2.new(0,38,0,0); nm.BackgroundTransparency = 1
            nm.Text = player.DisplayName; nm.Font = Enum.Font.GothamMedium; nm.TextSize = 12
            nm.TextColor3 = IsKiller(player) and Color3.fromRGB(255,100,100) or T.Text; nm.TextXAlignment = Enum.TextXAlignment.Left; nm.ZIndex = 103

            entry.MouseEnter:Connect(function() TweenService:Create(entry, TweenInfo.new(0.1), {BackgroundTransparency=0.3}):Play() end)
            entry.MouseLeave:Connect(function() TweenService:Create(entry, TweenInfo.new(0.1), {BackgroundTransparency=0.5}):Play() end)
            entry.MouseButton1Click:Connect(function()
                PlayerListPanel.Visible = false
                callback(player)
            end)
        end
    end

    function Library:ShowPlayerList(callback)
        PopulatePlayerList(callback)
        PlayerListPanel.Visible = true
    end

    function Library:CreateWindow(Name)
        local Win = {}
        local Main = Instance.new("Frame", Screen); Main.Size=UDim2.new(0,520,0,400); Main.Position=UDim2.fromScale(0.5,0.5); Main.AnchorPoint=Vector2.new(0.5,0.5); Main.BackgroundColor3=T.Glass; Main.BackgroundTransparency=0.08; Main.BorderSizePixel=0; Instance.new("UICorner",Main).CornerRadius=UDim.new(0,16)
        local MS=Instance.new("UIStroke",Main); MS.Color=T.GlassBorder; MS.Thickness=1; MS.Transparency=0.3
        local TB=Instance.new("Frame",Main); TB.Size=UDim2.new(1,0,0,48); TB.BackgroundColor3=T.GlassLight; TB.BackgroundTransparency=0.4; TB.BorderSizePixel=0; Instance.new("UICorner",TB).CornerRadius=UDim.new(0,16)
        local TF=Instance.new("Frame",TB); TF.Size=UDim2.new(1,0,0,16); TF.Position=UDim2.new(0,0,1,-16); TF.BackgroundColor3=T.GlassLight; TF.BackgroundTransparency=0.4; TF.BorderSizePixel=0
        local AL=Instance.new("Frame",TB); AL.Size=UDim2.new(1,0,0,1); AL.Position=UDim2.new(0,0,1,-1); AL.BorderSizePixel=0; AL.BackgroundColor3=T.Pink; AL.BackgroundTransparency=0.5
        local TC=Instance.new("Frame",TB); TC.Size=UDim2.new(0,160,0,48); TC.Position=UDim2.new(0,16,0,0); TC.BackgroundTransparency=1
        local TN=Instance.new("TextLabel",TC); TN.Size=UDim2.new(0,55,1,0); TN.BackgroundTransparency=1; TN.Text="Never"; TN.Font=Enum.Font.GothamBlack; TN.TextSize=18; TN.TextColor3=T.Text; TN.TextXAlignment=Enum.TextXAlignment.Left
        local TW=Instance.new("TextLabel",TC); TW.Size=UDim2.new(0,80,1,0); TW.Position=UDim2.new(0,55,0,0); TW.BackgroundTransparency=1; TW.Text="Ware VD"; TW.Font=Enum.Font.GothamBlack; TW.TextSize=18; TW.TextColor3=T.Pink; TW.TextXAlignment=Enum.TextXAlignment.Left
        local UP=Instance.new("Frame",TB); UP.Size=UDim2.new(0,180,0,34); UP.Position=UDim2.new(1,-230,0.5,0); UP.AnchorPoint=Vector2.new(0,0.5); UP.BackgroundColor3=T.Glass; UP.BackgroundTransparency=0.5; UP.BorderSizePixel=0; Instance.new("UICorner",UP).CornerRadius=UDim.new(0,10); Instance.new("UIStroke",UP).Color=T.GlassBorder
        local AC=Instance.new("Frame",UP); AC.Size=UDim2.new(0,26,0,26); AC.Position=UDim2.new(0,4,0.5,0); AC.AnchorPoint=Vector2.new(0,0.5); AC.BackgroundTransparency=1; Instance.new("UICorner",AC).CornerRadius=UDim.new(1,0)
        local AI=Instance.new("ImageLabel",AC); AI.Size=UDim2.fromScale(1,1); AI.BackgroundTransparency=1; AI.Image="rbxthumb://type=AvatarHeadShot&id="..LocalPlayer.UserId.."&w=150&h=150"; Instance.new("UICorner",AI).CornerRadius=UDim.new(1,0)
        local DN=Instance.new("TextLabel",UP); DN.Size=UDim2.new(0,140,1,0); DN.Position=UDim2.new(0,36,0,0); DN.BackgroundTransparency=1; DN.Text=LocalPlayer.DisplayName; DN.Font=Enum.Font.GothamBold; DN.TextSize=12; DN.TextColor3=T.Text; DN.TextXAlignment=Enum.TextXAlignment.Left
        local CB=Instance.new("TextButton",TB); CB.Size=UDim2.new(0,32,0,32); CB.Position=UDim2.new(1,-44,0.5,0); CB.AnchorPoint=Vector2.new(0,0.5); CB.BackgroundColor3=T.Error; CB.BackgroundTransparency=0.8; CB.Text="×"; CB.TextColor3=T.Error; CB.Font=Enum.Font.GothamBold; CB.TextSize=20; CB.AutoButtonColor=false; Instance.new("UICorner",CB).CornerRadius=UDim.new(0,8)
        CB.MouseEnter:Connect(function() TweenService:Create(CB,TweenInfo.new(0.15),{BackgroundTransparency=0.5}):Play() end); CB.MouseLeave:Connect(function() TweenService:Create(CB,TweenInfo.new(0.15),{BackgroundTransparency=0.8}):Play() end); CB.MouseButton1Click:Connect(function() Main.Visible=false end)
        local d,s,p; TB.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then d=true;s=i.Position;p=Main.Position end end)
        UserInputService.InputChanged:Connect(function(i) if d and i.UserInputType==Enum.UserInputType.MouseMovement then Main.Position=UDim2.new(p.X.Scale,p.X.Offset+i.Position.X-s.X,p.Y.Scale,p.Y.Offset+i.Position.Y-s.Y) end end)
        UserInputService.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then d=false end end)
        local Side=Instance.new("Frame",Main); Side.Size=UDim2.new(0,130,1,-58); Side.Position=UDim2.new(0,8,0,52); Side.BackgroundColor3=T.GlassLight; Side.BackgroundTransparency=0.6; Side.BorderSizePixel=0; Instance.new("UICorner",Side).CornerRadius=UDim.new(0,12)
        local TabBox=Instance.new("Frame",Side); TabBox.Position=UDim2.new(0,0,0,8); TabBox.Size=UDim2.new(1,0,1,-8); TabBox.BackgroundTransparency=1
        local TBL=Instance.new("UIListLayout",TabBox); TBL.Padding=UDim.new(0,4); TBL.HorizontalAlignment=Enum.HorizontalAlignment.Center; Instance.new("UIPadding",TabBox).PaddingTop=UDim.new(0,4)
        local Content=Instance.new("Frame",Main); Content.Name="Content"; Content.Position=UDim2.new(0,146,0,56); Content.Size=UDim2.new(1,-156,1,-66); Content.BackgroundTransparency=1
        local Open=true; table.insert(Connections, UserInputService.InputBegan:Connect(function(i,pr) if not pr and i.KeyCode==Enum.KeyCode.End then Open=not Open; Main.Visible=Open end end))
        function Win:Destroy() Screen:Destroy() end
        local firstPage = nil
        function Win:Tab(tabName)
            local t = {}
            local Btn=Instance.new("TextButton",TabBox); Btn.Size=UDim2.new(0,116,0,32); Btn.BackgroundColor3=T.Glass; Btn.BackgroundTransparency=0.7; Btn.Text=tabName; Btn.TextColor3=T.TextDim; Btn.Font=Enum.Font.GothamMedium; Btn.TextSize=12; Btn.AutoButtonColor=false; Instance.new("UICorner",Btn).CornerRadius=UDim.new(0,8)
            local Ind=Instance.new("Frame",Btn); Ind.Name="Indicator"; Ind.Size=UDim2.new(0,3,0.6,0); Ind.Position=UDim2.new(0,0,0.2,0); Ind.BackgroundColor3=T.Pink; Ind.BackgroundTransparency=1; Ind.BorderSizePixel=0; Instance.new("UICorner",Ind).CornerRadius=UDim.new(0,2)
            Btn.MouseEnter:Connect(function() if not Btn:GetAttribute("Active") then TweenService:Create(Btn,TweenInfo.new(0.12),{BackgroundTransparency=0.5}):Play() end end)
            Btn.MouseLeave:Connect(function() if not Btn:GetAttribute("Active") then TweenService:Create(Btn,TweenInfo.new(0.12),{BackgroundTransparency=0.7}):Play() end end)
            local Page=Instance.new("ScrollingFrame",Content); Page.Size=UDim2.fromScale(1,1); Page.Visible=false; Page.BackgroundTransparency=1; Page.ScrollBarThickness=3; Page.ScrollBarImageColor3=T.Pink; Page.ScrollBarImageTransparency=0.3; Page.AutomaticCanvasSize=Enum.AutomaticSize.Y; Page.CanvasSize=UDim2.new(0,0,0,0); Instance.new("UIListLayout",Page).Padding=UDim.new(0,4); Instance.new("UIPadding",Page).PaddingRight=UDim.new(0,8)
            if not firstPage then firstPage=true; Page.Visible=true; Btn:SetAttribute("Active",true); Btn.BackgroundTransparency=0.4; Btn.TextColor3=T.Text; Ind.BackgroundTransparency=0 end
            Btn.MouseButton1Click:Connect(function()
                for _,v in pairs(TabBox:GetChildren()) do if v:IsA("TextButton") then v:SetAttribute("Active",false); TweenService:Create(v,TweenInfo.new(0.12),{BackgroundTransparency=0.7,TextColor3=T.TextDim}):Play(); local ind=v:FindFirstChild("Indicator"); if ind then TweenService:Create(ind,TweenInfo.new(0.12),{BackgroundTransparency=1}):Play() end end end
                for _,v in pairs(Content:GetChildren()) do if v:IsA("ScrollingFrame") then v.Visible=false end end
                Btn:SetAttribute("Active",true); TweenService:Create(Btn,TweenInfo.new(0.12),{BackgroundTransparency=0.4,TextColor3=T.Text}):Play(); TweenService:Create(Ind,TweenInfo.new(0.12),{BackgroundTransparency=0}):Play(); Page.Visible=true
            end)
            t.Page = Page
            function t:Toggle(txt,cb,def) local on=def or false; local B=Instance.new("TextButton",Page); B.Size=UDim2.new(1,0,0,36); B.BackgroundColor3=T.GlassLight; B.BackgroundTransparency=0.6; B.Text=""; B.AutoButtonColor=false; Instance.new("UICorner",B).CornerRadius=UDim.new(0,8)
                B.MouseEnter:Connect(function() TweenService:Create(B,TweenInfo.new(0.1),{BackgroundTransparency=0.4}):Play() end); B.MouseLeave:Connect(function() TweenService:Create(B,TweenInfo.new(0.1),{BackgroundTransparency=0.6}):Play() end)
                local L=Instance.new("TextLabel",B); L.Text=txt; L.Size=UDim2.new(1,-70,1,0); L.Position=UDim2.new(0,12,0,0); L.BackgroundTransparency=1; L.TextColor3=T.Text; L.Font=Enum.Font.Gotham; L.TextSize=12; L.TextXAlignment=Enum.TextXAlignment.Left
                local S=Instance.new("Frame",B); S.Size=UDim2.new(0,40,0,20); S.Position=UDim2.new(1,-52,0.5,0); S.AnchorPoint=Vector2.new(0,0.5); S.BackgroundColor3=on and T.Pink or T.Glass; S.BackgroundTransparency=0.3; Instance.new("UICorner",S).CornerRadius=UDim.new(1,0)
                local D=Instance.new("Frame",S); D.Size=UDim2.new(0,14,0,14); D.Position=on and UDim2.new(1,-17,0.5,0) or UDim2.new(0,3,0.5,0); D.AnchorPoint=Vector2.new(0,0.5); D.BackgroundColor3=Color3.new(1,1,1); Instance.new("UICorner",D).CornerRadius=UDim.new(1,0)
                B.MouseButton1Click:Connect(function() on=not on; TweenService:Create(D,TweenInfo.new(0.15),{Position=on and UDim2.new(1,-17,0.5,0) or UDim2.new(0,3,0.5,0)}):Play(); TweenService:Create(S,TweenInfo.new(0.15),{BackgroundColor3=on and T.Pink or T.Glass}):Play(); cb(on) end)
                if def then cb(true) end end
            function t:Slider(txt,min,max,def,cb) local F=Instance.new("Frame",Page); F.Size=UDim2.new(1,0,0,50); F.BackgroundColor3=T.GlassLight; F.BackgroundTransparency=0.6; Instance.new("UICorner",F).CornerRadius=UDim.new(0,8)
                local L=Instance.new("TextLabel",F); L.Text=txt; L.Size=UDim2.new(1,-60,0,20); L.Position=UDim2.new(0,12,0,6); L.BackgroundTransparency=1; L.TextColor3=T.Text; L.Font=Enum.Font.Gotham; L.TextSize=12; L.TextXAlignment=Enum.TextXAlignment.Left
                local V=Instance.new("TextLabel",F); V.Text=tostring(def); V.Size=UDim2.new(0,45,0,20); V.Position=UDim2.new(1,-55,0,6); V.BackgroundTransparency=1; V.TextColor3=T.Pink; V.Font=Enum.Font.GothamBold; V.TextSize=12; V.TextXAlignment=Enum.TextXAlignment.Right
                local Bar=Instance.new("Frame",F); Bar.Size=UDim2.new(1,-24,0,6); Bar.Position=UDim2.new(0,12,0,34); Bar.BackgroundColor3=T.Glass; Bar.BackgroundTransparency=0.3; Instance.new("UICorner",Bar).CornerRadius=UDim.new(1,0)
                local Fill=Instance.new("Frame",Bar); Fill.Size=UDim2.new(math.clamp((def-min)/(max-min),0,1),0,1,0); Fill.BackgroundColor3=T.Pink; Fill.BackgroundTransparency=0.2; Instance.new("UICorner",Fill).CornerRadius=UDim.new(1,0)
                local Knob=Instance.new("Frame",Fill); Knob.Size=UDim2.new(0,12,0,12); Knob.Position=UDim2.new(1,-6,0.5,0); Knob.AnchorPoint=Vector2.new(0,0.5); Knob.BackgroundColor3=Color3.new(1,1,1); Instance.new("UICorner",Knob).CornerRadius=UDim.new(1,0)
                local BT=Instance.new("TextButton",Bar); BT.Size=UDim2.fromScale(1,1); BT.BackgroundTransparency=1; BT.Text=""
                local drag=false; BT.InputBegan:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then drag=true end end)
                UserInputService.InputEnded:Connect(function(i) if i.UserInputType==Enum.UserInputType.MouseButton1 then drag=false end end)
                UserInputService.InputChanged:Connect(function(i) if drag and i.UserInputType==Enum.UserInputType.MouseMovement then local pct=math.clamp((i.Position.X-Bar.AbsolutePosition.X)/Bar.AbsoluteSize.X,0,1); Fill.Size=UDim2.new(pct,0,1,0); local val=math.floor(min+(max-min)*pct); V.Text=tostring(val); cb(val) end end); cb(def) end
            function t:Label(txt,color) local L=Instance.new("TextLabel",Page); L.Size=UDim2.new(1,0,0,18); L.BackgroundTransparency=1; L.Text="  "..txt; L.TextColor3=color or T.TextDim; L.Font=Enum.Font.GothamMedium; L.TextSize=11; L.TextXAlignment=Enum.TextXAlignment.Left; return L end
            function t:Button(txt,cb) local B=Instance.new("TextButton",Page); B.Size=UDim2.new(1,0,0,34); B.BackgroundColor3=T.Pink; B.BackgroundTransparency=0.7; B.Text=txt; B.TextColor3=T.Text; B.Font=Enum.Font.GothamMedium; B.TextSize=12; B.AutoButtonColor=false; Instance.new("UICorner",B).CornerRadius=UDim.new(0,8)
                B.MouseEnter:Connect(function() TweenService:Create(B,TweenInfo.new(0.1),{BackgroundTransparency=0.4}):Play() end); B.MouseLeave:Connect(function() TweenService:Create(B,TweenInfo.new(0.1),{BackgroundTransparency=0.7}):Play() end)
                B.MouseButton1Click:Connect(function() TweenService:Create(B,TweenInfo.new(0.05),{BackgroundTransparency=0.2}):Play(); task.wait(0.05); TweenService:Create(B,TweenInfo.new(0.1),{BackgroundTransparency=0.7}):Play(); pcall(cb) end) end
            function t:Separator() local S=Instance.new("Frame",Page); S.Size=UDim2.new(1,-16,0,1); S.BackgroundColor3=T.GlassBorder; S.BackgroundTransparency=0.5; S.BorderSizePixel=0 end
            return t
        end
        return Win
    end
end

local Win = Library:CreateWindow("NeverWare VD")

local ESPTab = Win:Tab("ESP")
ESPTab:Label("Player ESP"); ESPTab:Toggle("Enable ESP",function(v) Settings.ESP=v end,true)
ESPTab:Toggle("Player Highlights",function(v) Settings.Highlights=v; if not v then for _,e in pairs(ESP_Cache) do e.Highlight.Enabled=false end end end,true)
ESPTab:Toggle("Show Health",function(v) Settings.ShowHealth=v end,true); ESPTab:Toggle("Show Distance",function(v) Settings.ShowDistance=v end,true); ESPTab:Toggle("Show Role Tag",function(v) Settings.ShowRole=v end,true)
ESPTab:Separator(); ESPTab:Label("Render Settings"); ESPTab:Slider("Max Distance",100,1000,600,function(v) Settings.MaxRenderDist=v end); ESPTab:Slider("Gen Font Size",14,32,22,function(v) Settings.GeneratorFontSize=v end)

local FilterTab = Win:Tab("Filters")
FilterTab:Label("Object Filters"); FilterTab:Toggle("Players",function(v) Settings.Filter.Players=v end,true)
FilterTab:Toggle("Generators",function(v) Settings.Filter.Generators=v; if v then ScanWorldObjects() end end,true)
FilterTab:Toggle("Hooks",function(v) Settings.Filter.Hooks=v; if v then ScanWorldObjects() end end,true)
FilterTab:Toggle("Exit Gates",function(v) Settings.Filter.Exits=v; if v then ScanWorldObjects() end end,true)
FilterTab:Toggle("Windows",function(v) Settings.Filter.Windows=v; if v then ScanWorldObjects() end end,true)
FilterTab:Toggle("Pallets",function(v) Settings.Filter.Pallets=v; if v then ScanWorldObjects() end end,true)
FilterTab:Toggle("Items",function(v) Settings.Filter.Items=v; if v then ScanWorldObjects() end end,true)
FilterTab:Separator(); FilterTab:Toggle("Object Highlights",function(v) Settings.Highlights=v; if not v then for _,d in pairs(Highlight_Cache) do pcall(function() d.Highlight:Destroy() end) end; Highlight_Cache={} else ScanWorldObjects() end end,true)

local RageTab = Win:Tab("Rage")
RageTab:Label("Kill System", Color3.fromRGB(255, 100, 100))

local targetFrame = Instance.new("Frame", RageTab.Page)
targetFrame.Size = UDim2.new(1, 0, 0, 44)
targetFrame.BackgroundColor3 = Color3.fromRGB(35, 35, 50)
targetFrame.BackgroundTransparency = 0.5
targetFrame.BorderSizePixel = 0
Instance.new("UICorner", targetFrame).CornerRadius = UDim.new(0, 8)

local tAvatar = Instance.new("ImageLabel", targetFrame)
tAvatar.Size = UDim2.new(0, 30, 0, 30)
tAvatar.Position = UDim2.new(0, 7, 0.5, 0)
tAvatar.AnchorPoint = Vector2.new(0, 0.5)
tAvatar.BackgroundTransparency = 1
tAvatar.Visible = false
Instance.new("UICorner", tAvatar).CornerRadius = UDim.new(1, 0)

local tName = Instance.new("TextLabel", targetFrame)
tName.Size = UDim2.new(1, -50, 0, 16)
tName.Position = UDim2.new(0, 42, 0, 5)
tName.BackgroundTransparency = 1
tName.Text = ""
tName.Font = Enum.Font.GothamBold
tName.TextSize = 12
tName.TextColor3 = Color3.new(1, 1, 1)
tName.TextXAlignment = Enum.TextXAlignment.Left
tName.Visible = false

local tStatus = Instance.new("TextLabel", targetFrame)
tStatus.Size = UDim2.new(1, -50, 0, 14)
tStatus.Position = UDim2.new(0, 42, 0, 22)
tStatus.BackgroundTransparency = 1
tStatus.Text = "  Idle"
tStatus.Font = Enum.Font.Gotham
tStatus.TextSize = 11
tStatus.TextColor3 = Color3.fromRGB(160, 160, 180)
tStatus.TextXAlignment = Enum.TextXAlignment.Left

local tNoTarget = Instance.new("TextLabel", targetFrame)
tNoTarget.Size = UDim2.new(1, -14, 1, 0)
tNoTarget.Position = UDim2.new(0, 7, 0, 0)
tNoTarget.BackgroundTransparency = 1
tNoTarget.Text = "No Target"
tNoTarget.Font = Enum.Font.GothamMedium
tNoTarget.TextSize = 12
tNoTarget.TextColor3 = Color3.fromRGB(120, 120, 140)
tNoTarget.TextXAlignment = Enum.TextXAlignment.Left

RageSystem.TargetAvatar = tAvatar
RageSystem.TargetLabel = tName
RageSystem.StatusLabel = tStatus

local origUpdateTarget = UpdateTargetDisplay
UpdateTargetDisplay = function(player)
    if player then
        tAvatar.Image = "rbxthumb://type=AvatarHeadShot&id=" .. player.UserId .. "&w=150&h=150"
        tAvatar.Visible = true
        tName.Text = player.DisplayName
        tName.Visible = true
        tStatus.Text = "  Attacking..."
        tStatus.TextColor3 = Color3.fromRGB(255, 100, 100)
        tNoTarget.Visible = false
    else
        tAvatar.Visible = false
        tName.Visible = false
        tStatus.Text = "  Idle"
        tStatus.TextColor3 = Color3.fromRGB(160, 160, 180)
        tNoTarget.Visible = true
    end
end

RageTab:Button("Kill (Select Target)", function()
    if RageSystem.Active or RageSystem.KillAllActive then return end
    Library:ShowPlayerList(function(selectedPlayer)
        StartKill(selectedPlayer)
    end)
end)

RageTab:Button("Kill All", function()
    if RageSystem.Active or RageSystem.KillAllActive then
        StopRage()
    else
        StartKillAll()
    end
end)

RageTab:Button("Stop", function()
    StopRage()
end)

RageTab:Separator()
RageTab:Label("Kill = TP 7s + click 2s CD")
RageTab:Label("Kill All = cycle all players")

local MiscTab = Win:Tab("Misc")
MiscTab:Label("Visual"); MiscTab:Toggle("Fullbright",function(v) Settings.Fullbright=v; if v then EnableFullbright() else DisableFullbright() end end)
MiscTab:Toggle("Watermark",function(v) Settings.Watermark=v end,true)
MiscTab:Separator(); MiscTab:Label("Camera"); MiscTab:Toggle("Freecam [Z]",function(v) Settings.Freecam=v; if not v and Freecam.Active then StopFreecam() end end)
MiscTab:Slider("Freecam Speed",1,5,1,function(v) Settings.FreecamSpeed=v end)
MiscTab:Separator(); MiscTab:Label("Utility"); MiscTab:Toggle("Anti-AFK",function(v) Settings.AntiAFK=v end,true)
MiscTab:Separator(); MiscTab:Label("Actions")
MiscTab:Button("Rescan World",function() for _,d in pairs(Highlight_Cache) do pcall(function() d.Highlight:Destroy() end) end; Highlight_Cache={}; ScanWorldObjects() end)
MiscTab:Button("Clear All ESP",function() for _,d in pairs(Highlight_Cache) do pcall(function() d.Highlight:Destroy() end) end; Highlight_Cache={}; for _,d in pairs(Generator_Data) do pcall(function() d.Label:Remove(); if d.Listener then d.Listener:Disconnect() end end) end; Generator_Data={} end)
MiscTab:Button("Unload Script",function() Cleanup() end)

local InfoTab = Win:Tab("Info")
InfoTab:Label("NeverWare VD",Color3.fromRGB(255,150,200)); InfoTab:Label("Toggle UI: END"); InfoTab:Label("Freecam: Z (WASD+QE)")
InfoTab:Separator(); InfoTab:Label("ESP Colors:")
InfoTab:Label("  Survivor = Green",Color3.fromRGB(100,255,100)); InfoTab:Label("  Killer = Red",Color3.fromRGB(255,100,100))
InfoTab:Label("  Generator = Purple",Color3.fromRGB(200,140,255)); InfoTab:Label("  Exit Gate = Green",Color3.fromRGB(100,255,150))
InfoTab:Label("  Window = White",Color3.fromRGB(255,255,255)); InfoTab:Label("  Hook = Red",Color3.fromRGB(255,100,100))
InfoTab:Label("  Pallet = Orange",Color3.fromRGB(255,210,120)); InfoTab:Label("  Item = Cyan",Color3.fromRGB(100,255,200))

function Cleanup()
    ScriptUnloaded = true; StopRage()
    if Freecam.Active then StopFreecam() end
    pcall(function() Win:Destroy() end)
    for p,_ in pairs(ESP_Cache) do CleanupPlayerESP(p) end
    for _,d in pairs(Highlight_Cache) do pcall(function() d.Highlight:Destroy() end) end
    for _,d in pairs(Generator_Data) do pcall(function() d.Label:Remove(); if d.Listener then d.Listener:Disconnect() end end) end
    pcall(function() for _,v in pairs(WM) do v:Remove() end end)
    for _,c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
    if Settings.Fullbright then DisableFullbright() end
end

for _,p in ipairs(Players:GetPlayers()) do SetupPlayerESP(p) end
table.insert(Connections, Players.PlayerAdded:Connect(SetupPlayerESP))
table.insert(Connections, Players.PlayerRemoving:Connect(CleanupPlayerESP))
task.wait(1); ScanWorldObjects(); SetupAntiAFK()

table.insert(Connections, RunService.RenderStepped:Connect(function() if ScriptUnloaded then return end; UpdatePlayerESP(); UpdateGeneratorLabels() end))
local lastScan = 0; table.insert(Connections, RunService.Heartbeat:Connect(function() if ScriptUnloaded then return end; if _Tick()-lastScan>=5 then ScanWorldObjects(); lastScan=_Tick() end end))
table.insert(Connections, Workspace.DescendantAdded:Connect(function(obj)
    if ScriptUnloaded or not Settings.Highlights then return end
    task.defer(function()
        if not obj or not obj.Parent then return end; local n,nl=obj.Name,obj.Name:lower()
        if nl:find("crate") or nl:find("wood") or nl:find("locker") then return end
        if obj:GetAttribute("RepairProgress")~=nil and Settings.Filter.Generators then SetupGeneratorTracker(obj); CreateHighlight(obj,Settings.Colors.Generator)
        elseif n=="Window" and obj:IsA("Model") and Settings.Filter.Windows then CreateHighlight(obj,Settings.Colors.Window)
        elseif n=="Palletwrong" and obj:IsA("Model") and Settings.Filter.Pallets then CreateHighlight(obj,Settings.Colors.Pallet)
        elseif nl:find("hook") and not nl:find("hooksmeat") and Settings.Filter.Hooks then CreateHighlight(obj,Settings.Colors.Hook)
        elseif n=="Gate" and obj:IsA("Model") and Settings.Filter.Exits then CreateHighlight(obj,Settings.Colors.Exit) end
    end)
end))
