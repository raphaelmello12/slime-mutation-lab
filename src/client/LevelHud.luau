--!strict

-- Rodada 7: NÍVEL DO JOGADOR no HUD (selo "Nv X" + barra de XP logo abaixo do
-- status) e efeito de level up (faixa no meio da tela + brilho no personagem).
-- O número vem do servidor (state.level); o cliente só desenha.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local SettingsPanel = require(script.Parent:WaitForChild("SettingsPanel")) :: any
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")) :: any

local LevelHud = {}

local badge: TextLabel? = nil
local fill: Frame? = nil
local caption: TextLabel? = nil
local banner: TextLabel? = nil
local lowGraphics = false

local GOLD = Color3.fromRGB(255, 206, 84)

function LevelHud.mount(gui: ScreenGui, top: Frame)
	local holder = Instance.new("Frame")
	holder.Name = "NivelJogador"
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, top.Position.Y.Offset + top.Size.Y.Offset + 2)
	holder.Size = UDim2.fromOffset(top.Size.X.Offset, 16)
	holder.BackgroundTransparency = 1
	holder.Parent = gui

	local level = Ui.label(holder, "Nv 1", 13, GOLD)
	level.Name = "Selo"
	level.Font = Enum.Font.GothamBlack
	level.Size = UDim2.new(0, 56, 1, 0)
	level.TextXAlignment = Enum.TextXAlignment.Left
	level.TextStrokeTransparency = 0.4
	badge = level

	local track = Instance.new("Frame")
	track.Name = "Barra"
	track.Position = UDim2.new(0, 58, 0.5, -5)
	track.Size = UDim2.new(1, -58, 0, 10)
	track.BackgroundColor3 = Color3.fromRGB(30, 30, 44)
	track.BackgroundTransparency = 0.2
	track.BorderSizePixel = 0
	track.Parent = holder
	Ui.corner(track, 5)

	local bar = Instance.new("Frame")
	bar.Name = "Preenchimento"
	bar.Size = UDim2.fromScale(0, 1)
	bar.BackgroundColor3 = GOLD
	bar.BorderSizePixel = 0
	bar.Parent = track
	Ui.corner(bar, 5)
	fill = bar

	local text = Ui.label(track, "", 10, Color3.new(1, 1, 1))
	text.Size = UDim2.fromScale(1, 1)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.Font = Enum.Font.GothamBold
	text.TextStrokeTransparency = 0.3
	text.ZIndex = 3
	caption = text

	local big = Ui.label(gui, "", 40, GOLD)
	big.Name = "LevelUp"
	big.AnchorPoint = Vector2.new(0.5, 0.5)
	big.Position = UDim2.fromScale(0.5, 0.32)
	big.Size = UDim2.fromOffset(600, 60)
	big.TextXAlignment = Enum.TextXAlignment.Center
	big.Font = Enum.Font.GothamBlack
	big.TextStrokeTransparency = 0
	big.TextStrokeColor3 = Color3.fromRGB(90, 50, 10)
	big.Visible = false
	big.ZIndex = 40
	banner = big
end

function LevelHud.render(state: any)
	local info = if type(state) == "table" then state.level else nil
	if type(info) ~= "table" or badge == nil or fill == nil or caption == nil then
		return
	end
	if type(state.settings) == "table" then
		lowGraphics = state.settings.lowGraphics == true
	end
	(badge :: TextLabel).Text = `{Locale.t("level.short")} {tostring(info.level)}`
	local fraction = tonumber(info.fraction) or 0
	TweenService:Create(fill :: Frame, TweenInfo.new(0.35), { Size = UDim2.fromScale(fraction, 1) })
		:Play()
	if info.max == true then
		(caption :: TextLabel).Text = Locale.t("level.max")
	else
		(caption :: TextLabel).Text = `{Ui.formatCoins(tonumber(info.into) or 0)} / {Ui.formatCoins(
			tonumber(info.need) or 0
		)} XP`
	end
end

-- Brilho rápido no personagem (some sozinho). Gráficos leves = só a faixa.
local function sparkle()
	if lowGraphics then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Parent = root
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(GOLD, Color3.fromRGB(255, 255, 255))
	emitter.LightEmission = 1
	emitter.Size = NumberSequence.new(0.6, 0)
	emitter.Lifetime = NumberRange.new(0.8, 1.4)
	emitter.Speed = NumberRange.new(6, 10)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.Parent = attachment
	emitter:Emit(60)
	task.delay(2, function()
		attachment:Destroy()
	end)
end

function LevelHud.levelUp(payload: any)
	local label = banner
	if label == nil or type(payload) ~= "table" then
		return
	end
	local level = tonumber(payload.to) or 1
	SettingsPanel.play("levelUp")
	label.Text = Locale.t("level.up", { level = level })
	label.TextTransparency = 1
	label.TextStrokeTransparency = 1
	label.Size = UDim2.fromOffset(400, 40)
	label.Visible = true
	TweenService:Create(label, TweenInfo.new(0.35, Enum.EasingStyle.Back), {
		TextTransparency = 0,
		TextStrokeTransparency = 0,
		Size = UDim2.fromOffset(600, 60),
	}):Play()
	sparkle()
	task.delay(2.6, function()
		if label.Text ~= Locale.t("level.up", { level = level }) then
			return
		end
		local fade = TweenService:Create(label, TweenInfo.new(0.5), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		})
		fade.Completed:Once(function()
			label.Visible = false
		end)
		fade:Play()
	end)
end

return LevelHud
