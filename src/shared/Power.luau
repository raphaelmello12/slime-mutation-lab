--!strict

-- Poder de combate. Aura não entra: esta função nem lê esse campo.
-- Atributo efetivo = base * (1 + (nível - 1) * crescimento) * raridade * mutações.

local Power = {}

function Power.statMultiplier(rarityId: string, mutationIds: { string }, config: any): number
	local rarity = config.raritiesById[rarityId]
	local total = if rarity ~= nil and type(rarity.statMultiplier) == "number"
		then rarity.statMultiplier
		else 1
	local best = nil
	for _, mutationId in mutationIds do
		local mutation = config.mutationsById[mutationId]
		if mutation ~= nil and (best == nil or (mutation.rank or 0) > (best.rank or 0)) then
			best = mutation
		end
	end
	if best ~= nil and type(best.statMultiplier) == "number" then
		total *= best.statMultiplier
	end
	return total
end

function Power.levelFactor(level: number, growth: number): number
	local safe = if level >= 1 then level else 1
	return 1 + (safe - 1) * growth
end

function Power.effectiveStats(
	base: any,
	level: number,
	rarityId: string,
	mutationIds: { string },
	config: any
): any
	local scale = Power.levelFactor(level, config.Combat.levelGrowth)
		* Power.statMultiplier(rarityId, mutationIds, config)
	return {
		hp = base.hp * scale,
		atk = base.atk * scale,
		def = base.def * scale,
		spd = base.spd * scale,
	}
end

function Power.value(stats: any, weights: any): number
	return math.floor(
		stats.hp * weights.hp
			+ stats.atk * weights.atk
			+ stats.def * weights.def
			+ stats.spd * weights.spd
			+ 1e-6
	)
end

function Power.of(
	base: any,
	level: number,
	rarityId: string,
	mutationIds: { string },
	config: any
): number
	local stats = Power.effectiveStats(base, level, rarityId, mutationIds, config)
	return Power.value(stats, config.Combat.weights)
end

return Power
