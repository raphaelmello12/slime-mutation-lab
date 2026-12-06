--!strict

-- Peças de UI e formatação em pt-BR. Sem arte: cores e cantos arredondados.

local Ui = {}

Ui.COLORS = {
	ink = Color3.fromRGB(236, 240, 248),
	muted = Color3.fromRGB(160, 168, 190),
	panel = Color3.fromRGB(22, 24, 34),
	panelAlt = Color3.fromRGB(34, 38, 54),
	header = Color3.fromRGB(14, 16, 24),
	accent = Color3.fromRGB(126, 224, 164),
	accentDark = Color3.fromRGB(40, 110, 76),
	danger = Color3.fromRGB(196, 72, 72),
	warn = Color3.fromRGB(240, 196, 90),
	disabled = Color3.fromRGB(58, 60, 72),
	premium = Color3.fromRGB(150, 110, 230),
}

-- Rodada 9 (playtest mobile): escala a tela pela altura (mesma regra do HUD) para
-- telas de tamanho fixo (chocagem, anúncios) caberem no celular e na TV.
function Ui.autoScale(screen: ScreenGui, minimum: number?)
	local scale = Instance.new("UIScale")
	scale.Parent = screen
	local function rescale()
		local camera = workspace.CurrentCamera
		local viewport = if camera ~= nil then camera.ViewportSize else Vector2.new(1280, 760)
		local UiScale = require(
			game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("UiScale")
		) :: any
		scale.Scale = UiScale.compute(viewport.X, viewport.Y, minimum or 0.55)
	end
	rescale()
	local camera = workspace.CurrentCamera
	if camera ~= nil then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	end
end

function Ui.corner(parent: GuiObject, radius: number)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = parent
end

function Ui.padding(parent: Instance, pixels: number)
	-- Reaproveita o UIPadding que já existir (o Roblox só usa um).
	local existing = parent:FindFirstChildOfClass("UIPadding")
	local uiPadding = if existing ~= nil then existing else Instance.new("UIPadding")
	uiPadding.PaddingTop = UDim.new(0, pixels)
	uiPadding.PaddingBottom = UDim.new(0, pixels)
	uiPadding.PaddingLeft = UDim.new(0, pixels)
	uiPadding.PaddingRight = UDim.new(0, pixels)
	uiPadding.Parent = parent
end

-- Rodada 10 (playtest): folga embaixo de texto que cresce sozinho
-- (AutomaticSize Y). A altura é calculada antes do UIScale; com escala < 1 o
-- arredondamento deixava a caixa ~1 px mais baixa que o texto, e o Roblox NÃO
-- desenha a última linha quebrada que não cabe inteira (sumia metade da dica).
Ui.TEXT_SLACK = 4

-- Escala total (produto dos UIScale acima do objeto).
local function scaleOf(object: Instance): number
	local total = 1
	local node: Instance? = object
	while node ~= nil do
		local uiScale = node:FindFirstChildOfClass("UIScale")
		if uiScale ~= nil then
			total *= uiScale.Scale
		end
		node = node.Parent
	end
	return total
end

-- Faixas de aviso (tutorial, toast, evento): padding e ALTURA medida com
-- TextService no tamanho sem escala, em vez de AutomaticSize (que ficava ~2 px
-- curto com UIScale < 1 e escondia a 2ª linha). Refaz quando muda o texto ou a
-- largura.
function Ui.textPadding(label: TextLabel, pixels: number)
	Ui.padding(label, pixels)
	local TextService = game:GetService("TextService")
	label.AutomaticSize = Enum.AutomaticSize.None
	local function fit()
		local scale = scaleOf(label)
		local inner = math.max(40, label.AbsoluteSize.X / math.max(scale, 0.01) - pixels * 2)
		local ok, bounds = pcall(function()
			return TextService:GetTextSize(
				label.Text,
				label.TextSize,
				label.Font,
				Vector2.new(inner, 10000)
			)
		end)
		local height = if ok then bounds.Y else label.TextSize
		label.Size = UDim2.new(
			label.Size.X.Scale,
			label.Size.X.Offset,
			0,
			math.ceil(height) + pixels * 2 + Ui.TEXT_SLACK
		)
	end
	label:GetPropertyChangedSignal("Text"):Connect(fit)
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		task.defer(fit)
	end)
	fit()
end

function Ui.list(parent: Instance, spacing: number, horizontal: boolean?): UIListLayout
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, spacing)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.FillDirection = if horizontal
		then Enum.FillDirection.Horizontal
		else Enum.FillDirection.Vertical
	layout.Parent = parent
	return layout
end

function Ui.label(parent: Instance, text: string, textSize: number, color: Color3?): TextLabel
	local textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.Font = Enum.Font.GothamMedium
	textLabel.TextSize = textSize
	textLabel.TextColor3 = color or Ui.COLORS.ink
	textLabel.TextXAlignment = Enum.TextXAlignment.Left
	textLabel.TextYAlignment = Enum.TextYAlignment.Center
	textLabel.TextWrapped = true
	textLabel.RichText = false
	textLabel.Text = text
	textLabel.AutoLocalize = false
	textLabel.Size = UDim2.new(1, 0, 0, textSize + 6)
	textLabel.Parent = parent
	return textLabel
end

-- Label que cresce na altura conforme o texto.
function Ui.paragraph(parent: Instance, text: string, textSize: number, color: Color3?): TextLabel
	local textLabel = Ui.label(parent, text, textSize, color)
	textLabel.Size = UDim2.fromScale(1, 0)
	textLabel.AutomaticSize = Enum.AutomaticSize.Y
	textLabel.TextYAlignment = Enum.TextYAlignment.Top
	local slack = Instance.new("UIPadding")
	slack.PaddingBottom = UDim.new(0, Ui.TEXT_SLACK)
	slack.Parent = textLabel
	return textLabel
end

export type ButtonKind = "normal" | "primary" | "danger" | "premium" | "disabled"

-- Rodada 10 (parte 2): som de clique dos botões (SettingsPanel liga; respeita
-- o botão "Efeitos" das Configurações).
Ui.clickSound = nil :: (() -> ())?

function Ui.button(
	parent: Instance,
	text: string,
	kind: ButtonKind,
	size: UDim2,
	onClick: () -> ()
): TextButton
	local background = Ui.COLORS.panelAlt
	if kind == "primary" then
		background = Ui.COLORS.accentDark
	elseif kind == "danger" then
		background = Ui.COLORS.danger
	elseif kind == "premium" then
		background = Ui.COLORS.premium
	elseif kind == "disabled" then
		background = Ui.COLORS.disabled
	end
	local widget = Instance.new("TextButton")
	widget.Size = size
	widget.BackgroundColor3 = background
	widget.BorderSizePixel = 0
	widget.AutoButtonColor = kind ~= "disabled"
	widget.Font = Enum.Font.GothamBold
	widget.TextSize = 14
	widget.TextColor3 = if kind == "disabled" then Ui.COLORS.muted else Ui.COLORS.ink
	widget.TextWrapped = true
	widget.Text = text
	widget.AutoLocalize = false
	widget.Parent = parent
	Ui.corner(widget, 8)
	widget.MouseButton1Click:Connect(function()
		local sound = Ui.clickSound
		if sound ~= nil and kind ~= "disabled" then
			sound()
		end
		onClick()
	end)
	return widget
end

function Ui.frame(parent: Instance, name: string, color: Color3?): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	if color ~= nil then
		frame.BackgroundColor3 = color
	else
		frame.BackgroundTransparency = 1
	end
	frame.Parent = parent
	return frame
end

-- Linha automática (altura cresce com o conteúdo, filhos empilhados).
function Ui.card(parent: Instance, name: string, order: number): Frame
	local card = Ui.frame(parent, name, Ui.COLORS.panelAlt)
	card.LayoutOrder = order
	card.Size = UDim2.fromScale(1, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	Ui.corner(card, 8)
	Ui.padding(card, 10)
	Ui.list(card, 6)
	return card
end

-- Fileira horizontal de botões dentro de um card.
function Ui.row(parent: Instance, order: number, height: number): Frame
	local row = Ui.frame(parent, "Linha")
	row.LayoutOrder = order
	row.Size = UDim2.new(1, 0, 0, height)
	Ui.list(row, 6, true)
	return row
end

function Ui.clear(frame: Instance)
	for _, child in frame:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

function Ui.colorFrom(channels: any, fallback: Color3?): Color3
	if type(channels) ~= "table" then
		return fallback or Ui.COLORS.ink
	end
	return Color3.fromRGB(
		tonumber(channels[1]) or 255,
		tonumber(channels[2]) or 255,
		tonumber(channels[3]) or 255
	)
end

function Ui.formatCoins(value: number): string
	local rounded = math.floor(value + 1e-6)
	local negative = rounded < 0
	local digits = tostring(math.abs(rounded))
	local withDots = string.reverse(digits):gsub("(%d%d%d)", "%1.")
	withDots = string.reverse(withDots)
	if string.sub(withDots, 1, 1) == "." then
		withDots = string.sub(withDots, 2)
	end
	if negative then
		return "-" .. withDots
	end
	return withDots
end

function Ui.formatRate(value: number): string
	if math.abs(value - math.floor(value + 1e-6)) < 1e-4 then
		return Ui.formatCoins(value)
	end
	return (string.format("%.1f", value):gsub("%.", ","))
end

-- 0,55 → "55,0%". Chances pequenas ganham mais casas para não virar "0,0%".
function Ui.formatPercent(probability: number): string
	local percent = probability * 100
	local pattern = "%.1f"
	if percent < 0.01 then
		pattern = "%.3f"
	elseif percent < 1 then
		pattern = "%.2f"
	end
	return (string.format(pattern, percent):gsub("%.", ",")) .. "%"
end

function Ui.formatDuration(seconds: number): string
	local total = math.max(0, math.floor(seconds))
	local minutes = math.floor(total / 60)
	local rest = total % 60
	if minutes >= 60 then
		return string.format("%dh%02d", math.floor(minutes / 60), minutes % 60)
	end
	return string.format("%d:%02d", minutes, rest)
end

return Ui
