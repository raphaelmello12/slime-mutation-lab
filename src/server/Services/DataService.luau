--!strict

-- Sessão do ProfileStore. O cliente nunca escreve nestes dados.
-- No Studio, sem place publicado ou sem API access, o ProfileStore cai no mock
-- interno e os dados morrem quando a sessão acaba.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Income = require(Shared:WaitForChild("Income")) :: any
local ProfileData = require(Shared:WaitForChild("ProfileData")) :: any
local Migrations = require(Shared:WaitForChild("Migrations")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any

local ServerPackages = ServerScriptService:WaitForChild("ServerPackages")
local ProfileStore = require(ServerPackages:WaitForChild("ProfileStore")) :: any

local TEMPLATE = {
	coins = Constants.STARTING_COINS,
	coinRemainder = 0,
	-- Perfil novo começa vazio: o primeiro slime sai do tutorial (elemento escolhido).
	-- `tutorialDone` NÃO fica no template de propósito: o Reconcile não pode criar
	-- o campo em perfis antigos. Onboarding.initFlag decide no carregamento.
	inventory = {},
	maxSlots = Constants.MAX_SLOTS,
	unlockedZones = { "clareira" },
	lastSeen = 0,
	stats = {
		hatches = 0,
	},
	gunLevel = 1,
	charges = {
		carga_basica = 5,
	},
	capturePity = {},
	hatchPity = {
		Epico = 0,
		Lendario = 0,
		Mitico = 0,
	},
	dropPity = {},
	eggTokens = {},
	catalysts = {},
	cosmetics = {},
	shelfSlots = 3,
	shelf = { "", "", "" },
	-- uids escolhidos para lutar. Vazio = os primeiros do inventário.
	team = {},
	-- PurchaseIds já creditados (mais novo primeiro). Ver ReceiptService.
	purchaseHistory = {},
	luckBoostUntil = 0,
	luckBoostBonus = 0,
	-- Slimes cujo id saiu da config. Ficam guardados, fora do jogo.
	quarantine = {},
	-- Cosméticos equipados: uid → { cabeca = id, rosto = id, costas = id, rastro = id }.
	equipped = {},
	-- Materiais raros de chefe (ainda sem uso; vão para fusão/forja).
	materials = {},
	-- Rodada 5: espécies já vistas (Slimedex), pulos guardados da incubadora,
	-- moedas dos frascos esperando "Coletar" e log de trocas.
	dex = {},
	incubatorSkips = 0,
	flaskPending = 0,
	tradeLog = {},
	-- Rodada 7: XP total do jogador (o nível sai daqui; ver shared/PlayerLevel).
	xp = 0,
	-- Rodada 7: pontos de viagem já descobertos (id → true).
	waypoints = {},
	-- Rodada 7: estado dos eventos sazonais por id (Flocos, calendário, missões,
	-- enfeites). Ver shared/Seasonal.state.
	events = {},
}

local DataService = {}

local sessions: { [Player]: any } = {}
local store: any = nil
local usingMock = false
local readyListeners: { (Player) -> () } = {}
local releaseListeners: { (Player) -> () } = {}

function DataService.isUsingMock(): boolean
	return usingMock
end

function DataService.getProfile(player: Player): any?
	return sessions[player]
end

function DataService.activeProfiles(): { { player: Player, profile: any } }
	local list = {}
	for player, profile in sessions do
		table.insert(list, {
			player = player,
			profile = profile,
		})
	end
	return list
end

function DataService.onPlayerReady(listener: (Player) -> ())
	table.insert(readyListeners, listener)
end

function DataService.onPlayerReleasing(listener: (Player) -> ())
	table.insert(releaseListeners, listener)
end

-- Rodada 5: só os frascos da prateleira rendem offline (Config/Flasks: fator e
-- teto de 8 h). As moedas ficam em `flaskPending` até o jogador clicar "Coletar".
local function applyOffline(profile: any)
	local data = profile.Data
	local now = os.time()
	local lastSeen = data.lastSeen
	if type(lastSeen) == "number" and lastSeen > 0 and now > lastSeen then
		local whole = Income.offlineFlasks(data, Config, now - lastSeen)
		if whole > 0 then
			data.flaskPending = (data.flaskPending or 0) + whole
		end
	end
	data.lastSeen = now
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync(`Player_{player.UserId}`, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	if profile == nil then
		if player.Parent == Players then
			player:Kick("Não foi possível carregar seus dados. Entre novamente.")
		end
		return
	end

	profile:AddUserId(player.UserId)
	profile:Reconcile()
	-- Rodada 6: save gravado por um servidor mais novo (deploy em andamento) não é
	-- tocado por este servidor antigo: devolve a sessão e pede para entrar de novo.
	if Migrations.isFromFuture(profile.Data) then
		profile:EndSession()
		if player.Parent == Players then
			player:Kick("O jogo foi atualizado. Entre de novo para pegar a versão nova.")
		end
		return
	end
	local migrated = Migrations.run(profile.Data, Config, os.time())
	if #migrated > 0 then
		print(
			`[Slime Mutation Lab] Save de {player.UserId} migrado: {table.concat(migrated, ", ")}`
		)
	end
	local notes = ProfileData.sanitize(profile.Data, Config, Passes.teamSize(profile.Data, Config))
	if #notes > 0 then
		warn(
			`[Slime Mutation Lab] Perfil de {player.UserId} corrigido: {table.concat(notes, ", ")}`
		)
	end

	profile.OnSave:Connect(function()
		if profile:IsActive() then
			profile.Data.lastSeen = os.time()
		end
	end)

	profile.OnSessionEnd:Connect(function()
		if sessions[player] == profile then
			sessions[player] = nil
		end
		for _, listener in releaseListeners do
			listener(player)
		end
		if player.Parent == Players then
			player:Kick("Sessão encerrada: seus dados foram abertos em outro servidor.")
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	applyOffline(profile)
	sessions[player] = profile

	for _, listener in readyListeners do
		listener(player)
	end
end

function DataService.prepareStore()
	store = ProfileStore.New(Constants.DATASTORE_NAME, TEMPLATE)

	if RunService:IsStudio() then
		local deadline = os.clock() + 5
		while ProfileStore.DataStoreState == "NotReady" and os.clock() < deadline do
			task.wait(0.1)
		end
		if ProfileStore.DataStoreState ~= "Access" then
			store = store.Mock
			usingMock = true
			warn(
				"[Slime Mutation Lab] DataStore sem acesso no Studio. "
					.. "Usando ProfileStore.Mock: o progresso desta sessão de Play não é salvo. "
					.. "Para persistir, publique o place e ative Enable Studio Access to API Services."
			)
		end
	end
end

function DataService.bindPlayers()
	if store == nil then
		error("Chame DataService.prepareStore antes de bindPlayers", 2)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		local profile = sessions[player]
		if profile ~= nil and profile:IsActive() then
			profile.Data.lastSeen = os.time()
			profile:EndSession()
		end
	end)
end

return DataService
