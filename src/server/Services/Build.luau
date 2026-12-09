--!strict

-- Peças simples para as construções da rodada 5 (Incubadora de Mutação e Praça
-- de Trocas). Mesmo estilo do WorldService: partes ancoradas, sem malha externa.

local Build = {}

function Build.block(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function Build.decor(part: BasePart): BasePart
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

function Build.cylinder(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	at: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local part = Build.block(
		parent,
		name,
		Vector3.new(height, diameter, diameter),
		CFrame.new(at.X, at.Y + height / 2, at.Z) * CFrame.Angles(0, 0, math.rad(90)),
		color,
		material
	)
	part.Shape = Enum.PartType.Cylinder
	return part
end

-- Placa flutuante (BillboardGui) presa numa parte invisível. Devolve o texto.
function Build.billboard(
	parent: Instance,
	name: string,
	at: Vector3,
	size: UDim2,
	color: Color3,
	maxDistance: number
): TextLabel
	local post = Build.decor(
		Build.block(
			parent,
			name,
			Vector3.new(0.4, 0.4, 0.4),
			CFrame.new(at),
			color,
			Enum.Material.SmoothPlastic
		)
	)
	post.Transparency = 1
	local billboard = Instance.new("BillboardGui")
	billboard.Size = size
	billboard.MaxDistance = maxDistance
	billboard.Parent = post
	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.GothamBold
	text.TextScaled = true
	text.TextWrapped = true
	text.TextColor3 = color
	text.TextStrokeTransparency = 0.35
	-- Texto de jogador já vem filtrado; não deixa o Roblox "traduzir".
	text.AutoLocalize = false
	text.Parent = billboard
	return text
end

function Build.prompt(
	parent: BasePart,
	action: string,
	object: string,
	panel: string?
): ProximityPrompt
	local proximity = Instance.new("ProximityPrompt")
	proximity.ActionText = action
	proximity.ObjectText = object
	proximity.HoldDuration = 0
	proximity.MaxActivationDistance = 10
	proximity.RequiresLineOfSight = false
	if panel ~= nil then
		proximity:SetAttribute("Painel", panel)
	end
	proximity.Parent = parent
	return proximity
end

return Build
