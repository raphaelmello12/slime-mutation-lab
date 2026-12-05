--!strict

-- Mapa da fatia jogável montado por código: chão, laboratório com prateleira,
-- incubadora, loja, trilha e a Clareira (zona 1) com slimes selvagens andando.
-- Funciona num place vazio do `rojo build` ou num Baseplate do Studio.
-- Arte é placeholder (peças simples); troque por modelos depois.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local RNG = require(Shared:WaitForChild("RNG")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

export type WildHandler = (player: Player, encounterId: string, slimeId: string, at: Vector3) -> ()

local WorldService = {}

local GROUND_TOP: number = WorldLayout.groundTop
local WILD_SIZE = 2.6

local random = Random.new()
local worldFolder: Folder? = nil
local wildFolder: Folder? = nil
local wildHandler: WildHandler? = nil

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

local function sign(parent: Instance, name: string, at: Vector3, text: string, color: Color3)
	local post = block(
		parent,
		name,
		Vector3.new(0.4, 0.4, 0.4),
		CFrame.new(at),
		color,
		Enum.Material.SmoothPlastic
	)
	post.Transparency = 1
	post.CanCollide = false
	post.CanQuery = false
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(320, 60)
	billboard.MaxDistance = 180
	billboard.Parent = post
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.4
	label.Text = text
	label.Parent = billboard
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

local function buildGround(folder: Folder)
	block(
		folder,
		"Chao",
		Vector3.new(420, 2, 420),
		CFrame.new(0, GROUND_TOP - 1, 60),
		Color3.fromRGB(86, 140, 74),
		Enum.Material.Grass
	)
end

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
		-- Faixa de vidro no alto das paredes laterais, só visual.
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
	local anchor = block(
		lab,
		"AncoraPrateleira",
		Vector3.new(1, 1, 1),
		CFrame.new(shelfAt.X, shelfAt.Y + 1.1, shelfAt.Z),
		wood,
		Enum.Material.SmoothPlastic
	)
	anchor.Transparency = 1
	anchor.CanCollide = false
	anchor.CanQuery = false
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
		Color3.fromRGB(240, 226, 180)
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
		Color3.fromRGB(186, 230, 255)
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

local function buildTree(parent: Instance, at: Vector3, scale: number)
	local trunkHeight = 6 * scale
	local trunk = block(
		parent,
		"Tronco",
		Vector3.new(trunkHeight, 1.4 * scale, 1.4 * scale),
		CFrame.new(at.X, GROUND_TOP + trunkHeight / 2, at.Z) * CFrame.Angles(0, 0, math.rad(90)),
		Color3.fromRGB(110, 76, 50),
		Enum.Material.Wood
	)
	trunk.Shape = Enum.PartType.Cylinder
	local leaves = block(
		parent,
		"Copa",
		Vector3.new(7, 7, 7) * scale,
		CFrame.new(at.X, GROUND_TOP + trunkHeight + 2 * scale, at.Z),
		Color3.fromRGB(70, 150, 70),
		Enum.Material.Grass
	)
	leaves.Shape = Enum.PartType.Ball
end

local function buildClareira(folder: Folder)
	local model = Instance.new("Model")
	model.Name = "Clareira"
	model.Parent = folder
	local bounds = WorldLayout.zones.clareira
	local center = vec(bounds.center)
	local half = vec(bounds.half)
	local labLayout = WorldLayout.lab

	-- Trilha do laboratório até a clareira.
	local pathStart = labLayout.center[3] + labLayout.size[3] / 2
	local pathEnd = center.Z - half.Z
	block(
		model,
		"Trilha",
		Vector3.new(8, 0.3, pathEnd - pathStart),
		CFrame.new(center.X, GROUND_TOP + 0.15, (pathStart + pathEnd) / 2),
		Color3.fromRGB(200, 176, 128),
		Enum.Material.Sand
	)

	block(
		model,
		"Gramado",
		Vector3.new(half.X * 2, 0.3, half.Z * 2),
		CFrame.new(center.X, GROUND_TOP + 0.15, center.Z),
		Color3.fromRGB(116, 182, 88),
		Enum.Material.Grass
	)
	sign(
		model,
		"PlacaClareira",
		Vector3.new(center.X, GROUND_TOP + 7, center.Z - half.Z),
		"Clareira · Zona 1",
		Color3.fromRGB(190, 240, 160)
	)

	-- Árvores na borda, sempre no mesmo lugar (seed fixa).
	local treeRng = RNG.makeStream(7)
	for _ = 1, 14 do
		local edge = treeRng()
		local along = treeRng() * 2 - 1
		local x: number
		local z: number
		if edge < 0.5 then
			x = center.X + (if edge < 0.25 then -1 else 1) * (half.X + 4)
			z = center.Z + along * half.Z
		else
			x = center.X + along * half.X
			z = center.Z + (if edge < 0.75 then -1 else 1) * (half.Z + 4)
		end
		if math.abs(x - center.X) > 7 then
			buildTree(model, Vector3.new(x, 0, z), 0.8 + treeRng() * 0.6)
		end
	end

	-- Portal da próxima zona: só decoração até existir desbloqueio por progresso.
	local gateAt = vec(WorldLayout.nextZoneGate)
	local stone = Color3.fromRGB(120, 116, 110)
	for _, side in { -1, 1 } do
		block(
			model,
			"PilarPortal",
			Vector3.new(2, 12, 2),
			CFrame.new(gateAt.X + side * 6, GROUND_TOP + 6, gateAt.Z),
			stone,
			Enum.Material.Slate
		)
	end
	local barrier = block(
		model,
		"PortalBloqueado",
		Vector3.new(10, 11, 0.6),
		CFrame.new(gateAt.X, GROUND_TOP + 5.5, gateAt.Z),
		Color3.fromRGB(120, 90, 200),
		Enum.Material.ForceField
	)
	barrier.Transparency = 0.3
	sign(
		model,
		"PlacaPortal",
		Vector3.new(gateAt.X, GROUND_TOP + 15, gateAt.Z),
		"Caverna · em breve",
		Color3.fromRGB(200, 180, 255)
	)
end

local function wildEncounter(): any?
	for _, encounter in Config.Encounters do
		if encounter.kind == "wild" and encounter.zoneId == "clareira" then
			return encounter
		end
	end
	return nil
end

local function rollWildSlime(encounter: any): string
	local pool = {}
	for _, entry in encounter.slimePool do
		table.insert(pool, { id = entry.slimeId, weight = entry.weight, luckExponent = 0 })
	end
	return RNG.roll(pool, 1, function()
		return random:NextNumber()
	end)
end

local spawnWild: (index: number) -> ()

local function wander(blob: BasePart, bounds: any)
	while blob.Parent ~= nil do
		if blob:GetAttribute("Ocupado") ~= true then
			local target = WorldLayout.randomPoint(bounds, 6, function()
				return random:NextNumber()
			end)
			local goal = Vector3.new(target[1], blob.Position.Y, target[3])
			local offset = goal - blob.Position
			if offset.Magnitude > 0.5 then
				local duration = offset.Magnitude / WorldLayout.wildSpeed
				local tween = TweenService:Create(
					blob,
					TweenInfo.new(duration, Enum.EasingStyle.Sine),
					{ CFrame = CFrame.lookAt(goal, goal + offset.Unit) }
				)
				tween:Play()
				-- Espera pelo tempo, não pelo Completed: o slime pode sumir no meio.
				task.wait(duration)
			end
		end
		task.wait(1 + random:NextNumber() * 2)
	end
end

spawnWild = function(index: number)
	local folder = wildFolder
	local encounter = wildEncounter()
	if folder == nil or encounter == nil then
		return
	end
	local bounds = WorldLayout.zones[encounter.zoneId]
	local slimeId = rollWildSlime(encounter)
	local definition = Config.slimesById[slimeId]
	local element = Config.elementsById[definition.elementId]
	local rarity = Config.raritiesById[definition.rarityId]
	local point = WorldLayout.randomPoint(bounds, 6, function()
		return random:NextNumber()
	end)

	local blob = Instance.new("Part")
	blob.Name = `Selvagem_{index}`
	blob.Shape = Enum.PartType.Ball
	blob.Size = Vector3.new(WILD_SIZE, WILD_SIZE, WILD_SIZE)
	blob.Anchored = true
	blob.CanCollide = false
	blob.Material = Enum.Material.SmoothPlastic
	blob.Reflectance = 0.08
	blob.Color = rgb(if element ~= nil then element.color else nil, Color3.new(1, 1, 1))
	blob.CFrame = CFrame.new(point[1], GROUND_TOP + WILD_SIZE / 2, point[3])
	blob:SetAttribute("SlimeId", slimeId)

	local face = Instance.new("Decal")
	face.Face = Enum.NormalId.Front
	face.Texture = "rbxasset://textures/face.png"
	face.Parent = blob

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(160, 40)
	billboard.StudsOffset = Vector3.new(0, 2.6, 0)
	billboard.MaxDistance = 70
	billboard.Parent = blob
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextStrokeTransparency = 0.3
	label.TextColor3 = rgb(if rarity ~= nil then rarity.color else nil, Color3.new(1, 1, 1))
	label.Text = `{definition.displayName} · nv {encounter.level}`
	label.Parent = billboard

	local proximity = Instance.new("ProximityPrompt")
	proximity.ActionText = "Lutar"
	proximity.ObjectText = `{definition.displayName} selvagem`
	proximity.HoldDuration = 0
	proximity.MaxActivationDistance = Constants.WILD_PROMPT_DISTANCE
	proximity.RequiresLineOfSight = false
	proximity.Parent = blob

	proximity.Triggered:Connect(function(player: Player)
		if blob:GetAttribute("Ocupado") == true or blob.Parent == nil then
			return
		end
		blob:SetAttribute("Ocupado", true)
		proximity.Enabled = false
		local at = blob.Position
		local handler = wildHandler
		if handler ~= nil then
			handler(player, encounter.id, slimeId, at)
		end
		blob:Destroy()
		task.delay(WorldLayout.wildRespawnSeconds, spawnWild, index)
	end)

	blob.Parent = folder
	task.spawn(wander, blob, bounds)
end

function WorldService.setWildHandler(handler: WildHandler)
	wildHandler = handler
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
	buildClareira(folder)

	local wild = Instance.new("Folder")
	wild.Name = "Selvagens"
	wild.Parent = folder
	wildFolder = wild
	folder.Parent = Workspace

	for index = 1, WorldLayout.wildCount do
		spawnWild(index)
	end
end

function WorldService.folder(): Folder?
	return worldFolder
end

return WorldService
