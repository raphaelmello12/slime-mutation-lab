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

-- Luta passo a passo: o servidor chama `stepRound` a cada tick e mostra o HP.
-- `resolve` roda a mesma simulação até o fim (testes e simulação rápida).
function Battle.newSim(playerTeam: { any }, enemyTeam: { any }, seed: number, config: any): any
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
	return {
		players = players,
		enemies = enemies,
		poderPlayer = poderPlayer,
		poderEnemy = poderEnemy,
		rng = RNG.makeStream(seed),
		config = config,
		rounds = 0,
		log = {},
		captureHpFraction = 1,
	}
end

-- "ongoing", "player" ou "enemy". Passou do maxTurns: ganha quem tem mais HP somado.
function Battle.outcome(sim: any): string
	local playersAlive = #living(sim.players) > 0
	local enemiesAlive = #living(sim.enemies) > 0
	if playersAlive and enemiesAlive and sim.rounds < sim.config.Combat.maxTurns then
		return "ongoing"
	end
	local timedOut = playersAlive == enemiesAlive
	local playerWins = (playersAlive and not enemiesAlive)
		or (timedOut and hpSum(sim.players) > hpSum(sim.enemies))
	return if playerWins then "player" else "enemy"
end

-- Uma rodada: todo mundo vivo age uma vez, do mais rápido ao mais lento.
-- Devolve os golpes desta rodada ({ from, to, amount, multiplier }).
function Battle.stepRound(sim: any): { any }
	local hits = {}
	if Battle.outcome(sim) ~= "ongoing" then
		return hits
	end
	local combat = sim.config.Combat
	sim.rounds += 1
	local actors = {}
	for _, unit in living(sim.players) do
		table.insert(actors, unit)
	end
	for _, unit in living(sim.enemies) do
		table.insert(actors, unit)
	end
	table.sort(actors, bySpeed)

	for _, actor in actors do
		if actor.hp <= 0 then
			continue
		end
		local foes = if actor.side == "player" then living(sim.enemies) else living(sim.players)
		if #foes == 0 then
			break
		end
		table.sort(foes, byWound)
		local target = foes[1]
		local fractionBefore = target.hp / target.maxHp
		local spread = combat.varianceMax - combat.varianceMin
		local variance = combat.varianceMin + sim.rng() * spread
		local typeMultiplier =
			TypeChart.multiplier(sim.config.TypeChart, actor.elementId, target.elementId)
		local amount =
			Battle.damage(actor.atk, target.def, typeMultiplier, variance, combat.defenseFactor)
		target.hp = math.max(0, target.hp - amount)
		if target.capturable and target.hp <= 0 then
			sim.captureHpFraction = fractionBefore
		end
		table.insert(hits, {
			from = actor.key,
			to = target.key,
			amount = amount,
			multiplier = typeMultiplier,
		})
		table.insert(
			sim.log,
			`{actor.name} causa {amount} em {target.name} (x{string.format("%.2f", typeMultiplier)}).`
		)
	end
	return hits
end

-- HP do primeiro inimigo (o selvagem ou o chefe), de 0 a 1.
function Battle.enemyHpFraction(sim: any): number
	local unit = sim.enemies[1]
	if unit == nil then
		return 0
	end
	return math.clamp(unit.hp / unit.maxHp, 0, 1)
end

-- Cópia leve para a UI.
function Battle.view(sim: any): any
	local function side(units: { any }): { any }
		local list = {}
		for _, unit in units do
			table.insert(list, {
				key = unit.key,
				name = unit.name,
				elementId = unit.elementId,
				hp = math.floor(unit.hp + 0.5),
				maxHp = math.floor(unit.maxHp + 0.5),
			})
		end
		return list
	end
	return {
		players = side(sim.players),
		enemies = side(sim.enemies),
		rounds = sim.rounds,
		poderPlayer = sim.poderPlayer,
		poderEnemy = sim.poderEnemy,
	}
end

function Battle.resolve(playerTeam: { any }, enemyTeam: { any }, seed: number, config: any): any
	local sim = Battle.newSim(playerTeam, enemyTeam, seed, config)
	while Battle.outcome(sim) == "ongoing" do
		Battle.stepRound(sim)
	end
	local winner = Battle.outcome(sim)
	if #living(sim.enemies) > 0 then
		for _, unit in sim.enemies do
			if unit.capturable then
				sim.captureHpFraction = unit.hp / unit.maxHp
			end
		end
	end
	return {
		winner = winner,
		rounds = sim.rounds,
		log = sim.log,
		poderPlayer = sim.poderPlayer,
		poderEnemy = sim.poderEnemy,
		captureHpFraction = sim.captureHpFraction,
	}
end

return Battle
