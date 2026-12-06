--!strict

-- Rodada 8 (0.3): anúncios do servidor. Raro ou melhor: mensagem de sistema no
-- chat de todos. Lendário e Mítico: também banner grande no topo e som.
-- Limiares em Config/RarityStyle.announce (o servidor decide o nível).

local Players = game:GetService("Players")
local TextChatService = game:GetService("TextChatService")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local RarityCard = require(script.Parent:WaitForChild("RarityCard")) :: any
local SettingsPanel = require(script.Parent:WaitForChild("SettingsPanel")) :: any

local AnnounceUi = {}

local config: any = nil
local gui: ScreenGui? = nil
local token = 0

local function escape(text: string): string
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function chat(text: string, color: Color3)
	local channels = TextChatService:FindFirstChild("TextChannels")
	local general = if channels ~= nil then channels:FindFirstChild("RBXGeneral") else nil
	if general ~= nil and general:IsA("TextChannel") then
		local hex = color:ToHex()
		pcall(function()
			general:DisplaySystemMessage(`<font color="#{hex}"><b>✨ {escape(text)}</b></font>`)
		end)
	end
end

local function banner(payload: any)
	local screen = gui
	if screen == nil then
		return
	end
	token += 1
	local mine = token
	local old = screen:FindFirstChild("Banner")
	if old ~= nil then
		old:Destroy()
	end
	local frame = Ui.frame(screen, "Banner")
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0, -120)
	frame.Size = UDim2.fromOffset(620, 86)
	Ui.corner(frame, 14)
	RarityCard.paint(frame, config, tostring(payload.rarityId))
	local text = Ui.label(frame, tostring(payload.text), 22, Color3.new(1, 1, 1))
	text.Font = Enum.Font.GothamBlack
	text.Size = UDim2.new(1, -24, 1, 0)
	text.Position = UDim2.fromOffset(12, 0)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.TextStrokeTransparency = 0.2
	TweenService:Create(
		frame,
		TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Position = UDim2.new(0.5, 0, 0, 110) }
	):Play()
	SettingsPanel.play("anuncio")
	task.delay(tonumber(payload.seconds) or 6, function()
		if token ~= mine or frame.Parent == nil then
			return
		end
		local out = TweenService:Create(
			frame,
			TweenInfo.new(0.35),
			{ Position = UDim2.new(0.5, 0, 0, -120) }
		)
		out:Play()
		out.Completed:Wait()
		frame:Destroy()
	end)
end

function AnnounceUi.mount(gameConfig: any)
	config = gameConfig
	local screen = Instance.new("ScreenGui")
	screen.Name = "Anuncios"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 15
	Ui.autoScale(screen)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = screen
end

function AnnounceUi.show(payload: any)
	if type(payload) ~= "table" or type(payload.text) ~= "string" or config == nil then
		return
	end
	local rarity = config.raritiesById[tostring(payload.rarityId)]
	local color = if rarity ~= nil then Ui.colorFrom(rarity.color) else Color3.new(1, 1, 1)
	chat(payload.text, color)
	-- Quem chocou vê a própria animação; o banner também aparece para ele depois.
	if payload.level == "banner" then
		banner(payload)
	end
end

return AnnounceUi
