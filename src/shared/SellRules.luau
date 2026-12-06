--!strict

-- Rodada 8 (parte 0.8): vender slimes ao NPC Comprador. Puro (Lune).
-- Números em Config/Selling.
--
-- Nunca vende: favorito, bloqueado, acompanhante equipado (time de luta) e,
-- sem confirmação explícita, o último exemplar de uma espécie.
-- Rodada 12 (playtest): a trava de 24 h da TROCA bloqueava a venda de todo
-- slime recém-capturado ou chocado; com o laboratório cheio de capturas novas,
-- nada podia ser vendido. Agora a trava só vale para slime comprado com Robux
-- (`paid`/`paidRandom`), para Robux não virar moedas na hora. Vende também do
-- Depósito (data.depot).

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Potential = loadSibling("Potential")
local Storage = loadSibling("Storage")
local PlayerLevel = loadSibling("PlayerLevel")
local CoinRewards = loadSibling("CoinRewards")

local SellRules = {}

local function stars(slime: any): number
	return if type(slime.stars) == "number" then slime.stars else 0
end

-- Preço de venda (moedas inteiras).
-- Rodada 13: `playerLevel` (opcional, padrão 1) multiplica o preço:
-- Config/Economy.sellLevel (+1% por nível, até ×1,5).
function SellRules.price(config: any, slime: any, playerLevel: number?): number
	local rules = config.Selling
	local def = config.slimesById[slime.slimeId]
	if def == nil then
		return 0
	end
	local base = rules.baseByRarity[def.rarityId] or 0
	local avg = Potential.average(Potential.of(slime))
	local ivMult = rules.ivMin + (rules.ivMax - rules.ivMin) * math.clamp(avg, 0, 100) / 100
	local value = base * rules.starBase ^ stars(slime) * ivMult
	if type(slime.auraId) == "string" and slime.auraId ~= "" then
		value *= rules.auraMult[slime.auraId] or 1
	end
	if def.mutant == true then
		value *= rules.mutantMult
	end
	if type(slime.mutations) == "table" and #slime.mutations > 0 then
		value *= rules.mutationMult
	end
	value *= CoinRewards.sellLevelMult(config, playerLevel)
	return math.floor(value)
end

-- true se a venda pede a confirmação extra (Épico+, aura ou IV alto).
function SellRules.needsWarning(config: any, slime: any): boolean
	local rules = config.Selling
	local def = config.slimesById[slime.slimeId]
	if def == nil then
		return false
	end
	local rarity = config.raritiesById[def.rarityId]
	local warnRarity = config.raritiesById[rules.warnRarity]
	if rarity ~= nil and warnRarity ~= nil and rarity.order >= warnRarity.order then
		return true
	end
	if type(slime.auraId) == "string" and slime.auraId ~= "" then
		return true
	end
	return Potential.average(Potential.of(slime)) >= rules.warnIvAverage
end

local function inTeam(data: any, uid: string): boolean
	return type(data.team) == "table" and table.find(data.team, uid) ~= nil
end

-- Por que este slime não pode ser vendido (nil = pode).
-- Códigos: "missing", "favorite", "locked", "team", "trade_lock", "incubating".
function SellRules.slimeDeny(data: any, slime: any?, now: number, fighters: { string }?): string?
	if slime == nil then
		return "missing"
	end
	if slime.favorite == true then
		return "favorite"
	end
	if slime.locked == true then
		return "locked"
	end
	if inTeam(data, slime.uid) or (fighters ~= nil and table.find(fighters, slime.uid) ~= nil) then
		return "team"
	end
	if
		(slime.paid == true or slime.paidRandom == true)
		and type(slime.tradeLockedUntil) == "number"
		and slime.tradeLockedUntil > now
	then
		return "trade_lock"
	end
	return nil
end

-- Todos os slimes do jogador (laboratório e Depósito).
local function allSlimes(data: any): { any }
	local rows = {}
	for _, key in { "inventory", "depot" } do
		if type(data[key]) == "table" then
			for _, slime in data[key] do
				table.insert(rows, slime)
			end
		end
	end
	return rows
end
SellRules.allSlimes = allSlimes

-- Espécies cujo ÚLTIMO exemplar sairia com essa venda.
function SellRules.lastOfSpecies(data: any, uids: { string }): { string }
	local selling: { [string]: boolean } = {}
	for _, uid in uids do
		selling[uid] = true
	end
	local remaining: { [string]: number } = {}
	local touched: { [string]: boolean } = {}
	for _, slime in allSlimes(data) do
		if selling[slime.uid] then
			touched[slime.slimeId] = true
		else
			remaining[slime.slimeId] = (remaining[slime.slimeId] or 0) + 1
		end
	end
	local list = {}
	for slimeId in touched do
		if (remaining[slimeId] or 0) == 0 then
			table.insert(list, slimeId)
		end
	end
	table.sort(list)
	return list
end

-- Filtro da venda em massa: { rarityIds = {..}?, maxStars = n?, maxIv = n?,
-- elementId = s?, noAura = bool? }. Devolve os uids vendáveis que batem.
function SellRules.filter(
	data: any,
	config: any,
	filter: any,
	now: number,
	fighters: { string }?
): { string }
	local list = {}
	if type(filter) ~= "table" then
		return list
	end
	for _, slime in allSlimes(data) do
		local def = config.slimesById[slime.slimeId]
		local ok = def ~= nil and SellRules.slimeDeny(data, slime, now, fighters) == nil
		if ok and type(filter.rarityIds) == "table" then
			ok = table.find(filter.rarityIds, def.rarityId) ~= nil
		end
		if ok and type(filter.maxStars) == "number" then
			ok = stars(slime) <= filter.maxStars
		end
		if ok and type(filter.maxIv) == "number" then
			ok = Potential.average(Potential.of(slime)) < filter.maxIv
		end
		if ok and type(filter.elementId) == "string" and filter.elementId ~= "" then
			ok = def.elementId == filter.elementId
		end
		if ok and filter.noAura == true then
			ok = type(slime.auraId) ~= "string" or slime.auraId == ""
		end
		if ok then
			table.insert(list, slime.uid)
			if #list >= config.Selling.maxBulk then
				break
			end
		end
	end
	return list
end

-- Cotação: total, quantos, avisos. Códigos de recusa: "empty", "too_many",
-- "duplicate", "last_slime", + códigos de slimeDeny (com o uid).
function SellRules.quote(data: any, config: any, uids: any, now: number, fighters: { string }?): any
	if type(uids) ~= "table" or #uids == 0 then
		return { denial = "empty" }
	end
	if #uids > config.Selling.maxBulk then
		return { denial = "too_many" }
	end
	local byUid: { [string]: any } = {}
	local inLab: { [string]: boolean } = {}
	for _, slime in data.inventory do
		byUid[slime.uid] = slime
		inLab[slime.uid] = true
	end
	for _, slime in (if type(data.depot) == "table" then data.depot else {}) do
		byUid[slime.uid] = slime
	end
	local fromLab = 0
	local level = PlayerLevel.of(data, config)
	local seen: { [string]: boolean } = {}
	local total, warn = 0, false
	for _, uid in uids do
		if type(uid) ~= "string" or seen[uid] then
			return { denial = "duplicate" }
		end
		seen[uid] = true
		local slime = byUid[uid]
		local denial = SellRules.slimeDeny(data, slime, now, fighters)
		if denial ~= nil then
			return { denial = denial, uid = uid }
		end
		total += SellRules.price(config, slime, level)
		warn = warn or SellRules.needsWarning(config, slime)
		if inLab[uid] then
			fromLab += 1
		end
	end
	if #data.inventory - fromLab < 1 then
		return { denial = "last_slime" }
	end
	return {
		total = total,
		count = #uids,
		warn = warn,
		lastSpecies = SellRules.lastOfSpecies(data, uids),
	}
end

-- Vende (chame com a cotação sem recusa e as confirmações já feitas).
-- `confirmLast` precisa ser true se a venda leva o último exemplar de alguma espécie.
-- Códigos extras: "confirm_last", "confirm_warn".
function SellRules.sell(
	data: any,
	config: any,
	uids: { string },
	now: number,
	options: { confirmLast: boolean?, confirmWarn: boolean?, fighters: { string }? }
): (string?, number)
	local quote = SellRules.quote(data, config, uids, now, options.fighters)
	if quote.denial ~= nil then
		return quote.denial, 0
	end
	if #quote.lastSpecies > 0 and options.confirmLast ~= true then
		return "confirm_last", 0
	end
	if quote.warn and options.confirmWarn ~= true then
		return "confirm_warn", 0
	end
	Storage.removeMany(data, uids)
	data.coins = (data.coins or 0) + quote.total
	return nil, quote.total
end

return SellRules
