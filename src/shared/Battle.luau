--!strict

-- Luta automática. O mesmo seed gera o mesmo log.
-- Dano mínimo 1, então a luta termina. Aura não entra nos atributos.

local function load(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Power = load("Power")
local TypeChart = load("TypeChart")
local RNG = load("RNG")

local Battle = {}

function Battle.damage(
	atk: number,
	def: number,
	typeMultiplier: number,
	variance: number,
	defenseFactor: number
): number
	local mitigated = atk * typeMultiplier * variance - def * defenseFactor
	return math.max(1, math.floor(mitigated))
end

local function makeUnit(source: any, config: any): any
	local stats = Power.effectiveStats(
		source.baseStats,
		source.level,
		source.rarityId,
		source.mutationIds,
		config
	)
	return {
		key = source.key,
		name = source.name,
		elementId = source.elementId,
		side = source.side,
		capturable = source.capturable == true,
		atk = stats.atk,
		def = stats.def,
		spd = stats.spd,
		maxHp = math.max(1, stats.hp),
		hp = math.max(1, stats.hp),
		poder = Power.value(stats, config.Combat.weights),
	}
end

function Battle.fighterFromSlime(instance: any, config: any, key: string): any
	local definition = config.slimesById[instance.slimeId]
	return {
		key = key,
		name = definition.displayName,
		elementId = definition.elementId,
		level = instance.level,
		rarityId = definition.rarityId,
		mutationIds = instance.mutations,
		baseStats = definition.baseStats,
		side = "player",
		capturable = false,
	}
end

function Battle.teamFromInventory(inventory: { any }, config: any): { any }
	local team = {}
	local limit = config.Combat.teamSize
	for index, slime in inventory do
		if #team >= limit then
			break
		end
		table.insert(team, Battle.fighterFromSlime(slime, config, `p{index}`))
	end
	return team
end

function Battle.wildFighter(slimeId: string, level: number, config: any): any
	local definition = config.slimesById[slimeId]
	return {
		key = "wild",
		name = definition.displayName,
		elementId = definition.elementId,
		level = level,
		rarityId = definition.rarityId,
		mutationIds = {},
		baseStats = definition.baseStats,
		side = "enemy",
		capturable = true,
	}
end

function Battle.bossFighter(encounter: any): any
	return {
		key = "boss",
		name = encounter.displayName,
		elementId = encounter.elementId,
		level = encounter.level,
		rarityId = encounter.rarityId,
		mutationIds = {},
		baseStats = encounter.baseStats,
		side = "enemy",
		capturable = false,
	}
end

local function living(units: { any }): { any }
	local alive = {}
	for _, unit in units do
		if unit.hp > 0 then
			table.insert(alive, unit)
		end
	end
	return alive
end

local function bySpeed(a: any, b: any): boolean
	if a.spd ~= b.spd then
		return a.spd > b.spd
	end
	return a.key < b.key
end

local function byWound(a: any, b: any): boolean
	local aRatio = a.hp / a.maxHp
	local bRatio = b.hp / b.maxHp
	if aRatio ~= bRatio then
		return aRatio < bRatio
	end
	return a.key < b.key
end

local function hpSum(units: { any }): number
	local total = 0
	for _, unit in units do
		total += unit.hp
	end
	return total
end

function Battle.resolve(playerTeam: { any }, enemyTeam: { any }, seed: number, config: any): any
	local players = {}
	local enemies = {}
	local poderPlayer = 0
	local poderEnemy = 0
	for _, fighter in playerTeam do
		local unit = makeUnit(fighter, config)
		poderPlayer += unit.poder
		table.insert(players, unit)
	end
	for _, fighter in enemyTeam do
		local unit = makeUnit(fighter, config)
		poderEnemy += unit.poder
		table.insert(enemies, unit)
	end

	local combat = config.Combat
	local rng = RNG.makeStream(seed)
	local log = {}
	local captureHpFraction = 1
	local rounds = 0

	while rounds < combat.maxTurns and #living(players) > 0 and #living(enemies) > 0 do
		rounds += 1
		local actors = {}
		for _, unit in living(players) do
			table.insert(actors, unit)
		end
		for _, unit in living(enemies) do
			table.insert(actors, unit)
		end
		table.sort(actors, bySpeed)

		for _, actor in actors do
			if actor.hp <= 0 then
				continue
			end
			local foes = if actor.side == "player" then living(enemies) else living(players)
			if #foes == 0 then
				break
			end
			table.sort(foes, byWound)
			local target = foes[1]
			local fractionBefore = target.hp / target.maxHp
			local spread = combat.varianceMax - combat.varianceMin
			local variance = combat.varianceMin + rng() * spread
			local typeMultiplier =
				TypeChart.multiplier(config.TypeChart, actor.elementId, target.elementId)
			local amount =
				Battle.damage(actor.atk, target.def, typeMultiplier, variance, combat.defenseFactor)
			target.hp = math.max(0, target.hp - amount)
			if target.capturable and target.hp <= 0 then
				captureHpFraction = fractionBefore
			end
			table.insert(
				log,
				`{actor.name} causa {amount} em {target.name} (x{string.format(
					"%.2f",
					typeMultiplier
				)}).`
			)
		end
	end

	local playersAlive = #living(players) > 0
	local enemiesAlive = #living(enemies) > 0
	local timedOut = playersAlive == enemiesAlive
	local playerWins = (playersAlive and not enemiesAlive)
		or (timedOut and hpSum(players) > hpSum(enemies))
	local winner = if playerWins then "player" else "enemy"

	if enemiesAlive then
		for _, unit in enemies do
			if unit.capturable then
				captureHpFraction = unit.hp / unit.maxHp
			end
		end
	end

	return {
		winner = winner,
		rounds = rounds,
		log = log,
		poderPlayer = poderPlayer,
		poderEnemy = poderEnemy,
		captureHpFraction = captureHpFraction,
	}
end

return Battle
