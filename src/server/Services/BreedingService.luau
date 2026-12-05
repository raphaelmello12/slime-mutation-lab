--!strict

-- Laboratório de Mutação (rodada 5): incubadora de 2 pais. Regras puras em
-- shared/Breeding; aqui só remote, mensagens e o aviso de "ovo pronto".
-- Remote "Incubator"(ação, ...): "start" (uidA, uidB), "collect", "useSkip".
-- Pular com Robux: produto `pular_incubadora` (ReceiptService/Receipts.grant).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local WorldService = require(script.Parent.WorldService)
local EventService = require(script.Parent.EventService)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)
local Progress = require(script.Parent.Progress)
local Economy = require(script.Parent.Economy)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Breeding = require(Shared:WaitForChild("Breeding")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local BreedingService = {}

local limiter = RateLimiter.new(Constants.LAB_RATE_LIMIT, Constants.LAB_RATE_WINDOW_SECONDS)
local random = Random.new()
-- Último readyAt avisado por jogador (para avisar "pronto" uma vez só).
local notified: { [Player]: number } = {}

local DENIAL: { [string]: string } = {
	busy = "A incubadora já tem um ovo. Colete antes de começar outro.",
	missing = "Escolha dois slimes seus.",
	same = "Escolha dois slimes diferentes.",
	cooldown = "Um dos pais ainda está descansando (recarga da incubadora).",
	not_enough_coins = "Moedas insuficientes para a incubação.",
	exclusive = "Slime exclusivo de chefe não entra na incubadora.",
	empty = "A incubadora está vazia.",
	not_ready = "O ovo ainda não está pronto.",
	full = "O laboratório está cheio. Libere um slime antes de coletar.",
	missing_parent = "Um dos pais sumiu; a incubadora foi esvaziada.",
}

local function formatTime(seconds: number): string
	local minutes = math.ceil(seconds / 60)
	if minutes >= 60 then
		return string.format("%dh%02d", math.floor(minutes / 60), minutes % 60)
	end
	return `{minutes} min`
end

local function activeData(player: Player): any?
	if not limiter:allow(player, os.clock()) then
		return nil
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function start(player: Player, data: any, uidA: any, uidB: any)
	if type(uidA) ~= "string" or type(uidB) ~= "string" or #uidA > 80 or #uidB > 80 then
		return
	end
	local now = os.time()
	local denial = Breeding.deny(data, Config, uidA, uidB, now)
	if denial ~= nil then
		Remotes.push(player, DENIAL[denial] or "Não foi possível incubar.")
		return
	end
	local plan = Breeding.start(data, Config, uidA, uidB, now)
	Economy.spent(player, data, plan.cost, "incubadora", "Gameplay")
	local note = if plan.mutantId ~= nil then " Esse par pode gerar um MUTANTE!" else ""
	Remotes.push(
		player,
		`Ovo de mutação incubando (-{plan.cost} moedas). Pronto em {formatTime(plan.seconds)}.{note}`
	)
end

local function collect(player: Player, data: any)
	local denial, child = Breeding.collect(data, Config, os.time(), function()
		return random:NextNumber()
	end, HttpService:GenerateGUID(false), EventService.breedingMods())
	if denial ~= nil then
		Remotes.push(player, DENIAL[denial] or "Não foi possível coletar.")
		return
	end
	notified[player] = nil
	local definition = Config.slimesById[child.slimeId]
	Progress.record(player, "mutation", {
		slimeId = child.slimeId,
		mutant = definition.mutant == true,
		ivs = child.ivs,
	})
	local aura = Config.aurasById[child.auraId]
	local auraNote = if aura ~= nil then ` Ele nasceu com a aura {aura.displayName}!` else ""
	if definition.mutant == true then
		Remotes.push(
			player,
			`MUTAÇÃO! Nasceu um {definition.displayName}, espécie híbrida!{auraNote}`
		)
	else
		Remotes.push(player, `O ovo chocou: {definition.displayName}.{auraNote}`)
	end
end

local function useSkip(player: Player, data: any)
	if Breeding.useSkip(data, os.time()) then
		Remotes.push(player, "Pulo usado: o ovo está pronto!")
	else
		Remotes.push(player, "Nenhum pulo guardado ou nenhum ovo incubando.")
	end
end

local function onAction(player: Player, action: any, a: any, b: any)
	if type(action) ~= "string" then
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	if action == "start" then
		start(player, data, a, b)
	elseif action == "collect" then
		collect(player, data)
	elseif action == "useSkip" then
		useSkip(player, data)
	end
end

-- Máquina no laboratório: base, duas cápsulas (os pais) e um ovo brilhando no meio.
local function buildMachine()
	local folder = WorldService.folder()
	local lab = if folder ~= nil then folder:FindFirstChild("Laboratorio") else nil
	if lab == nil then
		return
	end
	local spot = WorldLayout.lab.mutationLab
	local at = Vector3.new(spot[1], WorldLayout.groundTop, spot[3])
	local model = Instance.new("Model")
	model.Name = "IncubadoraMutacao"
	model.Parent = lab
	local base = Build.block(
		model,
		"Base",
		Vector3.new(7, 1.6, 4),
		CFrame.new(at + Vector3.new(0, 0.8, 0)),
		Color3.fromRGB(50, 64, 72),
		Enum.Material.Metal
	)
	for _, side in { -1, 1 } do
		local capsule = Build.decor(
			Build.cylinder(
				model,
				"Capsula",
				2,
				3.2,
				at + Vector3.new(side * 2.4, 1.6, 0),
				Color3.fromRGB(180, 255, 210),
				Enum.Material.Glass
			)
		)
		capsule.Transparency = 0.45
	end
	local egg = Build.decor(
		Build.block(
			model,
			"OvoMutante",
			Vector3.new(1.4, 1.9, 1.4),
			CFrame.new(at + Vector3.new(0, 2.6, 0)),
			Color3.fromRGB(120, 255, 150),
			Enum.Material.Neon
		)
	)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = egg
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(120, 255, 150)
	light.Range = 10
	light.Parent = egg
	Build.prompt(base, "Usar incubadora", "Laboratório de Mutação", "mutacao")
	Build.billboard(
		model,
		"Placa",
		at + Vector3.new(0, 6.5, 0),
		UDim2.fromOffset(320, 56),
		Color3.fromRGB(140, 255, 170),
		60
	).Text =
		"Laboratório de Mutação"
end

function BreedingService.start()
	buildMachine()
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
		notified[player] = nil
	end)
	Remotes.event("Incubator").OnServerEvent:Connect(onAction)
	-- Avisa uma vez quando o ovo fica pronto (inclusive depois do pulo com Robux).
	task.spawn(function()
		while true do
			task.wait(5)
			local now = os.time()
			for _, entry in DataService.activeProfiles() do
				local incubator = entry.profile.Data.incubator
				if
					type(incubator) == "table"
					and incubator.readyAt <= now
					and notified[entry.player] ~= incubator.readyAt
				then
					notified[entry.player] = incubator.readyAt
					Remotes.push(
						entry.player,
						"O ovo da Incubadora de Mutação está pronto! Vá coletar."
					)
				end
			end
		end
	end)
end

return BreedingService
