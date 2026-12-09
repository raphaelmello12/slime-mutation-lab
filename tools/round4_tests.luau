-- Testes da rodada 4: golpes por elemento, tabela de tipos (matriz), estrelas/fusão,
-- créditos de fusão por Robux e captura retunada.

local Battle = require("../src/shared/Battle")
local Capture = require("../src/shared/Capture")
local Fusion = require("../src/shared/Fusion")
local Power = require("../src/shared/Power")
local ProfileData = require("../src/shared/ProfileData")
local Receipts = require("../src/shared/Receipts")
local SkillRules = require("../src/shared/SkillRules")
local TypeChart = require("../src/shared/TypeChart")
local ValidateConfig = require("../src/shared/ValidateConfig")

local OPTIONS = { historyLimit = 10, boostCapSeconds = 3600 }

local function slime(uid: string, slimeId: string, stars: number?): any
	return {
		uid = uid,
		slimeId = slimeId,
		mutations = {},
		obtainedAt = 100,
		auraId = "",
		inFlask = true,
		stars = stars or 0,
	}
end

local function profile(): any
	return {
		coins = 0,
		inventory = {},
		team = {},
		shelf = { "", "", "" },
		cosmetics = {},
		equipped = {},
		fusionCredits = {},
		purchaseHistory = {},
	}
end

return function(test, eq, close, config)
	test("config da rodada 4 valida", function()
		local problems: { string } = {}
		ValidateConfig.round4(config, problems)
		eq(#problems, 0, table.concat(problems, "; "))
	end)

	test("matriz de tipos 18x18 com o modelo clássico", function()
		local chart = config.TypeChart
		eq(#chart.order, 18, "18 elementos")
		eq(#chart.matrix, 18, "18 linhas")
		local function m(a: string, d: string): number
			return TypeChart.multiplier(chart, a, d)
		end
		eq(m("Fogo", "Planta"), 2, "fogo > planta")
		eq(m("Agua", "Fogo"), 2, "água > fogo")
		eq(m("Planta", "Agua"), 2, "planta > água")
		eq(m("Eletrico", "Terra"), 0, "elétrico não afeta terra")
		eq(m("Normal", "Fantasma"), 0, "normal não afeta fantasma")
		eq(m("Fantasma", "Normal"), 0, "fantasma não afeta normal")
		eq(m("Terra", "Voador"), 0, "terra não afeta voador")
		eq(m("Psiquico", "Sombrio"), 0, "psíquico não afeta sombrio")
		eq(m("Dragao", "Fada"), 0, "dragão não afeta fada")
		eq(m("Veneno", "Metal"), 0, "veneno não afeta metal")
		eq(m("Lutador", "Fantasma"), 0, "lutador não afeta fantasma")
		eq(m("Gelo", "Dragao"), 2, "gelo > dragão")
		eq(m("Fada", "Dragao"), 2, "fada > dragão")
		eq(m("Metal", "Fada"), 2, "metal > fada")
		eq(m("Fogo", "Agua"), 0.5, "fogo < água")
		eq(m("Normal", "Normal"), 1, "neutro")
		-- Contagem do modelo clássico: 51 vantagens, 61 resistências, 8 imunidades.
		local counts = { [2] = 0, [0.5] = 0, [0] = 0 }
		for _, row in chart.matrix do
			for _, value in row do
				if counts[value] ~= nil then
					counts[value] += 1
				end
			end
		end
		eq(counts[2], 51, "vantagens")
		eq(counts[0.5], 61, "resistências")
		eq(counts[0], 8, "imunidades")
	end)

	test("54 golpes, 3 por elemento, nomes únicos", function()
		eq(#config.Skills.list, 54, "54 golpes")
		local names: { [string]: boolean } = {}
		for _, skill in config.Skills.list do
			if names[skill.displayName] then
				error(`nome repetido {skill.displayName}`)
			end
			names[skill.displayName] = true
		end
		for _, element in config.Elements do
			local kit = config.skillsByElement[element.id]
			eq(kit.basic ~= nil and kit.strong ~= nil and kit.utility ~= nil, true, element.id)
			eq(kit.strong.cooldown > 0, true, `{element.id} forte tem recarga`)
			eq(kit.strong.power > kit.basic.power, true, `{element.id} forte bate mais`)
		end
	end)

	test("raridade e estrelas destravam golpes", function()
		local function kinds(rarityId: string, stars: number): string
			local list = {}
			for _, skill in SkillRules.learned(config, "Fogo", rarityId, stars) do
				table.insert(list, skill.kind)
			end
			return table.concat(list, ",")
		end
		eq(kinds("Comum", 0), "basic", "comum 0★")
		eq(kinds("Comum", 1), "basic,utility", "comum 1★")
		eq(kinds("Comum", 2), "basic,utility,strong", "comum 2★")
		eq(kinds("Incomum", 0), "basic,utility", "incomum 0★")
		eq(kinds("Incomum", 1), "basic,utility,strong", "incomum 1★")
		eq(kinds("Raro", 0), "basic,utility,strong", "raro 0★")
		eq(#SkillRules.learned(config, "Fogo", "Comum", 0, true), 3, "chefe sabe tudo")
	end)

	test("IA escolhe suporte útil, depois forte, depois básico", function()
		local kit = config.skillsByElement.Agua
		local unit = {
			skills = { kit.basic, kit.utility, kit.strong },
			cooldowns = {},
			hp = 50,
			maxHp = 100,
			shield = 0,
			buffs = {},
		}
		local target = { elementId = "Fogo", status = nil, debuffs = {} }
		eq(SkillRules.choose(unit, target, config).kind, "utility", "escudo com HP baixo")
		unit.shield = 10
		eq(SkillRules.choose(unit, target, config).kind, "strong", "forte pronto")
		unit.cooldowns[kit.strong.id] = 2
		eq(SkillRules.choose(unit, target, config).kind, "basic", "forte em recarga")
		-- Forte que não afeta o alvo não é escolhido.
		local electric = config.skillsByElement.Eletrico
		local zap =
			{ skills = { electric.basic, electric.strong }, cooldowns = {}, hp = 1, maxHp = 1 }
		local ground = { elementId = "Terra", debuffs = {} }
		eq(SkillRules.choose(zap, ground, config).kind, "basic", "sem forte inútil")
		eq(SkillRules.effectivenessLabel(config, 2), "Super eficaz!", "super")
		eq(SkillRules.effectivenessLabel(config, 0.5), "Pouco eficaz", "pouco")
		eq(SkillRules.effectivenessLabel(config, 0), "Sem efeito", "sem efeito")
		eq(SkillRules.effectivenessLabel(config, 1), "", "normal")
	end)

	test("luta com golpes: nomes, recarga, sem efeito = 0 de dano", function()
		local player = Battle.fighterFromSlime(slime("a", "slime_eletrico_04", 0), config, "p1")
		local enemy = Battle.wildFighter("slime_terra_01", 0, config)
		local sim = Battle.newSim({ player }, { enemy }, 42, config)
		local seenStrong = false
		for _ = 1, 6 do
			for _, hit in Battle.stepRound(sim) do
				if hit.from == "p1" and hit.kind ~= "utility" and hit.kind ~= "status" then
					eq(hit.multiplier, 0, "elétrico em terra")
					eq(hit.amount, 0, "sem efeito não tira HP")
				end
				if hit.from == "p1" and hit.kind == "strong" then
					seenStrong = true
				end
				if hit.from ~= "" and hit.kind ~= "skip" and hit.kind ~= "status" then
					eq(
						type(hit.skillName) == "string" and hit.skillName ~= "",
						true,
						"nome do golpe"
					)
				end
			end
		end
		eq(seenStrong, false, "não gasta o forte num alvo imune")
		-- Mesma luta, mesmo seed = mesmo log.
		local first = Battle.resolve(
			{ player },
			{ Battle.wildFighter("slime_planta_01", 0, config) },
			7,
			config
		)
		local second = Battle.resolve(
			{ player },
			{ Battle.wildFighter("slime_planta_01", 0, config) },
			7,
			config
		)
		eq(table.concat(first.log, "\n"), table.concat(second.log, "\n"), "determinístico")
		eq(first.winner, "player", "épico vence comum")
	end)

	test("efeitos: escudo absorve, status tira HP, buff aumenta dano", function()
		local fire = Battle.fighterFromSlime(slime("f", "slime_fogo_04", 0), config, "p1")
		local enemy = Battle.wildFighter("slime_planta_01", 2, config)
		local sim = Battle.newSim({ fire }, { enemy }, 5, config)
		local burned = false
		for _ = 1, 12 do
			for _, hit in Battle.stepRound(sim) do
				if hit.kind == "status" and hit.skillName == "Queimado" then
					burned = true
				end
			end
		end
		eq(burned, true, "queimadura causou dano por rodada")
		local view = Battle.view(sim)
		eq(#view.players[1].skills, 3, "épico mostra 3 golpes")
	end)

	test("estrelas: bônus linear de HP e ATK por raridade", function()
		close(Power.starFactor("Comum", 5, config), 1.10, 1e-9, "comum 5★ +10%")
		close(Power.starFactor("Incomum", 5, config), 1.20, 1e-9, "incomum 5★ +20%")
		close(Power.starFactor("Raro", 5, config), 1.30, 1e-9, "raro 5★ +30%")
		close(Power.starFactor("Epico", 5, config), 1.40, 1e-9, "épico 5★ +40%")
		close(Power.starFactor("Lendario", 5, config), 1.50, 1e-9, "lendário 5★ +50%")
		close(Power.starFactor("Mitico", 5, config), 1.75, 1e-9, "mítico 5★ +75%")
		local base = { hp = 100, atk = 10, def = 10, spd = 10 }
		local zero = Power.effectiveStats(base, 0, "Mitico", {}, config, 0)
		local five = Power.effectiveStats(base, 0, "Mitico", {}, config, 5)
		close(five.hp / zero.hp, 1.75, 1e-9, "hp")
		close(five.atk / zero.atk, 1.75, 1e-9, "atk")
		close(five.def, zero.def, 1e-9, "def não muda")
	end)

	test("custo de fusão = base da raridade × estrela de destino", function()
		-- Base afinada pela simulação: Comum 1000 (o pedido citava 500 como exemplo).
		eq(Fusion.cost(config, "Comum", 1), 1000, "0→1")
		eq(Fusion.cost(config, "Comum", 5), 15000, "4→5 (marco do 5★, rodada 8)")
		eq(Fusion.totalCost(config, "Comum", 5), 67000, "5★ comum soma")
		eq(Fusion.copiesFor(5), 32, "32 cópias")
		local ratios = { Comum = 1, Incomum = 1.5, Raro = 3, Epico = 4, Lendario = 6, Mitico = 12 }
		for rarityId, ratio in ratios do
			close(
				config.Fusion.byRarity[rarityId].baseCost / config.Fusion.byRarity.Comum.baseCost,
				ratio,
				1e-9,
				rarityId
			)
		end
		eq(Fusion.bracketFor(config, 1000).id, "fusao_p", "faixa P")
		eq(Fusion.bracketFor(config, 4000).id, "fusao_m", "faixa M")
		eq(Fusion.bracketFor(config, 60000).id, "fusao_xg", "faixa XG")
		-- Rodada 8: XXG cobre o marco do 5★ Mítico (180.000).
		eq(
			Fusion.bracketFor(config, Fusion.cost(config, "Mitico", 5)).id,
			"fusao_xxg",
			"faixa XXG cobre mítico 5★"
		)
		eq(Fusion.bracketFor(config, 200001), nil, "acima da maior faixa")
	end)

	test("fusão: mesma espécie e estrelas, resultado +1★ com o melhor dos dois", function()
		local data = profile()
		local a = slime("a", "slime_fogo_01", 0)
		local b = slime("b", "slime_fogo_01", 0)
		b.auraId = "Prisma"
		b.mutations = { "ArcoIris" }
		b.obtainedAt = 50
		a.mutations = { "Dourado" }
		a.auraId = "Brilho"
		local other = slime("c", "slime_fogo_03", 0)
		local starred = slime("d", "slime_fogo_01", 1)
		table.insert(data.inventory, a)
		table.insert(data.inventory, b)
		table.insert(data.inventory, other)
		table.insert(data.inventory, starred)
		data.team = { "a", "b" }
		data.shelf = { "b", "", "" }
		data.cosmetics = { "cartola" }
		data.equipped = { b = { cabeca = "cartola" } }

		local partners = Fusion.partners(data, config, "a")
		eq(#partners, 1, "só o b")
		eq(partners[1], "b", "parceiro")
		eq(Fusion.deny(data, config, "a", "c"), "species", "outra espécie")
		eq(Fusion.deny(data, config, "a", "d"), "stars", "outra estrela")
		eq(Fusion.deny(data, config, "a", "a"), "same", "ele mesmo")
		eq(Fusion.deny(data, config, "a", "zzz"), "missing", "não existe")
		eq(Fusion.deny(data, config, "a", "b"), nil, "pode")
		eq(Fusion.payDeny(data, config, "a", "coins"), "not_enough_coins", "sem moedas")
		eq(Fusion.payDeny(data, config, "a", "credit"), "no_credit", "sem crédito")
		eq(Fusion.payDeny(data, config, "a", "robux"), "bad_method", "método inválido")

		data.coins = 1100
		local result = Fusion.apply(data, config, "a", "b", "coins")
		eq(data.coins, 100, "pagou 1000")
		eq(result.uid, "a", "fica o A")
		eq(result.stars, 1, "+1 estrela")
		eq(result.auraId, "Prisma", "melhor aura")
		eq(result.mutations[1], "ArcoIris", "melhor mutação")
		eq(#result.mutations, 1, "uma mutação")
		eq(result.level, nil, "sem nível de slime")
		eq(result.obtainedAt, 50, "mais antigo")
		eq(#data.inventory, 3, "B consumido")
		eq(table.find(data.team, "b"), nil, "B saiu do time")
		eq(data.shelf[1], "", "B saiu da prateleira")
		eq(data.equipped.b, nil, "cosmético de B desequipado")
		eq(table.find(data.cosmetics, "cartola") ~= nil, true, "cosmético volta ao inventário")
		-- Agora a e d têm 1★: podem fundir de novo.
		eq(Fusion.deny(data, config, "a", "d"), nil, "1★ + 1★")
	end)

	test("fusão no máximo de estrelas é recusada", function()
		local data = profile()
		table.insert(data.inventory, slime("a", "slime_fogo_01", 5))
		table.insert(data.inventory, slime("b", "slime_fogo_01", 5))
		eq(Fusion.deny(data, config, "a", "b"), "max", "5★ é o máximo")
		eq(#Fusion.partners(data, config, "a"), 0, "sem parceiros")
	end)

	test("Robux: recibo credita a faixa e a fusão gasta o crédito (sem moedas)", function()
		local data = profile()
		table.insert(data.inventory, slime("a", "slime_fogo_04", 0))
		table.insert(data.inventory, slime("b", "slime_fogo_04", 0))
		local coins, bracket = Fusion.quote(data, config, "a")
		eq(coins, 4000, "épico 0→1")
		eq(bracket.id, "fusao_m", "faixa M")
		local product = config.devProductsById[bracket.productKey]
		eq(
			Receipts.apply(data, "r1", product.productId, config.DevProducts, 0, OPTIONS),
			"granted",
			"recibo"
		)
		eq(
			Receipts.apply(data, "r1", product.productId, config.DevProducts, 0, OPTIONS),
			"duplicate",
			"idempotente"
		)
		eq(data.fusionCredits.fusao_m, 1, "1 crédito")
		eq(Fusion.payDeny(data, config, "a", "credit"), nil, "crédito paga")
		Fusion.apply(data, config, "a", "b", "credit")
		eq(data.fusionCredits.fusao_m, 0, "crédito gasto")
		eq(data.coins, 0, "moedas intactas")
		eq(data.inventory[1].stars, 1, "1★")
		-- Crédito maior paga fusão menor; menor não paga maior.
		Fusion.addCredit(data, "fusao_p", 1)
		table.insert(data.inventory, slime("c", "slime_fogo_04", 1))
		eq(Fusion.payDeny(data, config, "a", "credit"), "no_credit", "P não paga 8.000")
		Fusion.addCredit(data, "fusao_xg", 1)
		eq(Fusion.creditFor(data, config, 6000), "fusao_xg", "XG paga M")
	end)

	test("perfil antigo sem estrelas vira 0★; valor inválido é corrigido", function()
		local data = profile()
		data.inventory = { slime("a", "slime_fogo_01"), slime("b", "slime_fogo_01") }
		data.inventory[1].stars = nil
		data.inventory[2].stars = 99
		ProfileData.sanitize(data, config, 3)
		eq(data.inventory[1].stars, 0, "sem campo")
		eq(data.inventory[2].stars, 5, "teto")
	end)

	test("captura retunada: Comum 8% derrotado e 2% HP cheio, premium ~1,9x", function()
		local rules = config.Combat.capture
		local basic = Capture.chargeFactor(config.chargesById.carga_basica, rules)
		local super = Capture.chargeFactor(config.chargesById.carga_super, rules)
		local comum = config.raritiesById.Comum.captureBase
		close(
			Capture.chance(comum, basic, 0, true, 1, 1, rules, config.Gun),
			0.08,
			1e-9,
			"derrotado"
		)
		close(
			Capture.chance(comum, basic, 0.01, false, 1, 1, rules, config.Gun),
			0.08,
			0.002,
			"HP baixo"
		)
		close(
			Capture.chance(comum, basic, 1, false, 1, 1, rules, config.Gun),
			0.02,
			1e-9,
			"HP cheio"
		)
		close(
			Capture.chance(comum, super, 0, true, 1, 1, rules, config.Gun),
			0.152,
			1e-9,
			"premium"
		)
		local expected =
			{ Incomum = 0.05, Raro = 0.03, Epico = 0.015, Lendario = 0.007, Mitico = 0.003 }
		for rarityId, value in expected do
			close(config.raritiesById[rarityId].captureBase, value, 1e-9, rarityId)
		end
		local superRare = Capture.baseFor(config.raritiesById.Lendario, true, config.Hunting)
		-- Rodada 12: base própria do super raro (era 0,7% × 0,45 ≈ 0,3%).
		-- Rodada 14: 7%/3,5% → 4%/2% (raros aparecem mais, captura mais difícil).
		-- Rodada 15 (B1): 4%/2% → 3,2%/1,6% com bônus amortecidos (round15_tests).
		close(superRare, 0.032, 1e-6, "super raro lendário 3,2% (rodada 15)")
		close(
			Capture.baseFor(config.raritiesById.Mitico, true, config.Hunting),
			0.016,
			1e-6,
			"super raro mítico 1,6% (rodada 15)"
		)
		eq(config.Hunting.throwsPerFight, 1, "1 arremesso por luta")
	end)
end
