--!strict

-- Pistola de Vácuo (Tool), prateleira de frascos, time e liberar.
-- O cliente só manda slot e uid; nível, custo e regras ficam aqui.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)
local Economy = require(script.Parent.Economy)
local Fighters = require(script.Parent.Fighters)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Shelf = require(Shared:WaitForChild("Shelf")) :: any
local Team = require(Shared:WaitForChild("Team")) :: any
local Inventory = require(Shared:WaitForChild("Inventory")) :: any
local CosmeticRules = require(Shared:WaitForChild("CosmeticRules")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any
local BagRules = require(Shared:WaitForChild("BagRules")) :: any
local PlayerLevel = require(Shared:WaitForChild("PlayerLevel")) :: any
local GunRules = require(Shared:WaitForChild("GunRules")) :: any

local GUN_NAME = "Pistola de Vácuo"
local MAX_UID_LENGTH = 80

local LabService = {}

local labLimiter = RateLimiter.new(Constants.LAB_RATE_LIMIT, Constants.LAB_RATE_WINDOW_SECONDS)

-- Peça presa ao Handle. `at` é relativo ao Handle (frente = -Z).
local function gunPart(
	tool: Tool,
	handle: BasePart,
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local piece = Instance.new("Part")
	piece.Name = name
	if shape ~= nil then
		piece.Shape = shape
	end
	piece.Size = size
	piece.CFrame = handle.CFrame * at
	piece.Color = color
	piece.Material = material
	piece.CanCollide = false
	piece.CanQuery = false
	piece.CanTouch = false
	piece.Massless = true
	piece.TopSurface = Enum.SurfaceType.Smooth
	piece.BottomSurface = Enum.SurfaceType.Smooth
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = piece
	weld.Parent = piece
	piece.Parent = tool
	return piece
end

-- Cilindro deitado na direção do cano (eixo Z).
local function alongBarrel(at: CFrame): CFrame
	return at * CFrame.Angles(0, math.rad(90), 0)
end

-- Pistola de Vácuo feita de peças: cano com funil na frente, cabo de pistola,
-- tanque em cima e um frasco de contenção verde brilhando na lateral.
local function buildGun(): Tool
	local tool = Instance.new("Tool")
	tool.Name = GUN_NAME
	tool.ToolTip =
		"Mire e clique no slime para lutar. Atordoado: segure o clique para aspirar (gasta 1 carga)."
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	-- A mão segura o cabo de pistola, embaixo do cano.
	tool.Grip = CFrame.new(0, -0.55, 0.3)

	local metal = Color3.fromRGB(70, 80, 98)
	local dark = Color3.fromRGB(34, 38, 48)
	local accent = Color3.fromRGB(255, 176, 60)
	local glow = Color3.fromRGB(110, 255, 150)

	-- Corpo do cano (é o Handle).
	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.5, 0.5, 1.5)
	handle.Color = metal
	handle.Material = Enum.Material.Metal
	handle.CanCollide = false
	handle.TopSurface = Enum.SurfaceType.Smooth
	handle.BottomSurface = Enum.SurfaceType.Smooth
	handle.CFrame = CFrame.new()
	handle.Parent = tool

	-- Cabo de pistola e gatilho.
	gunPart(
		tool,
		handle,
		"Cabo",
		Vector3.new(0.3, 0.75, 0.38),
		CFrame.new(0, -0.5, 0.35) * CFrame.Angles(math.rad(-15), 0, 0),
		dark,
		Enum.Material.SmoothPlastic
	)
	gunPart(
		tool,
		handle,
		"Gatilho",
		Vector3.new(0.08, 0.22, 0.08),
		CFrame.new(0, -0.35, 0.05),
		accent,
		Enum.Material.SmoothPlastic
	)

	-- Funil de sucção: anéis cada vez mais largos e a boca escura.
	gunPart(
		tool,
		handle,
		"Funil1",
		Vector3.new(0.25, 0.55, 0.55),
		alongBarrel(CFrame.new(0, 0, -0.85)),
		metal,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	gunPart(
		tool,
		handle,
		"Funil2",
		Vector3.new(0.2, 0.75, 0.75),
		alongBarrel(CFrame.new(0, 0, -1.05)),
		metal,
		Enum.Material.Metal,
		Enum.PartType.Cylinder
	)
	gunPart(
		tool,
		handle,
		"AroBrilho",
		Vector3.new(0.08, 0.95, 0.95),
		alongBarrel(CFrame.new(0, 0, -1.2)),
		glow,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	gunPart(
		tool,
		handle,
		"Bico",
		Vector3.new(0.06, 0.78, 0.78),
		alongBarrel(CFrame.new(0, 0, -1.25)),
		Color3.fromRGB(10, 12, 16),
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)

	-- Aletas no cano.
	for index = 0, 2 do
		gunPart(
			tool,
			handle,
			"Aleta",
			Vector3.new(0.08, 0.62, 0.62),
			alongBarrel(CFrame.new(0, 0, 0.15 - index * 0.25)),
			dark,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
	end

	-- Tanque laranja em cima, com tampas.
	gunPart(
		tool,
		handle,
		"Tanque",
		Vector3.new(1, 0.48, 0.48),
		alongBarrel(CFrame.new(0, 0.46, 0.2)),
		accent,
		Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder
	)
	for _, z in { -0.32, 0.72 } do
		gunPart(
			tool,
			handle,
			"TampaTanque",
			Vector3.new(0.08, 0.52, 0.52),
			alongBarrel(CFrame.new(0, 0.46, z)),
			dark,
			Enum.Material.Metal,
			Enum.PartType.Cylinder
		)
	end

	-- Frasco de contenção na lateral: vidro com gosma verde brilhando.
	gunPart(
		tool,
		handle,
		"FrascoVidro",
		Vector3.new(0.7, 0.4, 0.4),
		alongBarrel(CFrame.new(0.42, 0.02, 0.2)),
		Color3.fromRGB(200, 240, 230),
		Enum.Material.Glass,
		Enum.PartType.Cylinder
	).Transparency =
		0.55
	local canister = gunPart(
		tool,
		handle,
		"FrascoGosma",
		Vector3.new(0.6, 0.3, 0.3),
		alongBarrel(CFrame.new(0.42, 0.02, 0.2)),
		glow,
		Enum.Material.Neon,
		Enum.PartType.Cylinder
	)
	local light = Instance.new("PointLight")
	light.Color = glow
	light.Range = 6
	light.Brightness = 1.2
	light.Parent = canister
	-- Mangueira do frasco até o funil.
	gunPart(
		tool,
		handle,
		"Mangueira",
		Vector3.new(0.7, 0.12, 0.12),
		alongBarrel(CFrame.new(0.3, 0.2, -0.45)),
		dark,
		Enum.Material.Fabric,
		Enum.PartType.Cylinder
	)
	return tool
end

-- StarterGear devolve a pistola a cada respawn. A mochila só recebe agora
-- se o personagem já existe; antes do spawn o Roblox copia da StarterGear sozinho.
local function giveGun(player: Player)
	local gear = player:FindFirstChild("StarterGear")
	if gear ~= nil and gear:FindFirstChild(GUN_NAME) == nil then
		buildGun().Parent = gear
	end
	local character = player.Character
	local backpack = player:FindFirstChild("Backpack")
	if character == nil or backpack == nil then
		return
	end
	if backpack:FindFirstChild(GUN_NAME) == nil and character:FindFirstChild(GUN_NAME) == nil then
		buildGun().Parent = backpack
	end
end

local function activeData(player: Player): any?
	if not labLimiter:allow(player, os.clock()) then
		Remotes.push(player, "Calma! Espere um instante.")
		return nil
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function displayName(slime: any): string
	local definition = if slime ~= nil then Config.slimesById[slime.slimeId] else nil
	return if definition ~= nil then definition.displayName else "Slime"
end

local GUN_DENIAL: { [string]: string } = {
	bad_track = "Melhoria desconhecida.",
	max = "Essa melhoria da pistola já está no máximo.",
	level = "Essa melhoria da pistola ainda não libera no seu nível.",
	coins = "Moedas insuficientes para melhorar a pistola.",
}

-- Rodada 12: `track` "range" (alcance) ou "aspire" (aspiração rápida); sem
-- `track`, a Precisão de sempre (gunLevel, +chance com teto).
local function upgradeGun(player: Player, track: any)
	local data = activeData(player)
	if data == nil then
		return
	end
	if track ~= nil then
		local denial = GunRules.upgradeDeny(data, Config, track, PlayerLevel.of(data, Config))
		if denial ~= nil then
			Remotes.push(player, GUN_DENIAL[denial] or "Não foi possível melhorar.")
			return
		end
		local cost = GunRules.buyUpgrade(data, Config, track)
		Economy.spent(player, data, cost, `pistola_{track}`, "Shop")
		Remotes.push(
			player,
			`Pistola: {Config.Gun[track].displayName} nível {GunRules.level(data, track)}.`
		)
		return
	end
	local level = if type(data.gunLevel) == "number" then data.gunLevel else Config.Gun.startLevel
	if level >= Config.Gun.maxLevel then
		Remotes.push(player, "A pistola já está no nível máximo.")
		return
	end
	local cost = Shelf.gunUpgradeCost(level, Config.Gun)
	if data.coins < cost then
		Remotes.push(player, "Moedas insuficientes para melhorar a pistola.")
		return
	end
	data.coins -= cost
	Economy.spent(player, data, cost, "pistola", "Shop")
	data.gunLevel = level + 1
	Remotes.push(player, `Pistola de Vácuo nível {data.gunLevel}.`)
end

local function upgradeShelf(player: Player)
	local data = activeData(player)
	if data == nil then
		return
	end
	if data.shelfSlots >= Passes.shelfMax(data, Config) then
		Remotes.push(player, "A prateleira já está no máximo.")
		return
	end
	-- Rodada 7: cada slot novo também pede um nível do jogador.
	local needed = PlayerLevel.shelfSlotLevel(Config, data.shelfSlots + 1)
	if PlayerLevel.of(data, Config) < needed then
		Remotes.push(player, `O próximo frasco da prateleira libera no nível {needed}.`)
		return
	end
	local cost = Shelf.upgradeCost(data.shelfSlots, Config.Showcase)
	if data.coins < cost then
		Remotes.push(player, "Moedas insuficientes para ampliar a prateleira.")
		return
	end
	data.coins -= cost
	Economy.spent(player, data, cost, "prateleira", "Shop")
	data.shelfSlots += 1
	table.insert(data.shelf, "")
	Remotes.push(player, `Prateleira com {data.shelfSlots} frascos.`)
end

local SHELF_DENIAL: { [string]: string } = {
	bad_slot = "Esse lugar da prateleira não existe.",
	missing = "Esse slime não está no laboratório.",
	not_in_flask = "Só slimes num frasco podem ir para a prateleira.",
	duplicate = "Esse frasco já está exposto.",
}

local function setShelf(player: Player, slotIndex: any, uid: any)
	if type(slotIndex) ~= "number" or type(uid) ~= "string" or #uid > MAX_UID_LENGTH then
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	local denial = Shelf.deny(data, slotIndex, uid)
	if denial ~= nil then
		Remotes.push(player, SHELF_DENIAL[denial] or "Não foi possível mexer na prateleira.")
		return
	end
	data.shelf[slotIndex] = uid
	Remotes.push(player, if uid == "" then "Frasco guardado." else "Frasco exposto na prateleira.")
end

local function setTeam(player: Player, uid: any)
	if type(uid) ~= "string" or #uid > MAX_UID_LENGTH then
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	local size = Passes.teamSize(data, Config)
	local denial, added = Team.toggle(data, uid, size)
	if denial == "full" then
		Remotes.push(player, `Você já tem {size} acompanhantes. Guarde um antes.`)
		return
	end
	if denial ~= nil then
		Remotes.push(player, "Esse slime não está no laboratório.")
		return
	end
	local slime = data.inventory[Inventory.indexOf(data.inventory, uid) or 0]
	local name = displayName(slime)
	Remotes.push(
		player,
		if added then `{name} agora te acompanha e luta no time.` else `{name} voltou para a bolsa.`
	)
end

local function releaseSlime(player: Player, uid: any)
	if type(uid) ~= "string" or #uid > MAX_UID_LENGTH then
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	-- Rodada 9 (auditoria S9): mesma proteção da Bolsa (favorito, cadeado, time).
	local protected = BagRules.releaseDeny(data, { uid }, Fighters.uids(data), 1)
	if protected == "favorite" or protected == "locked" or protected == "team" then
		Remotes.push(
			player,
			"Esse slime é favorito, tem cadeado ou está no time. Tire a marca antes."
		)
		return
	end
	local denial, removed = Inventory.release(data, uid)
	if denial == "last_slime" then
		Remotes.push(player, "Você precisa manter pelo menos um slime.")
		return
	end
	if denial == "incubating" then
		Remotes.push(player, "Esse slime está na incubadora de mutação. Colete o ovo antes.")
		return
	end
	if denial ~= nil then
		Remotes.push(player, "Esse slime não está no laboratório.")
		return
	end
	CosmeticRules.prune(data, Config)
	Remotes.push(player, `{displayName(removed)} foi liberado na natureza.`)
end

-- Rodada 5: moedas que os frascos renderam offline esperam o "Coletar".
local function collectFlasks(player: Player)
	local data = activeData(player)
	if data == nil then
		return
	end
	local pending = if type(data.flaskPending) == "number" then data.flaskPending else 0
	if pending <= 0 then
		Remotes.push(player, "Nada para coletar dos frascos agora.")
		return
	end
	data.flaskPending = 0
	local got = Economy.earn(player, data, pending, "coleta_frascos", true, nil, true)
	Remotes.push(player, `Você coletou {got} moedas dos frascos!`)
end

function LabService.start()
	DataService.onPlayerReady(function(player)
		giveGun(player)
	end)
	DataService.onPlayerReleasing(function(player)
		labLimiter:forget(player)
	end)

	Remotes.event("UpgradeGun").OnServerEvent:Connect(upgradeGun)
	Remotes.event("UpgradeShelf").OnServerEvent:Connect(upgradeShelf)
	Remotes.event("SetShelf").OnServerEvent:Connect(setShelf)
	Remotes.event("SetTeam").OnServerEvent:Connect(setTeam)
	Remotes.event("ReleaseSlime").OnServerEvent:Connect(releaseSlime)
	Remotes.event("CollectFlasks").OnServerEvent:Connect(collectFlasks)
end

return LabService
