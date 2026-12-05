-- Testes da rodada 6: 6 atributos, Potencial (IV), fórmula clássica de dano e os
-- sistemas de lançamento (missões, login, Slimedex, treinadores, monetização,
-- códigos, migração de dados).

local Battle = require("../src/shared/Battle")
local Potential = require("../src/shared/Potential")
local Power = require("../src/shared/Power")
local RNG = require("../src/shared/RNG")
local ValidateConfig = require("../src/shared/ValidateConfig")

local function slime(uid: string, slimeId: string, extra: any?): any
	local s = {
		uid = uid,
		slimeId = slimeId,
		mutations = {},
		level = 1,
		obtainedAt = 0,
		auraId = "",
		inFlask = true,
		stars = 0,
	}
	for key, value in extra or {} do
		s[key] = value
	end
	return s
end

local function flat(value: number): { [string]: number }
	local ivs = {}
	for _, stat in Potential.STATS do
		ivs[stat] = value
	end
	return ivs
end

local function fixed(value: number): () -> number
	return function(): number
		return value
	end
end

return function(test: any, eq: any, close: any, config: any)
	test("rodada 6: config válida e golpes com categoria", function()
		local problems = {}
		ValidateConfig.round6(config, problems)
		eq(#problems, 0, table.concat(problems, "; "))
		local physical, elemental = 0, 0
		for _, skill in config.Skills.list do
			if skill.category == "physical" then
				physical += 1
			elseif skill.category == "elemental" then
				elemental += 1
			end
		end
		eq(physical + elemental, 54, "54 golpes com categoria")
		if physical < 15 or elemental < 15 then
			error("as duas categorias precisam ter peso no jogo")
		end
	end)

	test("6 atributos coerentes com o elemento", function()
		for _, definition in config.AllSlimes do
			for _, stat in Potential.STATS do
				if
					type(definition.baseStats[stat]) ~= "number"
					or definition.baseStats[stat] <= 0
				then
					error(`{definition.id} sem {stat}`)
				end
			end
		end
		local rock = config.slimesById.slime_pedra_01.baseStats
		local electric = config.slimesById.slime_eletrico_01.baseStats
		local psychic = config.slimesById.slime_psiquico_01.baseStats
		local fighter = config.slimesById.slime_lutador_01.baseStats
		if rock.def <= rock.spDef or rock.def <= electric.def then
			error("Pedra deveria ter muita Defesa")
		end
		if electric.spd <= rock.spd then
			error("Elétrico deveria ser mais rápido que Pedra")
		end
		if psychic.spAtk <= psychic.atk then
			error("Psíquico deveria ter mais Poder Elemental")
		end
		if fighter.atk <= fighter.spAtk then
			error("Lutador deveria ter mais Ataque")
		end
		-- Mesma escala de raridade: o Épico tem bem mais atributos que o Comum.
		local common = config.slimesById.slime_fogo_01.baseStats
		local epic = config.slimesById.slime_fogo_04.baseStats
		if epic.hp < common.hp * 2 or epic.spAtk < common.spAtk * 1.6 then
			error("escala de raridade perdida")
		end
	end)

	test("IV: sorteio da captura puxado para o meio, cauda rara", function()
		local rng = RNG.makeStream(99)
		local total, above, perfect, mid = 0, 0, 0, 0
		for _ = 1, 30000 do
			local ivs = Potential.roll(config, rng)
			for _, stat in Potential.STATS do
				local value = ivs[stat]
				total += 1
				if value < 0 or value > 100 or value ~= math.floor(value) then
					error(`IV inválido {value}`)
				end
				if value > 90 then
					above += 1
				end
				if value == 100 then
					perfect += 1
				end
				if value >= 20 and value <= 70 then
					mid += 1
				end
			end
		end
		close(above / total, 0.02, 0.004, "acima de 90 ≈ 2%")
		close(perfect / total, 0.003, 0.0012, "100 ≈ 0,3%")
		if mid / total < 0.8 then
			error("a maioria deveria ficar entre 20 e 70")
		end
	end)

	test("IV: carga Robux só sobe o piso, sem garantir 100", function()
		local floor = Potential.chargeFloor(config, "carga_mestra")
		if floor <= 0 or floor >= 50 then
			error("piso da carga Mestra fora do esperado")
		end
		eq(Potential.chargeFloor(config, "carga_basica"), 0, "carga comum sem piso")
		-- Sorteio do meio com o pior número possível: fica no piso, não em 100.
		local samples = { 0.5, 0, 0, 0 }
		local index = 0
		local value = Potential.rollOne(config, function()
			index += 1
			return samples[index]
		end, floor)
		eq(value, floor, "piso da carga")
	end)

	test("IV: nota geral e bônus no atributo", function()
		eq(Potential.grade(config, flat(100)), "S+", "seis perfeitos = S+")
		eq(Potential.grade(config, flat(99)), "S", "99 = S")
		eq(Potential.grade(config, flat(90)), "S", "treino máximo = S")
		eq(Potential.grade(config, flat(45)), "C", "mediano = C")
		eq(Potential.grade(config, flat(0)), "F", "zero = F")
		local almost = flat(100)
		almost.spd = 99
		eq(Potential.grade(config, almost), "S", "S+ exige os seis em 100")
		close(Potential.factor(config, 100), 1.2, 1e-9, "100% = +20%")
		close(Potential.factor(config, 0), 1, 1e-9, "0% = base")
		local base = config.slimesById.slime_fogo_01.baseStats
		local low = Power.effectiveStats(base, 1, "Comum", {}, config, 0, flat(0))
		local high = Power.effectiveStats(base, 1, "Comum", {}, config, 0, flat(100))
		for _, stat in Potential.STATS do
			close(high[stat] / low[stat], 1.2, 1e-9, `IV 100 em {stat}`)
		end
	end)

	test("IV: saves antigos ganham IV estável pelo uid", function()
		local a = Potential.rollFromUid(config, "abc-123")
		local b = Potential.rollFromUid(config, "abc-123")
		for _, stat in Potential.STATS do
			eq(a[stat], b[stat], `mesmo IV em {stat}`)
		end
		eq(Potential.clean({ hp = 1 }), nil, "IV incompleto é recusado")
		local cleaned =
			Potential.clean({ hp = 120, atk = -4, def = 50.4, spAtk = 1, spDef = 2, spd = 3 })
		eq(cleaned and cleaned.hp, 100, "teto 100")
		eq(cleaned and cleaned.atk, 0, "piso 0")
		eq(cleaned and cleaned.def, 50, "inteiro")
	end)

	test("IV: herança dos pais passa de 90 e chega a 100", function()
		local a = { ivs = flat(95) }
		local b = { ivs = flat(97) }
		local rng = RNG.makeStream(7)
		local reached = false
		for _ = 1, 200 do
			local child = Potential.inherit(config, a, b, rng)
			for _, stat in Potential.STATS do
				local value = child[stat]
				if value < 92 or value > 100 then
					error(`filhote fora da faixa dos pais: {value}`)
				end
				if value == 100 then
					reached = true
				end
			end
		end
		eq(reached, true, "herança chega a 100")
		-- Variação mínima e pai pior.
		local low = Potential.inherit(config, { ivs = flat(10) }, { ivs = flat(80) }, fixed(0.99))
		eq(
			low.atk,
			80 + config.Potential.inherit.variationMax,
			"rng alto: pai B + variação máxima"
		)
	end)

	test("IV: fusão fica com o maior de cada atributo", function()
		local a = { ivs = { hp = 10, atk = 90, def = 30, spAtk = 100, spDef = 0, spd = 55 } }
		local b = { ivs = { hp = 70, atk = 20, def = 31, spAtk = 5, spDef = 99, spd = 54 } }
		local merged = Potential.mergeMax(a, b)
		eq(merged.hp, 70, "hp")
		eq(merged.atk, 90, "atk")
		eq(merged.def, 31, "def")
		eq(merged.spAtk, 100, "spAtk")
		eq(merged.spDef, 99, "spDef")
		eq(merged.spd, 55, "spd")
	end)

	test("treino: moedas com custo crescente, recarga, limite diário e teto 90", function()
		local day = 86400 * 20000
		local s = slime("t", "slime_fogo_01", { ivs = flat(40) })
		local data = { coins = 1000000, inventory = { s } }
		local cost1 = Potential.trainCost(config, "Comum", 40)
		local cost2 = Potential.trainCost(config, "Comum", 80)
		if cost2 <= cost1 then
			error("custo deveria crescer com o IV")
		end
		if Potential.trainCost(config, "Epico", 40) <= cost1 then
			error("raridade alta treina mais caro")
		end
		local denial, gained = Potential.train(config, data, s, "Comum", "atk", day, "coins")
		eq(denial, nil, "primeira sessão")
		eq(gained, config.Potential.training.coins.gain, "ganho por sessão")
		eq(data.coins, 1000000 - cost1, "cobrou")
		local again = Potential.train(config, data, s, "Comum", "atk", day + 1, "coins")
		eq(again, "cooldown", "recarga entre sessões")
		local cooldown = config.Potential.training.coins.cooldownSeconds
		local now = day
		for _ = 2, config.Potential.training.coins.dailySessions do
			now += cooldown
			eq(
				Potential.train(config, data, s, "Comum", "def", now, "coins"),
				nil,
				"sessão do dia"
			)
		end
		now += cooldown
		eq(
			Potential.train(config, data, s, "Comum", "def", now, "coins"),
			"daily_limit",
			"limite diário"
		)
		eq(
			Potential.train(config, data, s, "Comum", "def", day + 86400, "coins"),
			nil,
			"novo dia UTC libera"
		)
		eq(
			Potential.train(config, data, s, "Comum", "nada", day + 86400 * 2, "coins"),
			"bad_stat",
			"atributo inválido"
		)
		-- Robux: sem recarga, mas para em 90.
		s.ivs.spd = 85
		local _, robuxGain = Potential.train(config, data, s, "Comum", "spd", day + 86400, "robux")
		eq(robuxGain, 5, "Robux para no teto")
		eq(s.ivs.spd, 90, "teto 90")
		eq(
			Potential.train(config, data, s, "Comum", "spd", day + 86400, "robux"),
			"capped",
			"acima de 90 não treina"
		)
		s.ivs.hp = 97
		eq(
			Potential.train(config, data, s, "Comum", "hp", day + 86400 * 3, "coins"),
			"capped",
			"IV de captura acima de 90 não treina"
		)
		eq(s.ivs.hp, 97, "treino nunca reduz")
		local poor = { coins = 0, inventory = { s } }
		eq(
			Potential.train(config, poor, s, "Comum", "atk", day + 86400 * 5, "coins"),
			"coins",
			"sem moedas"
		)
	end)

	test("luta: físico x Defesa, elemental x Resistência Elemental, tipo sempre conta", function()
		-- Pedra: muita Defesa e pouca Resistência Elemental.
		local rock = Battle.wildFighter("slime_pedra_01", 1, config)
		local unitStats = Power.effectiveStats(
			config.slimesById.slime_pedra_01.baseStats,
			1,
			"Comum",
			{},
			config,
			0,
			nil
		)
		local damage = config.Combat.damage
		local physical = Battle.damage(1, 40, 12, unitStats.def, 1, 1, 1, damage)
		local elemental = Battle.damage(1, 40, 12, unitStats.spDef, 1, 1, 1, damage)
		if elemental <= physical then
			error("golpe elemental deveria doer mais na Pedra")
		end
		-- Lutador (só golpes físicos) não acerta Fantasma: a tabela vale para físico.
		local fighter =
			Battle.fighterFromSlime(slime("l", "slime_lutador_04", { stars = 5 }), config, "p1")
		local sim = Battle.newSim(
			{ fighter },
			{ Battle.wildFighter("slime_fantasma_01", 1, config) },
			3,
			config
		)
		local sawImmune = false
		for _ = 1, 5 do
			for _, hit in Battle.stepRound(sim) do
				if hit.from == "p1" and hit.amount > 0 and hit.kind ~= "utility" then
					error("golpe físico de Lutador não deveria acertar Fantasma")
				end
				if hit.from == "p1" and hit.multiplier == 0 then
					sawImmune = true
				end
			end
		end
		eq(sawImmune, true, "imunidade aplicada ao golpe físico")
		eq(rock.capturable, true, "selvagem continua capturável")
	end)

	test("luta: Velocidade decide quem age primeiro e IV muda o resultado", function()
		local fast = Battle.fighterFromSlime(slime("a", "slime_eletrico_01"), config, "p1")
		local sim = Battle.newSim(
			{ fast },
			{ Battle.wildFighter("slime_pedra_01", 1, config) },
			1,
			config
		)
		local hits = Battle.stepRound(sim)
		eq(hits[1].from, "p1", "o mais rápido age antes")
		-- Mesmo confronto, IV 0 contra IV 100: o IV 100 vence mais.
		local function winRate(ivs: any): number
			local wins = 0
			for seed = 1, 60 do
				local mine = Battle.fighterFromSlime(
					slime("m", "slime_fogo_01", { ivs = ivs }),
					config,
					"p1"
				)
				local result = Battle.resolve(
					{ mine },
					{ Battle.wildFighter("slime_fogo_03", 1, config) },
					seed,
					config
				)
				if result.winner == "player" then
					wins += 1
				end
			end
			return wins / 60
		end
		if winRate(flat(100)) <= winRate(flat(0)) then
			error("IV alto deveria ganhar mais")
		end
	end)
end
