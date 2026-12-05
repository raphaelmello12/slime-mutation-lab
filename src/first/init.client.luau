--!strict

-- Rodada 6: tela de carregamento. Roda em ReplicatedFirst (antes de tudo), troca a
-- tela padrão do Roblox e some quando o HUD recebe o primeiro estado do servidor
-- (atributo local "DadosProntos" no jogador) ou depois de um tempo limite.

local Players = game:GetService("Players")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local english = string.sub(string.lower(player.LocaleId or ""), 1, 2) ~= "pt"

local gui = Instance.new("ScreenGui")
gui.Name = "Carregando"
gui.IgnoreGuiInset = true
gui.DisplayOrder = 100
gui.ResetOnSpawn = false

local back = Instance.new("Frame")
back.Size = UDim2.fromScale(1, 1)
back.BackgroundColor3 = Color3.fromRGB(14, 16, 24)
back.BorderSizePixel = 0
back.Parent = gui

local gradient = Instance.new("UIGradient")
gradient.Color = ColorSequence.new(Color3.fromRGB(20, 40, 36), Color3.fromRGB(30, 18, 48))
gradient.Rotation = 90
gradient.Parent = back

-- Gota de slime pulando (só um frame arredondado).
local blob = Instance.new("Frame")
blob.AnchorPoint = Vector2.new(0.5, 1)
blob.Position = UDim2.fromScale(0.5, 0.46)
blob.Size = UDim2.fromOffset(90, 70)
blob.BackgroundColor3 = Color3.fromRGB(126, 224, 164)
blob.BorderSizePixel = 0
blob.Parent = back
local round = Instance.new("UICorner")
round.CornerRadius = UDim.new(0.5, 0)
round.Parent = blob
for _, x in { 0.33, 0.67 } do
	local eye = Instance.new("Frame")
	eye.AnchorPoint = Vector2.new(0.5, 0.5)
	eye.Position = UDim2.fromScale(x, 0.4)
	eye.Size = UDim2.fromOffset(10, 14)
	eye.BackgroundColor3 = Color3.fromRGB(20, 30, 30)
	eye.BorderSizePixel = 0
	eye.Parent = blob
	local eyeRound = Instance.new("UICorner")
	eyeRound.CornerRadius = UDim.new(0.5, 0)
	eyeRound.Parent = eye
end

local function text(content: string, y: number, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 0)
	label.Position = UDim2.fromScale(0.5, y)
	label.Size = UDim2.new(0.9, 0, 0, size + 8)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextSize = size
	label.TextColor3 = color
	label.TextWrapped = true
	label.AutoLocalize = false
	label.Text = content
	label.Parent = back
	return label
end

text("Slime Mutation Lab", 0.5, 40, Color3.fromRGB(236, 240, 248))
local status = text(
	if english then "Preparing the lab..." else "Preparando o laboratório...",
	0.58,
	18,
	Color3.fromRGB(160, 168, 190)
)
status.Font = Enum.Font.GothamMedium

gui.Parent = player:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

local bounce = TweenService:Create(
	blob,
	TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, -1, true),
	{ Size = UDim2.fromOffset(104, 56) }
)
bounce:Play()

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local started = os.clock()
while player:GetAttribute("DadosProntos") ~= true and os.clock() - started < 60 do
	if os.clock() - started > 25 then
		status.Text = if english
			then "Still loading your data. If it takes too long, rejoin."
			else "Ainda carregando seus dados. Se demorar, saia e entre de novo."
	end
	task.wait(0.25)
end

bounce:Cancel()
local fade = TweenInfo.new(0.5)
TweenService:Create(back, fade, { BackgroundTransparency = 1 }):Play()
for _, child in back:GetDescendants() do
	if child:IsA("TextLabel") then
		TweenService:Create(child, fade, { TextTransparency = 1 }):Play()
	elseif child:IsA("Frame") then
		TweenService:Create(child, fade, { BackgroundTransparency = 1 }):Play()
	end
end
task.wait(0.55)
gui:Destroy()
