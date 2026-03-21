-- AE LOADER - Key System
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local LP = Players.LocalPlayer
local PGui = LP:WaitForChild("PlayerGui")

local VALID_KEY = "czyasr-11.55"
local DISCORD   = "https://discord.gg/hbuYBVf5"

-- cleanup old
pcall(function()
    if PGui:FindFirstChild("AE_KeyGui") then PGui.AE_KeyGui:Destroy() end
end)

local Gui = Instance.new("ScreenGui")
Gui.Name = "AE_KeyGui"
Gui.ResetOnSpawn = false
Gui.IgnoreGuiInset = true
Gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
Gui.Parent = PGui

-- Backdrop
local BD = Instance.new("Frame", Gui)
BD.Size = UDim2.new(1,0,1,0)
BD.BackgroundColor3 = Color3.fromRGB(0,0,0)
BD.BackgroundTransparency = 0.45
BD.BorderSizePixel = 0
BD.ZIndex = 50

-- Main box
local Box = Instance.new("Frame", Gui)
Box.Size = UDim2.new(0, 320, 0, 230)
Box.AnchorPoint = Vector2.new(0.5, 0.5)
Box.Position = UDim2.new(0.5, 0, 0.5, 0)
Box.BackgroundColor3 = Color3.fromRGB(7, 0, 18)
Box.BorderSizePixel = 0
Box.ZIndex = 51
local bc = Instance.new("UICorner", Box)
bc.CornerRadius = UDim.new(0, 16)
local bs = Instance.new("UIStroke", Box)
bs.Color = Color3.fromRGB(120, 45, 230)
bs.Thickness = 1.8

-- Title
local Title = Instance.new("TextLabel", Box)
Title.Size = UDim2.new(1, 0, 0, 40)
Title.Position = UDim2.new(0, 0, 0, 10)
Title.BackgroundTransparency = 1
Title.Text = "🔑  AE LOADER"
Title.Font = Enum.Font.GothamBlack
Title.TextSize = 20
Title.TextColor3 = Color3.fromRGB(200, 100, 255)
Title.ZIndex = 52
TweenService:Create(Title, TweenInfo.new(1.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
    {TextColor3 = Color3.fromRGB(255, 210, 255)}):Play()

-- Subtitle
local Sub = Instance.new("TextLabel", Box)
Sub.Size = UDim2.new(0.9, 0, 0, 20)
Sub.Position = UDim2.new(0.05, 0, 0, 50)
Sub.BackgroundTransparency = 1
Sub.Text = "Enter your key to continue"
Sub.Font = Enum.Font.Gotham
Sub.TextSize = 11
Sub.TextColor3 = Color3.fromRGB(130, 80, 170)
Sub.ZIndex = 52

-- Key input box
local InputBG = Instance.new("Frame", Box)
InputBG.Size = UDim2.new(0.88, 0, 0, 38)
InputBG.Position = UDim2.new(0.06, 0, 0, 78)
InputBG.BackgroundColor3 = Color3.fromRGB(20, 4, 48)
InputBG.BorderSizePixel = 0
InputBG.ZIndex = 52
local ic = Instance.new("UICorner", InputBG)
ic.CornerRadius = UDim.new(0, 10)
local is = Instance.new("UIStroke", InputBG)
is.Color = Color3.fromRGB(80, 30, 140)
is.Thickness = 1.5

local Input = Instance.new("TextBox", InputBG)
Input.Size = UDim2.new(1, -16, 1, 0)
Input.Position = UDim2.new(0, 8, 0, 0)
Input.BackgroundTransparency = 1
Input.Text = ""
Input.PlaceholderText = "Paste key here..."
Input.PlaceholderColor3 = Color3.fromRGB(80, 50, 110)
Input.Font = Enum.Font.GothamBold
Input.TextSize = 13
Input.TextColor3 = Color3.fromRGB(220, 180, 255)
Input.ClearTextOnFocus = false
Input.ZIndex = 53

-- Status label
local Status = Instance.new("TextLabel", Box)
Status.Size = UDim2.new(0.88, 0, 0, 18)
Status.Position = UDim2.new(0.06, 0, 0, 122)
Status.BackgroundTransparency = 1
Status.Text = ""
Status.Font = Enum.Font.GothamBold
Status.TextSize = 11
Status.TextColor3 = Color3.fromRGB(255, 80, 80)
Status.TextXAlignment = Enum.TextXAlignment.Left
Status.ZIndex = 52

-- Submit button
local SubmitBtn = Instance.new("TextButton", Box)
SubmitBtn.Size = UDim2.new(0.88, 0, 0, 38)
SubmitBtn.Position = UDim2.new(0.06, 0, 0, 146)
SubmitBtn.BackgroundColor3 = Color3.fromRGB(100, 20, 200)
SubmitBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
SubmitBtn.Text = "▶  Submit Key"
SubmitBtn.Font = Enum.Font.GothamBold
SubmitBtn.TextSize = 14
SubmitBtn.BorderSizePixel = 0
SubmitBtn.ZIndex = 52
local subc = Instance.new("UICorner", SubmitBtn)
subc.CornerRadius = UDim.new(0, 10)
local subs = Instance.new("UIStroke", SubmitBtn)
subs.Color = Color3.fromRGB(180, 80, 255)
subs.Thickness = 1.5

-- Discord button
local DiscordBtn = Instance.new("TextButton", Box)
DiscordBtn.Size = UDim2.new(0.88, 0, 0, 28)
DiscordBtn.Position = UDim2.new(0.06, 0, 0, 192)
DiscordBtn.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
DiscordBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
DiscordBtn.Text = "📋  Get Key — Copy Discord"
DiscordBtn.Font = Enum.Font.GothamBold
DiscordBtn.TextSize = 12
DiscordBtn.BorderSizePixel = 0
DiscordBtn.ZIndex = 52
local dcc = Instance.new("UICorner", DiscordBtn)
dcc.CornerRadius = UDim.new(0, 8)

-- Discord copy logic
local copying = false
DiscordBtn.MouseButton1Click:Connect(function()
    if copying then return end
    copying = true
    pcall(function() setclipboard(DISCORD) end)
    DiscordBtn.Text = "✅  Copied! Join & get key"
    DiscordBtn.BackgroundColor3 = Color3.fromRGB(60, 200, 120)
    task.wait(2.5)
    DiscordBtn.Text = "📋  Get Key — Copy Discord"
    DiscordBtn.BackgroundColor3 = Color3.fromRGB(88, 101, 242)
    copying = false
end)

-- Submit logic
local function tryKey()
    local entered = Input.Text:gsub("%s+", "")
    if entered == VALID_KEY then
        Status.Text = "✅  Key accepted! Loading..."
        Status.TextColor3 = Color3.fromRGB(80, 255, 155)
        SubmitBtn.Active = false
        task.wait(1)
        TweenService:Create(Box, TweenInfo.new(0.4), {BackgroundTransparency = 1}):Play()
        TweenService:Create(BD,  TweenInfo.new(0.4), {BackgroundTransparency = 1}):Play()
        task.wait(0.45)
        pcall(function() Gui:Destroy() end)
        loadstring(game:HttpGet("https://raw.githubusercontent.com/kr1szt1an321456-blip/rivals-AE/refs/heads/main/script"))()
    else
        Status.Text = "❌  Wrong key! Get it on Discord."
        Status.TextColor3 = Color3.fromRGB(255, 80, 80)
        TweenService:Create(is, TweenInfo.new(0.1), {Color = Color3.fromRGB(255, 60, 60)}):Play()
        task.wait(0.8)
        TweenService:Create(is, TweenInfo.new(0.3), {Color = Color3.fromRGB(80, 30, 140)}):Play()
    end
end

SubmitBtn.MouseButton1Click:Connect(tryKey)
Input.FocusLost:Connect(function(enterPressed)
    if enterPressed then tryKey() end
end)
