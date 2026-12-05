--!strict

-- Monta o slime do cliente a partir do "visual" (CosmeticRules.visual):
-- corpo com a cor do elemento, cosméticos equipados e as duas auras.
-- Usado por acompanhantes, prateleira, luta, bolsa e prévia do Ateliê.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AuraVisual = require(script.Parent:WaitForChild("AuraVisual")) :: any

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SlimeModel = require(Shared:WaitForChild("SlimeModel")) :: any

local SlimeVisual = {}

local function elementColor(slimeId: string, config: any): Color3
	local slime = config.slimesById[slimeId]
	local element = if slime ~= nil then config.elementsById[slime.elementId] else nil
	local channels = if element ~= nil then element.color else { 230, 230, 230 }
	local color = Color3.fromRGB(channels[1], channels[2], channels[3])
	-- Mutante: cor puxada para o segundo elemento.
	local second = if slime ~= nil and type(slime.secondaryElementId) == "string"
		then config.elementsById[slime.secondaryElementId]
		else nil
	if second ~= nil then
		color = color:Lerp(Color3.fromRGB(second.color[1], second.color[2], second.color[3]), 0.4)
	end
	return color
end

export type BuildOptions = {
	scale: number,
	-- Cosméticos a mais só para provar no Ateliê (não precisa ter).
	extraCosmetics: { string }?,
	noAuras: boolean?,
	skipTrail: boolean?,
	name: string?,
}

function SlimeVisual.build(visual: any, config: any, options: BuildOptions): Model
	local cosmetics =
		table.clone(if type(visual.cosmetics) == "table" then visual.cosmetics else {})
	if options.extraCosmetics ~= nil then
		-- O item provado substitui o do mesmo slot.
		for _, extra in options.extraCosmetics do
			local item = config.cosmeticsById[extra]
			if item ~= nil then
				for index = #cosmetics, 1, -1 do
					local current = config.cosmeticsById[cosmetics[index]]
					if current ~= nil and current.slot == item.slot then
						table.remove(cosmetics, index)
					end
				end
				table.insert(cosmetics, extra)
			end
		end
	end
	-- Visual antigo (sem elementId) ainda funciona: o elemento vem da espécie.
	local definition = config.slimesById[visual.slimeId]
	local elementId = if type(visual.elementId) == "string" and visual.elementId ~= ""
		then visual.elementId
		elseif definition ~= nil then definition.elementId
		else nil
	local mutationId = if type(visual.mutationId) == "string" and visual.mutationId ~= ""
		then visual.mutationId
		else nil
	local model = SlimeModel.build({
		color = elementColor(visual.slimeId, config),
		scale = options.scale,
		cosmetics = cosmetics,
		cosmeticsById = config.cosmeticsById,
		name = options.name,
		skipTrail = options.skipTrail,
		elementId = elementId,
		secondaryElementId = if definition ~= nil then definition.secondaryElementId else nil,
		slimeId = visual.slimeId,
		stars = tonumber(visual.stars) or 0,
		mutationId = mutationId,
		looks = config.SlimeLooks,
	})
	if options.noAuras ~= true and model.PrimaryPart ~= nil then
		AuraVisual.applyVisual(model.PrimaryPart, visual, config)
	end
	return model
end

-- Retrato num ViewportFrame (para bolsa, luta e Ateliê). Partículas não aparecem
-- em viewport, então as auras viram moldura colorida (UIStroke + gradiente que gira).
function SlimeVisual.portrait(
	parent: GuiObject,
	visual: any,
	config: any,
	size: UDim2,
	extraCosmetics: { string }?
): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Retrato"
	viewport.Size = size
	viewport.BackgroundColor3 = Color3.fromRGB(40, 44, 62)
	viewport.BorderSizePixel = 0
	viewport.Ambient = Color3.fromRGB(200, 200, 210)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.LightDirection = Vector3.new(-0.4, -1, -0.6)
	viewport.Parent = parent
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = viewport

	local model = SlimeVisual.build(visual, config, {
		scale = 1,
		extraCosmetics = extraCosmetics,
		noAuras = true,
		skipTrail = true,
	})
	model.Parent = viewport
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	camera.CFrame = CFrame.lookAt(Vector3.new(0.9, 1.3, -3.4), Vector3.new(0, 0.55, 0))
	camera.Parent = viewport
	viewport.CurrentCamera = camera

	local captureColor, rarityColor = AuraVisual.portraitColors(visual, config)
	if captureColor ~= nil or rarityColor ~= nil then
		local stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.new(1, 1, 1)
		stroke.Parent = viewport
		local gradient = Instance.new("UIGradient")
		local first = captureColor or rarityColor :: Color3
		local second = rarityColor or captureColor :: Color3
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, first),
			ColorSequenceKeypoint.new(0.5, second),
			ColorSequenceKeypoint.new(1, first),
		})
		gradient.Parent = stroke
		-- Gira a moldura enquanto o retrato existir.
		local connection: RBXScriptConnection
		connection = RunService.Heartbeat:Connect(function()
			if viewport.Parent == nil then
				connection:Disconnect()
				return
			end
			gradient.Rotation = (os.clock() * 90) % 360
		end)
	end
	return viewport
end

return SlimeVisual
