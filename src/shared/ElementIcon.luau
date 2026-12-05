--!strict

-- Rodada 7: ícone de elemento feito por código (sem imagem enviada): um círculo
-- na cor do elemento, com borda escura e o símbolo do elemento (Config/Elements.icon).
-- Usado pelo servidor (letreiro dos selvagens, BillboardGui) e pelo cliente
-- (Bolsa, Slimedex, luta, fusão, mutação e trocas). Mutante = 2 ícones.
-- Não é puro (cria Instances), mas não usa serviços: roda nos dois lados.

local ElementIcon = {}

local function color(list: any): Color3
	if type(list) == "table" and #list >= 3 then
		return Color3.fromRGB(list[1], list[2], list[3])
	end
	return Color3.fromRGB(200, 200, 200)
end

-- Um ícone (Frame quadrado de `size` px). `zIndex` opcional.
function ElementIcon.create(
	parent: Instance,
	elementId: string,
	size: number,
	config: any,
	zIndex: number?
): Frame
	local element = config.elementsById[elementId]
	local frame = Instance.new("Frame")
	frame.Name = `Elemento_{elementId}`
	frame.Size = UDim2.fromOffset(size, size)
	frame.BackgroundColor3 = if element ~= nil
		then color(element.color)
		else Color3.fromRGB(120, 120, 120)
	frame.BorderSizePixel = 0
	frame.ZIndex = zIndex or 2
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(25, 25, 35)
	stroke.Thickness = math.max(1, math.floor(size / 14))
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	local glyph = Instance.new("TextLabel")
	glyph.Name = "Simbolo"
	glyph.BackgroundTransparency = 1
	glyph.AnchorPoint = Vector2.new(0.5, 0.5)
	glyph.Position = UDim2.fromScale(0.5, 0.52)
	glyph.Size = UDim2.fromScale(0.78, 0.78)
	glyph.Text = if element ~= nil and type(element.icon) == "string" then element.icon else "?"
	glyph.TextScaled = true
	glyph.Font = Enum.Font.GothamBold
	glyph.TextColor3 = Color3.new(1, 1, 1)
	glyph.ZIndex = (zIndex or 2) + 1
	glyph.Parent = frame
	frame.Parent = parent
	return frame
end

-- Um ou dois ícones lado a lado (mutante: elemento de luta + secundário).
-- Devolve o Frame que segura os ícones (largura automática).
function ElementIcon.row(
	parent: Instance,
	elementId: string,
	secondaryElementId: string?,
	size: number,
	config: any,
	zIndex: number?
): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Elementos"
	holder.BackgroundTransparency = 1
	holder.Size = UDim2.fromOffset(size, size)
	holder.AutomaticSize = Enum.AutomaticSize.X
	holder.ZIndex = zIndex or 2
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, math.max(1, math.floor(size / 8)))
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = holder
	local first = ElementIcon.create(holder, elementId, size, config, zIndex)
	first.LayoutOrder = 1
	if
		type(secondaryElementId) == "string"
		and secondaryElementId ~= ""
		and secondaryElementId ~= elementId
	then
		local second = ElementIcon.create(holder, secondaryElementId, size, config, zIndex)
		second.LayoutOrder = 2
	end
	holder.Parent = parent
	return holder
end

-- Prende o(s) ícone(s) dentro de um TextLabel/TextButton, à esquerda do texto
-- (o texto ganha um recuo). Serve para os painéis sem reorganizar o layout.
function ElementIcon.attach(
	target: GuiObject,
	elementId: string,
	secondaryElementId: string?,
	size: number,
	config: any
): Frame?
	if type(elementId) ~= "string" or config.elementsById[elementId] == nil then
		return nil
	end
	local old = target:FindFirstChild("Elementos")
	if old ~= nil then
		old:Destroy()
	end
	local holder =
		ElementIcon.row(target, elementId, secondaryElementId, size, config, target.ZIndex + 1)
	holder.AnchorPoint = Vector2.new(0, 0.5)
	holder.Position = UDim2.new(0, 2, 0.5, 0)
	local two = type(secondaryElementId) == "string"
		and secondaryElementId ~= ""
		and secondaryElementId ~= elementId
	local padding = target:FindFirstChildOfClass("UIPadding")
	if padding == nil then
		padding = Instance.new("UIPadding")
		padding.Parent = target
	end
	local inset = (if two then size * 2 + 3 else size) + 6
	(padding :: UIPadding).PaddingLeft = UDim.new(0, inset)
	-- O ícone fica no recuo (posição negativa compensa o padding).
	holder.Position = UDim2.new(0, 2 - inset, 0.5, 0)
	return holder
end

-- Elementos de uma espécie (para quem só tem o slimeId).
function ElementIcon.elementsOf(config: any, slimeId: string): (string, string?)
	local definition = config.slimesById[slimeId]
	if definition == nil then
		return "Normal", nil
	end
	return definition.elementId, definition.secondaryElementId
end

return ElementIcon
