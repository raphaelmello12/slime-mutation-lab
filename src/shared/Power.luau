--!strict

-- Poder de combate. Aura não entra: esta função nem lê esse campo.
-- Atributo efetivo = base * (1 + dificuldade * crescimento) * raridade * mutações * IV.
-- Rodada 7: slime NÃO tem nível no v1 (as estrelas fazem esse papel). `difficulty` só
-- existe para inimigos de NPC (selvagem por zona, chefe, treinador); slime do jogador = 0.
-- Estrelas (fusão) multiplicam HP, Ataque e Poder Elemental: 1 + statPerStar × estrelas.
-- IV (rodada 6): cada atributo × (1 + bonusAtMax × IV/100). Sem IV = 50 (neutro).

local function load(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Potential = load("Potential")

local Power = {}

Power.STATS = Potential.STATS
-- Atributos que as estrelas aumentam.
Power.STARRED = { hp = true, atk = true, spAtk = true }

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

-- Fator da dificuldade de um inimigo de NPC (0 = neutro, igual ao slime do jogador).
function Power.difficultyFactor(difficulty: number?, growth: number): number
	local safe = if type(difficulty) == "number" and difficulty > 0 then difficulty else 0
	return 1 + safe * growth
end

-- Bônus linear das estrelas (HP e ATK). 0 estrelas = 1.
function Power.starFactor(rarityId: string, stars: number?, config: any): number
	local count = if type(stars) == "number" then math.max(0, stars) else 0
	if count == 0 or type(config.Fusion) ~= "table" then
		return 1
	end
	local entry = config.Fusion.byRarity[rarityId]
	local perStar = if entry ~= nil and type(entry.statPerStar) == "number"
		then entry.statPerStar
		else 0
	return 1 + perStar * count
end

function Power.effectiveStats(
	base: any,
	difficulty: number?,
	rarityId: string,
	mutationIds: { string },
	config: any,
	stars: number?,
	ivs: any?
): any
	local scale = Power.difficultyFactor(difficulty, config.Combat.difficultyGrowth)
		* Power.statMultiplier(rarityId, mutationIds, config)
	local starred = scale * Power.starFactor(rarityId, stars, config)
	local result = {}
	for _, stat in Power.STATS do
		local baseValue = base[stat]
		if type(baseValue) ~= "number" then
			-- Config antiga (4 atributos): Poder/Resistência Elemental espelham ATK/DEF.
			baseValue = if stat == "spAtk" then base.atk elseif stat == "spDef" then base.def else 0
		end
		local iv = if type(ivs) == "table" then ivs[stat] else nil
		result[stat] = baseValue
			* (if Power.STARRED[stat] then starred else scale)
			* Potential.factor(config, iv)
	end
	return result
end

function Power.value(stats: any, weights: any): number
	local total = 0
	for _, stat in Power.STATS do
		total += (stats[stat] or 0) * (weights[stat] or 0)
	end
	return math.floor(total + 1e-6)
end

function Power.of(
	base: any,
	difficulty: number?,
	rarityId: string,
	mutationIds: { string },
	config: any,
	stars: number?,
	ivs: any?
): number
	local stats = Power.effectiveStats(base, difficulty, rarityId, mutationIds, config, stars, ivs)
	return Power.value(stats, config.Combat.weights)
end

return Power
