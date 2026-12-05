--!strict

-- Monta um slime de peças: corpo elipsoide, rosto, peças do elemento e da
-- espécie (Config/SlimeLooks), estrelas, mutação e cosméticos (Config/Cosmetics).
-- Usado pelo servidor (selvagens e chefes) e pelo cliente (acompanhantes,
-- prateleira, retratos da bolsa, luta e prévia da loja). Só visual: nada aqui é regra.
--
-- O pivô do Model fica no chão, embaixo do centro do corpo, olhando para -Z.
-- Todas as peças são ancoradas; mova com Model:PivotTo. Sem `looks`/`elementId`
-- sai o slime liso antigo (corpo + dois olhos).

local CosmeticAnchors = require(script.Parent:WaitForChild("CosmeticAnchors")) :: any

local SlimeModel = {}

-- Corpo unitário (veja Config/Cosmetics): 1,2 × 1 × 1,2, centro na origem.
local BODY = Vector3.new(1.2, 1, 1.2)
local DEFAULT_EYE = Color3.fromRGB(25, 25, 30)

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
	-- Aparência (Config/SlimeLooks). Sem isso, slime liso.
	elementId: string?,
	-- Mutante (rodada 5): segundo elemento, só visual.
	secondaryElementId: string?,
	slimeId: string?,
	stars: number?,
	mutationId: string?,
	looks: any?,
	-- Chefe: rosto bravo, peças "grand" e luzes.
	boss: boolean?,
}

type Ctx = {
	model: Model,
	center: CFrame,
	scale: number,
	-- Largura/profundidade do corpo (fator sobre o corpo unitário).
	width: number,
	depth: number,
	tokens: { [string]: Color3 },
	particles: any,
	lights: boolean,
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

-- Config de estrelas padrão (para `height` e para quem não passa `looks`).
local fallbackLooks: any = nil
local function defaultLooks(): any
	if fallbackLooks == nil then
		fallbackLooks = {}
		local config = script.Parent and script.Parent:FindFirstChild("Config")
		local module = if config ~= nil then config:FindFirstChild("SlimeLooks") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, result = pcall(require :: any, module)
			if ok and type(result) == "table" then
				fallbackLooks = result
			end
		end
	end
	return fallbackLooks
end

-- Degraus de estrela que valem (em ordem crescente) para `stars`.
local function starTiers(looks: any, stars: number): { any }
	local list: { { min: number, tier: any } } = {}
	if type(looks) == "table" and type(looks.stars) == "table" and stars > 0 then
		for minimum, tier in looks.stars do
			if type(minimum) == "number" and stars >= minimum and type(tier) == "table" then
				table.insert(list, { min = minimum, tier = tier })
			end
		end
	end
	table.sort(list, function(a, b)
		return a.min < b.min
	end)
	local tiers: { any } = {}
	for _, entry in list do
		table.insert(tiers, entry.tier)
	end
	return tiers
end

local function starScale(looks: any, stars: number?): number
	local factor = 1
	for _, tier in starTiers(looks, stars or 0) do
		if type(tier.sizeBonus) == "number" then
			factor += tier.sizeBonus
		end
	end
	return factor
end

local function emitter(parent: Instance, preset: any, scale: number)
	if type(preset) ~= "table" then
		return
	end
	local effect = Instance.new("ParticleEmitter")
	effect.Name = "EfeitoSlime"
	effect.Texture = preset.texture or "rbxasset://textures/particles/sparkles_main.dds"
	effect.Color = ColorSequence.new(rgb(preset.color, Color3.new(1, 1, 1)))
	effect.Rate = preset.rate or 4
	local life = preset.lifetime or { 0.5, 1 }
	effect.Lifetime = NumberRange.new(life[1], life[2])
	local speed = preset.speed or { 0.3, 0.6 }
	effect.Speed = NumberRange.new(speed[1] * scale, speed[2] * scale)
	effect.Size = NumberSequence.new((preset.size or 0.12) * scale)
	effect.Transparency = NumberSequence.new(0.2, 1)
	effect.LightEmission = preset.lightEmission or 0.5
	effect.Parent = parent
end

-- Rodada 8: cosmético de efeito (partículas em volta do slime, várias cores).
local function cosmeticEffect(parent: BasePart, spec: any, scale: number)
	local effect = Instance.new("ParticleEmitter")
	effect.Name = "EfeitoCosmetico"
	effect.Texture = spec.texture or "rbxasset://textures/particles/sparkles_main.dds"
	local colors = if type(spec.colors) == "table" and #spec.colors > 0
		then spec.colors
		else { { 255, 255, 255 } }
	if #colors == 1 then
		effect.Color = ColorSequence.new(rgb(colors[1], Color3.new(1, 1, 1)))
	else
		local keypoints = {}
		for position, channels in colors do
			table.insert(
				keypoints,
				ColorSequenceKeypoint.new(
					(position - 1) / (#colors - 1),
					rgb(channels, Color3.new(1, 1, 1))
				)
			)
		end
		effect.Color = ColorSequence.new(keypoints)
	end
	effect.Rate = math.clamp(tonumber(spec.rate) or 5, 1, 12)
	local life = spec.lifetime or { 0.6, 1.2 }
	effect.Lifetime = NumberRange.new(life[1], life[2])
	local speed = spec.speed or { 0.3, 0.8 }
	effect.Speed = NumberRange.new(speed[1] * scale, speed[2] * scale)
	effect.SpreadAngle = Vector2.new(180, 180)
	effect.Size = NumberSequence.new((tonumber(spec.size) or 0.14) * scale)
	effect.Transparency = NumberSequence.new(0.15, 1)
	effect.LightEmission = tonumber(spec.lightEmission) or 0.6
	effect.Parent = parent
end

local function resolveColor(color: any, ctx: Ctx): Color3
	if type(color) == "string" then
		return ctx.tokens[color] or ctx.tokens.body
	end
	return rgb(color, Color3.new(1, 1, 1))
end

-- Uma peça (cosmético ou visual), já posicionada relativa ao centro do corpo.
-- `stretch` estica o offset pela largura/profundidade do corpo.
local function addPart(spec: any, ctx: Ctx, defaultName: string, stretch: boolean): BasePart
	local scale = ctx.scale
	local size = spec.size or { 0.2, 0.2, 0.2 }
	local offset = spec.offset or { 0, 0, 0 }
	local rot = spec.rot or { 0, 0, 0 }
	local sx = if stretch then ctx.width else 1
	local sz = if stretch then ctx.depth else 1
	local shape = spec.shape
	local placed = ctx.center
		* CFrame.new(offset[1] * sx * scale, offset[2] * scale, offset[3] * sz * scale)
		* CFrame.Angles(math.rad(rot[1]), math.rad(rot[2]), math.rad(rot[3]))
	local piece: BasePart
	if shape == "Wedge" then
		local wedge = Instance.new("WedgePart")
		wedge.Anchored = true
		wedge.CanCollide = false
		wedge.CanQuery = false
		wedge.CanTouch = false
		wedge.CastShadow = false
		wedge.Size = Vector3.new(size[1], size[2], size[3]) * scale
		wedge.CFrame = placed
		wedge.Parent = ctx.model
		piece = wedge
	else
		local block = basePart(ctx.model, defaultName)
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
		elseif shape == "Ellipsoid" or shape == "Band" then
			if shape == "Band" then
				-- Faixa: elipsoide achatado do tamanho do corte do corpo naquela altura.
				local ry = math.clamp(offset[2] / 0.5, -1, 1)
				local ring = math.sqrt(math.max(0, 1 - ry * ry))
				local margin = size[1] or 0.03
				block.Size = Vector3.new(
					BODY.X * ctx.width * ring + margin * 2,
					size[2] or 0.1,
					BODY.Z * ctx.depth * ring + margin * 2
				) * scale
				block.CFrame = ctx.center * CFrame.new(0, offset[2] * scale, 0)
			else
				block.Size = Vector3.new(size[1], size[2], size[3]) * scale
				block.CFrame = placed
			end
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = block
		else
			block.Size = Vector3.new(size[1], size[2], size[3]) * scale
			block.CFrame = placed
		end
		piece = block
	end
	piece.Name = if type(spec.name) == "string" then spec.name else defaultName
	piece.Color = resolveColor(spec.color, ctx)
	piece.Material = if spec.neon == true then Enum.Material.Neon else material(spec.material)
	piece.Transparency = if type(spec.transparency) == "number" then spec.transparency else 0
	if type(spec.reflectance) == "number" then
		piece.Reflectance = spec.reflectance
	end
	if type(spec.particles) == "string" and type(ctx.particles) == "table" then
		emitter(piece, ctx.particles[spec.particles], scale)
	end
	if ctx.lights and type(spec.light) == "table" then
		local light = Instance.new("PointLight")
		light.Color = piece.Color
		light.Brightness = spec.light[1] or 1
		light.Range = math.min(60, (spec.light[2] or 8) * scale)
		light.Parent = piece
	end
	return piece
end

local function addList(list: any, ctx: Ctx, defaultName: string)
	if type(list) ~= "table" then
		return
	end
	for _, spec in list do
		if type(spec) == "table" then
			addPart(spec, ctx, defaultName, true)
		end
	end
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

-- Olhos do slime liso: bolinha preta com brilho branco.
local function plainEyes(model: Model, center: CFrame, scale: number)
	for _, side in { -1, 1 } do
		local eye = basePart(model, "Olho")
		eye.Shape = Enum.PartType.Ball
		eye.Size = Vector3.one * 0.2 * scale
		eye.Color = DEFAULT_EYE
		eye.CFrame = center * CFrame.new(side * 0.2 * scale, 0.1 * scale, -0.52 * scale)
		local glint = basePart(model, "Brilho")
		glint.Shape = Enum.PartType.Ball
		glint.Size = Vector3.one * 0.07 * scale
		glint.Color = Color3.new(1, 1, 1)
		glint.Material = Enum.Material.Neon
		glint.CFrame = eye.CFrame * CFrame.new(0.04 * scale, 0.04 * scale, -0.07 * scale)
	end
end

-- Variantes de espécie (cabeça, cauda, olhos, boca, padrão) + se é "grand".
local function speciesFor(looks: any, options: Options): any
	local species = if type(looks.species) == "table" and options.slimeId ~= nil
		then looks.species[options.slimeId]
		else nil
	if options.boss == true and type(looks.bossSpecies) == "table" then
		-- Chefe usa o rosto de chefe; a espécie (se houver) ainda define o resto.
		local boss = table.clone(looks.bossSpecies)
		if type(species) == "table" then
			boss.head = species.head
			boss.tail = species.tail
			boss.pattern = species.pattern
		end
		return boss
	end
	if type(species) == "table" then
		return species
	end
	return looks.defaultSpecies or {}
end

function SlimeModel.build(options: Options): Model
	local looks = options.looks
	local kit = if type(looks) == "table"
			and type(looks.elements) == "table"
			and options.elementId ~= nil
		then looks.elements[options.elementId]
		else nil
	local stars = math.clamp(math.floor(options.stars or 0), 0, 5)
	local tierLooks = if type(looks) == "table" then looks else defaultLooks()
	local tiers = starTiers(tierLooks, stars)
	local scale = options.scale * starScale(tierLooks, stars)
	local mutation = if type(kit) == "table"
			and options.mutationId ~= nil
			and type(looks.mutations) == "table"
		then looks.mutations[options.mutationId]
		else nil

	local model = Instance.new("Model")
	model.Name = options.name or "Slime"

	local bodyLook = if type(kit) == "table" and type(kit.body) == "table" then kit.body else {}
	local mutationBody = if type(mutation) == "table" and type(mutation.body) == "table"
		then mutation.body
		else {}
	local width = tonumber(bodyLook.width) or 1
	local depth = tonumber(bodyLook.depth) or 1
	local bodyColor = if mutationBody.color ~= nil
		then rgb(mutationBody.color, options.color)
		else options.color

	local body = basePart(model, "Corpo")
	body.Size = Vector3.new(BODY.X * width, BODY.Y, BODY.Z * depth) * scale
	body.Color = bodyColor
	body.Material = material(mutationBody.material or bodyLook.material)
	body.Reflectance = tonumber(mutationBody.reflectance) or tonumber(bodyLook.reflectance) or 0.08
	body.Transparency = options.transparency
		or tonumber(mutationBody.transparency)
		or tonumber(bodyLook.transparency)
		or 0
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = body
	local center = CFrame.new(0, BODY.Y * scale / 2, 0)
	body.CFrame = center
	model.PrimaryPart = body

	local base = options.color
	local ctx: Ctx = {
		model = model,
		center = center,
		scale = scale,
		width = width,
		depth = depth,
		tokens = {
			body = bodyColor,
			dark = base:Lerp(Color3.new(0, 0, 0), 0.45),
			light = base:Lerp(Color3.new(1, 1, 1), 0.55),
			accent = rgb(
				if type(kit) == "table" then kit.accent else nil,
				base:Lerp(Color3.new(1, 1, 1), 0.55)
			),
			eye = rgb(if type(kit) == "table" then kit.eye else nil, DEFAULT_EYE),
			glint = rgb(if type(kit) == "table" then kit.glint else nil, Color3.new(1, 1, 1)),
		},
		particles = if type(looks) == "table" then looks.particles else nil,
		lights = options.boss == true,
	}

	if type(kit) == "table" then
		model:SetAttribute("Elemento", options.elementId)
		local species = speciesFor(looks, options)
		local variants = if type(looks.variants) == "table" then looks.variants else {}
		-- Ordem: rosto, espécie, elemento (as peças do elemento ficam por cima).
		for _, category in { "eyes", "mouth", "pattern", "head", "tail" } do
			local pool = variants[category]
			local key = species[category]
			if type(pool) == "table" and type(key) == "string" then
				addList(pool[key], ctx, "Detalhe")
			end
		end
		addList(kit.parts, ctx, "Detalhe")
		-- Mutante: algumas peças do kit do segundo elemento (rodada 5).
		local secondKit = if options.secondaryElementId ~= nil
				and type(looks.elements) == "table"
			then looks.elements[options.secondaryElementId]
			else nil
		if type(secondKit) == "table" and type(secondKit.parts) == "table" then
			local limit = tonumber(looks.hybridParts) or 3
			local some = {}
			for index, spec in secondKit.parts do
				if index > limit then
					break
				end
				table.insert(some, spec)
			end
			addList(some, ctx, "Hibrido")
			model:SetAttribute("Elemento2", options.secondaryElementId)
		end
		local grand = species.grand == true or options.boss == true
		for _, tier in tiers do
			if tier.grand == true then
				grand = true
			end
		end
		if grand then
			addList(kit.grand, ctx, "Detalhe")
		end
		if type(kit.particles) == "string" and type(ctx.particles) == "table" then
			emitter(body, ctx.particles[kit.particles], scale)
		end
		for _, tier in tiers do
			addList(tier.parts, ctx, "Estrela")
		end
		if type(mutation) == "table" then
			model:SetAttribute("Mutacao", options.mutationId)
			addList(mutation.parts, ctx, "Mutacao")
			if type(mutation.particles) == "string" and type(ctx.particles) == "table" then
				emitter(body, ctx.particles[mutation.particles], scale)
			end
			if type(mutation.attribute) == "string" then
				-- O cliente pode animar a cor (ex.: arco-íris girando).
				model:SetAttribute(mutation.attribute, true)
			end
		end
	else
		plainEyes(model, center, scale)
		for _, tier in tiers do
			addList(tier.parts, ctx, "Estrela")
		end
	end
	if stars > 0 then
		model:SetAttribute("Estrelas", stars)
	end

	local byId = options.cosmeticsById
	if type(options.cosmetics) == "table" and type(byId) == "table" then
		for _, cosmeticId in options.cosmetics do
			local item = byId[cosmeticId]
			if type(item) == "table" and item.kind ~= "traje" then
				-- Rodada 8: âncora por silhueta (sobe a cabeça e escala o item).
				local anchor = CosmeticAnchors.forKit(item.slot, kit)
				for index, spec in item.parts or {} do
					local offset, size = CosmeticAnchors.place(anchor, spec)
					local placed = table.clone(spec)
					local raw = spec.offset or { 0, 0, 0 }
					-- addPart já estica X/Z pela largura/profundidade do corpo.
					placed.offset = { raw[1], offset[2], raw[3] }
					placed.size = if spec.shape == "Band" then spec.size else size
					addPart(placed, ctx, `Cosmetico_{index}`, true)
				end
				-- Corpo: pinta o slime (uma mutação continua mandando na cor).
				if type(item.body) == "table" then
					if item.body.color ~= nil and mutationBody.color == nil then
						body.Color = rgb(item.body.color, body.Color)
					end
					if item.body.material ~= nil and mutationBody.material == nil then
						body.Material = material(item.body.material)
					end
					if type(item.body.reflectance) == "number" then
						body.Reflectance = item.body.reflectance
					end
				end
				if type(item.effect) == "table" then
					cosmeticEffect(body, item.effect, scale * anchor.scale)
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
-- Com `stars`, soma o bônus de tamanho das estrelas (Config/SlimeLooks).
function SlimeModel.height(scale: number, stars: number?): number
	if stars == nil or stars <= 0 then
		return BODY.Y * scale
	end
	return BODY.Y * scale * starScale(defaultLooks(), stars)
end

return SlimeModel
