--!strict

-- Rodada 6: Treinadores de Elemento. Um NPC por bioma (Config/Trainers), feito de
-- peças simples. O ProximityPrompt "Desafiar" roda no servidor (o Roblox já
-- confere a distância) e chama BattleService.fightTrainer. Na 1ª vitória: insígnia
-- (Badge do Roblox + item no perfil) e prêmio; depois, revanche com prêmio menor.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BadgeAwards = require(script.Parent.BadgeAwards)
local BattleService = require(script.Parent.BattleService)
local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local LevelService = require(script.Parent.LevelService)
local Progress = require(script.Parent.Progress)
local RateLimiter = require(script.Parent.RateLimiter)
local WorldService = require(script.Parent.WorldService)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local TrainerRules = require(Shared:WaitForChild("TrainerRules")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local TrainerService = {}

local limiter = RateLimiter.new(2, 3)
local GROUND = WorldLayout.groundTop or 0.1

local function rgb(list: { number }): Color3
	return Color3.fromRGB(list[1], list[2], list[3])
end

-- Ponto do NPC. Rodada 7: fica no fundo do bioma (WorldLayout.pois.trainer),
-- longe da entrada. Sem POI, cai na borda voltada para o laboratório.
function TrainerService.spotFor(biomeId: string): Vector3?
	local zone = WorldLayout.zones[biomeId]
	if zone == nil then
		return nil
	end
	local poi = WorldLayout.pois[biomeId]
	if poi ~= nil and poi.trainer ~= nil then
		return Vector3.new(poi.trainer[1], 0, poi.trainer[2])
	end
	local center = Vector3.new(zone.center[1], 0, zone.center[3])
	local toHub = Vector3.new(-center.X, 0, -center.Z)
	if toHub.Magnitude < 1 then
		return center
	end
	local dir = toHub.Unit
	local reach = math.min(zone.half[1], zone.half[3]) - 8
	local side = Vector3.new(-dir.Z, 0, dir.X) * 9
	return center + dir * reach + side
end

local function hat(model: Model, kind: string, head: Vector3, main: Color3, accent: Color3)
	if kind == "capacete" or kind == "capacete_mineiro" then
		local dome = Build.block(
			model,
			"Capacete",
			Vector3.new(1.9, 0.8, 1.9),
			CFrame.new(head + Vector3.new(0, 0.7, 0)),
			accent,
			Enum.Material.Metal
		)
		dome.Shape = Enum.PartType.Ball
		Build.decor(dome)
		if kind == "capacete_mineiro" then
			local lamp = Build.block(
				model,
				"Lanterna",
				Vector3.new(0.4, 0.4, 0.3),
				CFrame.new(head + Vector3.new(0, 0.8, -0.9)),
				Color3.fromRGB(255, 240, 160),
				Enum.Material.Neon
			)
			Build.decor(lamp)
		end
	elseif kind == "touca" then
		local cap = Build.block(
			model,
			"Touca",
			Vector3.new(1.7, 0.9, 1.7),
			CFrame.new(head + Vector3.new(0, 0.6, 0)),
			accent,
			Enum.Material.Fabric
		)
		cap.Shape = Enum.PartType.Ball
		Build.decor(cap)
		local pom = Build.block(
			model,
			"Pompom",
			Vector3.new(0.6, 0.6, 0.6),
			CFrame.new(head + Vector3.new(0, 1.25, 0)),
			main,
			Enum.Material.Fabric
		)
		pom.Shape = Enum.PartType.Ball
		Build.decor(pom)
	elseif kind == "oculos_raio" then
		local glasses = Build.block(
			model,
			"Oculos",
			Vector3.new(1.4, 0.3, 0.2),
			CFrame.new(head + Vector3.new(0, 0.15, -0.75)),
			accent,
			Enum.Material.Neon
		)
		Build.decor(glasses)
		local bolt = Build.block(
			model,
			"Raio",
			Vector3.new(0.3, 1.1, 0.3),
			CFrame.new(head + Vector3.new(0, 1.1, 0)) * CFrame.Angles(0, 0, math.rad(25)),
			main,
			Enum.Material.Neon
		)
		Build.decor(bolt)
	else
		-- chapeu_largo / chapeu_capita: aba larga + copa.
		local brim = Build.decor(
			Build.cylinder(
				model,
				"Aba",
				2.6,
				0.15,
				head + Vector3.new(0, 0.55, 0),
				accent,
				Enum.Material.Fabric
			)
		)
		brim.Name = "Aba"
		local crown = Build.decor(
			Build.cylinder(
				model,
				"Copa",
				1.4,
				0.7,
				head + Vector3.new(0, 0.6, 0),
				main,
				Enum.Material.Fabric
			)
		)
		crown.Name = "Copa"
	end
end

-- NPC de peças: pernas, corpo, braços, cabeça, chapéu e um slime parceiro.
local function buildNpc(parent: Instance, trainer: any, at: Vector3): BasePart
	local model = Instance.new("Model")
	model.Name = trainer.id
	local main = rgb(trainer.color)
	local accent = rgb(trainer.accentColor)
	local skin = Color3.fromRGB(240, 200, 160)
	local face = CFrame.lookAt(at, Vector3.new(0, at.Y, 0))
	local function piece(
		name: string,
		size: Vector3,
		offset: Vector3,
		color: Color3,
		material: Enum.Material
	): Part
		local part = Build.block(model, name, size, face * CFrame.new(offset), color, material)
		return part
	end
	piece(
		"PernaE",
		Vector3.new(0.8, 2, 0.8),
		Vector3.new(-0.5, GROUND + 1, 0),
		accent,
		Enum.Material.SmoothPlastic
	)
	piece(
		"PernaD",
		Vector3.new(0.8, 2, 0.8),
		Vector3.new(0.5, GROUND + 1, 0),
		accent,
		Enum.Material.SmoothPlastic
	)
	local torso = piece(
		"Corpo",
		Vector3.new(2, 2, 1),
		Vector3.new(0, GROUND + 3, 0),
		main,
		Enum.Material.SmoothPlastic
	)
	piece(
		"BracoE",
		Vector3.new(0.7, 1.9, 0.7),
		Vector3.new(-1.4, GROUND + 3, 0),
		main,
		Enum.Material.SmoothPlastic
	)
	piece(
		"BracoD",
		Vector3.new(0.7, 1.9, 0.7),
		Vector3.new(1.4, GROUND + 3, 0),
		main,
		Enum.Material.SmoothPlastic
	)
	local head = piece(
		"Cabeca",
		Vector3.new(1.5, 1.5, 1.5),
		Vector3.new(0, GROUND + 4.8, 0),
		skin,
		Enum.Material.SmoothPlastic
	)
	head.Shape = Enum.PartType.Ball
	for _, x in { -0.3, 0.3 } do
		Build.decor(
			piece(
				"Olho",
				Vector3.new(0.18, 0.25, 0.1),
				Vector3.new(x, GROUND + 4.95, -0.72),
				Color3.fromRGB(30, 30, 40),
				Enum.Material.SmoothPlastic
			)
		)
	end
	hat(model, trainer.hat, head.Position, main, accent)
	-- Slime parceiro (cor do elemento do 1º slime do time).
	local first = Config.slimesById[trainer.team[1][1]]
	local element = if first ~= nil then Config.elementsById[first.elementId] else nil
	local buddy = piece(
		"Parceiro",
		Vector3.new(1.6, 1.3, 1.6),
		Vector3.new(2.3, GROUND + 0.65, -0.6),
		if element ~= nil then rgb(element.color) else main,
		Enum.Material.Glass
	)
	buddy.Shape = Enum.PartType.Ball
	buddy.Transparency = 0.15
	Build.decor(buddy)
	model.PrimaryPart = torso
	model.Parent = parent

	local label = Build.billboard(
		parent,
		`Placa_{trainer.id}`,
		at + Vector3.new(0, GROUND + 7.4, 0),
		UDim2.fromOffset(300, 70),
		Color3.fromRGB(255, 240, 200),
		90
	)
	label.Text = `{trainer.displayName}\n{trainer.title} · {trainer.badgeName}`
	return torso
end

-- Chamado pelo BattleService quando o time vence o treinador.
local function onTrainerWin(player: Player, trainer: any): string
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return ""
	end
	local data = profile.Data
	local first, text, coins, rewarded = TrainerRules.win(data, Config, trainer, os.time())
	-- Rodada 7: XP do jogador (1ª vitória 1x por conta; revanche 1x por dia).
	local xpNote = if rewarded
		then LevelService.note(LevelService.onTrainer(player, trainer.biomeId, first))
		else ""
	if coins > 0 then
		Economy.earned(player, data, coins, `treinador_{trainer.id}`, "Gameplay")
	end
	Progress.record(player, "trainer_win", { trainerId = trainer.id, first = first })
	if first then
		BadgeAwards.award(player, data, trainer.id)
		Remotes.push(player, nil)
		return `{trainer.displayName}: "{trainer.defeatLine}" {trainer.badgeName} conquistada! Prêmio: {text}.{xpNote}`
	end
	Remotes.push(player, nil)
	if not rewarded then
		return `Revanche vencida contra {trainer.displayName}! O prêmio da revanche já foi pego hoje (volta às 00:00 UTC).`
	end
	return `Revanche vencida contra {trainer.displayName}! Prêmio: {text}.{xpNote}`
end

local DENIAL: { [string]: string } = {
	unknown = "Treinador desconhecido.",
}

local function challenge(player: Player, trainer: any, at: Vector3)
	if not limiter:allow(player, os.clock()) then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	local data = profile.Data
	local denial, wait = TrainerRules.deny(data, Config, trainer.id, os.time())
	local zone = LevelService.zoneOf(trainer.biomeId)
	local needed = Config.PlayerLevel.zoneLevels[zone] or 1
	if LevelService.levelOf(player) < needed then
		Remotes.push(player, `{trainer.displayName}: "Volte quando for nível {needed}."`)
		return
	end
	if denial == "locked" then
		local before = Config.trainersById[trainer.requires]
		Remotes.push(
			player,
			`{trainer.displayName}: "Volte quando tiver a {before.badgeName} ({before.displayName})."`
		)
		return
	elseif denial == "cooldown" then
		Remotes.push(
			player,
			`{trainer.displayName} está descansando. Revanche em {math.ceil(wait / 60)} min.`
		)
		return
	elseif denial ~= nil then
		Remotes.push(player, DENIAL[denial] or "Não dá para desafiar agora.")
		return
	end
	if BattleService.fightTrainer(player, trainer, at) then
		TrainerRules.started(data, trainer.id, os.time())
	end
end

function TrainerService.start()
	BattleService.setTrainerHandler(onTrainerWin)
	task.spawn(function()
		local world = WorldService.folder()
		local deadline = os.clock() + 30
		while world == nil and os.clock() < deadline do
			task.wait(0.5)
			world = WorldService.folder()
		end
		if world == nil then
			warn("[Slime Mutation Lab] Treinadores: mapa não encontrado.")
			return
		end
		local folder = Instance.new("Folder")
		folder.Name = "Treinadores"
		folder.Parent = world
		for _, trainer in Config.Trainers do
			local at = TrainerService.spotFor(trainer.biomeId)
			if at ~= nil then
				local torso = buildNpc(folder, trainer, at)
				local prompt = Build.prompt(
					torso,
					"Desafiar",
					`{trainer.displayName} · {trainer.badgeName}`,
					nil
				)
				prompt.HoldDuration = 0.3
				prompt.Triggered:Connect(function(player: Player)
					challenge(player, trainer, at)
				end)
			end
		end
	end)
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
end

return TrainerService
