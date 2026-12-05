--!strict

-- Rodada 8 (0.4/0.5): cartão quadrado com fundo em gradiente diagonal pela
-- raridade (shared/RarityStyle). O mesmo cartão serve slimes, ovos, prateleira
-- e, no futuro, itens. Retrato 3D (ViewportFrame) opcional e contador no canto.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local SlimeVisual = require(script.Parent:WaitForChild("SlimeVisual")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RarityStyle = require(Shared:WaitForChild("RarityStyle")) :: any

local RarityCard = {}

local function rgb(list: any, fallback: Color3): Color3
	if type(list) ~= "table" then
		return fallback
	end
	return Color3.fromRGB(tonumber(list[1]) or 0, tonumber(list[2]) or 0, tonumber(list[3]) or 0)
end

function RarityCard.colors(config: any, rarityId: string): (Color3, Color3, Color3)
	local style = RarityStyle.get(config, rarityId)
	local top = rgb(style.gradient[1], Color3.fromRGB(200, 200, 200))
	local bottom = rgb(style.gradient[2], Color3.fromRGB(120, 120, 120))
	return top, bottom, rgb(style.stroke, Color3.fromRGB(40, 40, 40))
end

-- Pinta um GuiObject com o gradiente diagonal da raridade.
function RarityCard.paint(target: GuiObject, config: any, rarityId: string)
	local top, bottom, strokeColor = RarityCard.colors(config, rarityId)
	target.BackgroundColor3 = Color3.new(1, 1, 1)
	target.BackgroundTransparency = 0
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Rotation = 45
	gradient.Parent = target
	local stroke = Instance.new("UIStroke")
	stroke.Color = strokeColor
	stroke.Thickness = 2
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = target
end

export type CardOptions = {
	rarityId: string,
	size: number,
	title: string?,
	subtitle: string?,
	count: number?,
	visual: any?,
	order: number?,
	icon: string?,
	onClick: (() -> ())?,
}

-- Devolve o botão do cartão (TextButton sem texto) para quem quiser enfeitar.
function RarityCard.create(parent: Instance, config: any, options: CardOptions): TextButton
	local card = Instance.new("TextButton")
	card.Name = "Cartao"
	card.Text = ""
	card.AutoButtonColor = options.onClick ~= nil
	card.Size = UDim2.fromOffset(options.size, options.size)
	card.LayoutOrder = options.order or 0
	card.BorderSizePixel = 0
	card.Parent = parent
	Ui.corner(card, 10)
	RarityCard.paint(card, config, options.rarityId)
	if options.visual ~= nil then
		local inset = math.floor(options.size * 0.1)
		local portrait = SlimeVisual.portrait(
			card,
			options.visual,
			config,
			UDim2.fromOffset(options.size - inset * 2, options.size - inset * 2 - 14)
		)
		portrait.Position = UDim2.fromOffset(inset, inset - 2)
		portrait.BackgroundTransparency = 1
		portrait.ZIndex = card.ZIndex
	elseif options.icon ~= nil then
		local icon = Ui.label(card, options.icon, math.floor(options.size * 0.42))
		icon.Size = UDim2.new(1, 0, 1, -16)
		icon.TextXAlignment = Enum.TextXAlignment.Center
	end
	if options.title ~= nil then
		local title = Ui.label(card, options.title, 11, Color3.new(1, 1, 1))
		title.Font = Enum.Font.GothamBold
		title.AnchorPoint = Vector2.new(0, 1)
		title.Position = UDim2.new(0, 3, 1, -2)
		title.Size = UDim2.new(1, -6, 0, 14)
		title.TextXAlignment = Enum.TextXAlignment.Center
		title.TextTruncate = Enum.TextTruncate.AtEnd
		title.TextStrokeTransparency = 0.4
		title.TextWrapped = false
	end
	if options.subtitle ~= nil and options.subtitle ~= "" then
		local subtitle = Ui.label(card, options.subtitle, 10, Color3.new(1, 1, 1))
		subtitle.Position = UDim2.fromOffset(4, 2)
		subtitle.Size = UDim2.new(1, -8, 0, 12)
		subtitle.TextStrokeTransparency = 0.5
		subtitle.TextWrapped = false
	end
	if options.count ~= nil then
		local badge = Ui.label(card, `x{options.count}`, 12, Color3.new(1, 1, 1))
		badge.Font = Enum.Font.GothamBlack
		badge.AnchorPoint = Vector2.new(1, 0)
		badge.Position = UDim2.new(1, -4, 0, 2)
		badge.Size = UDim2.fromOffset(40, 14)
		badge.TextXAlignment = Enum.TextXAlignment.Right
		badge.TextStrokeTransparency = 0.3
	end
	if options.onClick ~= nil then
		card.MouseButton1Click:Connect(options.onClick)
	end
	return card
end

-- Grade de cartões (UIGridLayout) dentro de um frame de altura automática.
function RarityCard.grid(parent: Instance, name: string, order: number, cell: number): Frame
	local frame = Ui.frame(parent, name)
	frame.LayoutOrder = order
	frame.Size = UDim2.fromScale(1, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(cell, cell)
	layout.CellPadding = UDim2.fromOffset(6, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame
	return frame
end

return RarityCard
