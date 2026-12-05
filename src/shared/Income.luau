--!strict

-- Renda passiva. Se o slime tiver várias mutações salvas, só a de maior rank conta.
-- Nível entra como fator linear (fusão, mais tarde, só aumenta `level`).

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
	local level = slime.level
	if type(level) ~= "number" or level < 1 then
		level = 1
	end
	return definition.baseIncome * Income.mutationMultiplier(slime.mutations, mutationsById) * level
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

return Income
