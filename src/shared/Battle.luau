--!strict

-- Luta automática com golpes por elemento (Config/Skills). O mesmo seed gera o mesmo log.
-- Rodada 6: 6 atributos (Vida, Ataque, Defesa, Poder Elemental, Resistência Elemental,
-- Velocidade) e dano no estilo clássico (Config/Combat.damage). Golpe Físico usa
-- Ataque × Defesa; Elemental usa Poder Elemental × Resistência Elemental. Todo golpe
-- passa pela tabela de tipos e pelo bônus de mesmo elemento. Velocidade decide a ordem.
-- Cada slime escolhe o golpe da vez (SkillRules.choose): suporte útil, forte
-- pronto ou básico. Dano mínimo 1 (exceto "sem efeito" = 0), então a luta termina
-- (ou acaba no maxTurns). Aura não entra nos atributos.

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
local SkillRules = load("SkillRules")

local Battle = {}

-- Dano no estilo clássico. `level` é o termo L da fórmula (Battle.combatLevel):
-- base fixa + bônus da raridade (+ dificuldade, só em inimigo de NPC). Sem nível de slime.
function Battle.damage(
	level: number,
	power: number,
	attack: number,
	defense: number,
	stab: number,
	typeMultiplier: number,
	variance: number,
	damageConfig: any
): number
	if typeMultiplier <= 0 or power <= 0 then
		return 0
	end
	local divisor = damageConfig.divisor or 22
	local flat = damageConfig.flat or 2
	local levelTerm = 2 * math.max(1, level) / 5 + 2
	local base = levelTerm * power * attack / math.max(1, defense) / divisor + flat
	return math.max(1, math.floor(base * stab * typeMultiplier * variance))
end

-- Termo L: base fixa + bônus da raridade + dificuldade do NPC (Config/Combat.damage).
function Battle.combatLevel(difficulty: number?, rarityId: string, config: any): number
	local damage = config.Combat.damage or {}
	local bonus = (damage.rarityLevelBonus or {})[rarityId] or 0
	local base = if type(damage.baseLevel) == "number" then damage.baseLevel else 1
	local extra = if type(difficulty) == "number" and difficulty > 0 then difficulty else 0
	return math.max(1, base + extra + bonus)
end

local function makeUnit(source: any, config: any): any
	local stars = if type(source.stars) == "number" then source.stars else 0
	local stats = Power.effectiveStats(
		source.baseStats,
		source.difficulty,
		source.rarityId,
		source.mutationIds,
		config,
		stars,
		source.ivs
	)
	-- Rodada 10 (tutorial): ajuda de iniciante até a 1ª captura
	-- (Config/Tutorial.firstCapture). hpScale < 1 tira HP do selvagem;
	-- damageScale < 1 corta o dano que ele causa (o atributo de ataque quase não
	-- mexe no dano por causa do termo de nível e do multiplicador de tipo).
	local hpScale = if type(source.hpScale) == "number" then source.hpScale else 1
	if hpScale ~= 1 then
		stats = table.clone(stats)
		stats.hp = math.max(1, math.floor(stats.hp * hpScale + 0.5))
	end
	return {
		key = source.key,
		name = source.name,
		elementId = source.elementId,
		side = source.side,
		capturable = source.capturable == true,
		damageScale = if type(source.damageScale) == "number" then source.damageScale else 1,
		stars = stars,
		atk = stats.atk,
		def = stats.def,
		spAtk = stats.spAtk,
		spDef = stats.spDef,
		spd = stats.spd,
		combatLevel = Battle.combatLevel(source.difficulty, source.rarityId, config),
		maxHp = math.max(1, stats.hp),
		hp = math.max(1, stats.hp),
		poder = Power.value(stats, config.Combat.weights),
		skills = SkillRules.learned(
			config,
			source.elementId,
			source.rarityId,
			stars,
			source.allSkills == true
		),
		cooldowns = {},
		buffs = {},
		debuffs = {},
		shield = 0,
		status = nil,
	}
end

function Battle.fighterFromSlime(instance: any, config: any, key: string): any
	local definition = config.slimesById[instance.slimeId]
	return {
		key = key,
		name = definition.displayName,
		elementId = definition.elementId,
		difficulty = 0,
		rarityId = definition.rarityId,
		mutationIds = instance.mutations,
		baseStats = definition.baseStats,
		stars = if type(instance.stars) == "number" then instance.stars else 0,
		ivs = instance.ivs,
		side = "player",
		capturable = false,
	}
end

function Battle.teamFromInventory(inventory: { any }, config: any, size: number?): { any }
	local team = {}
	local limit = size or config.Combat.teamSize
	for index, slime in inventory do
		if #team >= limit then
			break
		end
		table.insert(team, Battle.fighterFromSlime(slime, config, `p{index}`))
	end
	return team
end

function Battle.wildFighter(slimeId: string, difficulty: number, config: any, ivs: any?): any
	local definition = config.slimesById[slimeId]
	return {
		key = "wild",
		name = definition.displayName,
		elementId = definition.elementId,
		difficulty = difficulty,
		rarityId = definition.rarityId,
		mutationIds = {},
		baseStats = definition.baseStats,
		ivs = ivs,
		side = "enemy",
		capturable = true,
	}
end

-- Rodada 14: Lendário/Mítico selvagem luta com força PROPORCIONAL aos selvagens
-- normais do próprio bioma (Hunting.superRare.fight): HP efetivo (HP × defesas)
-- = hpVsNormal × a média dos normais; dano (termo de nível × ataque) =
-- damageVsNormal × a média. Sem isto um Lendário da Clareira vencia até times
-- de Épicos 2-3★ (tools/simulate_battles, rodada 14) e o raro "aparecia" mas
-- não dava para atordoar. A vantagem de tipo continua valendo.
-- Devolve (hpScale, damageScale), cada um <= 1 (nunca deixa o raro mais forte).
local function strength(slimeId: string, difficulty: number, config: any): (number, number)
	local definition = config.slimesById[slimeId]
	local stats = Power.effectiveStats(
		definition.baseStats,
		difficulty,
		definition.rarityId,
		{},
		config,
		0,
		nil
	)
	local level = Battle.combatLevel(difficulty, definition.rarityId, config)
	local bulk = stats.hp * (stats.def + stats.spDef) / 2
	local hit = (2 * level / 5 + 2) * math.max(stats.atk, stats.spAtk)
	return bulk, hit
end

function Battle.rareWildScale(
	config: any,
	encounter: any,
	slimeId: string,
	difficulty: number
): (number, number)
	local rules = ((config.Hunting or {}).superRare or {}).fight
	if type(rules) ~= "table" or type(encounter.slimePool) ~= "table" then
		return 1, 1
	end
	local bulkSum, hitSum, weightSum = 0, 0, 0
	for _, entry in encounter.slimePool do
		local weight = tonumber(entry.weight) or 0
		if weight > 0 and config.slimesById[entry.slimeId] ~= nil then
			local bulk, hit = strength(entry.slimeId, encounter.difficulty or 0, config)
			bulkSum += bulk * weight
			hitSum += hit * weight
			weightSum += weight
		end
	end
	if weightSum <= 0 or config.slimesById[slimeId] == nil then
		return 1, 1
	end
	local rareBulk, rareHit = strength(slimeId, difficulty, config)
	local hpScale = (tonumber(rules.hpVsNormal) or 1) * bulkSum / weightSum / math.max(rareBulk, 1)
	local damageScale = (tonumber(rules.damageVsNormal) or 1)
		* hitSum
		/ weightSum
		/ math.max(rareHit, 1)
	return math.clamp(hpScale, 0.01, 1), math.clamp(damageScale, 0.01, 1)
end

function Battle.bossFighter(encounter: any): any
	return {
		key = "boss",
		name = encounter.displayName,
		elementId = encounter.elementId,
		difficulty = encounter.difficulty,
		rarityId = encounter.rarityId,
		mutationIds = {},
		baseStats = encounter.baseStats,
		stars = 0,
		allSkills = true,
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

-- Fator de um atributo com buffs e debuffs ativos (1 = sem mudança).
local function statFactor(unit: any, stat: string, cap: number): number
	local up = unit.buffs[stat]
	local down = unit.debuffs[stat]
	local value = 1
		+ (if up ~= nil then up.amount else 0)
		- (if down ~= nil then down.amount else 0)
	return math.clamp(value, 1 - cap, 1 + cap)
end

local function capOf(config: any): number
	local cap = config.Skills.maxStatChange
	return if type(cap) == "number" then cap else 0.6
end

local function speedOf(unit: any, config: any): number
	return unit.spd * statFactor(unit, "spd", capOf(config))
end

local function bySpeedWith(config: any): (any, any) -> boolean
	return function(a: any, b: any): boolean
		local aSpeed = speedOf(a, config)
		local bSpeed = speedOf(b, config)
		if aSpeed ~= bSpeed then
			return aSpeed > bSpeed
		end
		return a.key < b.key
	end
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

-- Dano no alvo: escudo absorve primeiro. Dormindo acorda ao apanhar.
local function applyDamage(sim: any, target: any, amount: number)
	if amount <= 0 then
		return
	end
	local fractionBefore = target.hp / target.maxHp
	local absorbed = math.min(target.shield, amount)
	target.shield -= absorbed
	target.hp = math.max(0, target.hp - (amount - absorbed))
	if target.status ~= nil then
		local status = sim.config.Skills.statuses[target.status.id]
		if status ~= nil and status.wakeOnHit == true then
			target.status = nil
		end
	end
	if target.capturable and target.hp <= 0 then
		sim.captureHpFraction = fractionBefore
	end
end

local function applyModifier(unit: any, bag: string, effect: any, cap: number)
	local amount = math.min(effect.amount or 0, cap)
	local current = unit[bag][effect.stat]
	if current == nil or current.amount <= amount then
		unit[bag][effect.stat] = { amount = amount, turns = effect.turns or 1 }
	else
		current.turns = math.max(current.turns, effect.turns or 1)
	end
end

-- Aplica o efeito do golpe. Devolve o texto curto para a UI ("" se nada).
local function applyEffect(
	sim: any,
	actor: any,
	target: any,
	skill: any,
	effect: any,
	multiplier: number
): string
	local config = sim.config
	local skillsConfig = config.Skills
	local kind = effect.type
	if type(effect.chance) == "number" and effect.chance < 1 then
		if sim.rng() >= effect.chance then
			return if skill.kind == "utility" then "Falhou" else ""
		end
	end
	if kind == "heal" then
		local amount = actor.maxHp * (effect.amount or 0)
		actor.hp = math.min(actor.maxHp, actor.hp + amount)
		return `+{math.floor(amount + 0.5)} HP`
	elseif kind == "shield" then
		local cap = if type(skillsConfig.maxShieldFraction) == "number"
			then skillsConfig.maxShieldFraction
			else 0.5
		actor.shield =
			math.min(actor.maxHp * cap, actor.shield + actor.maxHp * (effect.amount or 0))
		return "Escudo"
	elseif kind == "buff" then
		applyModifier(actor, "buffs", effect, capOf(config))
		return SkillRules.effectText(
			config,
			{ type = "buff", stat = effect.stat, amount = effect.amount }
		)
	end
	if target == nil or target.hp <= 0 then
		return ""
	end
	if multiplier <= 0 then
		return "Sem efeito"
	end
	if kind == "debuff" then
		applyModifier(target, "debuffs", effect, capOf(config))
		return SkillRules.effectText(
			config,
			{ type = "debuff", stat = effect.stat, amount = effect.amount }
		)
	elseif kind == "status" then
		if target.status ~= nil then
			return if skill.kind == "utility" then "Já tem status" else ""
		end
		local status = skillsConfig.statuses[effect.status]
		if status == nil then
			return ""
		end
		target.status = { id = effect.status, turns = effect.turns or 1 }
		return status.displayName
	end
	return ""
end

local function tickModifiers(unit: any)
	for _, bag in { unit.buffs, unit.debuffs } do
		for stat, entry in bag do
			entry.turns -= 1
			if entry.turns <= 0 then
				bag[stat] = nil
			end
		end
	end
	for skillId, left in unit.cooldowns do
		if left > 0 then
			unit.cooldowns[skillId] = left - 1
		end
	end
end

-- Início do turno: dano de status e chance de perder a vez. Devolve (perdeu a vez, golpe de status).
local function tickStatus(sim: any, unit: any): (boolean, any?)
	local current = unit.status
	if current == nil then
		return false, nil
	end
	local status = sim.config.Skills.statuses[current.id]
	current.turns -= 1
	if current.turns <= 0 then
		unit.status = nil
	end
	if status == nil then
		return false, nil
	end
	local hit: any = nil
	if (status.damagePerTurn or 0) > 0 then
		local amount = math.max(1, math.floor(unit.maxHp * status.damagePerTurn))
		unit.hp = math.max(0, unit.hp - amount)
		if unit.capturable and unit.hp <= 0 then
			sim.captureHpFraction = 0
		end
		hit = {
			from = unit.key,
			to = unit.key,
			skillId = "",
			skillName = status.displayName,
			amount = amount,
			multiplier = 1,
			effectText = status.displayName,
			kind = "status",
		}
	end
	local skip = (status.skipChance or 0) > 0 and sim.rng() < status.skipChance
	return skip, hit
end

-- Uma rodada: todo mundo vivo age uma vez, do mais rápido ao mais lento.
-- Devolve os golpes desta rodada:
-- { from, to, skillId, skillName, amount, multiplier, effectText, kind }.
function Battle.stepRound(sim: any): { any }
	local hits = {}
	sim.lastHits = hits
	if Battle.outcome(sim) ~= "ongoing" then
		return hits
	end
	local config = sim.config
	local combat = config.Combat
	local basePower = if type(config.Skills.basePower) == "number"
		then config.Skills.basePower
		else 40
	sim.rounds += 1
	local actors = {}
	for _, unit in living(sim.players) do
		table.insert(actors, unit)
	end
	for _, unit in living(sim.enemies) do
		table.insert(actors, unit)
	end
	table.sort(actors, bySpeedWith(config))

	for _, actor in actors do
		if actor.hp <= 0 then
			continue
		end
		local foes = if actor.side == "player" then living(sim.enemies) else living(sim.players)
		if #foes == 0 then
			break
		end
		local skipped, statusHit = tickStatus(sim, actor)
		if statusHit ~= nil then
			table.insert(hits, statusHit)
		end
		if actor.hp <= 0 then
			continue
		end
		if skipped then
			table.insert(hits, {
				from = actor.key,
				to = actor.key,
				skillId = "",
				skillName = "",
				amount = 0,
				multiplier = 1,
				effectText = "Perdeu a vez",
				kind = "skip",
			})
			table.insert(sim.log, `{actor.name} perdeu a vez.`)
			tickModifiers(actor)
			continue
		end
		table.sort(foes, byWound)
		local target = foes[1]
		local skill = SkillRules.choose(actor, target, config)
		local multiplier = 1
		local amount = 0
		local effectText = ""
		local skillId = ""
		local skillName = "Ataque"
		local kind = "basic"
		local selfCast = false
		if skill ~= nil then
			skillId = skill.id
			skillName = skill.displayName
			kind = skill.kind
			selfCast = SkillRules.selfTarget(skill)
			if (skill.cooldown or 0) > 0 then
				-- +1 porque o fim deste turno já desconta uma rodada.
				actor.cooldowns[skill.id] = skill.cooldown + 1
			end
			multiplier = if selfCast
				then 1
				else TypeChart.multiplier(config.TypeChart, skill.elementId, target.elementId)
		else
			multiplier = TypeChart.multiplier(config.TypeChart, actor.elementId, target.elementId)
		end
		local power = if skill ~= nil then skill.power else basePower
		if power > 0 then
			local cap = capOf(config)
			local spread = combat.varianceMax - combat.varianceMin
			local variance = combat.varianceMin + sim.rng() * spread
			local category = if skill ~= nil and skill.category == "elemental"
				then "elemental"
				else "physical"
			local attackStat = if category == "elemental" then "spAtk" else "atk"
			local defenseStat = if category == "elemental" then "spDef" else "def"
			local attack = actor[attackStat] * statFactor(actor, attackStat, cap)
			local defense = target[defenseStat] * statFactor(target, defenseStat, cap)
			local skillElement = if skill ~= nil then skill.elementId else actor.elementId
			local damageConfig = combat.damage or {}
			local stab = if skillElement == actor.elementId then damageConfig.stab or 1 else 1
			amount = Battle.damage(
				actor.combatLevel,
				power,
				attack,
				defense,
				stab,
				multiplier,
				variance,
				damageConfig
			)
			if actor.damageScale ~= nil and actor.damageScale ~= 1 then
				amount = math.max(1, math.floor(amount * actor.damageScale + 0.5))
			end
			applyDamage(sim, target, amount)
		end
		if skill ~= nil and skill.effect ~= nil then
			effectText = applyEffect(sim, actor, target, skill, skill.effect, multiplier)
		end
		table.insert(hits, {
			from = actor.key,
			to = if selfCast then actor.key else target.key,
			skillId = skillId,
			skillName = skillName,
			amount = amount,
			multiplier = multiplier,
			effectText = effectText,
			kind = kind,
		})
		table.insert(
			sim.log,
			`{actor.name} usa {skillName} em {target.name}: {amount} (x{string.format(
				"%.2f",
				multiplier
			)}){if effectText ~= "" then " " .. effectText else ""}.`
		)
		tickModifiers(actor)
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

-- HP somado de um lado (time do treinador), de 0 a 1.
function Battle.teamHpFraction(units: { any }): number
	local hp, maxHp = 0, 0
	for _, unit in units do
		hp += math.max(0, unit.hp)
		maxHp += unit.maxHp
	end
	return if maxHp > 0 then math.clamp(hp / maxHp, 0, 1) else 0
end

-- Cópia leve para a UI.
function Battle.view(sim: any): any
	local function side(units: { any }): { any }
		local list = {}
		for _, unit in units do
			local skills = {}
			for _, skill in unit.skills do
				table.insert(skills, {
					id = skill.id,
					name = skill.displayName,
					kind = skill.kind,
					cooldown = unit.cooldowns[skill.id] or 0,
				})
			end
			table.insert(list, {
				key = unit.key,
				name = unit.name,
				elementId = unit.elementId,
				stars = unit.stars,
				hp = math.floor(unit.hp + 0.5),
				maxHp = math.floor(unit.maxHp + 0.5),
				shield = math.floor(unit.shield + 0.5),
				status = if unit.status ~= nil then unit.status.id else "",
				skills = skills,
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
		hits = sim.lastHits or {},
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
