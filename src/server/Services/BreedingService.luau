--!strict

-- Laboratório de Mutação. Rodada 8: 2–3 slimes consumidos (shared/Breeding);
-- aqui só remote, mensagens e o aviso de "pronto".
-- Remote "Incubator"(ação, ...): "start" ({uids}, confirmado), "collect", "useSkip".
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
local TradeService = require(script.Parent.TradeService)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local CosmeticRules = require(Shared:WaitForChild("CosmeticRules")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Breeding = require(Shared:WaitForChild("Breeding")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local BreedingService = {}

-- Anúncio no servidor (0.3), ligado no init (AnnounceService).
local announceHandler: ((Player, any, string) -> ())? = nil
function BreedingService.setAnnounceHandler(handler: (Player, any, string) -> ())
	announceHandler = handler
end

local limiter = RateLimiter.new(Constants.LAB_RATE_LIMIT, Constants.LAB_RATE_WINDOW_SECONDS)
local random = Random.new()
-- Último readyAt avisado por jogador (para avisar "pronto" uma vez só).
local notified: { [Player]: number } = {}

local DENIAL: { [string]: string } = {
	busy = "O laboratório já está mutando. Colete antes de começar outra mistura.",
	count = "Escolha de 2 a 3 slimes para a mistura.",
	missing = "Escolha slimes seus.",
	same = "Escolha slimes diferentes.",
	favorite = "Favoritos não entram na mutação. Desfavorite antes.",
	locked = "Slime com cadeado não entra na mutação.",
	cooldown = "Um dos slimes acabou de sair do laboratório (recarga da mutação).",
	not_enough_coins = "Moedas insuficientes para a mistura.",
	exclusive = "Slime exclusivo de chefe não entra na mutação.",
	last_slimes = "Você precisa ficar com pelo menos 1 slime no laboratório.",
	team = "Slime do time (acompanhante) não entra na mutação. Tire do time antes.",
	trading = "Esse slime está numa oferta de troca aberta.",
	confirm = "Confirme: esses slimes valiosos serão CONSUMIDOS.",
	empty = "O laboratório está vazio.",
	not_ready = "A mutação ainda não terminou.",
	full = "O laboratório está cheio. Libere um slime antes de coletar.",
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

-- Rodada 8: 2–3 slimes CONSUMIDOS; o resultado é sorteado aqui (antes do timer).
local function start(player: Player, data: any, uids: any, confirmed: any)
	if type(uids) ~= "table" or #uids > Config.Breeding.maxInputs then
		Remotes.push(player, DENIAL.count)
		return
	end
	local clean = {}
	for _, uid in uids do
		if type(uid) ~= "string" or #uid > 80 then
			return
		end
		table.insert(clean, uid)
	end
	local now = os.time()
	local denial = Breeding.deny(data, Config, clean, now)
	-- Rodada 11: igual à Bolsa (soltar), time e oferta de troca ficam de fora.
	if denial == nil then
		for _, uid in clean do
			if type(data.team) == "table" and table.find(data.team, uid) ~= nil then
				denial = "team"
				break
			end
			if TradeService.isOffered(player, uid) then
				denial = "trading"
				break
			end
		end
	end
	if denial ~= nil then
		Remotes.push(player, DENIAL[denial] or "Não foi possível misturar.")
		return
	end
	local inputs = Breeding.describeUids(data, Config, clean)
	if Breeding.needsWarning(Config, inputs) and confirmed ~= true then
		Remotes.push(player, DENIAL.confirm)
		return
	end
	local plan = Breeding.start(data, Config, clean, now, function()
		return random:NextNumber()
	end, HttpService:GenerateGUID(false), EventService.breedingMods())
	Economy.spent(player, data, plan.cost, "mutacao", "Gameplay")
	-- Rodada 11: tira do save os cosméticos equipados em slimes que saíram.
	CosmeticRules.prune(data, Config)
	Remotes.push(
		player,
		`Mistura no laboratório (-{plan.cost} moedas, {#clean} slimes consumidos). Pronta em {formatTime(
			plan.seconds
		)}.`
	)
	-- Rodada 10: notificações (pedido de opt-in na 1ª mutação e aviso agendado).
	Progress.record(player, "mutation_start", { seconds = plan.seconds })
end

local function collect(player: Player, data: any)
	local denial, child = Breeding.collect(data, Config, os.time())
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
		auraId = child.auraId,
	})
	local rarity = Config.raritiesById[definition.rarityId]
	local aura = Config.aurasById[child.auraId]
	local auraNote = if aura ~= nil then ` Com a aura {aura.displayName}!` else ""
	if definition.mutant == true then
		Remotes.push(
			player,
			`MUTAÇÃO! Nasceu um {definition.displayName} ({rarity.displayName}), espécie híbrida!{auraNote}`
		)
	else
		Remotes.push(
			player,
			`A mutação terminou: {definition.displayName} ({rarity.displayName}).{auraNote}`
		)
	end
	if announceHandler ~= nil then
		announceHandler(player, child, "mutou")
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
						"A mistura do Laboratório de Mutação terminou! Vá coletar."
					)
				end
			end
		end
	end)
end

return BreedingService
