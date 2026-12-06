--!strict

-- A choca inteira acontece no servidor. O cliente só manda o id do ovo.
-- Não há yield entre a validação e a escrita, então um remote spamado
-- não gasta a mesma moeda duas vezes.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Luck = require(script.Parent.Luck)
local Remotes = require(script.Parent.Parent.Remotes)
local Progress = require(script.Parent.Progress)
local Economy = require(script.Parent.Economy)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local HatchRoll = require(Shared:WaitForChild("HatchRoll")) :: any
local HatchRules = require(Shared:WaitForChild("HatchRules")) :: any
local Potential = require(Shared:WaitForChild("Potential")) :: any

local DENIAL_MESSAGE: { [string]: string } = {
	unknown_egg = "Ovo desconhecido.",
	locked_zone = "Essa zona ainda está bloqueada.",
	inventory_full = "O laboratório está cheio.",
	not_enough_coins = "Moedas insuficientes.",
}

local HatchService = {}

local random = Random.new()
local preparedByEgg: { [string]: any } = {}
local pityFloors: { any } = {}
local hatchLimiter =
	RateLimiter.new(Constants.HATCH_RATE_LIMIT, Constants.HATCH_RATE_WINDOW_SECONDS)

local function nextNumber(): number
	return random:NextNumber()
end

local function describe(
	result: { slimeId: string, rarityId: string, mutations: { string } }
): string
	local slime = Config.slimesById[result.slimeId]
	local rarity = Config.raritiesById[result.rarityId]
	local slimeName = if slime ~= nil then slime.displayName else result.slimeId
	local rarityName = if rarity ~= nil then rarity.displayName else result.rarityId
	if #result.mutations == 0 then
		return `Nasceu {slimeName} ({rarityName}).`
	end

	local names: { string } = {}
	for _, mutationId in result.mutations do
		local mutation = Config.mutationsById[mutationId]
		table.insert(names, if mutation ~= nil then mutation.displayName else mutationId)
	end
	return `Nasceu {slimeName} ({rarityName}) · {table.concat(names, ", ")}.`
end

local function hatch(player: Player, eggId: any)
	if not hatchLimiter:allow(player, os.clock()) then
		Remotes.push(player, "Muitas tentativas. Espere um instante.")
		return
	end
	if type(eggId) ~= "string" or eggId == "" or #eggId > 64 then
		Remotes.push(player, "Pedido inválido.")
		return
	end

	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		Remotes.push(player, "Dados ainda carregando.")
		return
	end

	local egg = Config.eggsById[eggId]
	if egg == nil then
		Remotes.push(player, DENIAL_MESSAGE.unknown_egg)
		return
	end

	local data = profile.Data
	if data.tutorialDone ~= true then
		Remotes.push(player, "Escolha o elemento do seu primeiro ovo no painel da incubadora.")
		return
	end
	local tokens = 0
	if type(data.eggTokens) == "table" and type(data.eggTokens[egg.id]) == "number" then
		tokens = data.eggTokens[egg.id]
	end
	local denial = HatchRules.deny({
		coins = data.coins,
		inventoryCount = #data.inventory,
		maxSlots = data.maxSlots,
		unlockedZones = data.unlockedZones,
		eggTokens = tokens,
		egg = {
			cost = egg.cost,
			zoneId = egg.zoneId,
		},
	})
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
		Remotes.push(player, DENIAL_MESSAGE[denial] or "Não foi possível chocar.")
		return
	end

	local prepared = preparedByEgg[egg.id]
	if type(data.hatchPity) ~= "table" then
		data.hatchPity = {}
	end
	if tokens > 0 then
		data.eggTokens[egg.id] = tokens - 1
	else
		data.coins -= egg.cost
		Economy.spent(player, data, egg.cost, egg.id, "Shop")
	end
	local result = HatchRoll.roll(
		prepared,
		Config.Mutations,
		Luck.multiplier(player),
		nextNumber,
		data.hatchPity,
		pityFloors
	)
	if result.pity ~= nil then
		data.hatchPity = result.pity
	end
	table.insert(data.inventory, {
		uid = HttpService:GenerateGUID(false),
		slimeId = result.slimeId,
		mutations = result.mutations,
		obtainedAt = os.time(),
		auraId = "",
		-- Todo slime do laboratório vive num frasco, então o chocado também pode ir à prateleira.
		inFlask = true,
		stars = 0,
		ivs = Potential.roll(Config, nextNumber),
		-- Rodada 5: recém-chocado não pode ser trocado por um tempo.
		tradeLockedUntil = os.time() + (Config.Trading.lockSeconds or 0),
	})
	data.stats.hatches += 1
	Progress.record(player, "hatch", {
		slimeId = result.slimeId,
		ivs = data.inventory[#data.inventory].ivs,
	})
	Remotes.push(player, describe(result))
end

function HatchService.start()
	for _, rarity in Config.Rarities do
		if type(rarity.hatchPity) == "number" and rarity.hatchPity > 0 then
			table.insert(pityFloors, {
				id = rarity.id,
				order = rarity.order,
				hatchPity = rarity.hatchPity,
			})
		end
	end
	for _, egg in Config.Eggs do
		local zone = Config.zonesById[egg.zoneId]
		local weights = if zone ~= nil then zone.rarityWeights else nil
		preparedByEgg[egg.id] = HatchRoll.prepare(egg, Config.slimesById, Config.Rarities, weights)
	end

	DataService.onPlayerReleasing(function(player)
		hatchLimiter:forget(player)
	end)

	Remotes.hatchEvent().OnServerEvent:Connect(function(player: Player, eggId: any)
		hatch(player, eggId)
	end)
end

return HatchService
