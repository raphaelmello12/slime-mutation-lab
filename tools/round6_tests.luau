-- Testes da rodada 6: 6 atributos, Potencial (IV), fórmula clássica de dano e os
-- sistemas de lançamento (missões, login, Slimedex, treinadores, monetização,
-- códigos, migração de dados).

local Battle = require("../src/shared/Battle")
local Potential = require("../src/shared/Potential")
local Power = require("../src/shared/Power")
local RNG = require("../src/shared/RNG")
local ValidateConfig = require("../src/shared/ValidateConfig")
local Quests = require("../src/shared/Quests")
local Dex = require("../src/shared/Dex")
local Codes = require("../src/shared/Codes")
local Passes = require("../src/shared/Passes")
local Rewards = require("../src/shared/Rewards")
local Migrations = require("../src/shared/Migrations")
local Receipts = require("../src/shared/Receipts")
local ProfileData = require("../src/shared/ProfileData")
local Fusion = require("../src/shared/Fusion")
local Breeding = require("../src/shared/Breeding")
local TrainerRules = require("../src/shared/TrainerRules")

local function slime(uid: string, slimeId: string, extra: any?): any
	local s = {
		uid = uid,
		slimeId = slimeId,
		mutations = {},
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
		local low = Power.effectiveStats(base, 0, "Comum", {}, config, 0, flat(0))
		local high = Power.effectiveStats(base, 0, "Comum", {}, config, 0, flat(100))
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
		local rock = Battle.wildFighter("slime_pedra_01", 0, config)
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
			{ Battle.wildFighter("slime_fantasma_01", 0, config) },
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
			{ Battle.wildFighter("slime_pedra_01", 0, config) },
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
					{ Battle.wildFighter("slime_fogo_03", 0, config) },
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
	-- Lançamento ------------------------------------------------------------------

	local DAY = 86400
	-- 2026-12-07 (segunda-feira) 00:00 UTC.
	local MONDAY = 1796601600

	test("missões: 3 diárias + 3 semanais, reset por UTC, sem repetir", function()
		eq(os.date("!%w", MONDAY), "1", "a âncora é segunda-feira")
		local data: any = { coins = 0 }
		local rng = RNG.makeStream(5)
		eq(Quests.ensure(data, config, MONDAY + 3600, rng), true, "primeiro sorteio")
		eq(#data.missions.daily.list, 3, "3 diárias")
		eq(#data.missions.weekly.list, 3, "3 semanais")
		local ids = {}
		for _, entry in data.missions.daily.list do
			eq(ids[entry.id], nil, "sem repetir")
			ids[entry.id] = true
		end
		eq(Quests.ensure(data, config, MONDAY + DAY - 1, rng), false, "mesmo dia UTC")
		local weekBefore = data.missions.weekly.period
		Quests.ensure(data, config, MONDAY + DAY, rng)
		eq(data.missions.daily.period, Quests.dayOf(MONDAY + DAY), "diárias trocaram à 00:00 UTC")
		eq(data.missions.weekly.period, weekBefore, "semana continua")
		Quests.ensure(data, config, MONDAY + 7 * DAY, rng)
		if data.missions.weekly.period == weekBefore then
			error("semanais deveriam trocar na segunda 00:00 UTC")
		end
		eq(Quests.secondsLeft("daily", MONDAY + 3600), DAY - 3600, "tempo até o reset diário")
		eq(
			Quests.secondsLeft("weekly", MONDAY + 3600),
			7 * DAY - 3600,
			"tempo até o reset semanal"
		)
	end)

	test("missões: progresso, resgate único e reroll grátis depois pago", function()
		local data: any = {
			coins = 0,
			charges = {},
			missions = {
				daily = {
					period = Quests.dayOf(MONDAY),
					rerolls = 0,
					list = {
						{ id = "d_capture_3", progress = 0, claimed = false },
						{ id = "d_hatch_3", progress = 0, claimed = false },
						{ id = "d_battle_10", progress = 0, claimed = false },
					},
				},
				weekly = { period = Quests.weekOf(MONDAY), rerolls = 0, list = {} },
			},
		}
		eq(Quests.claim(data, config, "daily", "d_capture_3"), "not_done", "incompleta")
		Quests.track(data, config, "capture", 2)
		local done = Quests.track(data, config, "capture", 5)
		eq(#done, 1, "avisa ao completar")
		eq(data.missions.daily.list[1].progress, 3, "progresso tem teto na meta")
		local denial, text = Quests.claim(data, config, "daily", "d_capture_3")
		eq(denial, nil, "resgata")
		eq(data.coins, 200, "recompensa em moedas")
		if text == "" then
			error("texto da recompensa vazio")
		end
		eq(Quests.claim(data, config, "daily", "d_capture_3"), "claimed", "só uma vez")
		eq(Quests.rerollCost(data, config, "daily"), 0, "1º reroll grátis")
		local rng = RNG.makeStream(3)
		eq(Quests.reroll(data, config, "daily", "d_hatch_3", rng), nil, "troca")
		eq(
			Quests.reroll(data, config, "daily", "d_capture_3", rng),
			"done",
			"não troca concluída"
		)
		local paid = Quests.rerollCost(data, config, "daily")
		eq(paid, config.Missions.reroll.cost.daily, "2º reroll pago")
		local target = data.missions.daily.list[3].id
		eq(Quests.reroll(data, config, "daily", target, rng), "coins", "sem moedas")
		data.coins = paid
		eq(Quests.reroll(data, config, "daily", target, rng), nil, "pago")
		eq(data.coins, 0, "cobrou o reroll")
		local seen = {}
		for _, entry in data.missions.daily.list do
			eq(seen[entry.id], nil, "reroll não repete missão")
			seen[entry.id] = true
		end
	end)

	test("login: sequência de 7 dias, perde um dia volta ao 1, capa no 7º", function()
		local data: any = { coins = 0, charges = {}, eggTokens = {}, cosmetics = {} }
		local day = MONDAY + 600
		for expected = 1, 7 do
			local streak = Quests.login(data, config, day)
			eq(streak, expected, `dia {expected}`)
			eq(Quests.login(data, config, day + 3600), nil, "mesmo dia não repete")
			day += DAY
		end
		eq(table.find(data.cosmetics, "capa_constancia") ~= nil, true, "capa no 7º dia")
		eq(data.charges.carga_mestra, 1, "carga mestra no 7º dia")
		eq(Quests.login(data, config, day), 1, "depois do 7º recomeça")
		eq(Quests.login(data, config, day + 3 * DAY), 1, "pulou dias: volta ao 1")
		local coinsBefore = data.coins
		-- 2ª capa vira moedas.
		local again: any = { coins = 0, cosmetics = { "capa_constancia" }, charges = {} }
		again.login = { lastDay = Quests.dayOf(MONDAY) - 1, streak = 6 }
		Quests.login(again, config, MONDAY)
		eq(again.coins, config.Missions.cosmeticFallbackCoins, "capa repetida vira moedas")
		eq(coinsBefore >= 0, true, "ok")
	end)

	test("Slimedex: recompensa por elemento e por completar tudo", function()
		local data: any = { coins = 0, maxSlots = 25, dex = {}, cosmetics = {}, charges = {} }
		eq(Dex.claim(data, config, "Fogo"), "incomplete", "faltam espécies")
		for _, definition in config.Slimes do
			if definition.elementId == "Fogo" then
				data.dex[definition.id] = true
			end
		end
		local denial = Dex.claim(data, config, "Fogo")
		eq(denial, nil, "completo")
		eq(data.maxSlots, 25 + config.DexRewards.slotsPerElement, "slot extra na bolsa")
		eq(table.find(data.cosmetics, "rastro_dex_fogo") ~= nil, true, "cosmético do elemento")
		eq(table.find(data.titles, config.DexRewards.titles.Fogo) ~= nil, true, "título")
		eq(Dex.claim(data, config, "Fogo"), "claimed", "só uma vez")
		eq(Dex.claim(data, config, "Nada"), "unknown", "elemento inválido")
		eq(Dex.claim(data, config, "complete"), "incomplete", "falta tudo")
		for _, definition in config.AllSlimes do
			data.dex[definition.id] = true
		end
		eq(Dex.claim(data, config, "complete"), nil, "Slimedex completa")
		eq(table.find(data.cosmetics, "coroa_slimedex") ~= nil, true, "coroa")
		local rows = Dex.rows(data, config)
		eq(#rows, #config.Elements + 1, "uma linha por elemento + completa")
	end)

	test("códigos: uso único, expiração e texto normalizado", function()
		local data: any = { coins = 0, charges = {} }
		local now = 1796000000
		eq(Codes.redeem(data, config, "  slime-fofo! ", now), nil, "normaliza")
		eq(data.coins, 500, "recompensa")
		eq(Codes.redeem(data, config, "SLIMEFOFO", now), "used", "uso único por conta")
		eq(Codes.redeem(data, config, "NAOEXISTE", now), "unknown", "desconhecido")
		eq(Codes.redeem(data, config, "", now), "invalid", "vazio")
		eq(Codes.redeem(data, config, string.rep("A", 500), now), "invalid", "gigante")
		eq(Codes.redeem(data, config, "lancamento", 1798761600), "expired", "expirado")
		eq(Codes.redeem(data, config, "lancamento", 1798761599), nil, "um segundo antes vale")
	end)

	test("gamepasses: sorte, moedas, VIP, 4º acompanhante e espaço extra uma vez só", function()
		local data: any =
			{ coins = 0, maxSlots = 25, shelfSlots = 3, shelf = { "", "", "" }, cosmetics = {} }
		eq(Passes.luckMultiplier(data, config), 1, "sem passe")
		eq(Passes.teamSize(data, config), config.Combat.teamSize, "time padrão")
		eq(Passes.grant(data, config, "sorte_x2"), true, "sorte")
		eq(Passes.luckMultiplier(data, config), 2, "sorte x2")
		Passes.grant(data, config, "moedas_x2")
		Passes.grant(data, config, "vip")
		close(Passes.coinMultiplier(data, config), 2.2, 1e-9, "moedas x2 e VIP +10%")
		eq(Passes.isVip(data, config), true, "VIP")
		eq(table.find(data.cosmetics, "faixa_vip") ~= nil, true, "faixa VIP")
		Passes.grant(data, config, "acompanhante_4")
		eq(Passes.teamSize(data, config), config.Combat.teamSize + 1, "4º acompanhante")
		eq(Passes.grant(data, config, "espaco_extra"), true, "espaço")
		eq(Passes.grant(data, config, "espaco_extra"), false, "não aplica duas vezes")
		eq(data.maxSlots, 55, "+30 na bolsa")
		eq(data.shelfSlots, 5, "+2 frascos")
		eq(#data.shelf, 5, "prateleira cresceu")
		eq(Passes.shelfMax(data, config), config.Showcase.maxSlots + 2, "teto da prateleira")
		-- O sanitize respeita o teto maior.
		data.inventory = {}
		data.shelfSlots = config.Showcase.maxSlots + 2
		ProfileData.sanitize(data, config, Passes.teamSize(data, config))
		eq(data.shelfSlots, config.Showcase.maxSlots + 2, "sanitize não corta o bônus")
		eq(Passes.grant(data, config, "nao_existe"), false, "passe desconhecido")
	end)

	test("produtos da rodada 6: oferta única, moedas, treino turbo e id 0 ignorado", function()
		local OPTIONS = { historyLimit = 50, boostCapSeconds = 3600 }
		eq(Receipts.findProduct({ { id = "x", productId = 0 } }, 0), nil, "id 0 nunca casa")
		local data: any = { coins = 0, charges = {} }
		local starter = config.devProductsById.pacote_inicial
		eq(
			Receipts.apply(data, "s1", starter.productId, config.DevProducts, 0, OPTIONS),
			"granted",
			"1ª"
		)
		eq(data.coins, starter.coins, "moedas do pacote")
		eq(data.charges.carga_super, 3, "cargas do pacote")
		eq(
			Receipts.apply(data, "s1", starter.productId, config.DevProducts, 0, OPTIONS),
			"duplicate",
			"mesmo recibo"
		)
		Receipts.apply(data, "s2", starter.productId, config.DevProducts, 0, OPTIONS)
		eq(data.charges.carga_super, 3, "oferta única não repete as cargas")
		eq(data.coins, starter.coins + starter.onceFallbackCoins, "recibo extra vira moedas")
		local turbo = config.devProductsById.treino_turbo
		Receipts.applyProduct(data, "t1", turbo, 0, OPTIONS)
		eq(data.trainingCredits, 1, "crédito de treino")
		local coinsBefore = data.coins
		Receipts.applyProduct(data, "m1", config.devProductsById.moedas_m, 0, OPTIONS)
		eq(data.coins, coinsBefore + 20000, "pacote de moedas")
		for _, product in config.DevProducts do
			if Receipts.describe(product, config.chargesById, config.cosmeticsById) == "" then
				error(`produto sem descrição: {product.id}`)
			end
		end
	end)

	test("recompensa padrão entrega tudo e descreve sem mexer no perfil", function()
		local data: any = { coins = 10, charges = {}, eggTokens = {}, cosmetics = {}, maxSlots = 5 }
		local reward = {
			coins = 5,
			charges = { carga_boa = 2 },
			eggTokens = { ovo_clareira = 1 },
			cosmeticId = "rastro_dex_fogo",
			slots = 2,
			title = "Teste",
			trainingCredits = 1,
		}
		local text, coins = Rewards.grant(data, config, reward)
		eq(coins, 5, "moedas")
		eq(data.coins, 15, "somou")
		eq(data.charges.carga_boa, 2, "cargas")
		eq(data.eggTokens.ovo_clareira, 1, "ovo")
		eq(data.maxSlots, 7, "slots")
		eq(data.trainingCredits, 1, "treino")
		if Rewards.describe(config, reward) ~= text then
			error("descrição deveria bater com o texto entregue")
		end
	end)

	test(
		"migração: save antigo ganha IV, campos novos e versão; futuro não é tocado",
		function()
			local old: any = {
				coins = 5,
				inventory = { slime("u1", "slime_fogo_01"), slime("u2", "slime_agua_01") },
				quarantine = { { uid = "q1", slimeId = "sumiu" } },
			}
			local notes = Migrations.run(old, config, 0)
			eq(#notes, Migrations.CURRENT - 1, "aplicou todos os passos")
			eq(old.dataVersion, Migrations.CURRENT, "versão gravada")
			for _, s in old.inventory do
				if Potential.clean(s.ivs) == nil then
					error("slime antigo sem IV")
				end
			end
			eq(type(old.quarantine[1].ivs), "table", "quarentena também ganha IV")
			local ivsBefore = old.inventory[1].ivs.atk
			eq(#Migrations.run(old, config, 0), 0, "rodar de novo não faz nada")
			eq(old.inventory[1].ivs.atk, ivsBefore, "IV estável")
			eq(type(old.missions), "table", "campos da rodada 6")
			local future: any = { dataVersion = Migrations.CURRENT + 1, inventory = {} }
			eq(Migrations.isFromFuture(future), true, "save do futuro")
			eq(#Migrations.run(future, config, 0), 0, "não mexe")
			-- Sanitize conserta IV quebrado sem perder o slime.
			local broken: any = {
				coins = 0,
				inventory = { slime("b1", "slime_fogo_01", { ivs = { hp = "x" } }) },
			}
			ProfileData.sanitize(broken, config, 3)
			eq(Potential.clean(broken.inventory[1].ivs) ~= nil, true, "IV refeito")
		end
	)

	test("IV atravessa fusão, incubadora e troca", function()
		local a = slime(
			"a",
			"slime_fogo_01",
			{ ivs = { hp = 90, atk = 10, def = 10, spAtk = 10, spDef = 10, spd = 10 } }
		)
		local b = slime(
			"b",
			"slime_fogo_01",
			{ ivs = { hp = 10, atk = 95, def = 10, spAtk = 10, spDef = 10, spd = 10 } }
		)
		local data: any =
			{ coins = 1000000, inventory = { a, b }, team = {}, shelf = {}, fusionCredits = {} }
		local result = Fusion.apply(data, config, "a", "b", "coins", 0)
		eq(result.ivs.hp, 90, "maior HP")
		eq(result.ivs.atk, 95, "maior ATQ")
		eq(#data.inventory, 1, "consumiu o parceiro")
		-- Incubadora: filhote nasce com IV herdado.
		local p1 = slime("p1", "slime_fogo_01", { ivs = flat(99) })
		local p2 = slime("p2", "slime_agua_01", { ivs = flat(99) })
		local breed: any = { coins = 1000000, inventory = { p1, p2 }, maxSlots = 25 }
		Breeding.start(breed, config, "p1", "p2", 0)
		local denial, child = Breeding.collect(breed, config, 10 ^ 9, fixed(0.99), "c1")
		eq(denial, nil, "coletou")
		eq(child.ivs.hp, 100, "herança passou de 90 e chegou a 100")
	end)
	test("treinadores: corrente de insígnias, revanche e recompensa", function()
		local first = config.Trainers[1]
		local second
		for _, trainer in config.Trainers do
			if trainer.requires == first.id then
				second = trainer
			end
		end
		local data: any = { coins = 0, charges = {}, inventory = {}, maxSlots = 25 }
		eq(TrainerRules.deny(data, config, "nao_existe", 0), "unknown", "desconhecido")
		eq(TrainerRules.deny(data, config, second.id, 0), "locked", "falta a insígnia anterior")
		eq(TrainerRules.deny(data, config, first.id, 0), nil, "primeiro liberado")
		TrainerRules.started(data, first.id, 100)
		local isFirst, _, coins = TrainerRules.win(data, config, first, 100)
		eq(isFirst, true, "primeira vitória")
		eq(coins, first.firstReward.coins or 0, "prêmio da 1ª vitória")
		eq(TrainerRules.beaten(data, first.id), true, "vencido")
		eq(TrainerRules.deny(data, config, second.id, 100), nil, "segundo liberado")
		local denial, wait = TrainerRules.deny(data, config, first.id, 100)
		eq(denial, "cooldown", "revanche espera")
		eq(wait, first.rematchCooldown, "tempo de revanche")
		local again, _, _, rewarded =
			TrainerRules.win(data, config, first, 100 + first.rematchCooldown)
		eq(again, false, "revanche não é primeira")
		eq(rewarded, false, "revanche no mesmo dia UTC da 1ª vitória não premia")
		local _, _, rematchCoins, nextDay = TrainerRules.win(data, config, first, 100 + 86400)
		eq(nextDay, true, "revanche no dia seguinte premia")
		eq(rematchCoins, first.rematchReward.coins or 0, "prêmio da revanche")
		local _, _, _, twice = TrainerRules.win(data, config, first, 200 + 86400)
		eq(twice, false, "revanche premiada 1x por dia")
		local rows = TrainerRules.rows(data, config, 100)
		eq(#rows, #config.Trainers, "uma linha por treinador")
		eq(rows[1].beaten, true, "linha marca vencido")
	end)

	test("missões: linhas do painel com progresso e login", function()
		local now = 20000 * 86400 + 3600
		local data: any = { coins = 0, charges = {} }
		Quests.ensure(data, config, now, fixed(0.1))
		local rows = Quests.rows(data, config, now)
		eq(#rows.daily.list, config.Missions.dailyCount, "diárias")
		eq(#rows.weekly.list, config.Missions.weeklyCount, "semanais")
		eq(rows.daily.secondsLeft, 86400 - 3600, "reset 00:00 UTC")
		eq(rows.daily.rerollCost, 0, "1º reroll grátis")
		eq(#rows.login.days, 7, "trilha de 7 dias")
		eq(rows.login.claimedToday, false, "login ainda não dado")
		Quests.login(data, config, now)
		eq(Quests.rows(data, config, now).login.claimedToday, true, "login dado")
	end)
end
