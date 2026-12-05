--!strict

-- Mapa montado por código: chão, laboratório (hub) com porta, praça, trilhas,
-- portais e seis biomas de caça com tema próprio. Cada bioma tem slimes
-- selvagens andando (tabela de spawn + super raros) e alguns têm um chefe gigante.
-- Funciona num place vazio do `rojo build` ou num Baseplate do Studio.
-- Arte é de peças simples; troque por modelos depois.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local RNG = require(Shared:WaitForChild("RNG")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any
local Spawning = require(Shared:WaitForChild("Spawning")) :: any
local SlimeModel = require(Shared:WaitForChild("SlimeModel")) :: any
local ElementIcon = require(Shared:WaitForChild("ElementIcon")) :: any

local EventService = require(script.Parent.EventService)

export type Wild = {
	key: string,
	biomeId: string,
	encounterId: string,
	slimeId: string,
	superRare: boolean,
	difficulty: number,
	model: Model,
	body: BasePart,
	prompt: ProximityPrompt,
	busy: boolean,
	index: number,
}

export type Boss = {
	encounterId: string,
	biomeId: string,
	model: Model?,
	body: BasePart?,
	prompt: ProximityPrompt?,
	busy: boolean,
	alive: boolean,
	respawnAt: number,
	marker: BasePart,
	label: TextLabel,
	hpBar: Frame,
}

export type WildHandler = (player: Player, wild: Wild) -> ()
export type BossHandler = (player: Player, boss: Boss) -> ()

local WorldService = {}

local GROUND_TOP: number = WorldLayout.groundTop
local FLOOR_TOP = GROUND_TOP + 0.3
local WILD_SCALE = WorldLayout.wildSize / 1.2

local random = Random.new()
local worldFolder: Folder? = nil
local wildFolder: Folder? = nil
local wildHandler: WildHandler? = nil
local bossHandler: BossHandler? = nil
local bosses: { [string]: Boss } = {}
local wildCounter = 0

local function vec(list: { number }): Vector3
	return Vector3.new(list[1], list[2], list[3])
end

local function rgb(list: any, fallback: Color3): Color3
	if type(list) ~= "table" then
		return fallback
	end
	return Color3.fromRGB(list[1] or 255, list[2] or 255, list[3] or 255)
end

local function block(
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

local function decor(part: BasePart): BasePart
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

-- Cilindro em pé: diâmetro e altura, com a base em `baseY`.
local function pillar(
	parent: Instance,
	name: string,
	diameter: number,
	height: number,
	at: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local part = block(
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

local function ball(
	parent: Instance,
	name: string,
	size: Vector3,
	at: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local part = block(parent, name, size, CFrame.new(at), color, material)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function label(parent: Instance, text: string, color: Color3, size: UDim2?): TextLabel
	local textLabel = Instance.new("TextLabel")
	textLabel.BackgroundTransparency = 1
	textLabel.Size = size or UDim2.fromScale(1, 1)
	textLabel.Font = Enum.Font.GothamBold
	textLabel.TextScaled = true
	textLabel.TextColor3 = color
	textLabel.TextStrokeTransparency = 0.35
	textLabel.Text = text
	textLabel.Parent = parent
	return textLabel
end

local function sign(
	parent: Instance,
	name: string,
	at: Vector3,
	text: string,
	color: Color3,
	maxDistance: number?
)
	local post = decor(
		block(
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
	billboard.Size = UDim2.fromOffset(340, 64)
	billboard.MaxDistance = maxDistance or 220
	billboard.Parent = post
	label(billboard, text, color)
end

local function prompt(parent: BasePart, action: string, object: string, panel: string)
	local proximity = Instance.new("ProximityPrompt")
	proximity.ActionText = action
	proximity.ObjectText = object
	proximity.HoldDuration = 0
	proximity.MaxActivationDistance = 10
	proximity.RequiresLineOfSight = false
	-- O cliente abre o painel com esse nome. O servidor não faz nada aqui.
	proximity:SetAttribute("Painel", panel)
	proximity.Parent = parent
end

-- Chão grande e a praça --------------------------------------------------------

local function buildGround(folder: Folder)
	block(
		folder,
		"Chao",
		Vector3.new(900, 2, 900),
		CFrame.new(0, GROUND_TOP - 1, 150),
		Color3.fromRGB(86, 140, 74),
		Enum.Material.Grass
	)
	local plaza = WorldLayout.plaza
	local center = vec(plaza.center)
	pillar(
		folder,
		"Praca",
		plaza.radius * 2,
		0.3,
		Vector3.new(center.X, GROUND_TOP, center.Z),
		Color3.fromRGB(190, 184, 170),
		Enum.Material.Cobblestone
	)
	local lines: { string } = { "ZONAS DE CAÇA" }
	for _, biome in Config.Hunting.biomes do
		table.insert(lines, `{biome.displayName} · Zona {biome.order}`)
	end
	local board = block(
		folder,
		"QuadroZonas",
		Vector3.new(7, 9, 0.5),
		CFrame.new(center.X, GROUND_TOP + 4.5, center.Z),
		Color3.fromRGB(70, 60, 50),
		Enum.Material.WoodPlanks
	)
	local surface = Instance.new("SurfaceGui")
	surface.Face = Enum.NormalId.Back
	surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	surface.PixelsPerStud = 40
	surface.Parent = board
	local text = label(surface, table.concat(lines, "\n"), Color3.fromRGB(255, 240, 200))
	text.TextScaled = false
	text.TextSize = 34
	text.TextWrapped = true
end

-- Laboratório (hub) -------------------------------------------------------------

local function buildLab(folder: Folder)
	local lab = Instance.new("Model")
	lab.Name = "Laboratorio"
	lab.Parent = folder
	local layout = WorldLayout.lab
	local center = vec(layout.center)
	local size = vec(layout.size)
	local wallColor = Color3.fromRGB(96, 116, 138)

	block(
		lab,
		"Piso",
		Vector3.new(size.X, 0.4, size.Z),
		CFrame.new(center.X, GROUND_TOP + 0.2, center.Z),
		Color3.fromRGB(214, 222, 230),
		Enum.Material.SmoothPlastic
	)
	local wallY = GROUND_TOP + size.Y / 2
	block(
		lab,
		"ParedeFundo",
		Vector3.new(size.X, size.Y, 1),
		CFrame.new(center.X, wallY, center.Z - size.Z / 2),
		wallColor,
		Enum.Material.Concrete
	)
	for _, side in { -1, 1 } do
		block(
			lab,
			if side < 0 then "ParedeEsquerda" else "ParedeDireita",
			Vector3.new(1, size.Y, size.Z),
			CFrame.new(center.X + side * size.X / 2, wallY, center.Z),
			wallColor,
			Enum.Material.Concrete
		)
		local glass = block(
			lab,
			"Janela",
			Vector3.new(1.2, 3, size.Z - 8),
			CFrame.new(center.X + side * size.X / 2, GROUND_TOP + size.Y - 3, center.Z),
			Color3.fromRGB(170, 220, 240),
			Enum.Material.Glass
		)
		glass.Transparency = 0.5
	end

	-- Parede da frente com a porta no meio (o tutorial tranca a porta no cliente
	-- e o servidor puxa de volta quem sair antes de chocar).
	local doorWidth = layout.doorWidth
	local doorHeight = layout.doorHeight
	local frontZ = center.Z + size.Z / 2
	local segment = (size.X - doorWidth) / 2
	for _, side in { -1, 1 } do
		block(
			lab,
			"ParedeFrente",
			Vector3.new(segment, size.Y, 1),
			CFrame.new(center.X + side * (doorWidth / 2 + segment / 2), wallY, frontZ),
			wallColor,
			Enum.Material.Concrete
		)
	end
	block(
		lab,
		"Verga",
		Vector3.new(doorWidth, size.Y - doorHeight, 1),
		CFrame.new(center.X, GROUND_TOP + doorHeight + (size.Y - doorHeight) / 2, frontZ),
		wallColor,
		Enum.Material.Concrete
	)
	local door = decor(
		block(
			lab,
			"Porta",
			Vector3.new(doorWidth, doorHeight, 0.4),
			CFrame.new(center.X, GROUND_TOP + doorHeight / 2, frontZ),
			Color3.fromRGB(126, 224, 164),
			Enum.Material.ForceField
		)
	)
	door.Transparency = 1
	sign(
		lab,
		"Placa",
		Vector3.new(center.X, GROUND_TOP + size.Y + 3, center.Z - size.Z / 2),
		"LABORATÓRIO DE MUTAÇÃO",
		Color3.fromRGB(126, 224, 164)
	)

	-- Prateleira: o cliente põe os frascos em cima da AncoraPrateleira.
	local shelfAt = vec(layout.shelf)
	local wood = Color3.fromRGB(122, 84, 56)
	block(
		lab,
		"Prateleira",
		Vector3.new(layout.shelfLength, 0.4, 3),
		CFrame.new(shelfAt.X, shelfAt.Y - 0.2, shelfAt.Z),
		wood,
		Enum.Material.WoodPlanks
	)
	for _, side in { -1, 1 } do
		local legHeight = shelfAt.Y - GROUND_TOP
		block(
			lab,
			"PePrateleira",
			Vector3.new(0.6, legHeight, 2.6),
			CFrame.new(
				shelfAt.X + side * (layout.shelfLength / 2 - 0.5),
				GROUND_TOP + legHeight / 2,
				shelfAt.Z
			),
			wood,
			Enum.Material.WoodPlanks
		)
	end
	local anchor = decor(
		block(
			lab,
			"AncoraPrateleira",
			Vector3.new(1, 1, 1),
			CFrame.new(shelfAt.X, shelfAt.Y + 1.1, shelfAt.Z),
			wood,
			Enum.Material.SmoothPlastic
		)
	)
	anchor.Transparency = 1
	anchor:SetAttribute("Comprimento", layout.shelfLength)

	local terminalAt = vec(layout.terminal)
	local terminal = block(
		lab,
		"Terminal",
		Vector3.new(3, 3.4, 1.4),
		CFrame.new(terminalAt.X, GROUND_TOP + 1.7, terminalAt.Z),
		Color3.fromRGB(40, 46, 60),
		Enum.Material.Metal
	)
	prompt(terminal, "Abrir laboratório", "Terminal", "laboratorio")

	local incubatorAt = vec(layout.incubator)
	local base = block(
		lab,
		"Incubadora",
		Vector3.new(4, 1.2, 4),
		CFrame.new(incubatorAt.X, GROUND_TOP + 0.6, incubatorAt.Z),
		Color3.fromRGB(60, 66, 84),
		Enum.Material.Metal
	)
	local dome = block(
		lab,
		"Cupula",
		Vector3.new(3.6, 3.6, 3.6),
		CFrame.new(incubatorAt.X, GROUND_TOP + 2.6, incubatorAt.Z),
		Color3.fromRGB(190, 240, 220),
		Enum.Material.Glass
	)
	dome.Shape = Enum.PartType.Ball
	dome.Transparency = 0.45
	local egg = block(
		lab,
		"Ovo",
		Vector3.new(1.4, 1.8, 1.4),
		CFrame.new(incubatorAt.X, GROUND_TOP + 2.2, incubatorAt.Z),
		Color3.fromRGB(240, 226, 180),
		Enum.Material.SmoothPlastic
	)
	egg.Shape = Enum.PartType.Ball
	prompt(base, "Chocar ovos", "Incubadora", "ovos")
	sign(
		lab,
		"PlacaIncubadora",
		Vector3.new(incubatorAt.X, GROUND_TOP + 6, incubatorAt.Z),
		"Incubadora",
		Color3.fromRGB(240, 226, 180),
		60
	)

	local shopAt = vec(layout.shop)
	local counter = block(
		lab,
		"Loja",
		Vector3.new(6, 3, 2.4),
		CFrame.new(shopAt.X, GROUND_TOP + 1.5, shopAt.Z),
		Color3.fromRGB(70, 90, 130),
		Enum.Material.SmoothPlastic
	)
	prompt(counter, "Abrir loja", "Cargas e pistola", "loja")
	sign(
		lab,
		"PlacaLoja",
		Vector3.new(shopAt.X, GROUND_TOP + 6, shopAt.Z),
		"Loja de Cargas",
		Color3.fromRGB(186, 230, 255),
		60
	)

	local atelierAt = vec(layout.cosmeticShop)
	local atelier = block(
		lab,
		"Atelie",
		Vector3.new(6, 3, 2.4),
		CFrame.new(atelierAt.X, GROUND_TOP + 1.5, atelierAt.Z),
		Color3.fromRGB(150, 90, 160),
		Enum.Material.SmoothPlastic
	)
	prompt(atelier, "Abrir ateliê", "Cosméticos de slime", "cosmeticos")
	sign(
		lab,
		"PlacaAtelie",
		Vector3.new(atelierAt.X, GROUND_TOP + 6, atelierAt.Z),
		"Ateliê de Cosméticos",
		Color3.fromRGB(255, 180, 230),
		60
	)

	-- Máquina de fusão: base, dois tubos de vidro e um anel neon no meio.
	local fusionAt = vec(layout.fusionBench)
	local fusionBase = block(
		lab,
		"MaquinaFusao",
		Vector3.new(6, 2, 3),
		CFrame.new(fusionAt.X, GROUND_TOP + 1, fusionAt.Z),
		Color3.fromRGB(60, 70, 96),
		Enum.Material.Metal
	)
	for _, side in { -1, 1 } do
		local tube = block(
			lab,
			"TuboFusao",
			Vector3.new(1.6, 3, 1.6),
			CFrame.new(fusionAt.X + side * 1.8, GROUND_TOP + 3.5, fusionAt.Z),
			Color3.fromRGB(200, 236, 255),
			Enum.Material.Glass
		)
		tube.Transparency = 0.5
		decor(tube)
	end
	local ring = block(
		lab,
		"AnelFusao",
		Vector3.new(0.4, 2.2, 2.2),
		CFrame.new(fusionAt.X, GROUND_TOP + 3.6, fusionAt.Z) * CFrame.Angles(0, math.rad(90), 0),
		Color3.fromRGB(255, 210, 90),
		Enum.Material.Neon
	)
	ring.Shape = Enum.PartType.Cylinder
	decor(ring)
	prompt(fusionBase, "Fundir slimes", "Fusão de estrelas", "fusao")
	sign(
		lab,
		"PlacaFusao",
		Vector3.new(fusionAt.X, GROUND_TOP + 7, fusionAt.Z),
		"Fusão de Estrelas ★",
		Color3.fromRGB(255, 220, 120),
		60
	)

	local spawnAt = vec(layout.spawn)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "SpawnLaboratorio"
	spawn.Anchored = true
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Size = Vector3.new(6, 1, 6)
	spawn.CFrame = CFrame.new(spawnAt.X, GROUND_TOP + 0.5, spawnAt.Z)
	spawn.Color = Color3.fromRGB(126, 224, 164)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = lab
end

-- Trilhas e portais ---------------------------------------------------------------

local function buildTrails(folder: Folder)
	local model = Instance.new("Model")
	model.Name = "Trilhas"
	model.Parent = folder
	local width = WorldLayout.trailWidth
	local color = Color3.fromRGB(200, 176, 128)
	-- Do laboratório até a praça.
	local labFront = WorldLayout.lab.center[3] + WorldLayout.lab.size[3] / 2
	local plaza = WorldLayout.plaza
	block(
		model,
		"TrilhaLab",
		Vector3.new(width, 0.3, plaza.center[3] - labFront),
		CFrame.new(0, GROUND_TOP + 0.15, (labFront + plaza.center[3]) / 2),
		color,
		Enum.Material.Sand
	)
	for _, trail in WorldLayout.trails do
		local points = trail.points
		for index = 1, #points - 1 do
			local a = Vector3.new(points[index][1], GROUND_TOP + 0.15, points[index][2])
			local b = Vector3.new(points[index + 1][1], GROUND_TOP + 0.15, points[index + 1][2])
			local length = (b - a).Magnitude
			block(
				model,
				`Trilha_{trail.zoneId}`,
				Vector3.new(width, 0.3, length),
				CFrame.lookAt((a + b) / 2, b),
				color,
				Enum.Material.Sand
			)
			pillar(
				model,
				"Curva",
				width,
				0.3,
				Vector3.new(b.X, GROUND_TOP, b.Z),
				color,
				Enum.Material.Sand
			)
		end
	end
end

local THEME_COLORS: { [string]: Color3 } = {
	floresta = Color3.fromRGB(120, 200, 100),
	vulcao = Color3.fromRGB(255, 110, 50),
	pantano = Color3.fromRGB(90, 170, 140),
	caverna = Color3.fromRGB(150, 200, 255),
	gelo = Color3.fromRGB(190, 240, 255),
	eletrico = Color3.fromRGB(255, 225, 70),
}

local function buildPortal(parent: Instance, biome: any)
	local entry = WorldLayout.entryOf(biome.id)
	if entry == nil then
		return
	end
	local trail = nil
	for _, candidate in WorldLayout.trails do
		if candidate.zoneId == biome.id then
			trail = candidate
		end
	end
	local points = trail.points
	local last = points[#points]
	local previous = points[#points - 1]
	local at = Vector3.new(last[1], GROUND_TOP, last[2])
	local from = Vector3.new(previous[1], GROUND_TOP, previous[2])
	local facing = CFrame.lookAt(at, at + (at - from).Unit)
	local color = THEME_COLORS[biome.theme] or Color3.new(1, 1, 1)
	local stone = Color3.fromRGB(110, 106, 100)
	for _, side in { -1, 1 } do
		block(
			parent,
			"PilarPortal",
			Vector3.new(1.6, 11, 1.6),
			facing * CFrame.new(side * 5.5, 5.5, 0),
			stone,
			Enum.Material.Slate
		)
	end
	block(
		parent,
		"VigaPortal",
		Vector3.new(13, 1.4, 1.8),
		facing * CFrame.new(0, 11.4, 0),
		stone,
		Enum.Material.Slate
	)
	local glow = decor(
		block(
			parent,
			"BrilhoPortal",
			Vector3.new(9.4, 10, 0.3),
			facing * CFrame.new(0, 5.3, 0),
			color,
			Enum.Material.ForceField
		)
	)
	glow.Transparency = 0.55
	local names: { string } = {}
	for _, elementId in biome.elementIds do
		local element = Config.elementsById[elementId]
		table.insert(names, if element ~= nil then element.displayName else elementId)
	end
	sign(
		parent,
		"PlacaPortal",
		(facing * CFrame.new(0, 14.5, 0)).Position,
		`{biome.displayName} · {table.concat(names, "/")}`,
		color
	)
end

-- Temas dos biomas -------------------------------------------------------------------

local function tree(parent: Instance, at: Vector3, scale: number, leaf: Color3)
	local trunkHeight = 6 * scale
	pillar(
		parent,
		"Tronco",
		1.4 * scale,
		trunkHeight,
		at,
		Color3.fromRGB(110, 76, 50),
		Enum.Material.Wood
	)
	local leaves = block(
		parent,
		"Copa",
		Vector3.new(7, 7, 7) * scale,
		CFrame.new(at.X, at.Y + trunkHeight + 2 * scale, at.Z),
		leaf,
		Enum.Material.Grass
	)
	leaves.Shape = Enum.PartType.Ball
end

local function pine(parent: Instance, at: Vector3, scale: number)
	pillar(
		parent,
		"Tronco",
		1 * scale,
		3 * scale,
		at,
		Color3.fromRGB(100, 70, 50),
		Enum.Material.Wood
	)
	for tier = 0, 3 do
		pillar(
			parent,
			"Pinheiro",
			(6 - tier * 1.4) * scale,
			1.6 * scale,
			at + Vector3.new(0, (3 + tier * 1.5) * scale, 0),
			if tier == 3 then Color3.fromRGB(240, 248, 255) else Color3.fromRGB(60, 110, 80),
			if tier == 3 then Enum.Material.Snow else Enum.Material.Grass
		)
	end
end

-- Pontos ao longo da borda (dentro), longe da entrada e do chefe.
local function edgePoints(biomeId: string, count: number, seed: number, inset: number): { Vector3 }
	local bounds = WorldLayout.zones[biomeId]
	local center = vec(bounds.center)
	local half = vec(bounds.half)
	local entry = WorldLayout.entryOf(biomeId)
	local entryAt = if entry ~= nil then vec(entry) else center
	local boss = WorldLayout.bossSpots[biomeId]
	local bossAt = if boss ~= nil then vec(boss) else nil
	local rng = RNG.makeStream(seed)
	local list: { Vector3 } = {}
	local tries = 0
	while #list < count and tries < count * 20 do
		tries += 1
		local edge = rng()
		local along = rng() * 2 - 1
		local x: number
		local z: number
		if edge < 0.5 then
			x = center.X + (if edge < 0.25 then -1 else 1) * (half.X - inset)
			z = center.Z + along * (half.Z - inset)
		else
			x = center.X + along * (half.X - inset)
			z = center.Z + (if edge < 0.75 then -1 else 1) * (half.Z - inset)
		end
		local point = Vector3.new(x, FLOOR_TOP, z)
		local clearEntry = (Vector3.new(x, 0, z) - Vector3.new(entryAt.X, 0, entryAt.Z)).Magnitude
			> 14
		local clearBoss = bossAt == nil
			or (Vector3.new(x, 0, z) - Vector3.new(bossAt.X, 0, bossAt.Z)).Magnitude > 16
		if clearEntry and clearBoss then
			table.insert(list, point)
		end
	end
	return list
end

-- Pontos soltos no meio do bioma (poças, cristais), longe da entrada e do chefe.
local function innerPoints(biomeId: string, count: number, seed: number): { Vector3 }
	local bounds = WorldLayout.zones[biomeId]
	local rng = RNG.makeStream(seed)
	local entry = WorldLayout.entryOf(biomeId)
	local boss = WorldLayout.bossSpots[biomeId]
	local list: { Vector3 } = {}
	local tries = 0
	while #list < count and tries < count * 20 do
		tries += 1
		local p = WorldLayout.randomPoint(bounds, 8, rng)
		local okEntry = entry == nil or math.abs(p[1] - entry[1]) + math.abs(p[3] - entry[3]) > 16
		local okBoss = boss == nil or math.abs(p[1] - boss[1]) + math.abs(p[3] - boss[3]) > 18
		if okEntry and okBoss then
			table.insert(list, Vector3.new(p[1], FLOOR_TOP, p[3]))
		end
	end
	return list
end

local function floor(parent: Instance, biomeId: string, color: Color3, material: Enum.Material)
	local bounds = WorldLayout.zones[biomeId]
	local center = vec(bounds.center)
	local half = vec(bounds.half)
	block(
		parent,
		"Piso",
		Vector3.new(half.X * 2, 0.3, half.Z * 2),
		CFrame.new(center.X, GROUND_TOP + 0.15, center.Z),
		color,
		material
	)
end

local THEMES: { [string]: (model: Model, biome: any) -> () } = {}

THEMES.floresta = function(model: Model, biome: any)
	floor(model, biome.id, Color3.fromRGB(116, 182, 88), Enum.Material.Grass)
	for index, at in edgePoints(biome.id, 16, 7, -3) do
		tree(model, at, 0.8 + (index % 4) * 0.15, Color3.fromRGB(70, 150 + (index % 3) * 15, 70))
	end
	for _, at in innerPoints(biome.id, 10, 8) do
		decor(
			ball(
				model,
				"Flor",
				Vector3.new(1, 0.6, 1),
				at + Vector3.new(0, 0.3, 0),
				Color3.fromRGB(255, 200, 220),
				Enum.Material.SmoothPlastic
			)
		)
	end
end

THEMES.vulcao = function(model: Model, biome: any)
	floor(model, biome.id, Color3.fromRGB(62, 48, 44), Enum.Material.Basalt)
	local bounds = WorldLayout.zones[biome.id]
	local center = vec(bounds.center)
	-- Vulcão no fundo do bioma.
	local cone = Vector3.new(center.X - 18, GROUND_TOP, center.Z - 24)
	for tier = 0, 4 do
		pillar(
			model,
			"Vulcao",
			34 - tier * 6,
			5,
			cone + Vector3.new(0, tier * 5, 0),
			Color3.fromRGB(80 - tier * 6, 56, 48),
			Enum.Material.Basalt
		)
	end
	local crater = decor(
		pillar(
			model,
			"Cratera",
			9,
			0.6,
			cone + Vector3.new(0, 25, 0),
			Color3.fromRGB(255, 120, 30),
			Enum.Material.Neon
		)
	)
	local fire = Instance.new("Fire")
	fire.Size = 14
	fire.Heat = 20
	fire.Color = Color3.fromRGB(255, 120, 40)
	fire.SecondaryColor = Color3.fromRGB(255, 220, 80)
	fire.Parent = crater
	local smoke = Instance.new("Smoke")
	smoke.Size = 12
	smoke.RiseVelocity = 8
	smoke.Color = Color3.fromRGB(90, 80, 80)
	smoke.Opacity = 0.25
	smoke.Parent = crater
	for index, at in innerPoints(biome.id, 9, 11) do
		local pool = decor(
			pillar(
				model,
				"Lava",
				5 + (index % 3) * 2,
				0.15,
				at,
				Color3.fromRGB(255, 100, 30),
				Enum.Material.Neon
			)
		)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 120, 40)
		light.Range = 12
		light.Parent = pool
	end
	for index, at in edgePoints(biome.id, 14, 12, -2) do
		local size = 3 + (index % 4)
		block(
			model,
			"Rocha",
			Vector3.new(size, size * 0.8, size),
			CFrame.new(at + Vector3.new(0, size * 0.4, 0)) * CFrame.Angles(0, index, 0.3),
			Color3.fromRGB(50, 40, 38),
			Enum.Material.Basalt
		)
	end
end

THEMES.pantano = function(model: Model, biome: any)
	floor(model, biome.id, Color3.fromRGB(84, 92, 62), Enum.Material.Mud)
	for index, at in innerPoints(biome.id, 10, 21) do
		local water = decor(
			pillar(
				model,
				"Agua",
				8 + (index % 3) * 3,
				0.2,
				at,
				Color3.fromRGB(60, 130, 150),
				Enum.Material.Glass
			)
		)
		water.Transparency = 0.25
		decor(
			pillar(
				model,
				"VitoriaRegia",
				2,
				0.1,
				at + Vector3.new(1.5, 0.2, 1),
				Color3.fromRGB(80, 170, 80),
				Enum.Material.Grass
			)
		)
	end
	for index, at in edgePoints(biome.id, 30, 22, 2) do
		local height = 3 + (index % 3)
		decor(
			pillar(
				model,
				"Junco",
				0.3,
				height,
				at,
				Color3.fromRGB(110, 140, 70),
				Enum.Material.Grass
			)
		)
		decor(
			ball(
				model,
				"Taboa",
				Vector3.new(0.5, 1.2, 0.5),
				at + Vector3.new(0, height, 0),
				Color3.fromRGB(110, 70, 40),
				Enum.Material.Fabric
			)
		)
	end
	for index, at in edgePoints(biome.id, 7, 23, -3) do
		tree(model, at, 0.7 + (index % 3) * 0.1, Color3.fromRGB(80, 110, 70))
	end
end

THEMES.caverna = function(model: Model, biome: any)
	floor(model, biome.id, Color3.fromRGB(70, 70, 80), Enum.Material.Slate)
	-- Paredões de pedra em volta (com folga na entrada).
	for index, at in edgePoints(biome.id, 26, 31, -2) do
		local height = 10 + (index % 5) * 3
		block(
			model,
			"Paredao",
			Vector3.new(9, height, 9),
			CFrame.new(at + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, index * 0.7, 0),
			Color3.fromRGB(80, 76, 84),
			Enum.Material.Rock
		)
	end
	local colors = {
		Color3.fromRGB(120, 200, 255),
		Color3.fromRGB(190, 120, 255),
		Color3.fromRGB(120, 255, 210),
	}
	for index, at in innerPoints(biome.id, 14, 32) do
		local color = colors[(index % #colors) + 1]
		local height = 2 + (index % 3) * 1.5
		local crystal = Instance.new("WedgePart")
		crystal.Name = "Cristal"
		crystal.Anchored = true
		crystal.Size = Vector3.new(1.2, height, 1.2)
		crystal.CFrame = CFrame.new(at + Vector3.new(0, height / 2, 0))
			* CFrame.Angles(0, index, math.rad(10))
		crystal.Color = color
		crystal.Material = Enum.Material.Neon
		crystal.Transparency = 0.15
		crystal.Parent = model
		local light = Instance.new("PointLight")
		light.Color = color
		light.Range = 10
		light.Brightness = 0.8
		light.Parent = crystal
	end
end

THEMES.gelo = function(model: Model, biome: any)
	floor(model, biome.id, Color3.fromRGB(220, 236, 248), Enum.Material.Glacier)
	for index, at in edgePoints(biome.id, 14, 41, -3) do
		pine(model, at, 0.9 + (index % 3) * 0.15)
	end
	for index, at in innerPoints(biome.id, 10, 42) do
		if index % 2 == 0 then
			ball(
				model,
				"Neve",
				Vector3.new(6, 2.4, 5),
				at + Vector3.new(0, 0.6, 0),
				Color3.fromRGB(250, 252, 255),
				Enum.Material.Snow
			)
		else
			local spike = Instance.new("WedgePart")
			spike.Name = "Estalactite"
			spike.Anchored = true
			spike.Size = Vector3.new(1.5, 5, 1.5)
			spike.CFrame = CFrame.new(at + Vector3.new(0, 2.5, 0)) * CFrame.Angles(0, index, 0)
			spike.Color = Color3.fromRGB(170, 220, 255)
			spike.Material = Enum.Material.Ice
			spike.Transparency = 0.2
			spike.Parent = model
		end
	end
	local snow = Instance.new("ParticleEmitter")
	local center = vec(WorldLayout.zones[biome.id].center)
	local emitterPart = decor(
		block(
			model,
			"Nevasca",
			Vector3.new(80, 1, 80),
			CFrame.new(center + Vector3.new(0, 30, 0)),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic
		)
	)
	emitterPart.Transparency = 1
	snow.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	snow.Rate = 40
	snow.Lifetime = NumberRange.new(5, 7)
	snow.Speed = NumberRange.new(4, 6)
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Size = NumberSequence.new(0.25)
	snow.Parent = emitterPart
end

THEMES.eletrico = function(model: Model, biome: any)
	floor(model, biome.id, Color3.fromRGB(120, 118, 100), Enum.Material.Concrete)
	local towers = edgePoints(biome.id, 8, 51, 2)
	for index, at in towers do
		block(
			model,
			"Torre",
			Vector3.new(1.4, 16, 1.4),
			CFrame.new(at + Vector3.new(0, 8, 0)),
			Color3.fromRGB(90, 96, 110),
			Enum.Material.DiamondPlate
		)
		local top = decor(
			ball(
				model,
				"Bobina",
				Vector3.new(2.4, 2.4, 2.4),
				at + Vector3.new(0, 16.8, 0),
				Color3.fromRGB(255, 230, 80),
				Enum.Material.Neon
			)
		)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 230, 90)
		light.Range = 14
		light.Parent = top
		local sparks = Instance.new("ParticleEmitter")
		sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparks.Rate = 6
		sparks.Lifetime = NumberRange.new(0.2, 0.4)
		sparks.Speed = NumberRange.new(6, 10)
		sparks.SpreadAngle = Vector2.new(180, 180)
		sparks.Color = ColorSequence.new(Color3.fromRGB(255, 240, 140))
		sparks.Size = NumberSequence.new(0.3)
		sparks.Parent = top
		local nextTower = towers[(index % #towers) + 1]
		if nextTower ~= nil and nextTower ~= at then
			local a = at + Vector3.new(0, 15, 0)
			local b = nextTower + Vector3.new(0, 15, 0)
			decor(
				block(
					model,
					"Cabo",
					Vector3.new(0.15, 0.15, (b - a).Magnitude),
					CFrame.lookAt((a + b) / 2, b),
					Color3.fromRGB(30, 30, 34),
					Enum.Material.SmoothPlastic
				)
			)
		end
	end
	for index, at in innerPoints(biome.id, 8, 52) do
		block(
			model,
			"Pedra",
			Vector3.new(3, 2, 3),
			CFrame.new(at + Vector3.new(0, 1, 0)) * CFrame.Angles(0, index, 0),
			Color3.fromRGB(100, 96, 90),
			Enum.Material.Pebble
		)
	end
end

local function buildBiome(folder: Folder, biome: any)
	local model = Instance.new("Model")
	model.Name = `Bioma_{biome.id}`
	model.Parent = folder
	local builder = THEMES[biome.theme] or THEMES.floresta
	builder(model, biome)
	buildPortal(model, biome)
end

-- Selvagens --------------------------------------------------------------------------

local spawnWild: (biome: any, index: number) -> ()

local function wander(wild: Wild)
	local body = wild.body
	while body.Parent ~= nil and wild.model.Parent ~= nil do
		if not wild.busy then
			local target = WorldLayout.wildPoint(wild.biomeId, 6, function()
				return random:NextNumber()
			end)
			local goal = Vector3.new(target[1], body.Position.Y, target[3])
			local offset = goal - body.Position
			if offset.Magnitude > 0.5 then
				local duration = offset.Magnitude / Config.Hunting.wildSpeed
				local tween = TweenService:Create(
					body,
					TweenInfo.new(duration, Enum.EasingStyle.Sine),
					{ CFrame = CFrame.lookAt(goal, goal + offset.Unit) }
				)
				tween:Play()
				-- Espera em pedaços: a luta pode começar no meio do caminho.
				local waited = 0
				while waited < duration and not wild.busy and body.Parent ~= nil do
					waited += task.wait(0.2)
				end
				if wild.busy then
					tween:Cancel()
				end
			end
		end
		task.wait(1 + random:NextNumber() * 2)
	end
end

local function hpBillboard(parent: BasePart, offsetY: number, width: number): (TextLabel, Frame)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Placa"
	billboard.Size = UDim2.fromOffset(width, 56)
	billboard.StudsOffset = Vector3.new(0, offsetY, 0)
	billboard.MaxDistance = 140
	billboard.Parent = parent
	local title = label(billboard, "", Color3.new(1, 1, 1), UDim2.new(1, 0, 0, 36))
	local back = Instance.new("Frame")
	back.Name = "BarraFundo"
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
	back.BorderSizePixel = 0
	back.Position = UDim2.fromOffset(0, 40)
	back.Size = UDim2.new(1, 0, 0, 10)
	back.Visible = false
	back.Parent = billboard
	local fill = Instance.new("Frame")
	fill.Name = "Barra"
	fill.BackgroundColor3 = Color3.fromRGB(110, 230, 120)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = back
	return title, fill
end

spawnWild = function(biome: any, index: number)
	local folder = wildFolder
	local encounter = Config.encountersById[biome.encounterId]
	if folder == nil or encounter == nil then
		return
	end
	-- Evento global (meteoros, tempestade...) muda as chances de nascer.
	local slimeId, superRare = Spawning.roll(encounter, Config, function()
		return random:NextNumber()
	end, EventService.spawnMods())
	local difficulty = Spawning.difficulty(encounter, superRare, Config)
	local definition = Config.slimesById[slimeId]
	local element = Config.elementsById[definition.elementId]
	local rarity = Config.raritiesById[definition.rarityId]
	local point = WorldLayout.wildPoint(biome.id, 6, function()
		return random:NextNumber()
	end)

	wildCounter += 1
	local model = SlimeModel.build({
		color = rgb(if element ~= nil then element.color else nil, Color3.new(1, 1, 1)),
		scale = WILD_SCALE,
		name = `Selvagem_{biome.id}_{index}`,
		welded = true,
		elementId = definition.elementId,
		slimeId = slimeId,
		stars = 0,
		looks = Config.SlimeLooks,
	})
	local body = model.PrimaryPart :: BasePart
	body.CanQuery = true
	model:PivotTo(CFrame.new(point[1], FLOOR_TOP, point[3]))
	model:SetAttribute("SlimeId", slimeId)
	model:SetAttribute("Bioma", biome.id)
	model:SetAttribute("SuperRaro", superRare)
	model:SetAttribute("Estado", "livre")

	local title = hpBillboard(body, WorldLayout.wildSize * 0.9, 220)
	-- Rodada 7: ícone do elemento À ESQUERDA do nome (mutante: 2 ícones).
	title.Text = if superRare then "★ SUPER RARO ★" else ""
	title.TextColor3 = rgb(rarity.color, Color3.new(1, 1, 1))
	title.Size = UDim2.new(1, 0, 0, 14)
	local nameRow = Instance.new("Frame")
	nameRow.Name = "Nome"
	nameRow.BackgroundTransparency = 1
	nameRow.Position = UDim2.fromOffset(0, if superRare then 14 else 10)
	nameRow.Size = UDim2.new(1, 0, 0, 24)
	nameRow.Parent = title.Parent
	local nameLayout = Instance.new("UIListLayout")
	nameLayout.FillDirection = Enum.FillDirection.Horizontal
	nameLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	nameLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	nameLayout.Padding = UDim.new(0, 4)
	nameLayout.SortOrder = Enum.SortOrder.LayoutOrder
	nameLayout.Parent = nameRow
	ElementIcon.row(nameRow, definition.elementId, definition.secondaryElementId, 20, Config).LayoutOrder =
		1
	local nameText =
		label(nameRow, `{definition.displayName} · {rarity.displayName}`, title.TextColor3)
	nameText.TextScaled = false
	nameText.TextSize = 18
	nameText.AutomaticSize = Enum.AutomaticSize.X
	nameText.Size = UDim2.fromOffset(0, 24)
	nameText.LayoutOrder = 2
	if superRare then
		local highlight = Instance.new("Highlight")
		highlight.FillColor = Color3.fromRGB(255, 215, 90)
		highlight.OutlineColor = Color3.fromRGB(255, 250, 200)
		highlight.FillTransparency = 0.7
		highlight.Parent = model
		local sparkle = Instance.new("ParticleEmitter")
		sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		sparkle.Rate = 12
		sparkle.Lifetime = NumberRange.new(0.6, 1.2)
		sparkle.Speed = NumberRange.new(1, 2)
		sparkle.LightEmission = 1
		sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 225, 120))
		sparkle.Parent = body
	end

	local proximity = Instance.new("ProximityPrompt")
	proximity.ActionText = "Lutar"
	proximity.ObjectText = `{definition.displayName} selvagem`
	proximity.HoldDuration = 0
	proximity.MaxActivationDistance = Constants.WILD_PROMPT_DISTANCE
	proximity.RequiresLineOfSight = false
	proximity.Parent = body

	local wild: Wild = {
		key = `w{wildCounter}`,
		biomeId = biome.id,
		encounterId = encounter.id,
		slimeId = slimeId,
		superRare = superRare,
		difficulty = difficulty,
		model = model,
		body = body,
		prompt = proximity,
		busy = false,
		index = index,
	}
	model:SetAttribute("Chave", wild.key)

	proximity.Triggered:Connect(function(player: Player)
		if wild.busy or model.Parent == nil then
			return
		end
		local handler = wildHandler
		if handler ~= nil then
			handler(player, wild)
		end
	end)

	model.Parent = folder
	task.spawn(wander, wild)
end

-- Selvagem entra em luta: para de andar, some o prompt, mostra a barra de HP.
function WorldService.engageWild(wild: Wild, playerName: string)
	wild.busy = true
	wild.prompt.Enabled = false
	wild.model:SetAttribute("Estado", "luta")
	wild.model:SetAttribute("Lutador", playerName)
	WorldService.setWildHp(wild, 1, false)
end

function WorldService.setWildHp(wild: Wild, fraction: number, stunned: boolean)
	local billboard = wild.body:FindFirstChild("Placa")
	local back = if billboard ~= nil then billboard:FindFirstChild("BarraFundo") else nil
	local fill = if back ~= nil then back:FindFirstChild("Barra") else nil
	if back ~= nil and back:IsA("Frame") then
		back.Visible = true
	end
	if fill ~= nil and fill:IsA("Frame") then
		fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
		fill.BackgroundColor3 = if stunned
			then Color3.fromRGB(255, 200, 70)
			else Color3.fromRGB(110, 230, 120)
	end
	wild.model:SetAttribute("HP", fraction)
	if stunned and wild.model:GetAttribute("Estado") ~= "atordoado" then
		wild.model:SetAttribute("Estado", "atordoado")
		-- Atordoado: tomba de lado e fica meio transparente. Não muda o tamanho do
		-- corpo: as peças soldadas (chifres, cauda...) descolariam.
		local body = wild.body
		body.Transparency = math.max(body.Transparency, 0.25)
		body.CFrame = body.CFrame * CFrame.Angles(0, 0, math.rad(20))
	end
end

-- Luta acabou sem captura (jogador perdeu ou fugiu): o selvagem volta a andar.
function WorldService.releaseWild(wild: Wild)
	if wild.model.Parent == nil then
		return
	end
	if wild.model:GetAttribute("Estado") == "atordoado" then
		-- Acordou e fugiu.
		WorldService.removeWild(wild)
		return
	end
	wild.busy = false
	wild.prompt.Enabled = true
	wild.model:SetAttribute("Estado", "livre")
	wild.model:SetAttribute("Lutador", nil)
	local billboard = wild.body:FindFirstChild("Placa")
	local back = if billboard ~= nil then billboard:FindFirstChild("BarraFundo") else nil
	if back ~= nil and back:IsA("Frame") then
		back.Visible = false
	end
	-- O laço `wander` original continua rodando e volta a andar sozinho.
end

-- Capturado ou fugiu: some e nasce outro depois.
function WorldService.removeWild(wild: Wild)
	if wild.model.Parent ~= nil then
		wild.model:Destroy()
	end
	local biome = Config.biomesById[wild.biomeId]
	task.delay(Config.Hunting.wildRespawnSeconds, spawnWild, biome, wild.index)
end

-- Chefes -------------------------------------------------------------------------------

local function formatCountdown(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", math.floor(total / 60), total % 60)
end

local function spawnBoss(boss: Boss)
	local encounter = Config.encountersById[boss.encounterId]
	local spec = encounter.boss
	local spot = vec(WorldLayout.bossSpots[boss.biomeId])
	local model = SlimeModel.build({
		color = rgb(spec.color, Color3.new(1, 1, 1)),
		scale = spec.scale,
		cosmetics = spec.accessories,
		cosmeticsById = Config.cosmeticsById,
		name = `Chefe_{boss.encounterId}`,
		welded = true,
		elementId = encounter.elementId,
		boss = true,
		looks = Config.SlimeLooks,
	})
	local body = model.PrimaryPart :: BasePart
	body.CanQuery = true
	body.CanCollide = true
	model:PivotTo(CFrame.new(spot.X, FLOOR_TOP, spot.Z) * CFrame.Angles(0, math.rad(180), 0))
	model:SetAttribute("Chefe", boss.encounterId)
	local proximity = Instance.new("ProximityPrompt")
	proximity.ActionText = "Desafiar"
	proximity.ObjectText = `{encounter.displayName} (chefe)`
	proximity.HoldDuration = 0.4
	proximity.MaxActivationDistance = spec.scale * 3
	proximity.RequiresLineOfSight = false
	proximity.Parent = body
	proximity.Triggered:Connect(function(player: Player)
		if boss.busy or not boss.alive then
			return
		end
		local handler = bossHandler
		if handler ~= nil then
			handler(player, boss)
		end
	end)
	model.Parent = worldFolder
	boss.model = model
	boss.body = body
	boss.prompt = proximity
	boss.alive = true
	boss.busy = false
	boss.label.Text = `{encounter.displayName} · Chefe`
	boss.hpBar.Size = UDim2.fromScale(1, 1);
	(boss.hpBar.Parent :: Frame).Visible = true
	-- Respira devagar (sobe e desce o corpo).
	task.spawn(function()
		local up = true
		local base = body.CFrame
		while model.Parent ~= nil do
			local goal = if up then base * CFrame.new(0, 0.6, 0) else base
			TweenService:Create(body, TweenInfo.new(1.4, Enum.EasingStyle.Sine), { CFrame = goal })
				:Play()
			up = not up
			task.wait(1.4)
		end
	end)
end

local function buildBossMarker(folder: Folder, biomeId: string, encounter: any): Boss
	local spot = vec(WorldLayout.bossSpots[biomeId])
	local spec = encounter.boss
	local height = SlimeModel.height(spec.scale)
	local marker = decor(
		block(
			folder,
			`MarcaChefe_{encounter.id}`,
			Vector3.new(1, 1, 1),
			CFrame.new(spot.X, FLOOR_TOP + height + 3, spot.Z),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic
		)
	)
	marker.Transparency = 1
	pillar(
		folder,
		"Arena",
		spec.scale * 3.4,
		0.2,
		Vector3.new(spot.X, GROUND_TOP + 0.2, spot.Z),
		Color3.fromRGB(70, 60, 60),
		Enum.Material.Cobblestone
	)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "PlacaChefe"
	billboard.Size = UDim2.fromOffset(320, 64)
	billboard.MaxDistance = 220
	billboard.AlwaysOnTop = true
	billboard.Parent = marker
	local title = label(
		billboard,
		encounter.displayName,
		Color3.fromRGB(255, 200, 120),
		UDim2.new(1, 0, 0, 40)
	)
	local back = Instance.new("Frame")
	back.Name = "BarraFundo"
	back.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
	back.BorderSizePixel = 0
	back.Position = UDim2.fromOffset(20, 46)
	back.Size = UDim2.new(1, -40, 0, 12)
	back.Parent = billboard
	local fill = Instance.new("Frame")
	fill.Name = "Barra"
	fill.BackgroundColor3 = Color3.fromRGB(230, 70, 70)
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = back
	return {
		encounterId = encounter.id,
		biomeId = biomeId,
		model = nil,
		body = nil,
		prompt = nil,
		busy = false,
		alive = false,
		respawnAt = 0,
		marker = marker,
		label = title,
		hpBar = fill,
	}
end

function WorldService.engageBoss(boss: Boss, playerName: string)
	boss.busy = true
	if boss.prompt ~= nil then
		boss.prompt.Enabled = false
	end
	local encounter = Config.encountersById[boss.encounterId]
	boss.label.Text = `{encounter.displayName} · lutando com {playerName}`
end

function WorldService.setBossHp(boss: Boss, fraction: number)
	boss.hpBar.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
end

-- O jogador perdeu: o chefe recupera o HP e volta a aceitar desafios.
function WorldService.releaseBoss(boss: Boss)
	boss.busy = false
	if boss.prompt ~= nil then
		boss.prompt.Enabled = true
	end
	local encounter = Config.encountersById[boss.encounterId]
	boss.label.Text = `{encounter.displayName} · Chefe`
	boss.hpBar.Size = UDim2.fromScale(1, 1)
end

-- Derrotado: some e mostra a contagem até voltar.
function WorldService.defeatBoss(boss: Boss)
	local encounter = Config.encountersById[boss.encounterId]
	boss.alive = false
	boss.busy = false
	if boss.model ~= nil then
		boss.model:Destroy()
	end
	boss.model = nil
	boss.body = nil
	boss.prompt = nil
	boss.respawnAt = os.clock() + encounter.boss.respawnSeconds;
	(boss.hpBar.Parent :: Frame).Visible = false
	boss.marker:SetAttribute("VoltaEm", os.time() + encounter.boss.respawnSeconds)
	task.spawn(function()
		while not boss.alive do
			local left = boss.respawnAt - os.clock()
			if left <= 0 then
				spawnBoss(boss)
				boss.marker:SetAttribute("VoltaEm", nil)
				return
			end
			boss.label.Text = `{encounter.displayName} volta em {formatCountdown(left)}`
			task.wait(1)
		end
	end)
end

function WorldService.setWildHandler(handler: WildHandler)
	wildHandler = handler
end

function WorldService.setBossHandler(handler: BossHandler)
	bossHandler = handler
end

-- O servidor confere a posição do personagem antes de aceitar luta pelo remote.
function WorldService.isInZone(player: Player, zoneId: string): boolean
	local bounds = WorldLayout.zones[zoneId]
	local character = player.Character
	if bounds == nil or character == nil then
		return false
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end
	local position = root.Position
	return WorldLayout.contains(
		bounds,
		{ position.X, position.Y, position.Z },
		WorldLayout.zoneMargin
	)
end

function WorldService.start()
	local existing = Workspace:FindFirstChild("Mundo")
	if existing ~= nil then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Mundo"
	worldFolder = folder

	buildGround(folder)
	buildLab(folder)
	buildTrails(folder)
	for _, biome in Config.Hunting.biomes do
		buildBiome(folder, biome)
	end

	local wild = Instance.new("Folder")
	wild.Name = "Selvagens"
	wild.Parent = folder
	wildFolder = wild
	folder.Parent = Workspace

	for _, biome in Config.Hunting.biomes do
		for index = 1, biome.wildCount do
			spawnWild(biome, index)
		end
		if biome.bossEncounterId ~= "" then
			local encounter = Config.encountersById[biome.bossEncounterId]
			local boss = buildBossMarker(folder, biome.id, encounter)
			bosses[encounter.id] = boss
			spawnBoss(boss)
		end
	end
end

function WorldService.folder(): Folder?
	return worldFolder
end

return WorldService
