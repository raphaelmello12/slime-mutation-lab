--!strict

-- Rodada 8 (parte 0.11): reroll de elemento. Puro (Lune). Números em Config/Reroll.
--
-- slime.rerollWeek / slime.rerollCount = usos na semana UTC atual (custo crescente).
-- data.pendingReroll = { uid, elementId, at } esperando o recibo `reroll_escolher`.
-- data.rerollCredits = recibos pagos ainda não usados.
-- data.rerollLog     = últimos rerolls { at, uid, from, to, paid }.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Quests = loadSibling("Quests")

local Reroll = {}

local function find(data: any, uid: any): any?
	if type(uid) ~= "string" or type(data.inventory) ~= "table" then
		return nil
	end
	for _, slime in data.inventory do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end

local function excluded(config: any, slimeId: string): boolean
	return table.find(config.Reroll.excludedSlimeIds or {}, slimeId) ~= nil
end

-- Espécie equivalente de cada elemento numa raridade: { [elemento] = slimeId }.
-- Só espécies comuns (nada de mutante, evento ou exclusivo); base antes de ápice.
function Reroll.equivalents(config: any, rarityId: string): { [string]: string }
	local map: { [string]: string } = {}
	local function consider(def: any)
		if
			def.rarityId == rarityId
			and def.mutant ~= true
			and def.eventId == nil
			and not excluded(config, def.id)
			and map[def.elementId] == nil
		then
			map[def.elementId] = def.id
		end
	end
	for _, def in config.Slimes do
		consider(def)
	end
	for _, def in config.ApexSlimes or {} do
		consider(def)
	end
	return map
end

-- Elementos para onde o slime pode ir (nunca o atual), em ordem.
function Reroll.targets(config: any, slime: any): { string }
	local def = config.slimesById[slime.slimeId]
	if def == nil then
		return {}
	end
	local list = {}
	for elementId in Reroll.equivalents(config, def.rarityId) do
		if elementId ~= def.elementId then
			table.insert(list, elementId)
		end
	end
	table.sort(list)
	return list
end

function Reroll.weekOf(now: number): number
	return Quests.weekOf(now)
end

-- Usos nesta semana no mesmo slime.
function Reroll.usesThisWeek(slime: any, now: number): number
	if slime.rerollWeek ~= Reroll.weekOf(now) then
		return 0
	end
	return if type(slime.rerollCount) == "number" then slime.rerollCount else 0
end

function Reroll.cost(config: any, slime: any, now: number): number
	local def = config.slimesById[slime.slimeId]
	local base = if def ~= nil then config.Reroll.baseCost[def.rarityId] else nil
	if base == nil then
		return math.huge
	end
	return base * config.Reroll.growth ^ Reroll.usesThisWeek(slime, now)
end

-- Códigos: "missing", "rarity", "exclusive", "no_targets", "same", "bad_element".
local function baseDeny(config: any, slime: any?, elementId: string?): string?
	if slime == nil then
		return "missing"
	end
	local def = config.slimesById[slime.slimeId]
	if def == nil or def.mutant == true or def.eventId ~= nil then
		return "rarity"
	end
	if config.Reroll.rarities[def.rarityId] ~= true then
		return "rarity"
	end
	if excluded(config, slime.slimeId) then
		return "exclusive"
	end
	local targets = Reroll.targets(config, slime)
	if #targets == 0 then
		return "no_targets"
	end
	if elementId ~= nil then
		if elementId == def.elementId then
			return "same"
		end
		if table.find(targets, elementId) == nil then
			return "bad_element"
		end
	end
	return nil
end

-- Reroll aleatório com moedas. Códigos de baseDeny + "not_enough_coins".
function Reroll.randomDeny(data: any, config: any, uid: any, now: number): string?
	local slime = find(data, uid)
	local denial = baseDeny(config, slime, nil)
	if denial ~= nil then
		return denial
	end
	if type(data.coins) ~= "number" or data.coins < Reroll.cost(config, slime, now) then
		return "not_enough_coins"
	end
	return nil
end

-- Pedido pago (escolher o elemento). Mesmos códigos de baseDeny.
function Reroll.chooseDeny(data: any, config: any, uid: any, elementId: any): string?
	if type(elementId) ~= "string" then
		return "bad_element"
	end
	return baseDeny(config, find(data, uid), elementId)
end

-- Chances do reroll aleatório (uniforme entre os outros elementos).
function Reroll.odds(config: any, slime: any): { any }
	local targets = Reroll.targets(config, slime)
	local rows = {}
	for _, elementId in targets do
		local def = config.slimesById[slime.slimeId]
		local map = Reroll.equivalents(config, def.rarityId)
		table.insert(rows, {
			elementId = elementId,
			slimeId = map[elementId],
			probability = 1 / #targets,
		})
	end
	return rows
end

-- Troca a espécie mantendo tudo do slime. Devolve a linha do log.
local function apply(
	data: any,
	config: any,
	slime: any,
	elementId: string,
	now: number,
	paid: boolean
): any
	local def = config.slimesById[slime.slimeId]
	local target = Reroll.equivalents(config, def.rarityId)[elementId]
	local from = slime.slimeId
	slime.slimeId = target
	local lock = if type(config.Trading) == "table" then config.Trading.lockSeconds or 0 else 0
	slime.tradeLockedUntil = math.max(slime.tradeLockedUntil or 0, now + lock)
	local entry = { at = now, uid = slime.uid, from = from, to = target, paid = paid }
	if type(data.rerollLog) ~= "table" then
		data.rerollLog = {}
	end
	table.insert(data.rerollLog, 1, entry)
	while #data.rerollLog > (config.Reroll.logLimit or 30) do
		table.remove(data.rerollLog)
	end
	if type(data.dex) == "table" then
		data.dex[target] = true
	end
	return entry
end

-- Reroll aleatório (chame depois de randomDeny == nil).
function Reroll.random(data: any, config: any, uid: string, now: number, rng: () -> number): any
	local slime = find(data, uid) :: any
	local cost = Reroll.cost(config, slime, now)
	local targets = Reroll.targets(config, slime)
	local index = math.clamp(math.floor(rng() * #targets) + 1, 1, #targets)
	data.coins -= cost
	slime.rerollCount = Reroll.usesThisWeek(slime, now) + 1
	slime.rerollWeek = Reroll.weekOf(now)
	local entry = apply(data, config, slime, targets[index], now, false)
	entry.cost = cost
	return entry
end

-- Guarda o pedido pago (antes de abrir a compra).
function Reroll.setPending(data: any, uid: string, elementId: string, now: number)
	data.pendingReroll = { uid = uid, elementId = elementId, at = now }
end

-- Depois do recibo salvo: usa 1 crédito no pedido pendente. Devolve a linha do
-- log ou (nil, código). Códigos: "no_pending", "expired", "no_credit" + baseDeny.
-- Pedido inválido/vencido NÃO gasta o crédito (fica para o próximo pedido).
function Reroll.applyPaid(data: any, config: any, now: number): (any?, string?)
	local pending = data.pendingReroll
	local credits = if type(data.rerollCredits) == "number" then data.rerollCredits else 0
	if credits <= 0 then
		return nil, "no_credit"
	end
	if type(pending) ~= "table" then
		return nil, "no_pending"
	end
	if now - (pending.at or 0) > config.Reroll.pendingSeconds then
		data.pendingReroll = nil
		return nil, "expired"
	end
	local denial = Reroll.chooseDeny(data, config, pending.uid, pending.elementId)
	if denial ~= nil then
		data.pendingReroll = nil
		return nil, denial
	end
	data.rerollCredits = credits - 1
	data.pendingReroll = nil
	return apply(data, config, find(data, pending.uid), pending.elementId, now, true), nil
end

return Reroll
