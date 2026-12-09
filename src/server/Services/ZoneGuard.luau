--!strict

-- Rodada 9 (auditoria S11, pendência da rodada 7): zonas travadas por nível têm
-- barreira física e o servidor confere a posição.
--
-- 1. Barreira translúcida em volta de cada bioma acima da zona 1. Cada bioma usa
--    o grupo de colisão "Barreira_<zona>"; o personagem fica no grupo
--    "Nivel_<maior zona liberada>". A barreira só bate em quem ainda não liberou a
--    zona (quem tem o nível passa direto).
-- 2. A cada segundo o servidor confere quem está dentro de um bioma sem o nível
--    (hack de teleporte/colisão) e devolve para fora da entrada com um aviso.
--    Quem está em luta termina a luta antes.
-- Regras puras (qual zona, qual nível, pode entrar) em shared/PlayerLevel e
-- shared/WorldLayout; testadas no round9_tests.

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local WorldService = require(script.Parent.WorldService)
local BattleService = require(script.Parent.BattleService)
local Build = require(script.Parent.Build)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any
local PlayerLevel = require(Shared:WaitForChild("PlayerLevel")) :: any
local ZoneGate = require(Shared:WaitForChild("ZoneGate")) :: any

local ZoneGuard = {}

local HEIGHT = 16
local THICKNESS = 1.2

local function zoneOf(biome: any): number
	return if type(biome.xpZone) == "number" then biome.xpZone else biome.order
end

-- Maior zona liberada pelo nível (1..N).
function ZoneGuard.unlockedZone(data: any): number
	local level = PlayerLevel.of(data, Config)
	local best = 1
	for _, biome in Config.Hunting.biomes do
		local zone = zoneOf(biome)
		if level >= PlayerLevel.zoneLevel(Config, zone) and zone > best then
			best = zone
		end
	end
	return best
end

local function maxZone(): number
	local best = 1
	for _, biome in Config.Hunting.biomes do
		best = math.max(best, zoneOf(biome))
	end
	return best
end

local function setupGroups()
	local top = maxZone()
	for zone = 1, top do
		pcall(function()
			PhysicsService:RegisterCollisionGroup(`Nivel_{zone}`)
		end)
		pcall(function()
			PhysicsService:RegisterCollisionGroup(`Barreira_{zone}`)
		end)
	end
	for barrier = 1, top do
		for level = 1, top do
			PhysicsService:CollisionGroupSetCollidable(
				`Barreira_{barrier}`,
				`Nivel_{level}`,
				level < barrier
			)
		end
		-- Barreira não segura slimes, chefes nem nada do mundo (só personagens).
		PhysicsService:CollisionGroupSetCollidable(`Barreira_{barrier}`, "Default", false)
	end
end

-- Rodada 12: placa grande "🔒 Nível X necessário" (o cliente esconde para quem
-- já liberou: client/ZoneLocks, pelos atributos NivelZona/Bioma).
local function lockSign(parent: Instance, biome: any, level: number, at: Vector3, big: boolean)
	local text = Build.billboard(
		parent,
		"PlacaCadeado",
		at,
		if big then UDim2.fromOffset(460, 120) else UDim2.fromOffset(300, 80),
		Color3.fromRGB(255, 120, 110),
		if big then 260 else 160
	)
	text.Text = `🔒 Nível {level} necessário\n{biome.displayName}`
	text.TextStrokeTransparency = 0
	local post = text.Parent and text.Parent.Parent
	if post ~= nil then
		post:SetAttribute("NivelZona", level)
		post:SetAttribute("Bioma", biome.id)
	end
end

-- Encostou na barreira sem o nível: aviso com o nível, o seu nível e a XP que falta.
local lastWarn: { [Player]: number } = {}

local function onBarrierTouched(biome: any, hit: BasePart)
	local character = hit:FindFirstAncestorOfClass("Model")
	local player = if character ~= nil then Players:GetPlayerFromCharacter(character) else nil
	if player == nil then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	if PlayerLevel.of(profile.Data, Config) >= ZoneGate.levelFor(Config, biome) then
		return
	end
	local now = os.clock()
	if now - (lastWarn[player] or 0) < 4 then
		return
	end
	lastWarn[player] = now
	Remotes.push(player, ZoneGate.lockMessage(Config, biome, profile.Data))
end

local function buildBarriers(parent: Instance)
	local folder = Instance.new("Model")
	folder.Name = "BarreirasDeZona"
	folder.ModelStreamingMode = Enum.ModelStreamingMode.Nonatomic
	for _, biome in Config.Hunting.biomes do
		local zone = zoneOf(biome)
		local bounds = WorldLayout.zones[biome.id]
		if zone > 1 and bounds ~= nil then
			local level = PlayerLevel.zoneLevel(Config, zone)
			local cx, cz = bounds.center[1], bounds.center[3]
			local hx, hz = bounds.half[1], bounds.half[3]
			local walls = {
				{ Vector3.new(cx, 0, cz - hz), Vector3.new(hx * 2, HEIGHT, THICKNESS) },
				{ Vector3.new(cx, 0, cz + hz), Vector3.new(hx * 2, HEIGHT, THICKNESS) },
				{ Vector3.new(cx - hx, 0, cz), Vector3.new(THICKNESS, HEIGHT, hz * 2) },
				{ Vector3.new(cx + hx, 0, cz), Vector3.new(THICKNESS, HEIGHT, hz * 2) },
			}
			for _, spec in walls do
				local wall = Build.block(
					folder,
					`Barreira_{biome.id}`,
					spec[2],
					CFrame.new(spec[1] + Vector3.new(0, WorldLayout.groundTop + HEIGHT / 2, 0)),
					Color3.fromRGB(255, 60, 60),
					Enum.Material.Neon
				)
				-- Rodada 12: vermelha translúcida (antes ForceField quase invisível) e
				-- avisa ao encostar.
				wall.Transparency = 0.72
				wall.CanQuery = false
				wall.CanTouch = true
				wall:SetAttribute("Bioma", biome.id)
				wall.Touched:Connect(function(hit)
					onBarrierTouched(biome, hit)
				end)
				wall.CastShadow = false
				wall.CollisionGroup = `Barreira_{zone}`
				wall:SetAttribute("NivelZona", level)
			end
			local entry = WorldLayout.entryOf(biome.id)
			if entry ~= nil then
				lockSign(
					folder,
					biome,
					level,
					Vector3.new(entry[1], WorldLayout.groundTop + HEIGHT + 4, entry[3]),
					true
				)
			end
			-- Uma placa no meio de cada parede (quem chega por outro lado também vê).
			for _, spec in walls do
				lockSign(
					folder,
					biome,
					level,
					spec[1] + Vector3.new(0, WorldLayout.groundTop + HEIGHT + 3, 0),
					false
				)
			end
		end
	end
	folder.Parent = parent
end

local function applyGroup(character: Model, zone: number)
	local group = `Nivel_{zone}`
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			part.CollisionGroup = group
		end
	end
	character:SetAttribute("NivelZona", zone)
end

local function watchCharacter(player: Player, character: Model)
	character.DescendantAdded:Connect(function(part)
		if part:IsA("BasePart") then
			local zone = character:GetAttribute("NivelZona")
			part.CollisionGroup = `Nivel_{if type(zone) == "number" then zone else 1}`
		end
	end)
	local profile = DataService.getProfile(player)
	local zone = if profile ~= nil then ZoneGuard.unlockedZone(profile.Data) else 1
	applyGroup(character, zone)
end

-- Bioma travado onde a posição está (ou nil).
function ZoneGuard.lockedZoneAt(data: any, position: Vector3): any?
	local zoneId = WorldLayout.zoneAt({ position.X, position.Y, position.Z }, 0)
	if zoneId == nil then
		return nil
	end
	local biome = Config.biomesById[zoneId]
	if biome == nil then
		return nil
	end
	local needed = PlayerLevel.zoneLevel(Config, zoneOf(biome))
	if PlayerLevel.of(data, Config) >= needed then
		return nil
	end
	return biome
end

local function sendBack(player: Player, character: Model, biome: any)
	local entry = WorldLayout.entryOf(biome.id)
	local bounds = WorldLayout.zones[biome.id]
	if entry == nil or bounds == nil then
		return
	end
	-- Um pouco para fora da entrada (na direção oposta ao centro do bioma).
	local away = Vector3.new(entry[1] - bounds.center[1], 0, entry[3] - bounds.center[3])
	away = if away.Magnitude > 0 then away.Unit else Vector3.new(0, 0, -1)
	local destination = Vector3.new(entry[1], WorldLayout.groundTop + 4, entry[3]) + away * 10
	character:PivotTo(CFrame.new(destination))
	local profile = DataService.getProfile(player)
	if profile ~= nil then
		Remotes.push(player, ZoneGate.lockMessage(Config, biome, profile.Data))
	end
end

local function guardLoop()
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			local profile = DataService.getProfile(player)
			local character = player.Character
			local root = if character ~= nil
				then character:FindFirstChild("HumanoidRootPart")
				else nil
			if
				profile ~= nil
				and profile:IsActive()
				and character ~= nil
				and root ~= nil
				and root:IsA("BasePart")
			then
				local zone = ZoneGuard.unlockedZone(profile.Data)
				if character:GetAttribute("NivelZona") ~= zone then
					applyGroup(character, zone)
				end
				local biome = ZoneGuard.lockedZoneAt(profile.Data, root.Position)
				if biome ~= nil and not BattleService.isFighting(player) then
					sendBack(player, character, biome)
				end
			end
		end
	end
end

function ZoneGuard.start()
	setupGroups()
	buildBarriers(WorldService.folder() :: Instance)
	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			watchCharacter(player, character)
		end)
		if player.Character ~= nil then
			watchCharacter(player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastWarn[player] = nil
	end)
	DataService.onPlayerReady(function(player)
		if player.Character ~= nil then
			applyGroup(
				player.Character,
				ZoneGuard.unlockedZone((DataService.getProfile(player) :: any).Data)
			)
		end
	end)
	task.spawn(guardLoop)
end

return ZoneGuard
