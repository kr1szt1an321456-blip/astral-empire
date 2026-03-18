-- AE LOADER v6.0
-- LocalScript -> StarterPlayerScripts

local Players          = game:GetService("Players")
local RunService       = game:GetService("RunService")
local TweenService     = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace        = game:GetService("Workspace")

local LP     = Players.LocalPlayer
local PGui   = LP:WaitForChild("PlayerGui")
local Camera = Workspace.CurrentCamera

-- cleanup old GUI
pcall(function()
    if PGui:FindFirstChild("AE_GUI")     then PGui.AE_GUI:Destroy()     end
    if PGui:FindFirstChild("AE_Welcome") then PGui.AE_Welcome:Destroy() end
end)

-- ════════════════════════════════════════
--  STATE
-- ════════════════════════════════════════
local espEnabled  = false
local tagsEnabled = false
local aimEnabled  = false
local flyEnabled  = false

local highlights  = {}
local nameTags    = {}
local fillTrans   = 0.5
local flySpeed    = 50
local flyConn     = nil

-- teleport state
local tpLoopEnabled = false
local tpLoopConn    = nil
local tpOffset      = Vector3.new(0, 3, 2)   -- land slightly behind & above target
local aimPart     = "Head"
local aimSmooth   = 0.18
local aimFOV      = 120
local aimTarget   = nil

local ENEMY_COL   = Color3.fromRGB(255, 80,  80)
local ALLY_COL    = Color3.fromRGB(80,  220, 120)
local NOTEAM_COL  = Color3.fromRGB(180, 80,  255)

-- ── Bone ESP state ──
local boneEnabled      = false
local boneLines        = {}   -- [player] = { lines = {BillboardGui...}, folder = Folder }
local boneColor        = Color3.fromRGB(80, 180, 255)
local boneWidth        = 0.04
local boneTransparency = 0

-- Roblox R15 bone connections (parent → child pairs)
local BONE_PAIRS = {
    {"Head",       "UpperTorso"},
    {"UpperTorso", "LowerTorso"},
    {"LowerTorso", "LeftUpperLeg"},
    {"LowerTorso", "RightUpperLeg"},
    {"LeftUpperLeg","LeftLowerLeg"},
    {"RightUpperLeg","RightLowerLeg"},
    {"LeftLowerLeg","LeftFoot"},
    {"RightLowerLeg","RightFoot"},
    {"UpperTorso", "LeftUpperArm"},
    {"UpperTorso", "RightUpperArm"},
    {"LeftUpperArm","LeftLowerArm"},
    {"RightUpperArm","RightLowerArm"},
    {"LeftLowerArm","LeftHand"},
    {"RightLowerArm","RightHand"},
}

-- keybind state
local menuKey     = Enum.KeyCode.RightShift
local espKey      = Enum.KeyCode.E
local rebinding   = nil  -- "menu" | "esp" | nil

-- ════════════════════════════════════════
--  SMALL HELPERS
-- ════════════════════════════════════════
local function C(p, r)
    local c = Instance.new("UICorner", p)
    c.CornerRadius = UDim.new(0, r or 10)
end
local function S(p, col, thick)
    local s = Instance.new("UIStroke", p)
    s.Color = col or Color3.fromRGB(160,80,255)
    s.Thickness = thick or 1.5
    return s
end
local function TW(obj, t, props)
    TweenService:Create(obj, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

-- ════════════════════════════════════════
--  COOL FX PACK
-- ════════════════════════════════════════
local function ripple(btn)
    local circle = Instance.new("Frame")
    circle.Parent = btn
    circle.BackgroundColor3 = Color3.fromRGB(255,255,255)
    circle.BackgroundTransparency = 0.6
    circle.Size = UDim2.new(0,0,0,0)
    circle.AnchorPoint = Vector2.new(0.5,0.5)
    circle.Position = UDim2.new(0.5,0,0.5,0)
    circle.ZIndex = btn.ZIndex + 1
    local c = Instance.new("UICorner", circle)
    c.CornerRadius = UDim.new(1,0)
    TweenService:Create(circle, TweenInfo.new(0.4), {
        Size = UDim2.new(0,200,0,200),
        BackgroundTransparency = 1
    }):Play()
    task.delay(0.4, function() circle:Destroy() end)
end

local function playClick()
    local s = Instance.new("Sound")
    s.SoundId = "rbxassetid://12221967"
    s.Volume = 1
    s.Parent = Workspace
    s:Play()
    game.Debris:AddItem(s, 2)
end

local function rainbow(speed)
    return Color3.fromHSV((tick()*speed)%1, 1, 1)
end

local function cameraShake(cam)
    for i = 1, 5 do
        cam.CFrame = cam.CFrame * CFrame.new(
            math.random(-1,1)*0.2,
            math.random(-1,1)*0.2,
            0
        )
        task.wait(0.02)
    end
end

-- ════════════════════════════════════════
--  TEAM COLOR
-- ════════════════════════════════════════
local function teamColor(p)
    local mt, pt = LP.Team, p.Team
    if mt and pt then
        if mt == pt then return ALLY_COL, "ALLY" end
        return ENEMY_COL, "ENEMY"
    elseif pt then
        return pt.TeamColor.Color, pt.Name
    end
    return NOTEAM_COL, "PLAYER"
end

-- ════════════════════════════════════════
--  NAME TAGS
-- ════════════════════════════════════════
local function removeTag(p)
    if nameTags[p] then
        pcall(function() nameTags[p]:Destroy() end)
        nameTags[p] = nil
    end
end

local function applyTag(p, char)
    removeTag(p)
    if not tagsEnabled or not espEnabled then return end
    local hrp = char:WaitForChild("HumanoidRootPart", 4)
    if not hrp then return end
    local bill = Instance.new("BillboardGui")
    bill.Adornee = hrp; bill.AlwaysOnTop = true
    bill.Size = UDim2.new(0,80,0,26); bill.StudsOffset = Vector3.new(0,-3.8,0)
    bill.ResetOnSpawn = false; bill.Parent = hrp
    local bg = Instance.new("Frame", bill)
    bg.Size = UDim2.new(1,0,1,0); bg.BackgroundColor3 = Color3.fromRGB(8,0,20)
    bg.BackgroundTransparency = 0.3; bg.BorderSizePixel = 0
    C(bg, 5)
    local bgS = S(bg, NOTEAM_COL, 1)
    local nL = Instance.new("TextLabel", bg)
    nL.Size = UDim2.new(1,-4,0.54,0); nL.Position = UDim2.new(0,2,0,1)
    nL.BackgroundTransparency = 1; nL.Text = p.DisplayName
    nL.Font = Enum.Font.GothamBold; nL.TextSize = 8
    nL.TextColor3 = Color3.fromRGB(230,200,255); nL.TextTruncate = Enum.TextTruncate.AtEnd
    local tL = Instance.new("TextLabel", bg)
    tL.Size = UDim2.new(1,-4,0.42,0); tL.Position = UDim2.new(0,2,0.55,0)
    tL.BackgroundTransparency = 1; tL.Font = Enum.Font.GothamSemibold; tL.TextSize = 7
    local col, lbl = teamColor(p)
    bgS.Color = col; tL.Text = "["..lbl.."]"; tL.TextColor3 = col
    nameTags[p] = bill
end

-- ════════════════════════════════════════
--  BONE ESP
-- ════════════════════════════════════════
local function removeBones(p)
    if boneLines[p] then
        pcall(function() boneLines[p].folder:Destroy() end)
        boneLines[p] = nil
    end
end

local function drawBones(p, char)
    removeBones(p)
    if not boneEnabled then return end
    local folder = Instance.new("Folder")
    folder.Name = "BoneESP_" .. p.Name
    folder.Parent = char
    local pairs_list = {}
    for _, pair in ipairs(BONE_PAIRS) do
        -- only add if both parts exist in this character
        if char:FindFirstChild(pair[1]) and char:FindFirstChild(pair[2]) then
            table.insert(pairs_list, {pair[1], pair[2]})
        end
    end
    boneLines[p] = {folder = folder, pairs = pairs_list}
end

-- Bone rendering via RenderStepped using screen lines (BillboardGui approach)
local boneGui = Instance.new("ScreenGui")
boneGui.Name = "AE_BoneLines"
boneGui.ResetOnSpawn = false
boneGui.IgnoreGuiInset = true
boneGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
boneGui.Parent = PGui

-- Pool of line frames
local linePool = {}
local function getLine()
    for _, ln in ipairs(linePool) do
        if not ln.inUse then ln.inUse = true; ln.frame.Visible = true; return ln end
    end
    local f = Instance.new("Frame", boneGui)
    f.BackgroundColor3 = boneColor; f.BorderSizePixel = 0; f.ZIndex = 8
    f.AnchorPoint = Vector2.new(0, 0.5)
    local entry = {frame = f, inUse = true}
    table.insert(linePool, entry)
    return entry
end
local function releaseAllLines()
    for _, ln in ipairs(linePool) do
        ln.inUse = false; ln.frame.Visible = false
    end
end

local function drawScreenLine(screenA, screenB)
    local ln = getLine()
    local f = ln.frame
    local dx = screenB.X - screenA.X
    local dy = screenB.Y - screenA.Y
    local len = math.sqrt(dx*dx + dy*dy)
    if len < 1 then return end
    local angle = math.atan2(dy, dx)
    local thick = math.max(1, boneWidth * 30)
    f.Size = UDim2.new(0, len, 0, thick)
    f.Position = UDim2.new(0, screenA.X, 0, screenA.Y)
    f.Rotation = math.deg(angle)
    f.BackgroundColor3 = boneColor
    f.BackgroundTransparency = boneTransparency
    f.Visible = true
end

-- Helper: project a part's world pos to screen, returns Vector2 or nil
local function toScreen(part)
    local ok, result = pcall(function()
        local v, onScreen = Camera:WorldToViewportPoint(part.Position)
        if not onScreen then return nil end
        return Vector2.new(v.X, v.Y)
    end)
    return ok and result or nil
end

RunService.RenderStepped:Connect(function()
    releaseAllLines()
    if not boneEnabled then return end
    for p, data in pairs(boneLines) do
        if not p or not p.Character then continue end
        -- Cache screen positions for all parts this frame
        local screenPos = {}
        for _, pair in ipairs(data.pairs) do
            for _, partName in ipairs({pair[1], pair[2]}) do
                if not screenPos[partName] then
                    local part = p.Character:FindFirstChild(partName)
                    if part then
                        screenPos[partName] = toScreen(part)
                    end
                end
            end
        end
        -- Draw each connected segment using cached positions
        for _, pair in ipairs(data.pairs) do
            local spA = screenPos[pair[1]]
            local spB = screenPos[pair[2]]
            if spA and spB then
                drawScreenLine(spA, spB)
            end
        end
    end
end)

-- ════════════════════════════════════════
--  HIGHLIGHTS
-- ════════════════════════════════════════
local function removeHL(p)
    if highlights[p] then
        pcall(function() highlights[p]:Destroy() end)
        highlights[p] = nil
    end
end

local function applyHL(p)
    if p == LP then return end
    local function onChar(char)
        removeHL(p); removeTag(p)
        if not espEnabled then return end
        local col = teamColor(p)
        local h = Instance.new("Highlight")
        h.FillColor = col; h.OutlineColor = col
        h.FillTransparency = fillTrans; h.OutlineTransparency = 0
        h.Adornee = char; h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
        h.Parent = char; highlights[p] = h
        task.spawn(applyTag, p, char)
        -- draw bones if enabled
        if boneEnabled then task.spawn(drawBones, p, char) end
    end
    p.CharacterAdded:Connect(onChar)
    if p.Character then onChar(p.Character) end
end

local function fullRemove(p)
    removeHL(p); removeTag(p); removeBones(p)
    if aimTarget == p then aimTarget = nil end
end

Players.PlayerAdded:Connect(function(p)
    p:GetPropertyChangedSignal("Team"):Connect(function()
        if espEnabled and p.Character then applyHL(p) end
    end)
end)
Players.PlayerRemoving:Connect(fullRemove)
for _, p in ipairs(Players:GetPlayers()) do
    p:GetPropertyChangedSignal("Team"):Connect(function()
        if espEnabled and p.Character then applyHL(p) end
    end)
end

-- ════════════════════════════════════════
--  FLY
-- ════════════════════════════════════════
local function startFly()
    local char = LP.Character or LP.CharacterAdded:Wait()
    local hrp  = char:FindFirstChild("HumanoidRootPart")
    local hum  = char:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum then return end
    hum.PlatformStand = true
    local bv = Instance.new("BodyVelocity", hrp)
    bv.Velocity = Vector3.zero; bv.MaxForce = Vector3.new(1e5,1e5,1e5)
    local bg = Instance.new("BodyGyro", hrp)
    bg.MaxTorque = Vector3.new(1e5,1e5,1e5); bg.D = 100
    flyConn = RunService.RenderStepped:Connect(function()
        if not flyEnabled then return end
        local dir = Vector3.zero; local cf = Camera.CFrame
        if UserInputService:IsKeyDown(Enum.KeyCode.W)            then dir += cf.LookVector  end
        if UserInputService:IsKeyDown(Enum.KeyCode.S)            then dir -= cf.LookVector  end
        if UserInputService:IsKeyDown(Enum.KeyCode.A)            then dir -= cf.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.D)            then dir += cf.RightVector end
        if UserInputService:IsKeyDown(Enum.KeyCode.Space)        then dir += Vector3.yAxis  end
        if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)  then dir -= Vector3.yAxis  end
        if dir.Magnitude > 0 then dir = dir.Unit end
        bv.Velocity = dir * flySpeed; bg.CFrame = cf
    end)
end

local function stopFly()
    if flyConn then flyConn:Disconnect(); flyConn = nil end
    local char = LP.Character; if not char then return end
    local hrp = char:FindFirstChild("HumanoidRootPart")
    local hum = char:FindFirstChildOfClass("Humanoid")
    if hrp then
        local bv = hrp:FindFirstChildOfClass("BodyVelocity")
        local bg = hrp:FindFirstChildOfClass("BodyGyro")
        if bv then bv:Destroy() end
        if bg then bg:Destroy() end
    end
    if hum then hum.PlatformStand = false end
end

LP.CharacterAdded:Connect(function()
    if flyEnabled then task.wait(0.5); startFly() end
end)

-- ════════════════════════════════════════
--  AIMBOT
-- ════════════════════════════════════════
local function getNearest()
    local cx, cy = Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2
    local best, bestD = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p == LP then continue end
        local char = p.Character; if not char then continue end
        local part = char:FindFirstChild(aimPart == "Torso" and "UpperTorso" or "Head")
                  or char:FindFirstChild("Torso") or char:FindFirstChild("Head")
        if not part then continue end
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then continue end
        local sp, on = Camera:WorldToViewportPoint(part.Position)
        if not on then continue end
        local d = math.sqrt((sp.X-cx)^2 + (sp.Y-cy)^2)
        if d < aimFOV and d < bestD then bestD = d; best = p end
    end
    return best
end

RunService.RenderStepped:Connect(function()
    if not aimEnabled then aimTarget = nil; return end
    aimTarget = getNearest()
    if not aimTarget then return end
    local char = aimTarget.Character; if not char then return end
    local part = char:FindFirstChild(aimPart == "Torso" and "UpperTorso" or "Head")
              or char:FindFirstChild("Torso") or char:FindFirstChild("Head")
    if not part then return end
    Camera.CFrame = Camera.CFrame:Lerp(CFrame.new(Camera.CFrame.Position, part.Position), aimSmooth)
    -- red aura pulse on locked target
    if aimTarget then
        local auraChar = aimTarget.Character
        if auraChar then
            local aura = Instance.new("Highlight")
            aura.FillColor = Color3.fromRGB(255,50,80)
            aura.FillTransparency = 0.7
            aura.OutlineTransparency = 1
            aura.Adornee = auraChar
            aura.Parent = auraChar
            task.delay(0.1, function()
                aura:Destroy()
            end)
        end
    end
end)

-- ════════════════════════════════════════
--  TELEPORT
-- ════════════════════════════════════════
local function getNearestByDistance()
    local myChar = LP.Character; if not myChar then return nil end
    local myHRP  = myChar:FindFirstChild("HumanoidRootPart"); if not myHRP then return nil end
    local best, bestD = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p == LP then continue end
        local char = p.Character; if not char then continue end
        local hrp  = char:FindFirstChild("HumanoidRootPart"); if not hrp then continue end
        local hum  = char:FindFirstChildOfClass("Humanoid")
        if hum and hum.Health <= 0 then continue end
        local d = (hrp.Position - myHRP.Position).Magnitude
        if d < bestD then bestD = d; best = p end
    end
    return best
end

local function doTeleport()
    local myChar = LP.Character; if not myChar then return end
    local myHRP  = myChar:FindFirstChild("HumanoidRootPart"); if not myHRP then return end
    local target = getNearestByDistance(); if not target then return end
    local tChar  = target.Character; if not tChar then return end
    local tHRP   = tChar:FindFirstChild("HumanoidRootPart"); if not tHRP then return end
    myHRP.CFrame = tHRP.CFrame * CFrame.new(tpOffset)
end

local function startTpLoop(interval)
    if tpLoopConn then tpLoopConn:Disconnect(); tpLoopConn = nil end
    tpLoopEnabled = true
    tpLoopConn = RunService.Heartbeat:Connect(function()
        if not tpLoopEnabled then
            tpLoopConn:Disconnect(); tpLoopConn = nil; return
        end
    end)
    task.spawn(function()
        while tpLoopEnabled do
            doTeleport()
            task.wait(interval)
        end
    end)
end

local function stopTpLoop()
    tpLoopEnabled = false
    if tpLoopConn then tpLoopConn:Disconnect(); tpLoopConn = nil end
end

-- ════════════════════════════════════════
--  GUI
-- ════════════════════════════════════════
local Gui = Instance.new("ScreenGui")
Gui.Name = "AE_GUI"; Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true; Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Gui.Parent = PGui

-- ── AE Button (right middle) ──
local OpenBtn = Instance.new("TextButton", Gui)
OpenBtn.Size = UDim2.new(0,52,0,52); OpenBtn.Position = UDim2.new(1,-66,0.5,-26)
OpenBtn.BackgroundColor3 = Color3.fromRGB(16,0,38); OpenBtn.TextColor3 = Color3.fromRGB(215,150,255)
OpenBtn.Text = "AE"; OpenBtn.Font = Enum.Font.GothamBold; OpenBtn.TextSize = 17
OpenBtn.BorderSizePixel = 0; OpenBtn.ZIndex = 5; OpenBtn.Visible = false
C(OpenBtn, 100)
local openStk = S(OpenBtn, Color3.fromRGB(150,55,255), 2)
TweenService:Create(openStk, TweenInfo.new(1,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
    {Color=Color3.fromRGB(255,190,255), Thickness=3.2}):Play()

-- ── Main Window ──
local WW, WH = 340, 640
local Win = Instance.new("Frame", Gui)
Win.Size = UDim2.new(0,WW,0,WH); Win.Position = UDim2.new(0.5,-WW/2,0.5,-WH/2)
Win.BackgroundColor3 = Color3.fromRGB(7,0,18); Win.BorderSizePixel = 0
Win.Visible = false; Win.ZIndex = 10; Win.ClipsDescendants = false
C(Win, 18); S(Win, Color3.fromRGB(120,45,230), 1.8)

-- star/planet clip layer
local Clip = Instance.new("Frame", Win)
Clip.Size = UDim2.new(1,0,1,0); Clip.BackgroundTransparency = 1
Clip.ClipsDescendants = true; Clip.ZIndex = 10; C(Clip, 18)

math.randomseed(12345)
for _ = 1, 60 do
    local s = Instance.new("Frame", Clip); local sz = math.random(1,3)
    s.Size = UDim2.new(0,sz,0,sz)
    s.Position = UDim2.new(math.random(0,100)/100,0,math.random(0,100)/100,0)
    s.BackgroundColor3 = Color3.fromRGB(math.random(180,255),math.random(150,220),255)
    s.BackgroundTransparency = math.random(20,55)/100; s.BorderSizePixel = 0; s.ZIndex = 11
    C(s, 100)
    TweenService:Create(s,TweenInfo.new(math.random(10,26)/10,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
        {BackgroundTransparency=math.random(60,92)/100}):Play()
end

local function mkPlanet(px,py,sz,col,ring)
    local p = Instance.new("Frame", Clip)
    p.Size=UDim2.new(0,sz,0,sz); p.Position=UDim2.new(0,px,0,py)
    p.BackgroundColor3=col; p.BorderSizePixel=0; p.ZIndex=12
    C(p,100); S(p,ring,2.5)
    TweenService:Create(p,TweenInfo.new(4,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
        {Position=UDim2.new(0,px,0,py-10)}):Play()
end
mkPlanet(WW-58,12, 46, Color3.fromRGB(75,12,135),  Color3.fromRGB(195,85,255))
mkPlanet(-16, WH-58,38, Color3.fromRGB(42,4,88),   Color3.fromRGB(155,55,255))
mkPlanet(WW/2-10,WH-30,22,Color3.fromRGB(105,28,165),Color3.fromRGB(230,135,255))

local function shootStars()
    for _ = 1, math.random(3,6) do
        task.spawn(function()
            task.wait(math.random(0,8)/10)
            local sx = math.random(10,WW-10)
            local s = Instance.new("Frame", Clip)
            s.Size=UDim2.new(0,math.random(2,5),0,math.random(2,5)); s.Position=UDim2.new(0,sx,0,-5)
            s.BackgroundColor3=Color3.fromRGB(245,210,255); s.BackgroundTransparency=0
            s.BorderSizePixel=0; s.ZIndex=25; C(s,100)
            TweenService:Create(s,TweenInfo.new(0.65,Enum.EasingStyle.Quad,Enum.EasingDirection.In),
                {Position=UDim2.new(0,sx+math.random(-20,20),0,WH+8),BackgroundTransparency=0.7}):Play()
            task.wait(0.65)
            TweenService:Create(s,TweenInfo.new(0.5,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),
                {Position=UDim2.new(0,sx,0,-5),BackgroundTransparency=0}):Play()
            task.wait(0.5); s:Destroy()
        end)
    end
end

-- ── Title bar ──
local TBar = Instance.new("Frame", Win)
TBar.Size=UDim2.new(1,0,0,46); TBar.BackgroundColor3=Color3.fromRGB(18,0,46)
TBar.BorderSizePixel=0; TBar.ZIndex=14; C(TBar,18)
local TBPatch = Instance.new("Frame", TBar)
TBPatch.Size=UDim2.new(1,0,0,18); TBPatch.Position=UDim2.new(0,0,1,-18)
TBPatch.BackgroundColor3=Color3.fromRGB(18,0,46); TBPatch.BorderSizePixel=0; TBPatch.ZIndex=14
local TitleLbl = Instance.new("TextLabel", TBar)
TitleLbl.Size=UDim2.new(1,-52,1,0); TitleLbl.Position=UDim2.new(0,14,0,0)
TitleLbl.BackgroundTransparency=1; TitleLbl.Text="* AE LOADER *"
TitleLbl.Font=Enum.Font.GothamBold; TitleLbl.TextSize=16
TitleLbl.TextColor3=Color3.fromRGB(205,145,255); TitleLbl.TextXAlignment=Enum.TextXAlignment.Left; TitleLbl.ZIndex=15
TweenService:Create(TitleLbl,TweenInfo.new(1.5,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
    {TextColor3=Color3.fromRGB(255,215,255)}):Play()
local CloseBtn = Instance.new("TextButton", TBar)
CloseBtn.Size=UDim2.new(0,28,0,28); CloseBtn.Position=UDim2.new(1,-38,0.5,-14)
CloseBtn.BackgroundColor3=Color3.fromRGB(130,28,210); CloseBtn.TextColor3=Color3.new(1,1,1)
CloseBtn.Text="X"; CloseBtn.Font=Enum.Font.GothamBold; CloseBtn.TextSize=13
CloseBtn.BorderSizePixel=0; CloseBtn.ZIndex=16; C(CloseBtn,100)

-- ── Tab bar (6 tabs: ESP / AIMBOT / FLY / TP / SAV / SET) ──
local TabBar = Instance.new("Frame", Win)
TabBar.Size=UDim2.new(0.92,0,0,28); TabBar.Position=UDim2.new(0.04,0,0,52)
TabBar.BackgroundColor3=Color3.fromRGB(12,0,28); TabBar.BorderSizePixel=0; TabBar.ZIndex=14
C(TabBar,7); S(TabBar,Color3.fromRGB(70,25,130),1)

local TAB_NAMES = {"ESP","AIM","FLY","TP","SAV","SET"}
local tabBtns = {}
for i = 1, #TAB_NAMES do
    local b = Instance.new("TextButton", TabBar)
    b.Size=UDim2.new(1/#TAB_NAMES,-3,1,-4); b.Position=UDim2.new((i-1)/#TAB_NAMES,2,0,2)
    b.BackgroundColor3=Color3.fromRGB(12,0,28); b.TextColor3=Color3.fromRGB(120,75,175)
    b.Text=TAB_NAMES[i]; b.Font=Enum.Font.GothamBold; b.TextSize=10
    b.BorderSizePixel=0; b.ZIndex=15; C(b,5)
    tabBtns[i] = b
end

local TabLine = Instance.new("Frame", TabBar)
TabLine.Size=UDim2.new(1/#TAB_NAMES,-3,0,2); TabLine.Position=UDim2.new(0,2,1,-2)
TabLine.BackgroundColor3=Color3.fromRGB(180,80,255); TabLine.BorderSizePixel=0; TabLine.ZIndex=16; C(TabLine,2)

-- ── Pages ──
local pages = {}
for i = 1, 6 do
    local f = Instance.new("Frame", Win)
    f.Size=UDim2.new(1,0,1,-86); f.Position=UDim2.new(0,0,0,86)
    f.BackgroundTransparency=1; f.BorderSizePixel=0
    f.ClipsDescendants=true; f.ZIndex=13; f.Visible=(i==1)
    pages[i] = f
end
local PageESP,PageAim,PageFly,PageTP,PageSave,PageSet = pages[1],pages[2],pages[3],pages[4],pages[5],pages[6]

-- ══════════════════════════════════════
--  REUSABLE UI COMPONENTS
-- ══════════════════════════════════════

-- Status badge: returns (frame, setFn)
local function mkBadge(parent, yPos)
    local f = Instance.new("Frame", parent)
    f.Size=UDim2.new(0,140,0,28); f.Position=UDim2.new(0.5,-70,0,yPos)
    f.BackgroundColor3=Color3.fromRGB(12,0,28); f.BorderSizePixel=0; f.ZIndex=14
    C(f,8); S(f,Color3.fromRGB(80,30,130),1)
    local dot = Instance.new("Frame", f)
    dot.Size=UDim2.new(0,9,0,9); dot.Position=UDim2.new(0,9,0.5,-4)
    dot.BackgroundColor3=Color3.fromRGB(255,65,75); dot.BorderSizePixel=0; dot.ZIndex=15; C(dot,100)
    local lbl = Instance.new("TextLabel", f)
    lbl.Size=UDim2.new(1,-25,1,0); lbl.Position=UDim2.new(0,23,0,0)
    lbl.BackgroundTransparency=1; lbl.Font=Enum.Font.GothamBold; lbl.TextSize=11
    lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.ZIndex=15
    lbl.TextColor3=Color3.fromRGB(255,65,75); lbl.Text="OFF"
    local function set(on, txt)
        local col = on and Color3.fromRGB(80,255,155) or Color3.fromRGB(255,65,75)
        dot.BackgroundColor3=col; lbl.TextColor3=col; lbl.Text=txt or (on and "ON" or "OFF")
    end
    return f, set
end

-- Toggle button: returns (btn, setFn)
local function mkToggle(parent, label, yPos, w)
    w = w or 210
    local btn = Instance.new("TextButton", parent)
    btn.Size=UDim2.new(0,w,0,40); btn.Position=UDim2.new(0.5,-w/2,0,yPos)
    btn.BackgroundColor3=Color3.fromRGB(20,4,48); btn.TextColor3=Color3.fromRGB(130,80,170)
    btn.Text=label; btn.Font=Enum.Font.GothamBold; btn.TextSize=13
    btn.BorderSizePixel=0; btn.ZIndex=14; C(btn,12)
    local stk = S(btn, Color3.fromRGB(70,25,120), 1.5)
    local tweenRef = nil
    local function set(on)
        if tweenRef then tweenRef:Cancel() end
        if on then
            TW(btn,.2,{BackgroundColor3=Color3.fromRGB(100,20,200)})
            btn.TextColor3=Color3.fromRGB(255,255,255)
            stk.Color=Color3.fromRGB(200,100,255); stk.Thickness=2
            tweenRef = TweenService:Create(stk,
                TweenInfo.new(0.9,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
                {Color=Color3.fromRGB(255,180,255),Thickness=3})
            tweenRef:Play()
        else
            TW(btn,.2,{BackgroundColor3=Color3.fromRGB(20,4,48)})
            btn.TextColor3=Color3.fromRGB(130,80,170)
            stk.Color=Color3.fromRGB(70,25,120); stk.Thickness=1.5
        end
    end
    return btn, set
end

-- Slider: returns (track, fill, knob, labelLbl)
local function mkSlider(parent, labelTxt, yPos, initVal)
    local lbl = Instance.new("TextLabel", parent)
    lbl.Size=UDim2.new(0.88,0,0,16); lbl.Position=UDim2.new(0.06,0,0,yPos)
    lbl.BackgroundTransparency=1; lbl.TextColor3=Color3.fromRGB(140,85,200)
    lbl.Text=labelTxt; lbl.Font=Enum.Font.GothamSemibold; lbl.TextSize=10
    lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.ZIndex=14
    local track = Instance.new("Frame", parent)
    track.Size=UDim2.new(0.88,0,0,8); track.Position=UDim2.new(0.06,0,0,yPos+20)
    track.BackgroundColor3=Color3.fromRGB(22,3,50); track.BorderSizePixel=0; track.ZIndex=14; C(track,100)
    local fill = Instance.new("Frame", track)
    fill.Size=UDim2.new(initVal,0,1,0); fill.BackgroundColor3=Color3.fromRGB(145,50,235)
    fill.BorderSizePixel=0; fill.ZIndex=15; C(fill,100)
    local knob = Instance.new("Frame", track)
    knob.Size=UDim2.new(0,16,0,16); knob.AnchorPoint=Vector2.new(0.5,0.5)
    knob.Position=UDim2.new(initVal,0,0.5,0); knob.BackgroundColor3=Color3.fromRGB(205,145,255)
    knob.BorderSizePixel=0; knob.ZIndex=16; C(knob,100)
    -- drag
    local dragging = false
    knob.InputBegan:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging=true end
    end)
    UserInputService.InputEnded:Connect(function(i)
        if i.UserInputType==Enum.UserInputType.MouseButton1 then dragging=false end
    end)
    return track, fill, knob, lbl, function() return dragging end
end

-- ══════════════════════════════════════
--  PAGE 1: ESP
-- ══════════════════════════════════════
local _, espBadge = mkBadge(PageESP, 10)
espBadge(false,"ESP: OFF")

local espBtn, espBtnSet = mkToggle(PageESP,">> TOGGLE ESP",48)
espBtnSet(false)

local tagBtn, tagBtnSet = mkToggle(PageESP,">> NAME TAGS: OFF",96,200)
tagBtnSet(false)

-- Legend
local LF = Instance.new("Frame", PageESP)
LF.Size=UDim2.new(0.88,0,0,32); LF.Position=UDim2.new(0.06,0,0,146)
LF.BackgroundColor3=Color3.fromRGB(10,0,24); LF.BorderSizePixel=0; LF.ZIndex=14
C(LF,8); S(LF,Color3.fromRGB(70,25,120),1)
local function ldot(par,col,xp)
    local d=Instance.new("Frame",par); d.Size=UDim2.new(0,9,0,9)
    d.Position=UDim2.new(xp,10,0.5,-4); d.BackgroundColor3=col
    d.BorderSizePixel=0; d.ZIndex=15; C(d,100)
end
local function llbl(par,txt,col,xp)
    local l=Instance.new("TextLabel",par); l.Size=UDim2.new(0,80,1,0)
    l.Position=UDim2.new(xp,24,0,0); l.BackgroundTransparency=1
    l.TextColor3=col; l.Text=txt; l.Font=Enum.Font.GothamBold
    l.TextSize=11; l.TextXAlignment=Enum.TextXAlignment.Left; l.ZIndex=15
end
ldot(LF,ALLY_COL,0);    llbl(LF,"ALLY",ALLY_COL,0)
ldot(LF,ENEMY_COL,0.5); llbl(LF,"ENEMY",ENEMY_COL,0.5)
local ldiv=Instance.new("Frame",LF); ldiv.Size=UDim2.new(0,1,0.6,0)
ldiv.Position=UDim2.new(0.5,0,0.2,0); ldiv.BackgroundColor3=Color3.fromRGB(70,25,120)
ldiv.BorderSizePixel=0; ldiv.ZIndex=15

-- Color swatches
local swLbl=Instance.new("TextLabel",PageESP)
swLbl.Size=UDim2.new(0.88,0,0,16); swLbl.Position=UDim2.new(0.06,0,0,188)
swLbl.BackgroundTransparency=1; swLbl.TextColor3=Color3.fromRGB(140,85,200)
swLbl.Text="NO-TEAM COLOR"; swLbl.Font=Enum.Font.GothamSemibold; swLbl.TextSize=10
swLbl.TextXAlignment=Enum.TextXAlignment.Left; swLbl.ZIndex=14
local SwRow=Instance.new("Frame",PageESP)
SwRow.Size=UDim2.new(0.88,0,0,32); SwRow.Position=UDim2.new(0.06,0,0,208)
SwRow.BackgroundTransparency=1; SwRow.ZIndex=14
local swLL=Instance.new("UIListLayout",SwRow)
swLL.FillDirection=Enum.FillDirection.Horizontal; swLL.Padding=UDim.new(0,6)
local swCols={Color3.fromRGB(180,80,255),Color3.fromRGB(75,165,255),Color3.fromRGB(75,255,145),Color3.fromRGB(255,75,115),Color3.fromRGB(255,185,55)}
local activeSwS=nil
for i,col in ipairs(swCols) do
    local sw=Instance.new("TextButton",SwRow); sw.Size=UDim2.new(0,32,0,32)
    sw.BackgroundColor3=col; sw.Text=""; sw.BorderSizePixel=0; sw.ZIndex=15; C(sw,8)
    local ss=S(sw,Color3.fromRGB(255,255,255),0)
    if i==1 then ss.Thickness=2.5; activeSwS=ss end
    sw.MouseButton1Click:Connect(function()
        if activeSwS then activeSwS.Thickness=0 end
        ss.Thickness=2.5; activeSwS=ss; NOTEAM_COL=col
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=LP and p.Character then applyHL(p) end
        end
        shootStars()
    end)
end

-- Transparency slider
local eTrack,eFill,eKnob,eTLbl,eIsDragging = mkSlider(PageESP,
    string.format("FILL OPACITY  %.2f",fillTrans), 250, fillTrans)
UserInputService.InputChanged:Connect(function(i)
    if eIsDragging() and i.UserInputType==Enum.UserInputType.MouseMovement then
        local v=math.clamp((i.Position.X-eTrack.AbsolutePosition.X)/eTrack.AbsoluteSize.X,0,1)
        fillTrans=v; eFill.Size=UDim2.new(v,0,1,0); eKnob.Position=UDim2.new(v,0,0.5,0)
        eTLbl.Text=string.format("FILL OPACITY  %.2f",v)
        for _,h in pairs(highlights) do h.FillTransparency=v end
    end
end)

local cntLbl=Instance.new("TextLabel",PageESP)
cntLbl.Size=UDim2.new(0.88,0,0,16); cntLbl.Position=UDim2.new(0.06,0,0,292)
cntLbl.BackgroundTransparency=1; cntLbl.TextColor3=Color3.fromRGB(100,60,150)
cntLbl.Text="Highlighted: 0"; cntLbl.Font=Enum.Font.Gotham; cntLbl.TextSize=10
cntLbl.TextXAlignment=Enum.TextXAlignment.Left; cntLbl.ZIndex=14
RunService.Heartbeat:Connect(function()
    local n=0; for _ in pairs(highlights) do n+=1 end
    cntLbl.Text="Highlighted: "..n
end)

-- ── Divider ──
local boneDiv=Instance.new("Frame",PageESP)
boneDiv.Size=UDim2.new(0.88,0,0,1); boneDiv.Position=UDim2.new(0.06,0,0,315)
boneDiv.BackgroundColor3=Color3.fromRGB(80,30,140); boneDiv.BorderSizePixel=0; boneDiv.ZIndex=14

local boneSectionLbl=Instance.new("TextLabel",PageESP)
boneSectionLbl.Size=UDim2.new(0.88,0,0,16); boneSectionLbl.Position=UDim2.new(0.06,0,0,320)
boneSectionLbl.BackgroundTransparency=1; boneSectionLbl.TextColor3=Color3.fromRGB(210,160,255)
boneSectionLbl.Text="BONE ESP"; boneSectionLbl.Font=Enum.Font.GothamBold; boneSectionLbl.TextSize=11
boneSectionLbl.TextXAlignment=Enum.TextXAlignment.Left; boneSectionLbl.ZIndex=14

-- Bone toggle button
local boneBtn, boneBtnSet = mkToggle(PageESP,">> BONE ESP: OFF",340,200)
boneBtnSet(false)

-- Bone color swatches
local boneSwLbl=Instance.new("TextLabel",PageESP)
boneSwLbl.Size=UDim2.new(0.88,0,0,14); boneSwLbl.Position=UDim2.new(0.06,0,0,390)
boneSwLbl.BackgroundTransparency=1; boneSwLbl.TextColor3=Color3.fromRGB(140,85,200)
boneSwLbl.Text="BONE COLOR"; boneSwLbl.Font=Enum.Font.GothamSemibold; boneSwLbl.TextSize=10
boneSwLbl.TextXAlignment=Enum.TextXAlignment.Left; boneSwLbl.ZIndex=14

local boneSwRow=Instance.new("Frame",PageESP)
boneSwRow.Size=UDim2.new(0.88,0,0,30); boneSwRow.Position=UDim2.new(0.06,0,0,406)
boneSwRow.BackgroundTransparency=1; boneSwRow.ZIndex=14
local boneSwLL=Instance.new("UIListLayout",boneSwRow)
boneSwLL.FillDirection=Enum.FillDirection.Horizontal; boneSwLL.Padding=UDim.new(0,6)

local boneSwCols={
    Color3.fromRGB(80,180,255),
    Color3.fromRGB(255,80,120),
    Color3.fromRGB(80,255,145),
    Color3.fromRGB(255,210,60),
    Color3.fromRGB(200,80,255)
}
local activeBoneSwS=nil
for i,col in ipairs(boneSwCols) do
    local sw=Instance.new("TextButton",boneSwRow); sw.Size=UDim2.new(0,30,0,30)
    sw.BackgroundColor3=col; sw.Text=""; sw.BorderSizePixel=0; sw.ZIndex=15; C(sw,8)
    local ss=S(sw,Color3.fromRGB(255,255,255),0)
    if i==1 then ss.Thickness=2.5; activeBoneSwS=ss end
    sw.MouseButton1Click:Connect(function()
        if activeBoneSwS then activeBoneSwS.Thickness=0 end
        ss.Thickness=2.5; activeBoneSwS=ss
        boneColor=col; shootStars()
    end)
end

-- Bone width slider
local bwTrack,bwFill,bwKnob,bwLbl,bwIsDragging = mkSlider(PageESP,
    string.format("BONE WIDTH  %.2f", boneWidth), 444, boneWidth/0.2)
bwFill.BackgroundColor3=Color3.fromRGB(80,180,255); bwKnob.BackgroundColor3=Color3.fromRGB(160,220,255)
UserInputService.InputChanged:Connect(function(i)
    if bwIsDragging() and i.UserInputType==Enum.UserInputType.MouseMovement then
        local v=math.clamp((i.Position.X-bwTrack.AbsolutePosition.X)/bwTrack.AbsoluteSize.X,0.01,1)
        boneWidth=v*0.2; bwFill.Size=UDim2.new(v,0,1,0); bwKnob.Position=UDim2.new(v,0,0.5,0)
        bwLbl.Text=string.format("BONE WIDTH  %.2f",boneWidth)
    end
end)

-- Bone transparency slider
local btTrack,btFill,btKnob,btLbl,btIsDragging = mkSlider(PageESP,
    string.format("BONE OPACITY  %.2f", 1-boneTransparency), 488, 1-boneTransparency)
btFill.BackgroundColor3=Color3.fromRGB(80,180,255); btKnob.BackgroundColor3=Color3.fromRGB(160,220,255)
UserInputService.InputChanged:Connect(function(i)
    if btIsDragging() and i.UserInputType==Enum.UserInputType.MouseMovement then
        local v=math.clamp((i.Position.X-btTrack.AbsolutePosition.X)/btTrack.AbsoluteSize.X,0,1)
        boneTransparency=1-v; btFill.Size=UDim2.new(v,0,1,0); btKnob.Position=UDim2.new(v,0,0.5,0)
        btLbl.Text=string.format("BONE OPACITY  %.2f",v)
    end
end)

-- ══════════════════════════════════════
--  PAGE 2: AIMBOT
-- ══════════════════════════════════════
local _, aimBadge = mkBadge(PageAim, 10)
aimBadge(false,"AIMBOT: OFF")

local aimBtn, aimBtnSet = mkToggle(PageAim,">> TOGGLE AIMBOT",48)
aimBtnSet(false)

-- Part buttons
local pLbl=Instance.new("TextLabel",PageAim)
pLbl.Size=UDim2.new(0.88,0,0,16); pLbl.Position=UDim2.new(0.06,0,0,100)
pLbl.BackgroundTransparency=1; pLbl.TextColor3=Color3.fromRGB(140,85,200)
pLbl.Text="AIM PART"; pLbl.Font=Enum.Font.GothamSemibold; pLbl.TextSize=10
pLbl.TextXAlignment=Enum.TextXAlignment.Left; pLbl.ZIndex=14

local function mkPartBtn(txt, xp, active)
    local b=Instance.new("TextButton",PageAim)
    b.Size=UDim2.new(0,100,0,30); b.Position=UDim2.new(0,xp,0,118)
    b.BackgroundColor3=active and Color3.fromRGB(110,25,190) or Color3.fromRGB(20,4,48)
    b.TextColor3=Color3.new(1,1,1); b.Text=txt
    b.Font=Enum.Font.GothamBold; b.TextSize=12; b.BorderSizePixel=0; b.ZIndex=14
    C(b,8); S(b,Color3.fromRGB(150,60,240),1.2); return b
end
local HeadBtn  = mkPartBtn("[HEAD]",  (WW-214)/2,     true)
local TorsoBtn = mkPartBtn("[TORSO]", (WW-214)/2+110, false)
local function updParts()
    HeadBtn.BackgroundColor3  = aimPart=="Head"  and Color3.fromRGB(110,25,190) or Color3.fromRGB(20,4,48)
    TorsoBtn.BackgroundColor3 = aimPart=="Torso" and Color3.fromRGB(110,25,190) or Color3.fromRGB(20,4,48)
end
HeadBtn.MouseButton1Click:Connect(function()  aimPart="Head";  updParts(); shootStars() end)
TorsoBtn.MouseButton1Click:Connect(function() aimPart="Torso"; updParts(); shootStars() end)

-- Smoothness slider
local sTrack,sFill,sKnob,sTLbl,sIsDragging = mkSlider(PageAim,
    string.format("SMOOTHNESS  %.2f",aimSmooth), 158, aimSmooth)
sFill.BackgroundColor3=Color3.fromRGB(255,80,120); sKnob.BackgroundColor3=Color3.fromRGB(255,150,180)
UserInputService.InputChanged:Connect(function(i)
    if sIsDragging() and i.UserInputType==Enum.UserInputType.MouseMovement then
        local v=math.clamp((i.Position.X-sTrack.AbsolutePosition.X)/sTrack.AbsoluteSize.X,0.01,1)
        aimSmooth=v; sFill.Size=UDim2.new(v,0,1,0); sKnob.Position=UDim2.new(v,0,0.5,0)
        sTLbl.Text=string.format("SMOOTHNESS  %.2f",v)
    end
end)

-- FOV slider
local fTrack,fFill,fKnob,fTLbl,fIsDragging = mkSlider(PageAim,
    string.format("FOV RADIUS  %d px",aimFOV), 200, aimFOV/500)
fFill.BackgroundColor3=Color3.fromRGB(255,80,120); fKnob.BackgroundColor3=Color3.fromRGB(255,150,180)
UserInputService.InputChanged:Connect(function(i)
    if fIsDragging() and i.UserInputType==Enum.UserInputType.MouseMovement then
        local v=math.clamp((i.Position.X-fTrack.AbsolutePosition.X)/fTrack.AbsoluteSize.X,0,1)
        aimFOV=math.floor(v*500); fFill.Size=UDim2.new(v,0,1,0); fKnob.Position=UDim2.new(v,0,0.5,0)
        fTLbl.Text=string.format("FOV RADIUS  %d px",aimFOV)
    end
end)

local tgtLbl=Instance.new("TextLabel",PageAim)
tgtLbl.Size=UDim2.new(0.88,0,0,16); tgtLbl.Position=UDim2.new(0.06,0,0,242)
tgtLbl.BackgroundTransparency=1; tgtLbl.TextColor3=Color3.fromRGB(100,60,150)
tgtLbl.Text="Target: none"; tgtLbl.Font=Enum.Font.Gotham; tgtLbl.TextSize=10
tgtLbl.TextXAlignment=Enum.TextXAlignment.Left; tgtLbl.ZIndex=14
RunService.Heartbeat:Connect(function()
    if aimTarget then tgtLbl.Text="Target: "..aimTarget.DisplayName; tgtLbl.TextColor3=Color3.fromRGB(255,80,120)
    else tgtLbl.Text="Target: none"; tgtLbl.TextColor3=Color3.fromRGB(100,60,150) end
end)

-- ── Single FOV circle: purple idle, red when locked ──
local FOVCircle = Instance.new("Frame", Gui)
FOVCircle.AnchorPoint = Vector2.new(0.5,0.5)
FOVCircle.BackgroundTransparency = 1
FOVCircle.BorderSizePixel = 0; FOVCircle.ZIndex = 30; FOVCircle.Visible = false
C(FOVCircle, 100)
local fovStroke = S(FOVCircle, Color3.fromRGB(180,60,255), 2)
TweenService:Create(fovStroke, TweenInfo.new(1.4,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
    {Color=Color3.fromRGB(255,140,255), Thickness=3}):Play()

local FOVDot = Instance.new("Frame", Gui)
FOVDot.Size = UDim2.new(0,7,0,7); FOVDot.AnchorPoint = Vector2.new(0.5,0.5)
FOVDot.Position = UDim2.new(0.5,0,0.5,0); FOVDot.BackgroundColor3 = Color3.fromRGB(255,60,90)
FOVDot.BorderSizePixel = 0; FOVDot.ZIndex = 31; FOVDot.Visible = false; C(FOVDot,100)

local prevAimTarget = nil  -- track target changes for cameraShake

RunService.RenderStepped:Connect(function()
    if aimEnabled then
        local r = aimFOV
        FOVCircle.Size = UDim2.new(0,r*2,0,r*2)
        FOVCircle.Position = UDim2.new(0.5,0,0.5,0)
        FOVCircle.Visible = true
        if aimTarget then
            -- rainbow colour while locked
            fovStroke.Color = rainbow(0.8)
            fovStroke.Thickness = 2.5
            FOVDot.Visible = true
            FOVDot.BackgroundColor3 = rainbow(1.2)
            -- camera shake on first lock
            if aimTarget ~= prevAimTarget then
                prevAimTarget = aimTarget
                task.spawn(cameraShake, Camera)
            end
        else
            prevAimTarget = nil
            fovStroke.Color = Color3.fromRGB(180,60,255)
            fovStroke.Thickness = 2
            FOVDot.Visible = false
        end
    else
        prevAimTarget = nil
        FOVCircle.Visible = false; FOVDot.Visible = false
    end
end)

-- ══════════════════════════════════════
--  PAGE 3: FLY
-- ══════════════════════════════════════
local _, flyBadge = mkBadge(PageFly, 10)
flyBadge(false,"FLY: OFF")

local flyBtn, flyBtnSet = mkToggle(PageFly,">> TOGGLE FLY",48)
flyBtnSet(false)

local spTrack,spFill,spKnob,spLbl,spIsDragging = mkSlider(PageFly,
    string.format("FLY SPEED  %d",flySpeed), 100, flySpeed/200)
spFill.BackgroundColor3=Color3.fromRGB(100,200,255); spKnob.BackgroundColor3=Color3.fromRGB(160,230,255)
UserInputService.InputChanged:Connect(function(i)
    if spIsDragging() and i.UserInputType==Enum.UserInputType.MouseMovement then
        local v=math.clamp((i.Position.X-spTrack.AbsolutePosition.X)/spTrack.AbsoluteSize.X,0,1)
        flySpeed=math.floor(v*200)+10
        spFill.Size=UDim2.new(v,0,1,0); spKnob.Position=UDim2.new(v,0,0.5,0)
        spLbl.Text=string.format("FLY SPEED  %d",flySpeed)
    end
end)

for i,line in ipairs({"W/S - Forward/Back","A/D - Left/Right","Space - Up","LCtrl - Down"}) do
    local hl=Instance.new("TextLabel",PageFly)
    hl.Size=UDim2.new(0.88,0,0,18); hl.Position=UDim2.new(0.06,0,0,140+(i-1)*20)
    hl.BackgroundTransparency=1; hl.TextColor3=Color3.fromRGB(100,65,145)
    hl.Text=line; hl.Font=Enum.Font.Gotham; hl.TextSize=11
    hl.TextXAlignment=Enum.TextXAlignment.Left; hl.ZIndex=14
end

-- ══════════════════════════════════════
--  PAGE 4: TELEPORT
-- ══════════════════════════════════════
local _, tpBadge = mkBadge(PageTP, 10)
tpBadge(false, "TELEPORT: OFF")

-- One-shot teleport button
local tpOnceBtn, _ = mkToggle(PageTP, ">> TELEPORT NOW", 48, 210)
tpOnceBtn.MouseButton1Click:Connect(function()
    shootStars()
    local target = getNearestByDistance()
    if not target then
        tpBadge(false, "NO TARGET")
        task.delay(1.5, function() tpBadge(tpLoopEnabled, tpLoopEnabled and "LOOP: ON" or "TELEPORT: OFF") end)
        return
    end
    doTeleport()
    tpBadge(true, "TP'd: " .. target.DisplayName)
    task.delay(2, function() tpBadge(tpLoopEnabled, tpLoopEnabled and "LOOP: ON" or "TELEPORT: OFF") end)
end)

-- Loop teleport toggle
local tpLoopBtn, tpLoopBtnSet = mkToggle(PageTP, ">> LOOP TP: OFF", 96, 210)
tpLoopBtnSet(false)

-- Loop interval slider
local tpTrack,tpFill,tpKnob,tpSliderLbl,tpIsDragging = mkSlider(PageTP,
    "LOOP INTERVAL  1.0s", 148, 0.2)
tpFill.BackgroundColor3 = Color3.fromRGB(120,255,200)
tpKnob.BackgroundColor3 = Color3.fromRGB(180,255,230)
local tpInterval = 1.0
UserInputService.InputChanged:Connect(function(i)
    if tpIsDragging() and i.UserInputType == Enum.UserInputType.MouseMovement then
        local v = math.clamp((i.Position.X - tpTrack.AbsolutePosition.X) / tpTrack.AbsoluteSize.X, 0, 1)
        tpInterval = 0.1 + v * 4.9  -- 0.1s to 5.0s
        tpFill.Size = UDim2.new(v,0,1,0); tpKnob.Position = UDim2.new(v,0,0.5,0)
        tpSliderLbl.Text = string.format("LOOP INTERVAL  %.1fs", tpInterval)
    end
end)

tpLoopBtn.MouseButton1Click:Connect(function()
    tpLoopEnabled = not tpLoopEnabled; shootStars()
    tpLoopBtnSet(tpLoopEnabled)
    tpLoopBtn.Text = tpLoopEnabled and ">> LOOP TP: ON" or ">> LOOP TP: OFF"
    tpBadge(tpLoopEnabled, tpLoopEnabled and "LOOP: ON" or "TELEPORT: OFF")
    if tpLoopEnabled then
        startTpLoop(tpInterval)
    else
        stopTpLoop()
    end
end)

-- Divider
local tpDiv = Instance.new("Frame", PageTP)
tpDiv.Size = UDim2.new(0.88,0,0,1); tpDiv.Position = UDim2.new(0.06,0,0,200)
tpDiv.BackgroundColor3 = Color3.fromRGB(80,30,140); tpDiv.BorderSizePixel = 0; tpDiv.ZIndex = 14

-- Target info label
local tpTargetLbl = Instance.new("TextLabel", PageTP)
tpTargetLbl.Size = UDim2.new(0.88,0,0,16); tpTargetLbl.Position = UDim2.new(0.06,0,0,210)
tpTargetLbl.BackgroundTransparency = 1; tpTargetLbl.TextColor3 = Color3.fromRGB(100,60,150)
tpTargetLbl.Text = "Nearest: none"; tpTargetLbl.Font = Enum.Font.Gotham; tpTargetLbl.TextSize = 10
tpTargetLbl.TextXAlignment = Enum.TextXAlignment.Left; tpTargetLbl.ZIndex = 14

local tpDistLbl = Instance.new("TextLabel", PageTP)
tpDistLbl.Size = UDim2.new(0.88,0,0,16); tpDistLbl.Position = UDim2.new(0.06,0,0,228)
tpDistLbl.BackgroundTransparency = 1; tpDistLbl.TextColor3 = Color3.fromRGB(100,60,150)
tpDistLbl.Text = "Distance: --"; tpDistLbl.Font = Enum.Font.Gotham; tpDistLbl.TextSize = 10
tpDistLbl.TextXAlignment = Enum.TextXAlignment.Left; tpDistLbl.ZIndex = 14

-- Live update nearest target display
RunService.Heartbeat:Connect(function()
    local myChar = LP.Character
    local myHRP  = myChar and myChar:FindFirstChild("HumanoidRootPart")
    local nearest = getNearestByDistance()
    if nearest and nearest.Character and myHRP then
        local hrp = nearest.Character:FindFirstChild("HumanoidRootPart")
        local dist = hrp and math.floor((hrp.Position - myHRP.Position).Magnitude) or 0
        tpTargetLbl.Text = "Nearest: " .. nearest.DisplayName
        tpTargetLbl.TextColor3 = Color3.fromRGB(120,255,190)
        tpDistLbl.Text = "Distance: " .. dist .. " studs"
        tpDistLbl.TextColor3 = Color3.fromRGB(120,200,255)
    else
        tpTargetLbl.Text = "Nearest: none"
        tpTargetLbl.TextColor3 = Color3.fromRGB(100,60,150)
        tpDistLbl.Text = "Distance: --"
        tpDistLbl.TextColor3 = Color3.fromRGB(100,60,150)
    end
end)

-- ══════════════════════════════════════
--  PAGE 5: SAV (Saturn-themed)
-- ══════════════════════════════════════
do
    -- ── Saturn decoration in the save page background ──
    local SatClip = Instance.new("Frame", PageSave)
    SatClip.Size = UDim2.new(1,0,1,0); SatClip.BackgroundTransparency = 1
    SatClip.ClipsDescendants = true; SatClip.ZIndex = 13

    -- tiny stars behind
    math.randomseed(99887)
    for _ = 1, 30 do
        local st = Instance.new("Frame", SatClip)
        local sz = math.random(1,2)
        st.Size = UDim2.new(0,sz,0,sz)
        st.Position = UDim2.new(math.random(0,100)/100,0,math.random(0,100)/100,0)
        st.BackgroundColor3 = Color3.fromRGB(200,180,255)
        st.BackgroundTransparency = math.random(20,55)/100
        st.BorderSizePixel = 0; st.ZIndex = 13; C(st,100)
        TweenService:Create(st,TweenInfo.new(math.random(8,20)/10,Enum.EasingStyle.Sine,
            Enum.EasingDirection.InOut,-1,true),{BackgroundTransparency=math.random(55,85)/100}):Play()
    end

    -- Saturn body (top-right corner of page)
    local sx,sy,sr = 280, 45, 34
    local Sat = Instance.new("Frame", SatClip)
    Sat.Size = UDim2.new(0,sr*2,0,sr*2); Sat.Position = UDim2.new(0,sx-sr,0,sy-sr)
    Sat.BackgroundColor3 = Color3.fromRGB(185,148,95); Sat.BorderSizePixel = 0; Sat.ZIndex = 14; C(Sat,100)
    S(Sat,Color3.fromRGB(225,190,115),1.2)
    -- band stripes on saturn
    for _,bd in ipairs({{0.20,0.11,Color3.fromRGB(155,118,65)},{0.42,0.10,Color3.fromRGB(205,168,102)},{0.60,0.13,Color3.fromRGB(142,110,60)}}) do
        local b=Instance.new("Frame",Sat); b.Size=UDim2.new(1,0,bd[2],0); b.Position=UDim2.new(0,0,bd[1],0)
        b.BackgroundColor3=bd[3]; b.BorderSizePixel=0; b.ZIndex=15
    end
    -- rings (flat ellipses)
    for _,rd in ipairs({{sr*2+32,8,0.38,Color3.fromRGB(210,178,105)},{sr*2+18,5,0.28,Color3.fromRGB(235,200,125)},{sr*2+42,4,0.50,Color3.fromRGB(188,155,88)}}) do
        local rng=Instance.new("Frame",SatClip)
        rng.Size=UDim2.new(0,rd[1],0,rd[2]); rng.AnchorPoint=Vector2.new(0.5,0.5)
        rng.Position=UDim2.new(0,sx,0,sy+3); rng.BackgroundTransparency=rd[3]
        rng.BackgroundColor3=rd[4]; rng.BorderSizePixel=0; rng.ZIndex=16; C(rng,100)
        S(rng,Color3.fromRGB(240,215,145),0.8)
    end
    -- float animation
    TweenService:Create(Sat,TweenInfo.new(3.5,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut,-1,true),
        {Position=UDim2.new(0,sx-sr,0,sy-sr-7)}):Play()

    -- ── Save UI ──
    local saveTitleLbl = Instance.new("TextLabel", PageSave)
    saveTitleLbl.Size=UDim2.new(0.6,0,0,22); saveTitleLbl.Position=UDim2.new(0.06,0,0,8)
    saveTitleLbl.BackgroundTransparency=1; saveTitleLbl.TextColor3=Color3.fromRGB(210,160,255)
    saveTitleLbl.Text="CONFIGS"; saveTitleLbl.Font=Enum.Font.GothamBold; saveTitleLbl.TextSize=14
    saveTitleLbl.TextXAlignment=Enum.TextXAlignment.Left; saveTitleLbl.ZIndex=20

    local saveTopDiv=Instance.new("Frame",PageSave)
    saveTopDiv.Size=UDim2.new(0.88,0,0,1); saveTopDiv.Position=UDim2.new(0.06,0,0,32)
    saveTopDiv.BackgroundColor3=Color3.fromRGB(80,30,140); saveTopDiv.BorderSizePixel=0; saveTopDiv.ZIndex=20

    local cfgNameBox=Instance.new("TextBox",PageSave)
    cfgNameBox.Size=UDim2.new(0.88,0,0,30); cfgNameBox.Position=UDim2.new(0.06,0,0,40)
    cfgNameBox.BackgroundColor3=Color3.fromRGB(12,2,30); cfgNameBox.BorderSizePixel=0
    cfgNameBox.Text="MyConfig"; cfgNameBox.Font=Enum.Font.GothamSemibold; cfgNameBox.TextSize=12
    cfgNameBox.TextColor3=Color3.fromRGB(220,180,255)
    cfgNameBox.PlaceholderText="Config name..."; cfgNameBox.PlaceholderColor3=Color3.fromRGB(80,50,120)
    cfgNameBox.ZIndex=20; C(cfgNameBox,8); S(cfgNameBox,Color3.fromRGB(100,40,180),1.2)

    local saveActBtn=Instance.new("TextButton",PageSave)
    saveActBtn.Size=UDim2.new(0.88,0,0,34); saveActBtn.Position=UDim2.new(0.06,0,0,76)
    saveActBtn.BackgroundColor3=Color3.fromRGB(14,3,35); saveActBtn.TextColor3=Color3.fromRGB(120,255,155)
    saveActBtn.Text=">> SAVE CURRENT CONFIG"; saveActBtn.Font=Enum.Font.GothamBold; saveActBtn.TextSize=12
    saveActBtn.BorderSizePixel=0; saveActBtn.ZIndex=20; C(saveActBtn,10)
    S(saveActBtn,Color3.fromRGB(45,170,85),1.5)

    local saveFeedback=Instance.new("TextLabel",PageSave)
    saveFeedback.Size=UDim2.new(0.88,0,0,16); saveFeedback.Position=UDim2.new(0.06,0,0,114)
    saveFeedback.BackgroundTransparency=1; saveFeedback.TextColor3=Color3.fromRGB(100,255,150)
    saveFeedback.Text=""; saveFeedback.Font=Enum.Font.GothamSemibold; saveFeedback.TextSize=10
    saveFeedback.TextXAlignment=Enum.TextXAlignment.Left; saveFeedback.ZIndex=20

    local listHdr=Instance.new("TextLabel",PageSave)
    listHdr.Size=UDim2.new(0.88,0,0,14); listHdr.Position=UDim2.new(0.06,0,0,134)
    listHdr.BackgroundTransparency=1; listHdr.TextColor3=Color3.fromRGB(140,85,200)
    listHdr.Text="── SAVED ──"; listHdr.Font=Enum.Font.GothamSemibold; listHdr.TextSize=10
    listHdr.TextXAlignment=Enum.TextXAlignment.Left; listHdr.ZIndex=20

    local SaveScroll=Instance.new("ScrollingFrame",PageSave)
    SaveScroll.Size=UDim2.new(0.88,0,0,390); SaveScroll.Position=UDim2.new(0.06,0,0,152)
    SaveScroll.BackgroundColor3=Color3.fromRGB(8,0,20); SaveScroll.BorderSizePixel=0
    SaveScroll.ScrollBarThickness=4; SaveScroll.ScrollBarImageColor3=Color3.fromRGB(120,50,200)
    SaveScroll.CanvasSize=UDim2.new(0,0,0,0); SaveScroll.ZIndex=20
    C(SaveScroll,8); S(SaveScroll,Color3.fromRGB(70,25,120),1)
    local SaveListLayout=Instance.new("UIListLayout",SaveScroll)
    SaveListLayout.SortOrder=Enum.SortOrder.Name; SaveListLayout.Padding=UDim.new(0,4)

    local savedConfigs = {}
    local cfgRows = {}

    local function getCurrentConfig()
        return {
            espEnabled=espEnabled, tagsEnabled=tagsEnabled,
            boneEnabled=boneEnabled, fillTrans=fillTrans,
            boneWidth=boneWidth, boneTrans=boneTransparency,
            boneR=boneColor.R, boneG=boneColor.G, boneB=boneColor.B,
            aimEnabled=aimEnabled, aimPart=aimPart,
            aimSmooth=aimSmooth, aimFOV=aimFOV,
            flyEnabled=flyEnabled, flySpeed=flySpeed,
        }
    end

    local function applyConfig(cfg)
        -- ESP
        espEnabled=cfg.espEnabled; espBtnSet(espEnabled)
        espBadge(espEnabled, espEnabled and "ESP: ACTIVE" or "ESP: OFF")
        if espEnabled then for _,p in ipairs(Players:GetPlayers()) do applyHL(p) end
        else for p,h in pairs(highlights) do pcall(function()h:Destroy()end); highlights[p]=nil end
             for p in pairs(nameTags) do removeTag(p) end end
        tagsEnabled=cfg.tagsEnabled; tagBtnSet(tagsEnabled)
        tagBtn.Text=tagsEnabled and ">> NAME TAGS: ON" or ">> NAME TAGS: OFF"
        fillTrans=cfg.fillTrans; for _,h in pairs(highlights) do h.FillTransparency=fillTrans end
        -- Bone
        boneEnabled=cfg.boneEnabled; boneBtnSet(boneEnabled)
        boneBtn.Text=boneEnabled and ">> BONE ESP: ON" or ">> BONE ESP: OFF"
        boneWidth=cfg.boneWidth; boneTransparency=cfg.boneTrans
        if cfg.boneR then boneColor=Color3.new(cfg.boneR,cfg.boneG,cfg.boneB) end
        -- Aim
        aimEnabled=cfg.aimEnabled; aimBtnSet(aimEnabled)
        aimBadge(aimEnabled, aimEnabled and "AIMBOT: ON" or "AIMBOT: OFF")
        aimPart=cfg.aimPart; aimSmooth=cfg.aimSmooth; aimFOV=cfg.aimFOV
        if not aimEnabled then aimTarget=nil end
        -- Fly
        flySpeed=cfg.flySpeed
        if cfg.flyEnabled~=flyEnabled then
            flyEnabled=cfg.flyEnabled; flyBtnSet(flyEnabled)
            flyBadge(flyEnabled, flyEnabled and "FLY: ON" or "FLY: OFF")
            if flyEnabled then startFly() else stopFly() end
        end
    end

    local function refreshList()
        for _,r in ipairs(cfgRows) do pcall(function()r:Destroy()end) end
        cfgRows={}
        local count=0
        for name,_ in pairs(savedConfigs) do
            count+=1
            local row=Instance.new("Frame",SaveScroll)
            row.Name="r_"..name; row.Size=UDim2.new(1,-8,0,36)
            row.BackgroundColor3=Color3.fromRGB(14,2,36); row.BorderSizePixel=0; row.ZIndex=21
            C(row,6); S(row,Color3.fromRGB(75,28,145),1)
            table.insert(cfgRows,row)

            local nL=Instance.new("TextLabel",row)
            nL.Size=UDim2.new(0.46,0,1,0); nL.Position=UDim2.new(0,8,0,0)
            nL.BackgroundTransparency=1; nL.Text=name
            nL.Font=Enum.Font.GothamBold; nL.TextSize=11
            nL.TextColor3=Color3.fromRGB(210,170,255)
            nL.TextXAlignment=Enum.TextXAlignment.Left; nL.ZIndex=22

            local lB=Instance.new("TextButton",row)
            lB.Size=UDim2.new(0,56,0,24); lB.Position=UDim2.new(1,-124,0.5,-12)
            lB.BackgroundColor3=Color3.fromRGB(16,55,28); lB.TextColor3=Color3.fromRGB(90,255,130)
            lB.Text="LOAD"; lB.Font=Enum.Font.GothamBold; lB.TextSize=11
            lB.BorderSizePixel=0; lB.ZIndex=22; C(lB,6); S(lB,Color3.fromRGB(45,170,80),1)
            lB.MouseButton1Click:Connect(function()
                applyConfig(savedConfigs[name]); shootStars()
                saveFeedback.Text="Loaded: "..name; saveFeedback.TextColor3=Color3.fromRGB(100,255,150)
                task.delay(2,function()saveFeedback.Text=""end)
            end)

            local dB=Instance.new("TextButton",row)
            dB.Size=UDim2.new(0,56,0,24); dB.Position=UDim2.new(1,-62,0.5,-12)
            dB.BackgroundColor3=Color3.fromRGB(55,8,16); dB.TextColor3=Color3.fromRGB(255,75,95)
            dB.Text="DEL"; dB.Font=Enum.Font.GothamBold; dB.TextSize=11
            dB.BorderSizePixel=0; dB.ZIndex=22; C(dB,6); S(dB,Color3.fromRGB(170,35,55),1)
            dB.MouseButton1Click:Connect(function()
                savedConfigs[name]=nil; shootStars()
                saveFeedback.Text="Deleted: "..name; saveFeedback.TextColor3=Color3.fromRGB(255,95,95)
                task.delay(2,function()saveFeedback.Text=""end)
                refreshList()
            end)
        end
        SaveScroll.CanvasSize=UDim2.new(0,0,0,count*40+4)
        if count==0 then
            local emp=Instance.new("TextLabel",SaveScroll)
            emp.Name="r_empty"; emp.Size=UDim2.new(1,-8,0,28); emp.BackgroundTransparency=1
            emp.Text="No configs saved yet."; emp.Font=Enum.Font.Gotham; emp.TextSize=10
            emp.TextColor3=Color3.fromRGB(75,45,115); emp.ZIndex=21
            table.insert(cfgRows,emp)
        end
    end

    saveActBtn.MouseButton1Click:Connect(function()
        local name=cfgNameBox.Text
        if name=="" or name=="Config name..." then
            saveFeedback.Text="Enter a name first!"; saveFeedback.TextColor3=Color3.fromRGB(255,155,55)
            task.delay(2,function()saveFeedback.Text=""end); return
        end
        savedConfigs[name]=getCurrentConfig(); shootStars()
        saveFeedback.Text="Saved: "..name; saveFeedback.TextColor3=Color3.fromRGB(100,255,150)
        task.delay(2,function()saveFeedback.Text=""end)
        refreshList()
    end)

    refreshList()
end

-- ══════════════════════════════════════
--  PAGE 6: SETTINGS (keybinds)
-- ══════════════════════════════════════
local setHdr=Instance.new("TextLabel",PageSet)
setHdr.Size=UDim2.new(0.88,0,0,22); setHdr.Position=UDim2.new(0.06,0,0,8)
setHdr.BackgroundTransparency=1; setHdr.TextColor3=Color3.fromRGB(210,160,255)
setHdr.Text="KEYBINDS"; setHdr.Font=Enum.Font.GothamBold; setHdr.TextSize=14
setHdr.TextXAlignment=Enum.TextXAlignment.Left; setHdr.ZIndex=14

local setDiv=Instance.new("Frame",PageSet)
setDiv.Size=UDim2.new(0.88,0,0,1); setDiv.Position=UDim2.new(0.06,0,0,32)
setDiv.BackgroundColor3=Color3.fromRGB(80,30,140); setDiv.BorderSizePixel=0; setDiv.ZIndex=14

-- keybind row builder
local function mkBindRow(parent, labelTxt, initKey, yPos)
    local lbl=Instance.new("TextLabel",parent)
    lbl.Size=UDim2.new(0.52,0,0,34); lbl.Position=UDim2.new(0.06,0,0,yPos)
    lbl.BackgroundTransparency=1; lbl.TextColor3=Color3.fromRGB(160,110,220)
    lbl.Text=labelTxt; lbl.Font=Enum.Font.GothamSemibold; lbl.TextSize=12
    lbl.TextXAlignment=Enum.TextXAlignment.Left; lbl.ZIndex=14
    local btn=Instance.new("TextButton",parent)
    btn.Size=UDim2.new(0,110,0,28); btn.Position=UDim2.new(1,-120,0,yPos+3)
    btn.BackgroundColor3=Color3.fromRGB(22,5,55); btn.TextColor3=Color3.fromRGB(200,150,255)
    btn.Text="["..initKey.Name.."]"; btn.Font=Enum.Font.GothamBold; btn.TextSize=12
    btn.BorderSizePixel=0; btn.ZIndex=14; C(btn,8); S(btn,Color3.fromRGB(120,50,200),1.5)
    return btn
end

local menuBindBtn = mkBindRow(PageSet,"Open/Close Menu", menuKey, 44)
local espBindBtn  = mkBindRow(PageSet,"Toggle ESP",      espKey,  88)

local bindWait=Instance.new("TextLabel",PageSet)
bindWait.Size=UDim2.new(0.88,0,0,22); bindWait.Position=UDim2.new(0.06,0,0,130)
bindWait.BackgroundTransparency=1; bindWait.TextColor3=Color3.fromRGB(255,200,80)
bindWait.Text=""; bindWait.Font=Enum.Font.GothamBold; bindWait.TextSize=12
bindWait.TextXAlignment=Enum.TextXAlignment.Center; bindWait.ZIndex=14

local bindTip=Instance.new("TextLabel",PageSet)
bindTip.Size=UDim2.new(0.88,0,0,32); bindTip.Position=UDim2.new(0.06,0,0,158)
bindTip.BackgroundTransparency=1; bindTip.TextColor3=Color3.fromRGB(80,50,120)
bindTip.Text="Click a button then press any key.\nEsc to cancel."; bindTip.TextWrapped=true
bindTip.Font=Enum.Font.Gotham; bindTip.TextSize=11
bindTip.TextXAlignment=Enum.TextXAlignment.Left; bindTip.ZIndex=14

-- ══════════════════════════════════════
--  TAB SWITCH FUNCTION
-- ══════════════════════════════════════
local function switchTab(idx)
    for i,p in ipairs(pages) do p.Visible=(i==idx) end
    for i,t in ipairs(tabBtns) do
        if i==idx then
            t.TextColor3=Color3.fromRGB(215,165,255)
            t.BackgroundColor3=Color3.fromRGB(28,5,62)
        else
            t.TextColor3=Color3.fromRGB(110,70,160)
            t.BackgroundColor3=Color3.fromRGB(12,0,28)
        end
    end
    TW(TabLine,.2,{Position=UDim2.new((idx-1)/#TAB_NAMES,2,1,-2)})
    shootStars()
end
-- connect each tab button with correct closure
do
    local function connect(i)
        tabBtns[i].MouseButton1Click:Connect(function()
            ripple(tabBtns[i]); playClick()
            switchTab(i)
        end)
    end
    for i=1,#TAB_NAMES do connect(i) end
end
switchTab(1)

-- ══════════════════════════════════════
--  OPEN / CLOSE
-- ══════════════════════════════════════
local isOpen = false

local function openWin()
    isOpen = true
    Win.Visible = true
    Win.Size = UDim2.new(0,0,0,0)
    Win.Position = UDim2.new(0.5,0,0.5,0)
    TweenService:Create(Win, TweenInfo.new(0.38,Enum.EasingStyle.Back,Enum.EasingDirection.Out),
        {Size=UDim2.new(0,WW,0,WH), Position=UDim2.new(0.5,-WW/2,0.5,-WH/2)}):Play()
    shootStars()
end

local function closeWin()
    isOpen = false
    shootStars()
    local t = TweenService:Create(Win, TweenInfo.new(0.28,Enum.EasingStyle.Back,Enum.EasingDirection.In),
        {Size=UDim2.new(0,0,0,0), Position=UDim2.new(0.5,0,0.5,0)})
    t:Play()
    t.Completed:Connect(function()
        if not isOpen then Win.Visible = false end
    end)
end

OpenBtn.MouseButton1Click:Connect(function()
    if isOpen then closeWin() else openWin() end
end)
CloseBtn.MouseButton1Click:Connect(closeWin)

-- ══════════════════════════════════════
--  DRAGGABLE
-- ══════════════════════════════════════
local drag, dragStart, winStart = false, nil, nil
TBar.InputBegan:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 then
        drag=true; dragStart=i.Position; winStart=Win.Position
    end
end)
UserInputService.InputEnded:Connect(function(i)
    if i.UserInputType==Enum.UserInputType.MouseButton1 then drag=false end
end)
UserInputService.InputChanged:Connect(function(i)
    if drag and i.UserInputType==Enum.UserInputType.MouseMovement and dragStart then
        local d=i.Position-dragStart
        Win.Position=UDim2.new(winStart.X.Scale,winStart.X.Offset+d.X,
                               winStart.Y.Scale,winStart.Y.Offset+d.Y)
    end
end)

-- ══════════════════════════════════════
--  KEYBIND SYSTEM
-- ══════════════════════════════════════

local function startRebind(which, btn)
    rebinding = which
    btn.Text = "Press key..."
    btn.TextColor3 = Color3.fromRGB(255,220,80)
    TW(btn,.15,{BackgroundColor3=Color3.fromRGB(50,20,5)})
    bindWait.Text = "Waiting..."
    bindWait.TextColor3 = Color3.fromRGB(255,200,80)
end

menuBindBtn.MouseButton1Click:Connect(function() startRebind("menu", menuBindBtn) end)
espBindBtn.MouseButton1Click:Connect(function()  startRebind("esp",  espBindBtn)  end)

-- Single InputBegan for BOTH rebinding and hotkeys
UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
    local kc = input.KeyCode

    -- ── Rebind capture ──
    if rebinding then
        if kc == Enum.KeyCode.Escape then
            -- cancel
            if rebinding=="menu" then
                menuBindBtn.Text="["..menuKey.Name.."]"
                menuBindBtn.TextColor3=Color3.fromRGB(200,150,255)
                TW(menuBindBtn,.15,{BackgroundColor3=Color3.fromRGB(22,5,55)})
            else
                espBindBtn.Text="["..espKey.Name.."]"
                espBindBtn.TextColor3=Color3.fromRGB(200,150,255)
                TW(espBindBtn,.15,{BackgroundColor3=Color3.fromRGB(22,5,55)})
            end
            bindWait.Text="Cancelled"
            task.delay(1.2,function() bindWait.Text="" end)
        elseif kc ~= Enum.KeyCode.Unknown then
            if rebinding=="menu" then
                menuKey = kc
                menuBindBtn.Text="["..kc.Name.."]"
                menuBindBtn.TextColor3=Color3.fromRGB(200,150,255)
                TW(menuBindBtn,.15,{BackgroundColor3=Color3.fromRGB(22,5,55)})
            else
                espKey = kc
                espBindBtn.Text="["..kc.Name.."]"
                espBindBtn.TextColor3=Color3.fromRGB(200,150,255)
                TW(espBindBtn,.15,{BackgroundColor3=Color3.fromRGB(22,5,55)})
            end
            bindWait.Text="Saved: "..kc.Name
            bindWait.TextColor3=Color3.fromRGB(100,255,150)
            task.delay(1.5,function() bindWait.Text=""; bindWait.TextColor3=Color3.fromRGB(255,200,80) end)
        end
        rebinding = nil
        return
    end

    -- ── Normal hotkeys (ignore if game captured input e.g. chat) ──
    if gameProcessed then return end

    if kc == menuKey then
        if isOpen then closeWin() else openWin() end
    end

    if kc == espKey then
        espEnabled = not espEnabled
        espBtnSet(espEnabled)
        espBadge(espEnabled, espEnabled and "ESP: ACTIVE" or "ESP: OFF")
        if espEnabled then
            for _,p in ipairs(Players:GetPlayers()) do applyHL(p) end
        else
            for p,h in pairs(highlights) do pcall(function() h:Destroy() end); highlights[p]=nil end
            for p in pairs(nameTags) do removeTag(p) end
        end
        shootStars()
    end
end)

-- ══════════════════════════════════════
--  TOGGLE BUTTONS LOGIC
-- ══════════════════════════════════════
espBtn.MouseButton1Click:Connect(function()
    ripple(espBtn); playClick()
    espEnabled = not espEnabled; shootStars()
    espBtnSet(espEnabled)
    espBadge(espEnabled, espEnabled and "ESP: ACTIVE" or "ESP: OFF")
    if espEnabled then
        for _,p in ipairs(Players:GetPlayers()) do applyHL(p) end
    else
        for p,h in pairs(highlights) do pcall(function() h:Destroy() end); highlights[p]=nil end
        for p in pairs(nameTags) do removeTag(p) end
    end
end)

tagBtn.MouseButton1Click:Connect(function()
    ripple(tagBtn); playClick()
    tagsEnabled = not tagsEnabled; shootStars()
    tagBtnSet(tagsEnabled)
    tagBtn.Text = tagsEnabled and ">> NAME TAGS: ON" or ">> NAME TAGS: OFF"
    if tagsEnabled and espEnabled then
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=LP and p.Character then task.spawn(applyTag,p,p.Character) end
        end
    else
        for p in pairs(nameTags) do removeTag(p) end
    end
end)

boneBtn.MouseButton1Click:Connect(function()
    ripple(boneBtn); playClick()
    boneEnabled = not boneEnabled; shootStars()
    boneBtnSet(boneEnabled)
    boneBtn.Text = boneEnabled and ">> BONE ESP: ON" or ">> BONE ESP: OFF"
    if boneEnabled then
        for _,p in ipairs(Players:GetPlayers()) do
            if p~=LP and p.Character then task.spawn(drawBones,p,p.Character) end
        end
    else
        for p in pairs(boneLines) do removeBones(p) end
    end
end)

aimBtn.MouseButton1Click:Connect(function()
    ripple(aimBtn); playClick()
    aimEnabled = not aimEnabled; shootStars()
    aimBtnSet(aimEnabled)
    aimBadge(aimEnabled, aimEnabled and "AIMBOT: ON" or "AIMBOT: OFF")
    if not aimEnabled then aimTarget=nil end
end)

flyBtn.MouseButton1Click:Connect(function()
    ripple(flyBtn); playClick()
    flyEnabled = not flyEnabled; shootStars()
    flyBtnSet(flyEnabled)
    flyBadge(flyEnabled, flyEnabled and "FLY: ON" or "FLY: OFF")
    if flyEnabled then startFly() else stopFly() end
end)

-- ══════════════════════════════════════
--  WELCOME SCREEN  (minimal: script name + player name only)
-- ══════════════════════════════════════
do
    OpenBtn.Visible = false

    local WGui = Instance.new("ScreenGui")
    WGui.Name="AE_Welcome"; WGui.ResetOnSpawn=false
    WGui.IgnoreGuiInset=true; WGui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
    WGui.Parent = PGui

    -- Script name label (centred, upper half)
    local SL = Instance.new("TextLabel", WGui)
    SL.Size = UDim2.new(0, 500, 0, 54)
    SL.AnchorPoint = Vector2.new(0.5, 0.5)
    SL.Position = UDim2.new(0.5, 0, 0.5, -32)
    SL.BackgroundTransparency = 1
    SL.Text = "AE LOADER"
    SL.Font = Enum.Font.GothamBlack
    SL.TextSize = 46
    SL.TextColor3 = Color3.fromRGB(200, 100, 255)
    SL.TextStrokeColor3 = Color3.fromRGB(60, 0, 120)
    SL.TextStrokeTransparency = 0.3
    SL.TextTransparency = 1
    SL.ZIndex = 110

    -- Player name label (centred, lower half)
    local PL = Instance.new("TextLabel", WGui)
    PL.Size = UDim2.new(0, 500, 0, 30)
    PL.AnchorPoint = Vector2.new(0.5, 0.5)
    PL.Position = UDim2.new(0.5, 0, 0.5, 22)
    PL.BackgroundTransparency = 1
    PL.Text = "Welcome, " .. LP.DisplayName
    PL.Font = Enum.Font.GothamSemibold
    PL.TextSize = 22
    PL.TextColor3 = Color3.fromRGB(210, 160, 255)
    PL.TextStrokeColor3 = Color3.fromRGB(60, 0, 120)
    PL.TextStrokeTransparency = 0.5
    PL.TextTransparency = 1
    PL.ZIndex = 110

    task.spawn(function()
        local ok = pcall(function()
            task.wait(0.2)
            TweenService:Create(SL, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                {TextTransparency = 0}):Play()
            TweenService:Create(PL, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
                {TextTransparency = 0}):Play()
            TweenService:Create(SL, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
                {TextColor3 = Color3.fromRGB(255, 210, 255)}):Play()
            task.wait(2.2)
            TweenService:Create(SL, TweenInfo.new(0.5), {TextTransparency = 1}):Play()
            TweenService:Create(PL, TweenInfo.new(0.5), {TextTransparency = 1}):Play()
            task.wait(0.55)
            pcall(function() WGui:Destroy() end)
        end)
        if not ok then pcall(function() WGui:Destroy() end) end
        OpenBtn.Visible = true
        OpenBtn.TextTransparency = 0
        OpenBtn.BackgroundTransparency = 0
    end)
end
