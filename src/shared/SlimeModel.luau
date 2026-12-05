--!strict

-- Monta um slime de peças: corpo elipsoide, olhos e cosméticos (Config/Cosmetics).
-- Usado pelo servidor (chefes) e pelo cliente (acompanhantes, prateleira,
-- retratos da bolsa, luta e prévia da loja). Só visual: nada aqui é regra.
--
-- O pivô do Model fica no chão, embaixo do centro do corpo, olhando para -Z.
-- Todas as peças são ancoradas; mova com Model:PivotTo.

local SlimeModel = {}

-- Corpo unitário (veja Config/Cosmetics): 1,2 × 1 × 1,2, centro na origem.
local BODY = Vector3.new(1.2, 1, 1.2)

export type Options = {
	color: Color3,
	scale: number,
	cosmetics: { string }?,
	cosmeticsById: any?,
	name: string?,
	transparency: number?,
	-- Viewport não precisa de rastro (não se move).
	skipTrail: boolean?,
	-- true: só o corpo fica ancorado e o resto é soldado nele. Assim dá para
	-- mover/tweenar só o Corpo (usado no servidor para selvagens e chefes).
	welded: boolean?,
}

local function rgb(list: any, fallback: Color3): Color3
	if type(list) ~= "table" then
		return fallback
	end
	return Color3.fromRGB(list[1] or 255, list[2] or 255, list[3] or 255)
end

local function material(name: any): Enum.Material
	if type(name) == "string" then
		local ok, value = pcall(function()
			return (Enum.Material :: any)[name]
		end)
		if ok and value ~= nil then
			return value
		end
	end
	return Enum.Material.SmoothPlastic
end

local function basePart(parent: Instance, name: string): Part
	local piece = Instance.new("Part")
	piece.Name = name
	piece.Anchored = true
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.CastShadow = false
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	piece.Parent = parent
	return piece
end

-- Uma peça de cosmético, já posicionada relativa ao centro do corpo.
local function cosmeticPart(
	parent: Instance,
	spec: any,
	center: CFrame,
	scale: number,
	index: number
)
	local size = spec.size or { 0.2, 0.2, 0.2 }
	local offset = spec.offset or { 0, 0, 0 }
	local rot = spec.rot or { 0, 0, 0 }
	local piece: BasePart
	local shape = spec.shape
	local placed = center
		* CFrame.new(offset[1] * scale, offset[2] * scale, offset[3] * scale)
		* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
	if shape == "Wedge" then
		local wedge = Instance.new("WedgePart")
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanQuery = false
		wedge.CanTouch = false
		wedge.CastShadow = false
		wedge.Size = Vector3.new(size[1], size[2], size[3]) * scale
		wedge.CFrame = placed
		wedge.Parent = parent
		piece = wedge
	else
		local block = basePart(parent, "Peca")
		if shape == "Ball" then
			local diameter = size[1] * scale
			block.Shape = Enum.PartType.Ball
			block.Size = Vector3.new(diameter, diameter, diameter)
			block.CFrame = placed
		elseif shape == "VCylinder" then
			block.Shape = Enum.PartType.Cylinder
			block.Size = Vector3.new(size[2], size[1], size[3]) * scale
			block.CFrame = placed * CFrame.Angles(0, 0, math.rad(90))
		elseif shape == "ZCylinder" then
			block.Shape = Enum.PartType.Cylinder
			block.Size = Vector3.new(size[3], size[1], size[2]) * scale
			block.CFrame = placed * CFrame.Angles(0, math.rad(90), 0)
		elseif shape == "Ellipsoid" then
			block.Size = Vector3.new(size[1], size[2], size[3]) * scale
			block.CFrame = placed
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = block
		else
			block.Size = Vector3.new(size[1], size[2], size[3]) * scale
			block.CFrame = placed
		end
		piece = block
	end
	piece.Name = `Cosmetico_{index}`
	piece.Color = rgb(spec.color, Color3.new(1, 1, 1))
	piece.Material = material(spec.material)
	piece.Transparency = if type(spec.transparency) == "number" then spec.transparency else 0
end

local function addTrail(body: BasePart, trail: any, scale: number)
	local top = Instance.new("Attachment")
	top.Name = "RastroTopo"
	top.Position = Vector3.new(0, 0.15 * scale, 0.45 * scale)
	top.Parent = body
	local bottom = Instance.new("Attachment")
	bottom.Name = "RastroBase"
	bottom.Position = Vector3.new(0, -0.35 * scale, 0.45 * scale)
	bottom.Parent = body
	local effect = Instance.new("Trail")
	effect.Name = "RastroCosmetico"
	effect.Attachment0 = top
	effect.Attachment1 = bottom
	effect.Lifetime = trail.lifetime or 0.6
	effect.LightEmission = 0.6
	effect.FaceCamera = true
	effect.WidthScale = NumberSequence.new(1, 0)
	effect.Transparency = NumberSequence.new(0.2, 1)
	if trail.rainbow == true then
		effect.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)),
			ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 170, 60)),
			ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 240, 80)),
			ColorSequenceKeypoint.new(0.6, Color3.fromRGB(90, 220, 110)),
			ColorSequenceKeypoint.new(0.8, Color3.fromRGB(80, 160, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 90, 255)),
		})
	else
		effect.Color = ColorSequence.new(
			rgb(trail.color0, Color3.new(1, 1, 1)),
			rgb(trail.color1, Color3.new(1, 1, 1))
		)
	end
	effect.Parent = body
	if trail.sparkles == true then
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Name = "RastroBrilho"
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Rate = 8
		sparkle.Lifetime = NumberRange.new(0.4, 0.8)
		sparkle.Speed = NumberRange.new(0.2, 0.6)
		sparkle.Size = NumberSequence.new(0.18 * scale)
		sparkle.LightEmission = 0.8
		sparkle.Color = ColorSequence.new(rgb(trail.color0, Color3.new(1, 1, 1)))
		sparkle.Parent = bottom
	end
end

function SlimeModel.build(options: Options): Model
	local scale = options.scale
	local model = Instance.new("Model")
	model.Name = options.name or "Slime"

	local body = basePart(model, "Corpo")
	body.Size = BODY * scale
	body.Color = options.color
	body.Material = Enum.Material.SmoothPlastic
	body.Reflectance = 0.08
	body.Transparency = options.transparency or 0
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = body
	local center = CFrame.new(0, BODY.Y * scale / 2, 0)
	body.CFrame = center
	model.PrimaryPart = body

	-- Olhos: bolinha preta com brilho branco.
	for _, side in { -1, 1 } do
		local eye = basePart(model, "Olho")
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.one * 0.2 * scale
		eye.Color = Color3.fromRGB(25, 25, 30)
		eye.CFrame = center * CFrame.new(side * 0.2 * scale, 0.1 * scale, -0.52 * scale)
		local glint = basePart(model, "Brilho")
		glint.Shape = Enum.PartType.Ball
		glint.Size = Vector3.one * 0.07 * scale
		glint.Color = Color3.new(1, 1, 1)
		glint.Material = Enum.Material.Neon
		glint.CFrame = eye.CFrame * CFrame.new(0.04 * scale, 0.04 * scale, -0.07 * scale)
	end

	local byId = options.cosmeticsById
	if type(options.cosmetics) == "table" and type(byId) == "table" then
		for _, cosmeticId in options.cosmetics do
			local item = byId[cosmeticId]
			if type(item) == "table" then
				for index, spec in item.parts or {} do
					cosmeticPart(model, spec, center, scale, index)
				end
				if type(item.trail) == "table" and options.skipTrail ~= true then
					addTrail(body, item.trail, scale)
				end
			end
		end
	end

	if options.welded == true then
		for _, child in model:GetChildren() do
			if child:IsA("BasePart") and child ~= body then
				child.Anchored = false
				child.Massless = true
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = body
				weld.Part1 = child
				weld.Parent = child
			end
		end
	end

	-- Pivô na base do corpo (chão). Com PrimaryPart, o pivô do Model é o do
	-- PrimaryPart: definir WorldPivot não basta, tem que ser PivotOffset.
	body.PivotOffset = center:Inverse()
	return model
end

-- Altura do corpo para um tamanho (útil para placas acima do slime).
function SlimeModel.height(scale: number): number
	return BODY.Y * scale
end

return SlimeModel
