--!strict

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DataService = require(script.Parent.Services.DataService)
local Snapshot = require(script.Parent.Snapshot)
local Luck = require(script.Parent.Services.Luck)
local EventService = require(script.Parent.Services.EventService)
local PolicyGate = require(script.Parent.Services.PolicyGate)
local BonusContext = require(script.Parent.Services.BonusContext)
local PushGate = require(script.Parent.Services.PushGate)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Income = require(Shared:WaitForChild("Income")) :: any
local Team = require(Shared:WaitForChild("Team")) :: any
local CosmeticRules = require(Shared:WaitForChild("CosmeticRules")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any
local Rewards = require(Shared:WaitForChild("Rewards")) :: any
local CoinBonus = require(Shared:WaitForChild("CoinBonus")) :: any
local AfkFarm = require(Shared:WaitForChild("AfkFarm")) :: any

local Remotes = {}

local groupRewardText = Rewards.describe(Config, Config.Monetization.group.reward)

-- Rodada 7: o SeasonalService registra quem monta a parte do evento sazonal do
-- snapshot (sem Remotes depender do serviço). Devolve (view ou nil, id ativo ou nil).
local seasonalProvider: ((Player, any) -> (any?, string?))? = nil

function Remotes.setSeasonalProvider(provider: (Player, any) -> (any?, string?))
	seasonalProvider = provider
end

-- Rodada 10: a farm AFK registra quem monta a parte dela do snapshot.
local farmProvider: ((Player, any) -> any)? = nil

function Remotes.setFarmProvider(provider: (Player, any) -> any)
	farmProvider = provider
end

local function coinMult(player: Player, data: any): number
	return CoinBonus.multiplier(data, Config, BonusContext.get(player))
end

local stateEvent: RemoteEvent? = nil
local battleEvent: RemoteEvent? = nil
local tradeEvent: RemoteEvent? = nil

local function ensureFolder(): Folder
	local existing = ReplicatedStorage:FindFirstChild("Remotes")
	if existing ~= nil and existing:IsA("Folder") then
		return existing
	end
	if existing ~= nil then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Remotes"
	folder.Parent = ReplicatedStorage
	return folder
end

local function ensureEvent(folder: Folder, name: string): RemoteEvent
	local existing = folder:FindFirstChild(name)
	if existing ~= nil and existing:IsA("RemoteEvent") then
		return existing
	end
	if existing ~= nil then
		existing:Destroy()
	end
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = folder
	return event
end

function Remotes.hatchEvent(): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local event = folder:WaitForChild("HatchEgg")
	if not event:IsA("RemoteEvent") then
		error("HatchEgg não é RemoteEvent")
	end
	return event
end

function Remotes.event(name: string): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local event = folder:WaitForChild(name)
	if not event:IsA("RemoteEvent") then
		error(`{name} não é RemoteEvent`)
	end
	return event
end

function Remotes.requestStateEvent(): RemoteEvent
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local event = folder:WaitForChild("RequestState")
	if not event:IsA("RemoteEvent") then
		error("RequestState não é RemoteEvent")
	end
	return event
end

-- Acompanhantes = o time de luta (até 3). Vai num atributo do jogador para
-- todos os clientes desenharem os slimes seguindo o dono (sem modelo no servidor).
local function refreshFollowers(player: Player, data: any)
	local fighters = Team.resolve(data.inventory, data.team, Passes.teamSize(data, Config))
	local list = {}
	if data.tutorialDone == true then
		for _, slime in fighters do
			local visual = CosmeticRules.visual(slime, data, Config)
			table.insert(list, {
				s = visual.slimeId,
				a = visual.auraId,
				r = visual.rarityAuraId,
				c = visual.cosmetics,
				t = visual.stars,
				m = visual.mutationId,
				-- Apelido JÁ filtrado pelo TextService (só a versão filtrada é salva).
				n = if type(slime.nickname) == "string" then slime.nickname else "",
			})
		end
	end
	local encoded = HttpService:JSONEncode(list)
	if player:GetAttribute("Acompanhantes") ~= encoded then
		player:SetAttribute("Acompanhantes", encoded)
	end
end

local function sendState(player: Player, message: string?)
	local event = stateEvent
	if event == nil or player.Parent == nil then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	refreshFollowers(player, profile.Data)
	-- Slimedex: toda espécie que já passou pelo inventário fica "vista".
	local data = profile.Data
	if type(data.dex) ~= "table" then
		data.dex = {}
	end
	for _, slime in data.inventory do
		data.dex[slime.slimeId] = true
	end
	local seasonalView, seasonalId = nil, nil
	local provider = seasonalProvider
	if provider ~= nil then
		local ok, view, id = pcall(provider, player, data)
		if ok then
			seasonalView, seasonalId = view, id
		else
			warn(`[Slime Mutation Lab] evento sazonal no snapshot: {tostring(view)}`)
		end
	end
	local farmView = nil
	if farmProvider ~= nil then
		local ok, view = pcall(farmProvider, player, data)
		if ok then
			farmView = view
		end
	end
	local ctx = BonusContext.get(player)
	event:FireClient(player, {
		message = message or "",
		state = Snapshot.build(profile.Data, Config, Luck.multiplier(player), nil, {
			seasonal = seasonalView,
			seasonalId = seasonalId,
			isStudio = RunService:IsStudio(),
			luckBoostSeconds = Luck.boostSeconds(player),
			flaskMult = EventService.flaskMult(),
			breedingMods = EventService.breedingMods(),
			serverLuckSeconds = Luck.serverSeconds(),
			serverLuckBy = ReplicatedStorage:GetAttribute("SorteServidorDe") or "",
			groupRewardText = groupRewardText,
			policy = PolicyGate.get(player),
			-- Rodada 10.
			coinMult = CoinBonus.multiplier(data, Config, ctx),
			coinBonus = CoinBonus.describe(data, Config, ctx),
			friendsInServer = ctx.friends,
			premium = ctx.premium,
			farm = farmView,
		}),
	})
end

-- Rodada 15: no máximo 1 estado completo a cada 0,15 s por jogador
-- (Services/PushGate). Pedidos em loop de um cliente modificado não fazem mais
-- o servidor montar centenas de snapshots por segundo.
local pushGate = PushGate.new(0.15)

function Remotes.push(player: Player, message: string?)
	local decision, delay, text = pushGate:request(player, os.clock(), message)
	if decision == "now" then
		sendState(player, text)
	elseif decision == "schedule" then
		task.delay(delay, function()
			local pending = pushGate:flush(player, os.clock())
			if player.Parent == nil then
				pushGate:forget(player)
				return
			end
			sendState(player, pending)
		end)
	end
end

game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
	pushGate:forget(player)
end)

-- Só moeda e renda. A renda passiva chama isto a cada segundo; o snapshot
-- inteiro só vai quando algo muda de verdade (choca, luta, compra...).
function Remotes.pushCoins(player: Player)
	local event = stateEvent
	if event == nil or player.Parent == nil then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	local data = profile.Data
	event:FireClient(player, {
		coinsOnly = true,
		coins = data.coins,
		incomePerSecond = Income.shelfPerSecond(data, Config, EventService.flaskMult())
			* coinMult(player, data)
			* AfkFarm.flaskFactor(data, Config),
		luckBoostSeconds = Luck.boostSeconds(player),
	})
end

-- Estado da luta em andamento (HP, chance de captura). Leve, a cada rodada.
function Remotes.pushBattle(player: Player, payload: any)
	local event = battleEvent
	if event == nil or player.Parent == nil then
		return
	end
	event:FireClient(player, payload)
end

-- Janela de troca (rodada 5): estado só desta pessoa (TradeService monta).
function Remotes.pushTrade(player: Player, payload: any)
	local event = tradeEvent
	if event == nil or player.Parent == nil then
		return
	end
	event:FireClient(player, payload)
end

function Remotes.start()
	local folder = ensureFolder()
	ensureEvent(folder, "HatchEgg")
	ensureEvent(folder, "RequestState")
	ensureEvent(folder, "FleeBattle")
	ensureEvent(folder, "TutorialHatch")
	ensureEvent(folder, "BuyCosmetic")
	ensureEvent(folder, "EquipCosmetic")
	battleEvent = ensureEvent(folder, "Battle")
	ensureEvent(folder, "AttemptCapture")
	ensureEvent(folder, "BuyCharge")
	ensureEvent(folder, "UpgradeGun")
	ensureEvent(folder, "UpgradeShelf")
	ensureEvent(folder, "SetShelf")
	ensureEvent(folder, "SetTeam")
	ensureEvent(folder, "ReleaseSlime")
	ensureEvent(folder, "Fuse")
	ensureEvent(folder, "CancelFusion")
	-- Rodada 5.
	ensureEvent(folder, "SetNickname")
	ensureEvent(folder, "CollectFlasks")
	ensureEvent(folder, "Incubator")
	ensureEvent(folder, "TradeAction")
	tradeEvent = ensureEvent(folder, "TradeState")
	-- Rodada 6.
	ensureEvent(folder, "Rewards")
	ensureEvent(folder, "Train")
	-- Rodada 7: level up (servidor → cliente), viagem rápida e ações do evento sazonal.
	ensureEvent(folder, "NivelSubiu")
	ensureEvent(folder, "Travel")
	ensureEvent(folder, "EventAction")
	-- Rodada 8: ovos por tier, bolsa, venda, reroll, compras com política e anúncios.
	ensureEvent(folder, "EggAction")
	ensureEvent(folder, "EggOpened")
	ensureEvent(folder, "BagAction")
	ensureEvent(folder, "SellAction")
	ensureEvent(folder, "RerollAction")
	ensureEvent(folder, "RequestPurchase")
	ensureEvent(folder, "Anuncio")
	-- Rodada 10: convite/favorito/notificações, farm AFK e animação de captura.
	ensureEvent(folder, "Engajamento")
	ensureEvent(folder, "FarmAction")
	ensureEvent(folder, "CapturaFx")
	-- Rodada 10 (parte 2): telemetria do cliente (loja aberta, erros de script).
	ensureEvent(folder, "Telemetria")
	ensureEvent(folder, "LabMelhoria")
	-- Rodada 12: pistola (luta à distância e aspirar segurando), laboratório
	-- cheio (aviso com atalhos), dica vista, área nova liberada e raro no bioma.
	ensureEvent(folder, "Pistola")
	ensureEvent(folder, "InventarioCheio")
	ensureEvent(folder, "DicaVista")
	ensureEvent(folder, "ZonaLiberada")
	ensureEvent(folder, "RaroNoBioma")
	-- Só existem no Studio: creditam produto/gamepass sem Robux para testar a loja.
	for _, name in { "SimulatePurchase", "SimulatePass" } do
		local simulate = folder:FindFirstChild(name)
		if RunService:IsStudio() then
			ensureEvent(folder, name)
		elseif simulate ~= nil then
			simulate:Destroy()
		end
	end
	stateEvent = ensureEvent(folder, "State")
end

return Remotes
