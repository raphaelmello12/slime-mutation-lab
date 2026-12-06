--!strict

-- Rodada 8 (parte 0.1/0.7): ovos por tier. Regras em shared/EggRules.
-- Remote "EggAction"(ação, ...):
--   "open"   (chave, quantidade 1/3/8) → sorteia TUDO no servidor, depois manda
--            os resultados no remote "EggOpened" para a animação (pular nunca
--            muda o resultado).
--   "expand" → +espaço no inventário de ovos (moedas).
-- Fontes grátis: selvagem derrotado (Básico/Bioma) e Ovo de Chefe 1x/dia/chefe.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Luck = require(script.Parent.Luck)
local Progress = require(script.Parent.Progress)
local Economy = require(script.Parent.Economy)
local PolicyGate = require(script.Parent.PolicyGate)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local EggRules = require(Shared:WaitForChild("EggRules")) :: any

local EggService = {}

local limiter = RateLimiter.new(4, 2)
local random = Random.new()
local announceHandler: ((Player, any, string) -> ())? = nil

local DENIAL: { [string]: string } = {
	unknown = "Ovo desconhecido.",
	bad_count = "Abra 1, 3 ou 8 de uma vez.",
	no_eggs = "Você não tem ovos suficientes desse tipo.",
	inventory_full = "Laboratório cheio: venda, solte ou guarde slimes no Depósito antes de chocar.",
	max = "O inventário de ovos já está no máximo.",
	not_enough_coins = "Moedas insuficientes.",
}

function EggService.setAnnounceHandler(handler: (Player, any, string) -> ())
	announceHandler = handler
end

local function nextNumber(): number
	return random:NextNumber()
end

local function makeUid(): string
	return HttpService:GenerateGUID(false)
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

local function open(player: Player, data: any, key: any, count: any)
	if data.tutorialDone ~= true then
		Remotes.push(player, "Termine o tutorial antes de chocar ovos.")
		return
	end
	-- Rodada 9 (auditoria S3): Ovo Premium é item aleatório pago; em região
	-- restrita não abre (nem comprado por fora da loja).
	if key == "premium" and PolicyGate.get(player).paidRandomRestricted == true then
		Remotes.push(player, "O Ovo Premium não está disponível na sua região.")
		return
	end
	local denial = EggRules.openDeny(data, Config, key, count)
	if denial ~= nil then
		if denial == "inventory_full" then
			-- Rodada 12: aviso com atalhos (vender, soltar, Depósito, mais espaço).
			Remotes.event("InventarioCheio"):FireClient(player, {
				source = "egg",
				used = #data.inventory,
				max = data.maxSlots,
				depotUsed = if type(data.depot) == "table" then #data.depot else 0,
				depotMax = Config.Storage.depotSlots,
			})
		end
		Remotes.push(player, DENIAL[denial] or "Não foi possível chocar.")
		return
	end
	local results = EggRules.open(
		data,
		Config,
		key,
		count,
		Luck.multiplier(player),
		nextNumber,
		makeUid,
		os.time()
	)
	data.stats.hatches = (data.stats.hatches or 0) + count
	for _, row in results do
		Progress.record(
			player,
			"hatch",
			{ slimeId = row.slimeId, rarityId = row.rarityId, ivs = row.ivs }
		)
	end
	Remotes.event("EggOpened"):FireClient(player, { key = key, results = results })
	Remotes.push(player, nil)
	-- O anúncio sai depois do tempo da animação mais longa, para não estragar a surpresa.
	local handler = announceHandler
	if handler ~= nil then
		task.delay(3, function()
			for _, row in results do
				handler(player, row, "chocou")
			end
		end)
	end
end

local function expand(player: Player, data: any)
	local denial, cost = EggRules.expand(data, Config)
	if denial ~= nil then
		Remotes.push(player, DENIAL[denial] or "Não foi possível expandir.")
		return
	end
	Economy.spent(player, data, cost, "espaco_ovos", "Shop")
	Remotes.push(
		player,
		`Inventário de ovos: {EggRules.bagMax(data, Config)} espaços (-{cost} moedas).`
	)
end

local function onBattleWin(player: Player, info: any)
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	local data = profile.Data
	local encounter = Config.encountersById[info.encounterId or ""]
	if encounter == nil then
		return
	end
	if info.kind == "wild" then
		local gained = {}
		for _, key in EggRules.wildDrops(Config, encounter.zoneId, nextNumber) do
			if EggRules.add(data, Config, key, 1) > 0 then
				table.insert(gained, key)
			else
				Remotes.push(player, "Caiu um ovo, mas o inventário de ovos está cheio!")
			end
		end
		for _, key in gained do
			local tier, biomeId = EggRules.parse(Config, key)
			local biome = if biomeId ~= nil then EggRules.biome(Config, biomeId) else nil
			local name = if biome ~= nil
				then `{tier.displayName} ({biome.displayName})`
				else tier.displayName
			Remotes.push(player, `🥚 Drop: {name}!`)
		end
	elseif info.kind == "boss" then
		local denial = EggRules.claimBossEgg(data, Config, encounter.id, os.time())
		if denial == nil then
			Remotes.push(player, `🥚 Ovo de Chefe garantido de hoje ({encounter.displayName})!`)
		elseif denial == "bag_full" then
			Remotes.push(
				player,
				"Ovo de Chefe não coube: abra espaço no inventário de ovos e vença de novo hoje."
			)
		end
	end
end

function EggService.start()
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
	Progress.listen(function(player, kind, info)
		if kind == "battle_win" then
			onBattleWin(player, info)
		end
	end)
	Remotes.event("EggAction").OnServerEvent
		:Connect(function(player: Player, action: any, a: any, b: any)
			if type(action) ~= "string" then
				return
			end
			local data = activeData(player)
			if data == nil then
				return
			end
			if action == "open" then
				open(player, data, a, b)
			elseif action == "expand" then
				expand(player, data)
			end
		end)
end

return EggService
