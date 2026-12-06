--!strict

-- Mapa montado por código: chão, laboratório (hub) com porta, praça, trilhas,
-- portais e seis biomas de caça com tema próprio. Cada bioma tem slimes
-- selvagens andando (tabela de spawn + super raros) e alguns têm um chefe gigante.
-- Funciona num place vazio do `rojo build` ou num Baseplate do Studio.
-- Arte é de peças simples; troque por modelos depois.

local Players = game:GetService("Players")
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
local CosmeticRules = require(Shared:WaitForChild("CosmeticRules")) :: any
local WildDensity = require(Shared:WaitForChild("WildDensity")) :: any
local WildRare = require(Shared:WaitForChild("WildRare")) :: any
local RareHunt = require(Shared:WaitForChild("RareHunt")) :: any

local EventService = require(script.Parent.EventService)
local Luck = require(script.Parent.Luck)
local DataService = require(script.Parent.DataService)

export type Wild = {
	key: string,
	biomeId: string,
	encounterId: string,
	slimeId: string,
	superRare: boolean,
	difficulty: number,
	-- Rodada 7: onde nasceu (anda só em volta) e se é da área secreta.
	home: Vector3,
	secret: boolean,
	-- Rodada 9: canto escondido (WorldLayout.pois.hidden), parado no canto.
	hidden: boolean?,
	-- Rodada 12: quando nasceu (vagas fixas trocam o ocupante parado).
	spawnedAt: number?,
	model: Model,
	title: TextLabel?,
	baseTitle: string?,
	body: BasePart,
	prompt: ProximityPrompt,
	busy: boolean,
	index: number,
	-- Rodada 14: raro nascido para um jogador (reserva por RareHunt.reserveSeconds).
	reservedFor: number?,
	reservedName: string?,
	reservedUntil: number?,
	-- "sorteio" | "garantia" (só raros da rodada 14).
	rareSource: string?,
	-- Rodada 15: dono (fica mesmo depois da reserva) e o contador do anti-azar
	-- dele antes do nascimento (volta ao perfil se ele sair sem capturar).
	ownerId: number?,
	rareRarity: string?,
	counterBefore: number?,
	-- Rodada 17: segundos de caça ativa de antes do nascimento (RareHunt.restore).
	secondsBefore: number?,
	-- Rodada 15: quem já recebeu a vitória contra este raro (RareHunt.firstWin).
	beatenBy: { [number]: boolean }?,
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
	-- Rodada 7: chefe de bioma sazonal que já foi retirado (não volta mais).
	removed: boolean?,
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
-- Rodada 7: biomas de evento sazonal montados agora (id → estado). `closing` =
-- o evento acabou: some tudo que não está em luta e o resto some ao terminar.
local seasonalBiomes: { [string]: { biome: any, model: Model, boss: Boss?, closing: boolean } } = {}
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
	-- Rodada 7: chão maior (mapa 5x). Medidas em WorldLayout.ground.
	local ground = WorldLayout.ground
	block(
		folder,
		"Chao",
		Vector3.new(ground.size[1], 2, ground.size[2]),
		CFrame.new(ground.center[1], GROUND_TOP - 1, ground.center[3]),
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
	prompt(counter, "Abrir loja", "Pacotes Robux e pistola", "loja")
	sign(
		lab,
		"PlacaLoja",
		Vector3.new(shopAt.X, GROUND_TOP + 6, shopAt.Z),
		"💎 Loja (Robux e pistola)",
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
	) -- Rodada 12: cadeado com o nível no portal (client/ZoneLocks esconde para quem
	-- já tem o nível e mostra "Liberado").
	local zone = if type(biome.xpZone) == "number" then biome.xpZone else biome.order
	local level = (Config.PlayerLevel.zoneLevels or {})[zone] or 1
	if level > 1 then
		glow:SetAttribute("NivelZona", level)
		glow:SetAttribute("Bioma", biome.id)
		local board = Instance.new("BillboardGui")
		board.Name = "PlacaCadeado"
		board.Size = UDim2.fromOffset(420, 110)
		board.StudsOffset = Vector3.new(0, 1, 0)
		board.MaxDistance = 240
		board.Parent = glow
		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.fromScale(1, 1)
		text.Font = Enum.Font.GothamBlack
		text.TextScaled = true
		text.TextColor3 = Color3.fromRGB(255, 120, 110)
		text.TextStrokeTransparency = 0
		text.AutoLocalize = false
		text.Text = `🔒 Nível {level} necessário\n{biome.displayName}`
		text.Parent = board
	end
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
-- Rodada 9: biomas 2x maiores ganham decoração proporcional (até 2x, mobile).
local BASE_AREA = 184 * 176
local function areaScale(biomeId: string): number
	local bounds = WorldLayout.zones[biomeId]
	local area = bounds.half[1] * 2 * bounds.half[3] * 2
	return math.clamp(area / BASE_AREA, 1, 2)
end

local function edgePoints(biomeId: string, count: number, seed: number, inset: number): { Vector3 }
	count = math.floor(count * areaScale(biomeId))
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
		if clearEntry and clearBoss and WorldLayout.isOpen(biomeId, x, z, 1) then
			table.insert(list, point)
		end
	end
	return list
end

-- Pontos soltos no meio do bioma (poças, cristais), longe da entrada e do chefe.
local function innerPoints(biomeId: string, count: number, seed: number): { Vector3 }
	count = math.floor(count * areaScale(biomeId))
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
		if okEntry and okBoss and WorldLayout.isOpen(biomeId, p[1], p[3], 1.5) then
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
	for index, at in edgePoints(biome.id, 36, 7, -3) do
		tree(model, at, 0.8 + (index % 4) * 0.15, Color3.fromRGB(70, 150 + (index % 3) * 15, 70))
	end
	for _, at in innerPoints(biome.id, 40, 8) do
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
	-- Vulcão no marco do bioma (WorldLayout.pois.landmark).
	local mark = WorldLayout.pois[biome.id].landmark
	local cone = Vector3.new(mark[1], GROUND_TOP, mark[2])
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
	for index, at in innerPoints(biome.id, 24, 11) do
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
		if index % 3 == 0 then
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 120, 40)
			light.Range = 12
			light.Parent = pool
		end
	end
	for index, at in edgePoints(biome.id, 32, 12, -2) do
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
	for index, at in innerPoints(biome.id, 30, 21) do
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
	for index, at in edgePoints(biome.id, 60, 22, 2) do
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
	for index, at in edgePoints(biome.id, 16, 23, -3) do
		tree(model, at, 0.7 + (index % 3) * 0.1, Color3.fromRGB(80, 110, 70))
	end
end

THEMES.caverna = function(model: Model, biome: any)
	floor(model, biome.id, Color3.fromRGB(70, 70, 80), Enum.Material.Slate)
	-- Paredões de pedra em volta (com folga na entrada).
	for index, at in edgePoints(biome.id, 58, 31, -2) do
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
	for index, at in innerPoints(biome.id, 40, 32) do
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
		if index % 3 == 0 then
			local light = Instance.new("PointLight")
			light.Color = color
			light.Range = 10
			light.Brightness = 0.8
			light.Parent = crystal
		end
	end
end

THEMES.gelo = function(model: Model, biome: any)
	floor(model, biome.id, Color3.fromRGB(220, 236, 248), Enum.Material.Glacier)
	for index, at in edgePoints(biome.id, 32, 41, -3) do
		pine(model, at, 0.9 + (index % 3) * 0.15)
	end
	for index, at in innerPoints(biome.id, 36, 42) do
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
	local half = WorldLayout.zones[biome.id].half
	local emitterPart = decor(
		block(
			model,
			"Nevasca",
			Vector3.new(half[1] * 2, 1, half[3] * 2),
			CFrame.new(center + Vector3.new(0, 30, 0)),
			Color3.new(1, 1, 1),
			Enum.Material.SmoothPlastic
		)
	)
	emitterPart.Transparency = 1
	snow.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	snow.Rate = 90
	snow.Lifetime = NumberRange.new(5, 7)
	snow.Speed = NumberRange.new(4, 6)
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Size = NumberSequence.new(0.25)
	snow.Parent = emitterPart
end

-- Rodada 7: Vila Nevada (evento de Natal). Gelo + casinhas, postes de luz,
-- árvore de Natal grande e presentes. Poucas peças (mobile).
THEMES.natal = function(model: Model, biome: any)
	THEMES.gelo(model, biome)
	local bounds = WorldLayout.zones[biome.id]
	local center = vec(bounds.center)
	local roofColors = {
		Color3.fromRGB(200, 50, 60),
		Color3.fromRGB(50, 130, 80),
		Color3.fromRGB(70, 90, 170),
	}
	-- Casinhas nas laterais.
	local houses = {
		{ -52, -30 },
		{ -52, 10 },
		{ 52, -30 },
		{ 52, 10 },
		{ -30, -48 },
		{ 30, -48 },
	}
	for index, spot in houses do
		local at = center + Vector3.new(spot[1], 0, spot[2])
		local face = if spot[1] < 0 then 90 elseif spot[1] > 0 then -90 else 0
		local frame = CFrame.new(at.X, GROUND_TOP, at.Z) * CFrame.Angles(0, math.rad(face), 0)
		block(
			model,
			"Casa",
			Vector3.new(12, 8, 10),
			frame * CFrame.new(0, 4, 0),
			Color3.fromRGB(150, 105, 70),
			Enum.Material.WoodPlanks
		)
		local roof = Instance.new("WedgePart")
		roof.Name = "Telhado"
		roof.Anchored = true
		roof.Size = Vector3.new(12.6, 4, 5.4)
		roof.CFrame = frame * CFrame.new(0, 10, 2.7)
		roof.Color = roofColors[(index % #roofColors) + 1]
		roof.Material = Enum.Material.Snow
		roof.Parent = model
		local roof2 = roof:Clone()
		roof2.CFrame = frame * CFrame.new(0, 10, -2.7) * CFrame.Angles(0, math.rad(180), 0)
		roof2.Parent = model
		local window = decor(
			block(
				model,
				"Janela",
				Vector3.new(3, 2.4, 0.2),
				frame * CFrame.new(0, 4.5, -5.05),
				Color3.fromRGB(255, 210, 120),
				Enum.Material.Neon
			)
		)
		if index % 2 == 0 then
			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 200, 120)
			light.Range = 12
			light.Parent = window
		end
	end
	-- Postes de luz na rua principal.
	for index = -2, 2 do
		local at = center + Vector3.new(if index % 2 == 0 then -9 else 9, 0, index * 22 + 6)
		pillar(
			model,
			"Poste",
			0.6,
			9,
			Vector3.new(at.X, GROUND_TOP, at.Z),
			Color3.fromRGB(40, 40, 50),
			Enum.Material.Metal
		)
		local lamp = decor(
			ball(
				model,
				"Lampiao",
				Vector3.new(1.6, 1.6, 1.6),
				Vector3.new(at.X, GROUND_TOP + 9.6, at.Z),
				Color3.fromRGB(255, 230, 160),
				Enum.Material.Neon
			)
		)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 220, 150)
		light.Range = 16
		light.Parent = lamp
	end
	-- Árvore de Natal grande no centro da vila.
	local treeAt = center + Vector3.new(0, 0, 18)
	pine(model, Vector3.new(treeAt.X, GROUND_TOP, treeAt.Z), 2.4)
	local ornaments = {
		Color3.fromRGB(230, 50, 60),
		Color3.fromRGB(255, 210, 60),
		Color3.fromRGB(80, 160, 255),
	}
	for index = 1, 12 do
		local angle = index / 12 * math.pi * 2
		local height = 9 + (index % 4) * 3
		local radius = 6.2 - (index % 4) * 1.2
		decor(
			ball(
				model,
				"Enfeite",
				Vector3.new(1.2, 1.2, 1.2),
				Vector3.new(
					treeAt.X + math.cos(angle) * radius,
					GROUND_TOP + height,
					treeAt.Z + math.sin(angle) * radius
				),
				ornaments[(index % #ornaments) + 1],
				Enum.Material.Neon
			)
		)
	end
	local star = decor(
		ball(
			model,
			"Estrela",
			Vector3.new(2.4, 2.4, 2.4),
			Vector3.new(treeAt.X, GROUND_TOP + 23, treeAt.Z),
			Color3.fromRGB(255, 220, 80),
			Enum.Material.Neon
		)
	)
	local starLight = Instance.new("PointLight")
	starLight.Color = Color3.fromRGB(255, 220, 120)
	starLight.Range = 24
	starLight.Parent = star
	-- Presentes em volta da árvore.
	for index = 1, 6 do
		local angle = index / 6 * math.pi * 2 + 0.3
		local size = 1.6 + (index % 3) * 0.5
		block(
			model,
			"Presente",
			Vector3.new(size, size, size),
			CFrame.new(
				treeAt.X + math.cos(angle) * 8,
				GROUND_TOP + size / 2,
				treeAt.Z + math.sin(angle) * 8
			) * CFrame.Angles(0, angle, 0),
			ornaments[(index % #ornaments) + 1],
			Enum.Material.SmoothPlastic
		)
	end
end

THEMES.eletrico = function(model: Model, biome: any)
	floor(model, biome.id, Color3.fromRGB(120, 118, 100), Enum.Material.Concrete)
	local towers = edgePoints(biome.id, 16, 51, 2)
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
	for index, at in innerPoints(biome.id, 30, 52) do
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

-- Rodada 7: pontos de interesse ------------------------------------------------

local PATH_COLORS: { [string]: Color3 } = {
	floresta = Color3.fromRGB(176, 150, 104),
	vulcao = Color3.fromRGB(96, 70, 60),
	pantano = Color3.fromRGB(120, 104, 74),
	caverna = Color3.fromRGB(110, 108, 118),
	gelo = Color3.fromRGB(196, 214, 230),
	eletrico = Color3.fromRGB(150, 140, 110),
}

-- Caminhos internos (da entrada às clareiras, ao chefe e ao treinador).
local function buildPaths(model: Model, biome: any)
	local poi = WorldLayout.pois[biome.id]
	local width = WorldLayout.pathWidth
	local color = PATH_COLORS[biome.theme] or PATH_COLORS.floresta
	for _, path in poi.paths do
		for index = 1, #path - 1 do
			local a = Vector3.new(path[index][1], FLOOR_TOP + 0.05, path[index][2])
			local b = Vector3.new(path[index + 1][1], FLOOR_TOP + 0.05, path[index + 1][2])
			decor(
				block(
					model,
					"Caminho",
					Vector3.new(width, 0.1, (b - a).Magnitude),
					CFrame.lookAt((a + b) / 2, b),
					color,
					Enum.Material.Ground
				)
			)
			decor(
				pillar(
					model,
					"CaminhoCurva",
					width,
					0.1,
					Vector3.new(b.X, FLOOR_TOP, b.Z),
					color,
					Enum.Material.Ground
				)
			)
		end
	end
end

-- Clareira: piso redondo mais claro e um anel de pedras baixas.
local function buildClearings(model: Model, biome: any)
	local poi = WorldLayout.pois[biome.id]
	local color = THEME_COLORS[biome.theme] or Color3.new(1, 1, 1)
	for index, clearing in poi.clearings do
		local at = Vector3.new(clearing[1], FLOOR_TOP, clearing[2])
		local patch = decor(
			pillar(
				model,
				"Clareira",
				clearing[3] * 2,
				0.08,
				at,
				color:Lerp(Color3.new(1, 1, 1), 0.55),
				Enum.Material.Grass
			)
		)
		patch.Transparency = 0.35
		for stone = 1, 6 do
			local angle = stone / 6 * math.pi * 2 + index
			local spot = at + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (clearing[3] + 1.5)
			block(
				model,
				"PedraClareira",
				Vector3.new(1.6, 1, 1.4),
				CFrame.new(spot + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0, angle, 0.1),
				Color3.fromRGB(130, 126, 118),
				Enum.Material.Slate
			)
		end
	end
end

-- Área secreta: muro de pedra com uma fresta estreita virada para o centro do
-- bioma e um brilho fraco lá dentro (é onde os super raros aparecem mais).
local function buildSecret(model: Model, biome: any)
	local poi = WorldLayout.pois[biome.id]
	local secret = poi.secret
	local center = WorldLayout.zones[biome.id].center
	local at = Vector3.new(secret[1], FLOOR_TOP, secret[2])
	local half = secret[3]
	local height = 9
	local wallColor = Color3.fromRGB(92, 88, 84)
	-- Lado da fresta: o que aponta para o centro do bioma (eixo dominante).
	local dx, dz = center[1] - secret[1], center[3] - secret[2]
	local gapSide = if math.abs(dx) > math.abs(dz)
		then (if dx > 0 then "east" else "west")
		else (if dz > 0 then "north" else "south")
	local gap = 3.2
	local sides = {
		east = { Vector3.new(half, 0, 0), Vector3.new(1.4, height, half * 2 + 1.4) },
		west = { Vector3.new(-half, 0, 0), Vector3.new(1.4, height, half * 2 + 1.4) },
		north = { Vector3.new(0, 0, half), Vector3.new(half * 2 + 1.4, height, 1.4) },
		south = { Vector3.new(0, 0, -half), Vector3.new(half * 2 + 1.4, height, 1.4) },
	}
	for side, spec in sides do
		local offset, size = spec[1], spec[2]
		if side ~= gapSide then
			block(
				model,
				"MuroSecreto",
				size,
				CFrame.new(at + offset + Vector3.new(0, height / 2, 0)),
				wallColor,
				Enum.Material.Rock
			)
		else
			-- Duas metades com a fresta no meio.
			local alongX = size.X > size.Z
			local piece = ((if alongX then size.X else size.Z) - gap) / 2
			for _, direction in { -1, 1 } do
				local shift = direction * (gap / 2 + piece / 2)
				block(
					model,
					"MuroSecreto",
					if alongX
						then Vector3.new(piece, height, size.Z)
						else Vector3.new(size.X, height, piece),
					CFrame.new(
						at
							+ offset
							+ (if alongX then Vector3.new(shift, 0, 0) else Vector3.new(0, 0, shift))
							+ Vector3.new(0, height / 2, 0)
					),
					wallColor,
					Enum.Material.Rock
				)
			end
		end
	end
	local glow = decor(
		ball(
			model,
			"BrilhoSecreto",
			Vector3.new(1.2, 1.2, 1.2),
			at + Vector3.new(0, 6, 0),
			Color3.fromRGB(255, 230, 140),
			Enum.Material.Neon
		)
	)
	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparkle.Rate = 4
	sparkle.Lifetime = NumberRange.new(1, 2)
	sparkle.Speed = NumberRange.new(0.5, 1.5)
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.LightEmission = 1
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 230, 140))
	sparkle.Parent = glow
end

-- Decoração extra por tema (variedade), em lugares livres do bioma.
local EXTRAS: { [string]: { { kind: string, count: number } } } = {
	floresta = {
		{ kind = "arbusto", count = 26 },
		{ kind = "tronco", count = 8 },
		{ kind = "cogumelo", count = 12 },
	},
	vulcao = { { kind = "obsidiana", count = 20 }, { kind = "cinzas", count = 10 } },
	pantano = { { kind = "cogumelo", count = 14 }, { kind = "tronco", count = 10 } },
	caverna = { { kind = "estalagmite", count = 24 }, { kind = "minerio", count = 10 } },
	gelo = { { kind = "bloco_gelo", count = 18 }, { kind = "arbusto_neve", count = 12 } },
	eletrico = { { kind = "sucata", count = 14 }, { kind = "pilha", count = 8 } },
}

local function extra(model: Model, kind: string, at: Vector3, index: number)
	if kind == "arbusto" or kind == "arbusto_neve" then
		local snowy = kind == "arbusto_neve"
		ball(
			model,
			"Arbusto",
			Vector3.new(3.4, 2.2, 3) * (0.8 + (index % 3) * 0.2),
			at + Vector3.new(0, 0.9, 0),
			if snowy
				then Color3.fromRGB(235, 245, 255)
				else Color3.fromRGB(70, 140 + (index % 3) * 12, 60),
			if snowy then Enum.Material.Snow else Enum.Material.Grass
		)
	elseif kind == "tronco" then
		local log = block(
			model,
			"TroncoCaido",
			Vector3.new(6, 1.4, 1.4),
			CFrame.new(at + Vector3.new(0, 0.7, 0)) * CFrame.Angles(0, index, 0),
			Color3.fromRGB(100, 72, 50),
			Enum.Material.Wood
		)
		log.Shape = Enum.PartType.Cylinder
	elseif kind == "cogumelo" then
		pillar(
			model,
			"PeCogumelo",
			0.5,
			1.2,
			at,
			Color3.fromRGB(240, 230, 210),
			Enum.Material.SmoothPlastic
		)
		decor(
			ball(
				model,
				"ChapeuCogumelo",
				Vector3.new(1.8, 0.8, 1.8),
				at + Vector3.new(0, 1.3, 0),
				if index % 2 == 0
					then Color3.fromRGB(220, 60, 60)
					else Color3.fromRGB(190, 140, 220),
				Enum.Material.SmoothPlastic
			)
		)
	elseif kind == "obsidiana" or kind == "estalagmite" then
		local spike = Instance.new("WedgePart")
		spike.Name = if kind == "obsidiana" then "Obsidiana" else "Estalagmite"
		spike.Anchored = true
		local height = 3 + (index % 4)
		spike.Size = Vector3.new(1.6, height, 1.6)
		spike.CFrame = CFrame.new(at + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, index, 0)
		spike.Color = if kind == "obsidiana"
			then Color3.fromRGB(30, 24, 36)
			else Color3.fromRGB(96, 92, 100)
		spike.Material = if kind == "obsidiana" then Enum.Material.Glass else Enum.Material.Rock
		spike.Parent = model
	elseif kind == "cinzas" then
		decor(
			ball(
				model,
				"Cinzas",
				Vector3.new(5, 1, 4),
				at + Vector3.new(0, 0.3, 0),
				Color3.fromRGB(90, 86, 84),
				Enum.Material.Sand
			)
		)
	elseif kind == "minerio" then
		block(
			model,
			"Minerio",
			Vector3.new(2.4, 1.8, 2.2),
			CFrame.new(at + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0.2, index, 0),
			Color3.fromRGB(70, 66, 72),
			Enum.Material.Slate
		)
		decor(
			block(
				model,
				"Veio",
				Vector3.new(0.6, 0.6, 0.6),
				CFrame.new(at + Vector3.new(0.6, 1.6, 0.3)),
				Color3.fromRGB(240, 200, 90),
				Enum.Material.Neon
			)
		)
	elseif kind == "bloco_gelo" then
		local ice = block(
			model,
			"BlocoGelo",
			Vector3.new(3, 2.5, 3) * (0.8 + (index % 3) * 0.25),
			CFrame.new(at + Vector3.new(0, 1.2, 0)) * CFrame.Angles(0, index, 0),
			Color3.fromRGB(170, 220, 250),
			Enum.Material.Ice
		)
		ice.Transparency = 0.25
	elseif kind == "sucata" then
		block(
			model,
			"Sucata",
			Vector3.new(2.6, 1, 1.8),
			CFrame.new(at + Vector3.new(0, 0.5, 0)) * CFrame.Angles(0.3, index, 0.2),
			Color3.fromRGB(120, 124, 132),
			Enum.Material.CorrodedMetal
		)
	elseif kind == "pilha" then
		pillar(model, "Pilha", 1.6, 3, at, Color3.fromRGB(60, 60, 66), Enum.Material.Metal)
		decor(
			pillar(
				model,
				"PoloPilha",
				0.7,
				0.5,
				at + Vector3.new(0, 3, 0),
				Color3.fromRGB(255, 220, 60),
				Enum.Material.Neon
			)
		)
	end
end

local function buildExtras(model: Model, biome: any)
	for kindIndex, entry in EXTRAS[biome.theme] or {} do
		for index, at in innerPoints(biome.id, entry.count, 900 + kindIndex * 31 + biome.order) do
			extra(model, entry.kind, at, index)
		end
	end
end

-- Rodada 9: sub-regiões com identidade visual própria. Poucas peças por cena
-- (mobile): cada uma usa só blocos, cilindros e bolas simples, sem luzes.
local function ringPoint(center: Vector3, radius: number, angle: number): Vector3
	return center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
end

local SUBREGION: { [string]: (model: Model, at: Vector3, r: number, theme: string, seed: number) -> () } =
	{}

SUBREGION.bosque = function(model, at, r, theme, seed)
	local snowy = theme == "gelo"
	local leaf = if theme == "pantano"
		then Color3.fromRGB(60, 110, 70)
		else Color3.fromRGB(50, 120, 60)
	decor(
		pillar(
			model,
			"PisoBosque",
			r * 2,
			0.06,
			at,
			leaf:Lerp(Color3.new(0, 0, 0), 0.35),
			Enum.Material.Grass
		)
	).Transparency =
		0.3
	for index = 1, 14 do
		local angle = index / 14 * math.pi * 2 + seed
		local spot = ringPoint(at, r * (0.55 + (index % 3) * 0.18), angle)
		if snowy then
			pine(model, spot, 1.2 + (index % 3) * 0.2)
		else
			tree(model, spot, 1.3 + (index % 4) * 0.2, leaf)
		end
	end
	for index = 1, 3 do
		local spot = ringPoint(at, r * 0.3, index * 2.1 + seed)
		local log = block(
			model,
			"TroncoBosque",
			Vector3.new(7, 1.6, 1.6),
			CFrame.new(spot + Vector3.new(0, 0.8, 0)) * CFrame.Angles(0, index, 0),
			Color3.fromRGB(96, 70, 48),
			Enum.Material.Wood
		)
		log.Shape = Enum.PartType.Cylinder
	end
end

SUBREGION.rio = function(model, at, r, theme, seed)
	local water = if theme == "pantano"
		then Color3.fromRGB(70, 130, 110)
		else Color3.fromRGB(70, 150, 220)
	-- Riacho em 3 trechos que atravessam a sub-região, com uma ponte no meio.
	local angle = seed % math.pi
	local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local side = Vector3.new(-dir.Z, 0, dir.X)
	for index = -1, 1 do
		local center = at + dir * (index * r * 0.66) + side * (index % 2) * 3
		local strip = decor(
			block(
				model,
				"Riacho",
				Vector3.new(7, 0.2, r * 0.75),
				CFrame.lookAt(
					center + Vector3.new(0, 0.12, 0),
					center + Vector3.new(0, 0.12, 0) + dir
				),
				water,
				Enum.Material.Glass
			)
		)
		strip.Transparency = 0.25
		for stone = -1, 1, 2 do
			block(
				model,
				"PedraRio",
				Vector3.new(1.6, 0.9, 1.6),
				CFrame.new(center + side * stone * 4.6 + Vector3.new(0, 0.45, 0))
					* CFrame.Angles(0, index, 0),
				Color3.fromRGB(120, 118, 112),
				Enum.Material.Slate
			)
		end
	end
	block(
		model,
		"Ponte",
		Vector3.new(4, 0.5, 10),
		CFrame.lookAt(at + Vector3.new(0, 0.6, 0), at + Vector3.new(0, 0.6, 0) + side),
		Color3.fromRGB(130, 96, 60),
		Enum.Material.WoodPlanks
	)
end

SUBREGION.lago = function(model, at, r, theme, _seed)
	local frozen = theme == "gelo"
	local disc = decor(
		pillar(
			model,
			"Lago",
			r * 1.3,
			0.2,
			at,
			if frozen then Color3.fromRGB(180, 225, 250) else Color3.fromRGB(60, 120, 200),
			if frozen then Enum.Material.Ice else Enum.Material.Glass
		)
	)
	disc.Transparency = if frozen then 0.1 else 0.3
	for index = 1, 10 do
		local spot = ringPoint(at, r * 0.7, index / 10 * math.pi * 2)
		if frozen then
			block(
				model,
				"GeloBorda",
				Vector3.new(2, 1.2, 2),
				CFrame.new(spot + Vector3.new(0, 0.6, 0)) * CFrame.Angles(0, index, 0),
				Color3.fromRGB(220, 240, 255),
				Enum.Material.Ice
			)
		else
			pillar(model, "Junco", 0.3, 2.4, spot, Color3.fromRGB(90, 140, 70), Enum.Material.Grass)
		end
	end
end

SUBREGION.ruinas = function(model, at, r, theme, seed)
	local stone = if theme == "gelo"
		then Color3.fromRGB(200, 210, 220)
		elseif theme == "vulcao" then Color3.fromRGB(70, 60, 58)
		else Color3.fromRGB(150, 146, 136)
	decor(
		pillar(
			model,
			"PisoRuinas",
			r * 1.4,
			0.08,
			at,
			stone:Lerp(Color3.new(0, 0, 0), 0.2),
			Enum.Material.Slate
		)
	)
	for index = 1, 8 do
		local spot = ringPoint(at, r * 0.62, index / 8 * math.pi * 2 + seed)
		pillar(
			model,
			"ColunaQuebrada",
			2.2,
			3 + (index * 7 % 5) * 1.6,
			spot,
			stone,
			Enum.Material.Cobblestone
		)
	end
	-- Arco caído no meio.
	for _, x in { -3.5, 3.5 } do
		block(
			model,
			"ArcoRuinas",
			Vector3.new(1.6, 8, 1.6),
			CFrame.new(at + Vector3.new(x, 4, 0)),
			stone,
			Enum.Material.Cobblestone
		)
	end
	block(
		model,
		"ArcoTopo",
		Vector3.new(9, 1.4, 1.8),
		CFrame.new(at + Vector3.new(0, 8.4, 0)) * CFrame.Angles(0, 0, 0.12),
		stone,
		Enum.Material.Cobblestone
	)
end

SUBREGION.lava = function(model, at, r, _theme, seed)
	for index = 1, 4 do
		local spot = ringPoint(at, r * 0.45, index / 4 * math.pi * 2 + seed)
		local pool = decor(
			pillar(
				model,
				"PocaLava",
				7 + index,
				0.15,
				spot,
				Color3.fromRGB(255, 120, 40),
				Enum.Material.Neon
			)
		)
		pool.Transparency = 0.1
	end
	for index = 1, 8 do
		local spot = ringPoint(at, r * 0.85, index / 8 * math.pi * 2)
		local rock = Instance.new("WedgePart")
		rock.Name = "RochaLava"
		rock.Anchored = true
		rock.Size = Vector3.new(2.4, 3 + index % 3, 2.4)
		rock.CFrame = CFrame.new(spot + Vector3.new(0, rock.Size.Y / 2, 0))
			* CFrame.Angles(0, index, 0)
		rock.Color = Color3.fromRGB(40, 30, 30)
		rock.Material = Enum.Material.Basalt
		rock.Parent = model
	end
	local ember = Instance.new("ParticleEmitter")
	ember.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	ember.Rate = 6
	ember.Lifetime = NumberRange.new(1.5, 3)
	ember.Speed = NumberRange.new(2, 4)
	ember.EmissionDirection = Enum.NormalId.Top
	ember.Color = ColorSequence.new(Color3.fromRGB(255, 150, 60))
	ember.LightEmission = 1
	local emitter = decor(
		block(
			model,
			"Brasas",
			Vector3.new(r, 0.2, r),
			CFrame.new(at),
			Color3.new(),
			Enum.Material.SmoothPlastic
		)
	)
	emitter.Transparency = 1
	ember.Parent = emitter
end

SUBREGION.caverna = function(model, at, r, theme, seed)
	local rockColor = if theme == "gelo"
		then Color3.fromRGB(170, 200, 225)
		elseif theme == "vulcao" then Color3.fromRGB(56, 44, 42)
		elseif theme == "pantano" then Color3.fromRGB(70, 80, 66)
		else Color3.fromRGB(80, 76, 90)
	local material = if theme == "gelo" then Enum.Material.Ice else Enum.Material.Rock
	decor(
		pillar(
			model,
			"PisoCaverna",
			r * 2,
			0.06,
			at,
			rockColor:Lerp(Color3.new(0, 0, 0), 0.4),
			Enum.Material.Slate
		)
	)
	-- Paredão em anel com duas aberturas (entrada e saída) e um teto parcial.
	local blocks = 16
	for index = 1, blocks do
		local angle = index / blocks * math.pi * 2 + seed
		local opening = index % 8 == 0 or index % 8 == 1
		if not opening then
			local spot = ringPoint(at, r, angle)
			block(
				model,
				"ParedeCaverna",
				Vector3.new(r * 0.45, 10 + (index % 3) * 2, 4),
				CFrame.lookAt(spot + Vector3.new(0, 5, 0), at + Vector3.new(0, 5, 0)),
				rockColor,
				material
			)
		end
	end
	local overhang = block(
		model,
		"TetoCaverna",
		Vector3.new(r * 0.9, 2, r * 0.7),
		CFrame.new(at + Vector3.new(r * 0.45, 12, 0)) * CFrame.Angles(0, seed, 0.15),
		rockColor,
		material
	)
	overhang.CanCollide = false
end

SUBREGION.cristais = function(model, at, r, theme, seed)
	local colors = {
		Color3.fromRGB(150, 210, 255),
		Color3.fromRGB(200, 150, 255),
		Color3.fromRGB(120, 255, 210),
	}
	if theme == "gelo" then
		colors = { Color3.fromRGB(200, 240, 255) }
	end
	for index = 1, 12 do
		local spot = ringPoint(at, r * (0.25 + (index % 4) * 0.2), index * 2.4 + seed)
		local crystal = Instance.new("WedgePart")
		crystal.Name = "Cristal"
		crystal.Anchored = true
		local height = 4 + (index % 5) * 1.5
		crystal.Size = Vector3.new(1.6, height, 1.6)
		crystal.CFrame = CFrame.new(spot + Vector3.new(0, height / 2, 0))
			* CFrame.Angles(0.15, index, 0.1)
		crystal.Color = colors[(index - 1) % #colors + 1]
		crystal.Material = if index % 3 == 0 then Enum.Material.Neon else Enum.Material.Glass
		crystal.Transparency = 0.15
		crystal.Parent = model
	end
end

SUBREGION.fendas = function(model, at, r, _theme, seed)
	for index = 1, 3 do
		local angle = seed + index * 1.1
		local center = ringPoint(at, r * 0.3 * (index - 2), angle)
		decor(
			block(
				model,
				"Fenda",
				Vector3.new(3, 0.12, r * 0.9),
				CFrame.new(center + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, angle, 0),
				Color3.fromRGB(20, 18, 26),
				Enum.Material.Slate
			)
		)
	end
	for index = 1, 5 do
		local spot = ringPoint(at, r * 0.6, index / 5 * math.pi * 2)
		local rock = ball(
			model,
			"PedraFlutuante",
			Vector3.new(3, 2.4, 3),
			spot + Vector3.new(0, 6 + index, 0),
			Color3.fromRGB(110, 104, 96),
			Enum.Material.Rock
		)
		decor(rock)
	end
end

SUBREGION.clareira = function(model, at, r, theme, seed)
	local color = (THEME_COLORS[theme] or Color3.new(1, 1, 1)):Lerp(Color3.new(1, 1, 1), 0.5)
	decor(pillar(model, "PisoClareira", r * 2, 0.06, at, color, Enum.Material.Grass)).Transparency =
		0.4
	for index = 1, 16 do
		local spot = ringPoint(at, r * 0.8, index / 16 * math.pi * 2 + seed)
		decor(
			ball(
				model,
				"FlorClareira",
				Vector3.new(1, 0.6, 1),
				spot + Vector3.new(0, 0.3, 0),
				if index % 2 == 0
					then Color3.fromRGB(255, 230, 120)
					else Color3.fromRGB(255, 180, 210),
				Enum.Material.SmoothPlastic
			)
		)
	end
end

local function buildSubregions(model: Model, biome: any)
	local poi = WorldLayout.pois[biome.id]
	local color = THEME_COLORS[biome.theme] or Color3.new(1, 1, 1)
	for index, sub in poi.subregions or {} do
		local builder = SUBREGION[sub.kind]
		local at = Vector3.new(sub.x, FLOOR_TOP, sub.z)
		if builder ~= nil then
			builder(model, at, sub.r, biome.theme, index * 1.7 + biome.order)
		end
		sign(model, "PlacaSubRegiao", at + Vector3.new(0, 14, 0), sub.name, color, 160)
	end
	-- Cantos escondidos: nicho de pedras em U com um brilho fraco (super raros).
	local center = WorldLayout.zones[biome.id].center
	for _, spot in poi.hidden or {} do
		local at = Vector3.new(spot[1], FLOOR_TOP, spot[2])
		local toCenter = (Vector3.new(center[1], FLOOR_TOP, center[3]) - at).Unit
		local frame = CFrame.lookAt(at, at + toCenter)
		for _, offset in { Vector3.new(-3.5, 0, 0), Vector3.new(3.5, 0, 0), Vector3.new(0, 0, 3.5) } do
			local wall = frame * CFrame.new(offset)
			block(
				model,
				"NichoEscondido",
				if offset.Z ~= 0 then Vector3.new(8, 5, 1.2) else Vector3.new(1.2, 5, 8),
				wall * CFrame.new(0, 2.5, 0),
				Color3.fromRGB(96, 92, 88),
				Enum.Material.Rock
			)
		end
		local glow = decor(
			ball(
				model,
				"BrilhoEscondido",
				Vector3.new(0.8, 0.8, 0.8),
				at + Vector3.new(0, 4, 0),
				Color3.fromRGB(255, 230, 140),
				Enum.Material.Neon
			)
		)
		glow.Transparency = 0.3
	end
end

local function buildBiome(folder: Folder, biome: any)
	local model = Instance.new("Model")
	model.Name = `Bioma_{biome.id}`
	-- Rodada 7 (streaming): o bioma é grande; deixa o Roblox mandar por pedaços.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Nonatomic
	model.Parent = folder
	local builder = THEMES[biome.theme] or THEMES.floresta
	builder(model, biome)
	buildPortal(model, biome)
	if WorldLayout.pois[biome.id] ~= nil then
		buildPaths(model, biome)
		buildClearings(model, biome)
		buildSecret(model, biome)
		buildExtras(model, biome)
		buildSubregions(model, biome)
	end
end

-- Selvagens --------------------------------------------------------------------------

local spawnWild: (
	biome: any,
	index: number,
	secret: boolean,
	near: Vector3?,
	hiddenAt: { number }?,
	nearRadius: number?,
	luck: number?,
	forced: any?
) -> ()

-- Rodada 7: vagas de selvagens por bioma (índice → selvagem). As vagas da área
-- secreta usam índices a partir de SECRET_BASE; rodada 9: cantos escondidos a
-- partir de HIDDEN_BASE.
local SECRET_BASE = 1000
local HIDDEN_BASE = 1100
-- Rodada 14: raros (Lendário/Mítico) ficam em vagas extras a partir daqui: o
-- gerente de densidade não os conta nem some com eles por distância; eles têm
-- tempo de vida próprio (RareHunt.expired) e nunca somem em luta.
local RARE_BASE = 2000
local rareCounter = 0
local slots: { [string]: { [number]: Wild } } = {}
-- Rodada 12: selvagem pela chave (a pistola manda a chave do modelo clicado).
local wildsByKey: { [string]: Wild } = {}

local function rareEvent(): RemoteEvent
	return ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("RaroNoBioma") :: RemoteEvent
end

function WorldService.wildByKey(key: string): Wild?
	local wild = wildsByKey[key]
	if wild ~= nil and wild.model.Parent == nil then
		return nil
	end
	return wild
end
local emptyUntil: { [string]: { [number]: number } } = {}

local function wander(wild: Wild)
	local body = wild.body
	while body.Parent ~= nil and wild.model.Parent ~= nil do
		if not wild.busy then
			-- Rodada 7: anda só em volta de onde nasceu (o bioma ficou grande).
			local home = wild.home
			local target = if wild.hidden == true
				then { home.X + random:NextNumber(-2, 2), home.Y, home.Z + random:NextNumber(-2, 2) }
				elseif wild.secret then WorldLayout.secretPoint(wild.biomeId, function()
					return random:NextNumber()
				end) or { home.X, home.Y, home.Z }
				else WorldLayout.nearPoint(
					wild.biomeId,
					{ home.X, home.Y, home.Z },
					WorldLayout.wanderRadius,
					function()
						return random:NextNumber()
					end
				)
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

spawnWild = function(
	biome: any,
	index: number,
	secret: boolean,
	near: Vector3?,
	hiddenAt: { number }?,
	nearRadius: number?,
	luck: number?,
	forced: any?
)
	local folder = wildFolder
	local encounter = Config.encountersById[biome.encounterId]
	if folder == nil or encounter == nil then
		return
	end
	-- Evento global (meteoros, tempestade...) muda as chances de nascer.
	local mods = EventService.spawnMods()
	local slimeId, superRare = Spawning.roll(encounter, Config, function()
		return random:NextNumber()
	end, mods)
	-- Rodada 14: Lendário/Mítico só nascem pelo WorldService.onWildDefeated
	-- (sorteio no renascimento depois de derrota + anti-azar), já escolhidos.
	local _ = luck
	if forced ~= nil then
		slimeId = forced.slimeId
		superRare = true
	elseif superRare then
		-- Evento antigo de super raro (superRare.spawnChance) está desligado.
		superRare = false
	end
	local difficulty = Spawning.difficulty(encounter, superRare, Config)
	local definition = Config.slimesById[slimeId]
	local element = Config.elementsById[definition.elementId]
	local rarity = Config.raritiesById[definition.rarityId]
	local function rng(): number
		return random:NextNumber()
	end
	-- Rodada 7: nasce perto de um jogador (não colado nele), na área secreta ou solto.
	local point = if hiddenAt ~= nil
		then { hiddenAt[1], 0, hiddenAt[2] }
		elseif secret then WorldLayout.secretPoint(biome.id, rng) or WorldLayout.wildPoint(
			biome.id,
			6,
			rng
		)
		elseif near ~= nil then WorldLayout.nearPoint(
			biome.id,
			{ near.X, near.Y, near.Z },
			nearRadius or WorldLayout.nearSpawnRadius,
			rng,
			if nearRadius ~= nil then 0 else 18
		)
		else WorldLayout.wildPoint(biome.id, 6, rng)

	wildCounter += 1
	local model = SlimeModel.build({
		color = rgb(if element ~= nil then element.color else nil, Color3.new(1, 1, 1)),
		scale = WILD_SCALE,
		name = `Selvagem_{biome.id}_{index}`,
		welded = true,
		elementId = definition.elementId,
		secondaryElementId = definition.secondaryElementId,
		-- Rodada 7: espécie de Natal já nasce de gorro/cachecol/luzinhas.
		cosmetics = CosmeticRules.defaultsFor(Config, slimeId, nil),
		cosmeticsById = Config.cosmeticsById,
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
	-- Rodada 14: string.upper não troca letra acentuada ("LENDáRIO").
	local upperName = string.upper(rarity.displayName)
	for lower, upper in
		{
			["á"] = "Á",
			["é"] = "É",
			["í"] = "Í",
			["ó"] = "Ó",
			["ú"] = "Ú",
			["ã"] = "Ã",
			["õ"] = "Õ",
			["ç"] = "Ç",
			["â"] = "Â",
			["ê"] = "Ê",
			["ô"] = "Ô",
		}
	do
		upperName = (string.gsub(upperName, lower, upper))
	end
	title.Text = if superRare then `★ {upperName} SELVAGEM ★` else ""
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
		-- Rodada 12: brilho visível de longe (coluna de luz + estrela por cima de tudo).
		local glowColor = rgb(rarity.color, Color3.fromRGB(255, 215, 90))
		local light = Instance.new("PointLight")
		light.Color = glowColor
		light.Range = 18
		light.Brightness = 3
		light.Parent = body
		local beacon = Instance.new("BillboardGui")
		beacon.Name = "FarolRaro"
		beacon.Size = UDim2.fromOffset(60, 60)
		beacon.StudsOffset = Vector3.new(0, WorldLayout.wildSize * 2.2, 0)
		beacon.AlwaysOnTop = true
		beacon.MaxDistance = (Config.Hunting.wildRare or {}).beaconDistance or 450
		beacon.Parent = body
		local star = label(beacon, "★", glowColor, UDim2.fromScale(1, 1))
		star.TextStrokeTransparency = 0
		local column = Instance.new("Part")
		column.Name = "ColunaRaro"
		column.Anchored = false
		column.Massless = true
		column.CanCollide = false
		column.CanQuery = false
		column.CanTouch = false
		column.CastShadow = false
		column.Material = Enum.Material.Neon
		column.Color = glowColor
		column.Transparency = 0.65
		column.Shape = Enum.PartType.Cylinder
		column.Size = Vector3.new(60, 1.4, 1.4)
		column.CFrame = body.CFrame * CFrame.new(0, 30, 0) * CFrame.Angles(0, 0, math.rad(90))
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = body
		weld.Part1 = column
		weld.Parent = column
		column.Parent = model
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
		home = Vector3.new(point[1], FLOOR_TOP, point[3]),
		secret = secret,
		hidden = hiddenAt ~= nil,
		model = model,
		title = title,
		baseTitle = title.Text,
		body = body,
		prompt = proximity,
		busy = false,
		index = index,
		spawnedAt = os.clock(),
	}
	if forced ~= nil and forced.owner ~= nil then
		wild.reservedFor = forced.owner.UserId
		wild.reservedName = forced.owner.DisplayName
		wild.reservedUntil = os.clock() + RareHunt.reserveSeconds(Config)
		wild.rareSource = forced.source
		wild.ownerId = forced.owner.UserId
		model:SetAttribute("ReservadoPara", forced.owner.UserId)
	end
	model:SetAttribute("Chave", wild.key)
	wildsByKey[wild.key] = wild

	proximity.Triggered:Connect(function(player: Player)
		if wild.busy or model.Parent == nil then
			return
		end
		local handler = wildHandler
		if handler ~= nil then
			handler(player, wild)
		end
	end)

	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model.Parent = folder
	-- Rodada 14: Mítico avisa o servidor todo; Lendário só o dono e quem está
	-- perto (RareHunt.noticeScope). O brilho continua visível de longe.
	if superRare then
		local payload = {
			name = definition.displayName,
			rarityId = definition.rarityId,
			rarityName = rarity.displayName,
			biomeName = biome.displayName,
			position = body.Position,
			owner = wild.reservedName,
			ownerId = wild.reservedFor,
			reserveSeconds = RareHunt.reserveSeconds(Config),
			source = wild.rareSource,
		}
		local scope = RareHunt.noticeScope(Config, definition.rarityId)
		local radius = RareHunt.noticeRadius(Config)
		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = if character ~= nil
				then character:FindFirstChild("HumanoidRootPart")
				else nil
			local close = root ~= nil
				and root:IsA("BasePart")
				and (root.Position - body.Position).Magnitude <= radius
			if scope == "server" or close or player.UserId == wild.reservedFor then
				rareEvent():FireClient(player, payload)
			end
		end
	end
	if slots[biome.id] == nil then
		slots[biome.id] = {}
	end
	slots[biome.id][index] = wild
	task.spawn(wander, wild)
end

-- Selvagem entra em luta: para de andar, some o prompt, mostra a barra de HP.
function WorldService.engageWild(wild: Wild, playerName: string)
	wild.busy = true
	wild.prompt.Enabled = false
	wild.model:SetAttribute("Estado", "luta")
	wild.model:SetAttribute("Lutador", playerName)
	-- Rodada 9 (anti-disputa): todo mundo vê que este já está em luta.
	local title = wild.title
	if title ~= nil then
		title.Text = `⚔ Em luta com {playerName}`
	end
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
		body:SetAttribute("TransparenciaOriginal", body.Transparency)
		body.Transparency = math.max(body.Transparency, 0.25)
		body.CFrame = body.CFrame * CFrame.Angles(0, 0, math.rad(20))
	end
end

-- Rodada 14: raro atordoado acorda e volta a andar (não foge nem some).
local function wakeUp(wild: Wild)
	if wild.model:GetAttribute("Estado") ~= "atordoado" then
		return
	end
	local body = wild.body
	local original = body:GetAttribute("TransparenciaOriginal")
	body.Transparency = if type(original) == "number" then original else 0
	body.CFrame = body.CFrame * CFrame.Angles(0, 0, math.rad(-20))
	wild.model:SetAttribute("HP", 1)
	wild.model:SetAttribute("Estado", "luta")
end

-- Luta acabou sem captura (jogador perdeu ou fugiu): o selvagem volta a andar.
function WorldService.releaseWild(wild: Wild)
	if wild.model.Parent == nil then
		return
	end
	-- Rodada 7: o evento sazonal acabou no meio da luta: some agora.
	local seasonal = seasonalBiomes[wild.biomeId]
	if seasonal ~= nil and seasonal.closing then
		WorldService.removeWild(wild)
		return
	end
	if wild.model:GetAttribute("Estado") == "atordoado" then
		if wild.superRare then
			-- Rodada 14: raro não foge; acorda e volta a andar (o pity está salvo).
			wakeUp(wild)
		else
			-- Acordou e fugiu.
			WorldService.removeWild(wild)
			return
		end
	end
	if wild.superRare then
		-- Rodada 14: depois de uma luta o raro fica pelo menos `rareGraceSeconds`
		-- (o tempo de vida conta do nascimento; sem isto ele sumia logo após uma
		-- luta longa).
		local life = tonumber((Config.Hunting.wildRare or {}).lifetimeSeconds) or 0
		local grace = tonumber((Config.Hunting.wildRare or {}).graceAfterFightSeconds) or 0
		wild.spawnedAt = math.max(wild.spawnedAt or 0, os.clock() - life + grace)
	end
	wild.busy = false
	wild.prompt.Enabled = true
	wild.model:SetAttribute("Estado", "livre")
	wild.model:SetAttribute("Lutador", nil)
	if wild.title ~= nil then
		wild.title.Text = wild.baseTitle or ""
	end
	local billboard = wild.body:FindFirstChild("Placa")
	local back = if billboard ~= nil then billboard:FindFirstChild("BarraFundo") else nil
	if back ~= nil and back:IsA("Frame") then
		back.Visible = false
	end
	-- O laço `wander` original continua rodando e volta a andar sozinho.
end

local function freeSlot(wild: Wild, cooldown: number)
	if wildsByKey[wild.key] == wild then
		wildsByKey[wild.key] = nil
	end
	local list = slots[wild.biomeId]
	if list ~= nil and list[wild.index] == wild then
		list[wild.index] = nil
	end
	-- Rodada 15: vaga de raro (índice único, nunca reusado) não guarda espera;
	-- antes ganhava uma entrada nova por raro, para sempre.
	if wild.index >= RARE_BASE then
		return
	end
	if emptyUntil[wild.biomeId] == nil then
		emptyUntil[wild.biomeId] = {}
	end
	emptyUntil[wild.biomeId][wild.index] = os.clock() + cooldown
end

-- Capturado ou fugiu: some e o gerente faz nascer outro depois.
function WorldService.removeWild(wild: Wild)
	if wild.model.Parent ~= nil then
		wild.model:Destroy()
	end
	freeSlot(wild, Config.Hunting.wildRespawnSeconds)
end

-- Rodada 9: gerente de selvagens para terrenos enormes e até 30 jogadores (regras
-- puras em shared/WildDensity, testadas no tools/load_test_wilds):
--   * cada bioma quer idle + perPlayerWilds × jogadores, até o teto do bioma;
--   * a soma nunca passa de serverWildCap (desempenho);
--   * cada nascimento vai para o jogador com MENOS livres por perto;
--   * bioma vazio fica com os ociosos espalhados pelas sub-regiões;
--   * livre longe de todos (despawnDistance) some e renasce perto de alguém.
-- Posições simuladas (StudioDebug "SimularJogadores") contam como jogadores, para o
-- teste de carga no Studio.
local simulatedSpots: { Vector3 } = {}

function WorldService.setSimulatedSpots(list: { Vector3 })
	simulatedSpots = list
end

-- Rodada 12: sorte de quem está em cada posição (o raro que nasce perto usa a
-- sorte desse jogador; posição simulada usa só a Sorte do Servidor).
local spotLuck: { [Vector3]: number } = {}

local function allSpots(): { Vector3 }
	local list: { Vector3 } = {}
	table.clear(spotLuck)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
		if root ~= nil and root:IsA("BasePart") then
			table.insert(list, root.Position)
			spotLuck[root.Position] = Luck.multiplier(player)
		end
	end
	for _, spot in simulatedSpots do
		table.insert(list, spot)
	end
	return list
end

local function spotsIn(biomeId: string, spots: { Vector3 }): { Vector3 }
	local bounds = WorldLayout.zones[biomeId]
	local list: { Vector3 } = {}
	for _, p in spots do
		if WorldLayout.contains(bounds, { p.X, p.Y, p.Z }, 20) then
			table.insert(list, p)
		end
	end
	return list
end

local function flat(position: Vector3): any
	return { x = position.X, z = position.Z }
end

local function tickBiome(biome: any, spots: { Vector3 }, desired: number)
	local hunting = Config.Hunting
	local list = slots[biome.id] or {}
	slots[biome.id] = list
	local waits = emptyUntil[biome.id] or {}
	emptyUntil[biome.id] = waits
	local now = os.clock()
	local players = {}
	for _, spot in spots do
		table.insert(players, flat(spot))
	end
	local wilds = {}
	for index, wild in table.clone(list) do
		if wild.model.Parent == nil and not wild.busy then
			-- Modelo sumiu por fora (nunca deveria): libera a vaga.
			freeSlot(wild, 0)
		elseif index < SECRET_BASE then
			local at = flat(wild.body.Position)
			wilds[index] = { x = at.x, z = at.z, busy = wild.busy }
		end
	end
	local anchorList = WorldLayout.idleAnchors(biome.id)
	local anchors = {}
	for _, anchor in anchorList do
		table.insert(anchors, { x = anchor[1], z = anchor[3] })
	end
	local plan = WildDensity.planBiome({
		wilds = wilds,
		waits = waits,
		players = players,
		anchors = anchors,
		desired = desired,
		now = now,
	}, hunting)
	for _, index in plan.despawn do
		local wild = list[index]
		if wild ~= nil and not wild.busy then
			wild.model:Destroy()
			freeSlot(wild, 0)
		end
	end
	for _, order in plan.spawn do
		if order.player ~= nil then
			local spot = spots[order.player]
			spawnWild(biome, order.index, false, spot, nil, nil, spotLuck[spot])
		elseif order.anchor ~= nil then
			spawnWild(biome, order.index, false, vec(anchorList[order.anchor]), nil, 26)
		else
			spawnWild(biome, order.index, false, nil)
		end
	end
	-- Rodada 12: ocupante parado de vaga fixa (área secreta, canto escondido) troca
	-- depois de um tempo, para nenhum raro ficar "morando" num ponto fixo.
	local reroll = (hunting.hiddenSpot or {}).idleRerollSeconds
	if type(reroll) == "number" then
		for index, wild in table.clone(list) do
			if
				index >= SECRET_BASE
				and index < RARE_BASE
				and not wild.busy
				and wild.model.Parent ~= nil
				and now - (wild.spawnedAt or now) > reroll
			then
				wild.model:Destroy()
				freeSlot(wild, 0)
			end
		end
	end
	-- Rodada 14: raro livre que passou do tempo de vida some (nunca em luta).
	for index, wild in table.clone(list) do
		if
			index >= RARE_BASE
			and not wild.busy
			and wild.model.Parent ~= nil
			and RareHunt.expired(Config, wild.spawnedAt or now, now)
		then
			wild.model:Destroy()
			freeSlot(wild, 0)
		end
	end
	local poi = WorldLayout.pois[biome.id]
	local secretCount = if poi ~= nil then (hunting.secret.wildCount or 0) else 0
	for offset = 1, secretCount do
		local index = SECRET_BASE + offset
		if list[index] == nil and (waits[index] or 0) <= now then
			spawnWild(biome, index, true, nil)
		end
	end
	-- Rodada 9: cantos escondidos (1 vaga cada, super raro com chance alta).
	for offset, at in if poi ~= nil then poi.hidden or {} else {} do
		local index = HIDDEN_BASE + offset
		if list[index] == nil and (waits[index] or 0) <= now then
			spawnWild(biome, index, false, nil, at)
		end
	end
end

-- Uma rodada do gerente: conta jogadores por bioma, divide o teto do servidor e
-- ajusta cada bioma. Devolve o total de selvagens vivos (para o teste de carga).
local lastTickStats = { wilds = 0, desired = 0, seconds = 0 }

local function managerTick(biomes: { any })
	local started = os.clock()
	local spots = allSpots()
	local perBiome = {}
	local wants = {}
	for index, biome in biomes do
		local inside = spotsIn(biome.id, spots)
		perBiome[index] = inside
		wants[index] = {
			desired = WildDensity.desired(biome, #inside, Config.Hunting),
			players = #inside,
		}
	end
	local allocation = WildDensity.allocate(wants, Config.Hunting)
	local desiredTotal = 0
	for index, biome in biomes do
		desiredTotal += allocation[index]
		local ok, err = pcall(tickBiome, biome, perBiome[index], allocation[index])
		if not ok then
			warn(`[Slime Mutation Lab] selvagens de {biome.id}: {tostring(err)}`)
		end
	end
	local total = 0
	for _, list in slots do
		for _ in list do
			total += 1
		end
	end
	lastTickStats = { wilds = total, desired = desiredTotal, seconds = os.clock() - started }
end

function WorldService.wildStats(): any
	return lastTickStats
end

-- Chefes -------------------------------------------------------------------------------

local function formatCountdown(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", math.floor(total / 60), total % 60)
end

local function spawnBoss(boss: Boss)
	if boss.removed == true then
		return
	end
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

local function buildBossMarker(folder: Instance, biomeId: string, encounter: any): Boss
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

-- Rodada 7: tira de vez um chefe de bioma sazonal (modelo, placa e arena).
local function retireBoss(boss: Boss)
	boss.removed = true
	boss.alive = false
	if boss.model ~= nil then
		boss.model:Destroy()
	end
	boss.model = nil
	boss.body = nil
	boss.prompt = nil
	if boss.marker.Parent ~= nil then
		boss.marker:Destroy()
	end
	if bosses[boss.encounterId] == boss then
		bosses[boss.encounterId] = nil
	end
end

-- O jogador perdeu: o chefe recupera o HP e volta a aceitar desafios.
function WorldService.releaseBoss(boss: Boss)
	if boss.removed == true then
		return
	end
	local seasonal = seasonalBiomes[boss.biomeId]
	if seasonal ~= nil and seasonal.closing then
		retireBoss(boss)
		return
	end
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
	local seasonal = seasonalBiomes[boss.biomeId]
	if boss.removed == true or (seasonal ~= nil and seasonal.closing) then
		retireBoss(boss)
		return
	end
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
		while not boss.alive and boss.removed ~= true do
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

	managerTick(Config.Hunting.biomes)
	for _, biome in Config.Hunting.biomes do
		if biome.bossEncounterId ~= "" then
			local encounter = Config.encountersById[biome.bossEncounterId]
			local boss = buildBossMarker(folder, biome.id, encounter)
			bosses[encounter.id] = boss
			spawnBoss(boss)
		end
	end
end

-- Rodada 7: biomas de evento sazonal. O SeasonalService chama na virada da data.
-- Monta o bioma (tema, chefe) e o gerente passa a povoar como os outros.
function WorldService.addSeasonalBiome(biome: any): Model?
	local folder = worldFolder
	if folder == nil or WorldLayout.zones[biome.id] == nil then
		return nil
	end
	local existing = seasonalBiomes[biome.id]
	if existing ~= nil and not existing.closing then
		return existing.model
	end
	local model = Instance.new("Model")
	model.Name = `Bioma_{biome.id}`
	model.ModelStreamingMode = Enum.ModelStreamingMode.Nonatomic
	local builder = THEMES[biome.theme] or THEMES.gelo
	builder(model, biome)
	model.Parent = folder
	local entry = { biome = biome, model = model, boss = nil :: Boss?, closing = false }
	seasonalBiomes[biome.id] = entry
	if biome.bossEncounterId ~= "" and WorldLayout.bossSpots[biome.id] ~= nil then
		local encounter = Config.encountersById[biome.bossEncounterId]
		if encounter ~= nil then
			local boss = buildBossMarker(model, biome.id, encounter)
			bosses[encounter.id] = boss
			entry.boss = boss
			spawnBoss(boss)
		end
	end
	return model
end

-- Fim do evento: some o bioma, o chefe e os selvagens livres. Quem estiver em
-- luta termina a luta e o selvagem/chefe some depois (releaseWild/defeatBoss).
function WorldService.removeSeasonalBiome(biomeId: string)
	local entry = seasonalBiomes[biomeId]
	if entry == nil or entry.closing then
		return
	end
	entry.closing = true
	local boss = entry.boss
	if boss ~= nil and not boss.busy then
		retireBoss(boss)
	end
	for _, wild in table.clone(slots[biomeId] or {}) do
		if not wild.busy then
			WorldService.removeWild(wild)
		end
	end
	-- Espera as lutas acabarem para tirar o cenário (no máximo ~2 min).
	task.spawn(function()
		local waited = 0
		while waited < 120 do
			local busy = boss ~= nil and boss.busy and boss.removed ~= true
			for _, wild in slots[biomeId] or {} do
				if wild.busy then
					busy = true
				end
			end
			if not busy then
				break
			end
			waited += task.wait(2)
		end
		if boss ~= nil and boss.removed ~= true then
			retireBoss(boss)
		end
		for _, wild in table.clone(slots[biomeId] or {}) do
			WorldService.removeWild(wild)
		end
		if entry.model.Parent ~= nil then
			entry.model:Destroy()
		end
		if seasonalBiomes[biomeId] == entry then
			seasonalBiomes[biomeId] = nil
		end
	end)
end

function WorldService.isSeasonalBiomeActive(biomeId: string): boolean
	local entry = seasonalBiomes[biomeId]
	return entry ~= nil and not entry.closing
end

-- Rodada 14: Lendário/Mítico por jogador (shared/RareHunt) ---------------------------

local function aliveRares(biomeId: string): number
	local total = 0
	for index, wild in slots[biomeId] or {} do
		if index >= RARE_BASE and wild.model.Parent ~= nil then
			total += 1
		end
	end
	return total
end

local function biomeById(biomeId: string): any
	local found = (Config.biomesById or {})[biomeId]
	if found ~= nil then
		return found
	end
	for _, biome in Config.Hunting.biomes do
		if biome.id == biomeId then
			return biome
		end
	end
	local seasonal = seasonalBiomes[biomeId]
	return if seasonal ~= nil then seasonal.biome else nil
end

-- Faz nascer um raro perto do jogador, reservado para ele. `slimeId` nil =
-- sorteia na lista do bioma. Devolve true se nasceu.
local function spawnRareFor(
	player: Player,
	biome: any,
	rarityId: string,
	source: string,
	slimeId: string?
): Wild?
	if wildFolder == nil or not RareHunt.fits(Config, aliveRares(biome.id), source) then
		return nil
	end
	local chosen = slimeId
	if chosen == nil then
		local pool = WildRare.pool(Config, biome, rarityId)
		if #pool == 0 then
			return nil
		end
		chosen = pool[random:NextInteger(1, #pool)]
	end
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return nil
	end
	rareCounter += 1
	local index = RARE_BASE + rareCounter
	spawnWild(biome, index, false, root.Position, nil, nil, nil, {
		slimeId = chosen,
		owner = player,
		source = source,
	})
	local list = slots[biome.id]
	return if list ~= nil then list[index] else nil
end

-- O jogador derrotou um selvagem (BattleService.onWin). Anti-azar primeiro; se
-- não venceu, o renascimento do derrotado sorteia (WildRare, sem dividir pela
-- lotação). AFK (farm da estação) não conta nem sorteia. Devolve
-- (raridade, origem) do raro que nasceu, ou nil.
function WorldService.onWildDefeated(player: Player, wild: Wild?, data: any): (string?, string?)
	if wild == nil or RareHunt.isAfk(data) then
		return nil, nil
	end
	local biome = biomeById(wild.biomeId)
	if biome == nil then
		return nil, nil
	end
	local due = RareHunt.onDefeat(data, Config, os.time())
	local guaranteed = if due ~= nil then spawnRareFor(player, biome, due, "garantia") else nil
	if due ~= nil and guaranteed ~= nil then
		guaranteed.rareRarity = due
		guaranteed.counterBefore, guaranteed.secondsBefore = RareHunt.reset(data, due)
		return due, "garantia"
	end
	local mods = EventService.spawnMods()
	local slimeId, rarityId = WildRare.roll(Config, biome, function()
		return random:NextNumber()
	end, {
		luck = Luck.multiplier(player),
		hidden = wild.hidden == true,
		eventMult = if mods ~= nil then mods.superRareMult else 1,
	})
	if slimeId ~= nil and rarityId ~= nil then
		local rolled = spawnRareFor(player, biome, rarityId, "sorteio", slimeId)
		if rolled ~= nil then
			rolled.rareRarity = rarityId
			rolled.counterBefore, rolled.secondsBefore = RareHunt.reset(data, rarityId)
			return rarityId, "sorteio"
		end
	end
	return nil, nil
end

-- Pode este jogador lutar com o selvagem? nil = pode; senão o texto da recusa.
function WorldService.reservationDenial(player: Player, wild: Wild): string?
	if not wild.superRare then
		return nil
	end
	local left = RareHunt.reservedFor(wild, player.UserId, os.clock())
	if left == nil then
		return nil
	end
	return `Esse slime apareceu para {wild.reservedName or "outro jogador"}: fica reservado por mais {RareHunt.clock(
		left
	)}. Depois fica livre para todos.`
end

-- Rodada 15: o dono saiu sem capturar o raro que nasceu para ele. O contador
-- do anti-azar volta ao valor de antes (o garantido não se perde) e a reserva
-- acaba na hora (antes ficava travada até 75 s para os outros).
DataService.onBeforeRelease(function(player: Player, data: any)
	for _, list in slots do
		for index, wild in list do
			if index >= RARE_BASE and wild.ownerId == player.UserId then
				if wild.rareRarity ~= nil then
					RareHunt.restore(data, wild.rareRarity, wild.counterBefore, wild.secondsBefore)
				end
				wild.ownerId = nil
				wild.counterBefore = nil
				wild.secondsBefore = nil
				if wild.reservedFor == player.UserId then
					wild.reservedFor = nil
					wild.reservedUntil = nil
					wild.model:SetAttribute("ReservadoPara", nil)
				end
			end
		end
	end
end)

-- Placa do raro: "reservado p/ Fulano 0:45" enquanto durar a reserva.
local function updateReservations()
	local now = os.clock()
	for _, list in slots do
		for index, wild in list do
			if
				index >= RARE_BASE
				and wild.model.Parent ~= nil
				and wild.title ~= nil
				and not wild.busy
			then
				local untilAt = wild.reservedUntil or 0
				if wild.reservedFor ~= nil and now < untilAt then
					wild.title.Text =
						`{wild.baseTitle or ""} 🔒 {wild.reservedName or "?"} {RareHunt.clock(
							untilAt - now
						)}`
				else
					-- Reserva acabou (ou voltou de uma luta): livre para todos.
					if wild.reservedFor ~= nil then
						wild.reservedFor = nil
						wild.model:SetAttribute("ReservadoPara", nil)
					end
					wild.title.Text = `{wild.baseTitle or ""} · LIVRE`
				end
			end
		end
	end
end

-- Rodada 7: laço do gerente de selvagens (densidade perto dos jogadores).
function WorldService.startWildManager()
	task.spawn(function()
		while true do
			task.wait(1)
			pcall(updateReservations)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(Config.Hunting.wildTickSeconds or 3)
			local list = table.clone(Config.Hunting.biomes)
			for _, entry in seasonalBiomes do
				if not entry.closing then
					table.insert(list, entry.biome)
				end
			end
			local ok, err = pcall(managerTick, list)
			if not ok then
				warn(`[Slime Mutation Lab] gerente de selvagens: {tostring(err)}`)
			end
		end
	end)
end

function WorldService.folder(): Folder?
	return worldFolder
end

return WorldService
