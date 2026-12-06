--!strict

-- Renda passiva. Se o slime tiver várias mutações salvas, só a de maior rank conta.
-- Rodada 7: slime não tem nível no v1 (as estrelas entram na renda da prateleira).

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local LabUpgrades = loadSibling("LabUpgrades")

local Income = {}

function Income.mutationMultiplier(
	mutationIds: { string },
	mutationsById: { [string]: any }
): number
	local best = nil
	for _, mutationId in mutationIds do
		local mutation = mutationsById[mutationId]
		if mutation == nil then
			error(`Mutação desconhecida "{mutationId}"`, 2)
		end
		if best == nil or (mutation.rank or 0) > (best.rank or 0) then
			best = mutation
		end
	end
	return if best ~= nil then best.multiplier else 1
end

function Income.slimePerSecond(
	slime: any,
	slimesById: { [string]: any },
	mutationsById: { [string]: any }
): number
	local definition = slimesById[slime.slimeId]
	if definition == nil then
		error(`Slime desconhecido "{tostring(slime.slimeId)}"`, 2)
	end
	return definition.baseIncome * Income.mutationMultiplier(slime.mutations, mutationsById)
end

function Income.perSecond(
	inventory: { any },
	slimesById: { [string]: any },
	mutationsById: { [string]: any }
): number
	local total = 0
	for _, slime in inventory do
		total += Income.slimePerSecond(slime, slimesById, mutationsById)
	end
	return total
end

-- Segundos que realmente geram moeda offline. Tempo negativo vira zero.
function Income.cappedSeconds(elapsed: number, cap: number): number
	if cap < 0 then
		error("O limite offline não pode ser negativo", 2)
	end
	if elapsed <= 0 then
		return 0
	end
	return math.min(elapsed, cap)
end

-- Soma renda fracionária e devolve as moedas inteiras a creditar + o resto.
function Income.grant(remainder: number, ratePerSecond: number, seconds: number): (number, number)
	if seconds < 0 then
		error("Segundos negativos", 2)
	end
	if ratePerSecond < 0 then
		error("Renda negativa", 2)
	end
	if remainder < 0 then
		remainder = 0
	end

	local accrued = remainder + (ratePerSecond * seconds)
	local whole = math.floor(accrued + 1e-8)
	if whole < 0 then
		whole = 0
	end
	local leftover = accrued - whole
	if leftover < 0 then
		leftover = 0
	end
	return whole, leftover
end

-- Frascos que rendem (rodada 5) ----------------------------------------------
-- Só slimes expostos na prateleira rendem: perMinute da raridade × estrelas × mutação.

function Income.flaskPerMinute(slime: any, config: any): number
	local definition = config.slimesById[slime.slimeId]
	if definition == nil then
		return 0
	end
	local flasks = config.Flasks
	local base = if type(flasks) == "table" and type(flasks.perMinute) == "table"
		then flasks.perMinute[definition.rarityId] or 0
		else 0
	local stars = if type(slime.stars) == "number" then slime.stars else 0
	local starBonus = if type(flasks) == "table" then flasks.starBonus or 0 else 0
	local mutations = if type(slime.mutations) == "table" then slime.mutations else {}
	return base
		* (1 + starBonus * stars)
		* Income.mutationMultiplier(mutations, config.mutationsById)
end

-- Moedas por segundo da prateleira inteira (× multiplicador de evento).
function Income.shelfPerSecond(data: any, config: any, multiplier: number?): number
	if type(data.shelf) ~= "table" or type(data.inventory) ~= "table" then
		return 0
	end
	local byUid: { [string]: any } = {}
	for _, slime in data.inventory do
		byUid[slime.uid] = slime
	end
	local total = 0
	local counted: { [string]: boolean } = {}
	for _, uid in data.shelf do
		local slime = if type(uid) == "string" then byUid[uid] else nil
		if slime ~= nil and not counted[uid] then
			counted[uid] = true
			total += Income.flaskPerMinute(slime, config)
		end
	end
	-- Rodada 10: Destilador de Frascos (melhoria do laboratório).
	return total / 60 * (multiplier or 1) * LabUpgrades.flaskMult(data, config)
end

-- Renda offline dos frascos: (moedas inteiras, resto) para `elapsed` segundos.
function Income.offlineFlasks(data: any, config: any, elapsed: number): (number, number)
	local flasks = config.Flasks or {}
	local seconds = Income.cappedSeconds(elapsed, flasks.offlineCapSeconds or 0)
	local rate = Income.shelfPerSecond(data, config) * (flasks.offlineFactor or 1)
	return Income.grant(0, rate, seconds)
end

return Income
