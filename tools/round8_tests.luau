-- Testes da rodada 8 (parte 0): raridade genérica, espécies ápice, ovos por tier,
-- pity compartilhado, ovo diário de chefe, regra de ouro (pago ⊆ grátis),
-- conformidade, Laboratório de Mutação novo, reroll de elemento, venda ao NPC,
-- ações da bolsa e migração v5.

local RarityStyle = require("../src/shared/RarityStyle")
local EggRules = require("../src/shared/EggRules")
local FreePaths = require("../src/shared/FreePaths")
local Compliance = require("../src/shared/Compliance")
local Breeding = require("../src/shared/Breeding")
local Reroll = require("../src/shared/Reroll")
local SellRules = require("../src/shared/SellRules")
local BagRules = require("../src/shared/BagRules")
local Receipts = require("../src/shared/Receipts")
local Migrations = require("../src/shared/Migrations")
local ProfileData = require("../src/shared/ProfileData")
local RNG = require("../src/shared/RNG")

local function flat(value: number): any
	return { hp = value, atk = value, def = value, spAtk = value, spDef = value, spd = value }
end

local function slime(uid: string, slimeId: string, extra: any?): any
	local result: any = {
		uid = uid,
		slimeId = slimeId,
		mutations = {},
		obtainedAt = 0,
		auraId = "",
		inFlask = true,
		stars = 0,
		ivs = flat(50),
	}
	for key, value in extra or {} do
		result[key] = value
	end
	return result
end

local function profile(inventory: { any }, coins: number?): any
	return {
		coins = coins or 0,
		inventory = inventory,
		maxSlots = 200,
		team = {},
		shelf = {},
		dex = {},
		stats = { hatches = 0 },
		charges = {},
		xp = 10 ^ 9,
	}
end

local function counter(): () -> string
	local n = 0
	return function(): string
		n += 1
		return `u{n}`
	end
end

local function inputOf(rarityId: string, stars: number, extra: any?): any
	local result: any = {
		slimeId = "x",
		rarityId = rarityId,
		elementId = "Fogo",
		stars = stars,
		ivAverage = 0,
		hasAura = false,
	}
	for key, value in extra or {} do
		result[key] = value
	end
	return result
end

return function(test: any, eq: any, close: any, config: any)
	test("rodada 8: raridade genérica serve todas as raridades", function()
		for _, rarity in config.Rarities do
			local style = RarityStyle.get(config, rarity.id)
			eq(style.displayName, rarity.displayName, "nome")
			eq(#style.gradient, 2, `gradiente {rarity.id}`)
			assert(style.hatch.seconds > 0, "duração")
		end
		local mitico = RarityStyle.get(config, "Mitico").hatch
		assert(mitico.rainbow and mitico.music, "Mítico: arco-íris e música")
		for _, rarity in config.Rarities do
			assert(
				RarityStyle.get(config, rarity.id).hatch.seconds <= mitico.seconds,
				"Mítico é a maior animação"
			)
		end
		eq(RarityStyle.announceLevel(config, "Comum"), nil, "Comum sem anúncio")
		eq(RarityStyle.announceLevel(config, "Raro"), "chat", "Raro no chat")
		eq(RarityStyle.announceLevel(config, "Epico"), "chat", "Épico no chat")
		eq(RarityStyle.announceLevel(config, "Lendario"), "banner", "Lendário com banner")
		eq(RarityStyle.announceLevel(config, "Mitico"), "banner", "Mítico com banner")
		eq(RarityStyle.get(config, "nada").displayName, "nada", "id desconhecido não quebra")
	end)

	test("rodada 8: todo elemento tem Lendário e Mítico (com visual)", function()
		for _, element in config.Elements do
			local has = { Lendario = false, Mitico = false }
			for _, def in config.AllSlimes do
				if def.elementId == element.id and def.mutant ~= true and def.eventId == nil then
					if has[def.rarityId] ~= nil then
						has[def.rarityId] = true
					end
				end
			end
			assert(has.Lendario, `{element.id} sem Lendário`)
			assert(has.Mitico, `{element.id} sem Mítico`)
		end
		for _, def in config.ApexSlimes do
			assert(config.SlimeLooks.species[def.id] ~= nil, `sem visual {def.id}`)
			assert(not string.find(def.displayName, "%d"), "nome sem número")
		end
		-- Ápice nasce como super raro (caminho grátis).
		local Spawning = require("../src/shared/Spawning")
		local pool = Spawning.superRarePool(config)
		local ids = {}
		for _, entry in pool do
			ids[entry.id] = true
		end
		eq(ids.slime_fada_06, true, "Feérica no super raro")
		eq(ids.slime_fada_04, nil, "Celestina continua só de chefe")
	end)

	test("rodada 8: chances dos ovos somam 100% e Chefe = Premium", function()
		local keys = { "chefe", "premium" }
		for _, biome in config.Hunting.biomes do
			table.insert(keys, EggRules.key("basico", biome.id))
			table.insert(keys, EggRules.key("bioma", biome.id))
		end
		for _, key in keys do
			local odds = EggRules.odds(config, key, 1)
			assert(odds ~= nil, `odds de {key}`)
			close(odds.total, 1, 1e-9, `soma {key}`)
			for _, row in odds.slimes do
				assert(row.probability > 0, "toda linha tem chance")
			end
		end
		local chefe = EggRules.odds(config, "chefe", 1)
		local premium = EggRules.odds(config, "premium", 1)
		eq(#chefe.slimes, #premium.slimes, "mesmo pool")
		for index, row in chefe.slimes do
			eq(premium.slimes[index].slimeId, row.slimeId, "mesmo slime")
			close(premium.slimes[index].probability, row.probability, 1e-12, "mesma chance")
		end
		for _, rarity in chefe.rarities do
			if rarity.rarityId == "Lendario" then
				close(rarity.probability, 0.01, 1e-9, "Lendário 1%")
			elseif rarity.rarityId == "Mitico" then
				close(rarity.probability, 0.001, 1e-9, "Mítico 0,1%")
			end
		end
		-- Sorte muda a chance mostrada na hora.
		local lucky = EggRules.odds(config, "premium", 2)
		local function legend(odds: any): number
			for _, rarity in odds.rarities do
				if rarity.rarityId == "Lendario" then
					return rarity.probability
				end
			end
			return 0
		end
		assert(legend(lucky) > legend(premium), "boost de sorte aparece nas chances")
		-- Básico tem raridades altas menores que o Bioma do mesmo lugar.
		local basico = EggRules.odds(config, "basico:planalto", 1)
		local bioma = EggRules.odds(config, "bioma:planalto", 1)
		local function high(odds: any): number
			local total = 0
			for _, rarity in odds.rarities do
				if
					rarity.rarityId == "Epico"
					or rarity.rarityId == "Lendario"
					or rarity.rarityId == "Mitico"
				then
					total += rarity.probability
				end
			end
			return total
		end
		assert(high(basico) < high(bioma), "Básico pior que Bioma")
		eq(EggRules.parse(config, "bioma:vila_nevada"), nil, "bioma de evento fora")
		eq(EggRules.parse(config, "chefe:clareira"), nil, "chefe não tem bioma")
		eq(EggRules.parse(config, "premium"), config.EggTiers.tiers.premium, "premium ok")
	end)

	test("rodada 8: inventário de ovos, drop de selvagem e ovo diário de chefe", function()
		local data = profile({ slime("a", "slime_fogo_01") })
		local max = EggRules.bagMax(data, config)
		eq(max, config.EggTiers.bag.base, "começa no base")
		eq(EggRules.add(data, config, "basico:clareira", max + 5), max, "limite")
		eq(EggRules.add(data, config, "premium", 3), 3, "Premium não ocupa espaço")
		eq(EggRules.bagUsed(data, config), max, "usado só grátis")
		eq(EggRules.claimBossEgg(data, config, "boss_vulcao", 86400 * 10 + 5), "bag_full", "cheio")
		assert(EggRules.bossEggReady(data, "boss_vulcao", 86400 * 10 + 5), "cheio não marca o dia")
		data.coins = 10 ^ 6
		eq((EggRules.expand(data, config)), nil, "expandiu")
		eq(EggRules.bagMax(data, config), max + config.EggTiers.bag.step, "+step")
		local day = 86400 * 10
		eq(EggRules.claimBossEgg(data, config, "boss_vulcao", day + 5), nil, "1º do dia")
		eq(
			EggRules.claimBossEgg(data, config, "boss_vulcao", day + 80000),
			"claimed_today",
			"1x/dia"
		)
		eq(EggRules.claimBossEgg(data, config, "boss_pantano", day + 80000), nil, "por chefe")
		eq(EggRules.claimBossEgg(data, config, "boss_vulcao", day + 86400), nil, "reset UTC")
		eq(EggRules.count(data, "chefe"), 3, "3 ovos de chefe")
		-- Drops: 3% de Básico em qualquer bioma; Bioma só nos altos.
		local stream = RNG.makeStream(7)
		local basic, biome = 0, 0
		for _ = 1, 100000 do
			for _, key in EggRules.wildDrops(config, "planalto", stream) do
				if string.sub(key, 1, 6) == "basico" then
					basic += 1
				else
					biome += 1
				end
			end
		end
		close(basic / 100000, config.EggTiers.drops.basicoChance, 0.003, "Básico ~3%")
		close(biome / 100000, config.EggTiers.drops.biomaChanceByOrder[6], 0.002, "Bioma")
		local low = 0
		for _ = 1, 20000 do
			for _, key in EggRules.wildDrops(config, "clareira", stream) do
				if string.sub(key, 1, 5) == "bioma" then
					low += 1
				end
			end
		end
		eq(low, 0, "Clareira não dá Ovo de Bioma")
	end)

	test("rodada 8: abrir ovos sorteia tudo antes, pity compartilhado, IV e NOVO!", function()
		local data = profile({ slime("a", "slime_fogo_01") })
		data.dex = { slime_fogo_01 = true }
		EggRules.add(data, config, "premium", 200)
		EggRules.add(data, config, "chefe", 10)
		eq(EggRules.openDeny(data, config, "premium", 2), "bad_count", "só 1/3/8")
		eq(EggRules.openDeny(data, config, "basico:clareira", 1), "no_eggs", "sem ovo")
		eq(EggRules.openDeny(data, config, "xyz", 1), "unknown", "desconhecido")
		data.maxSlots = 3
		eq(EggRules.openDeny(data, config, "premium", 3), "inventory_full", "sem espaço")
		data.maxSlots = 10000
		-- Sorte 0 quase zera Épico+ → o pity precisa garantir no 10º.
		local rng = RNG.makeStream(3)
		local results = {}
		for _, count in { 8, 1, 1 } do
			for _, row in EggRules.open(data, config, "chefe", count, 0.0001, rng, counter(), 1000) do
				table.insert(results, row)
			end
		end
		local epicOrBetter = 0
		for _, row in results do
			if RarityStyle.atLeast(config, row.rarityId, "Epico") then
				epicOrBetter += 1
			end
		end
		assert(epicOrBetter >= 1, "Épico+ garantido em 10 aberturas")
		-- O contador continua no Premium (mesmo contador).
		local before = data.eggPity.Lendario or 0
		EggRules.open(data, config, "premium", 1, 0.0001, rng, counter(), 1000)
		assert(
			(data.eggPity.Lendario or 0) == before + 1 or (data.eggPity.Lendario or 0) == 0,
			"mesmo contador"
		)
		-- Lendário+ garantido em 60 sem sorte.
		local data2 = profile({ slime("a", "slime_fogo_01") })
		EggRules.add(data2, config, "premium", 60)
		local legend = 0
		local opened = 0
		while opened < 60 do
			for _, row in EggRules.open(data2, config, "premium", 1, 0.0001, rng, counter(), 1000) do
				if RarityStyle.atLeast(config, row.rarityId, "Lendario") then
					legend += 1
				end
			end
			opened += 1
		end
		assert(legend >= 1, "Lendário+ garantido em 60")
		-- Premium: marca origem paga e IV com piso maior; chefe não marca.
		local premiumRow = data2.inventory[#data2.inventory]
		eq(premiumRow.paidRandom, true, "premium = aleatório pago")
		assert(premiumRow.tradeLockedUntil > 1000, "trava de 24 h")
		local chefeSlime = nil
		for _, entry in data.inventory do
			if entry.paidRandom == nil and entry.uid ~= "a" then
				chefeSlime = entry
			end
		end
		assert(chefeSlime ~= nil, "chocado do chefe sem marca paga")
		-- NOVO! só na 1ª vez que a espécie aparece.
		local data3 = profile({ slime("a", "slime_fogo_01") })
		data3.dex = {}
		EggRules.add(data3, config, "basico:clareira", 8)
		local seen = {}
		for _, row in EggRules.open(data3, config, "basico:clareira", 8, 1, rng, counter(), 0) do
			eq(row.isNew, seen[row.slimeId] == nil, "NOVO! uma vez por espécie")
			seen[row.slimeId] = true
		end
		eq(EggRules.count(data3, "basico:clareira"), 0, "gastou os 8")
	end)

	test("rodada 8: regra de ouro (tudo pago também sai de graça)", function()
		local violations = {}
		for _, item in FreePaths.violations(config) do
			-- Cosméticos são conferidos no teste do catálogo (rodada 8, parte 2).
			if string.sub(item, 1, 10) ~= "cosmetics:" then
				table.insert(violations, item)
			end
		end
		eq(table.concat(violations, ", "), "", "pago sem caminho grátis")
		local free = FreePaths.free(config)
		for _, entry in EggRules.pool(config, "premium", nil) do
			assert(free.slimes[entry.slimeId], `premium {entry.slimeId} sem caminho grátis`)
		end
		eq(#Compliance.coinProducts(config), 0, "nenhum produto vende moedas")
		for _, pass in config.Monetization.gamePasses do
			eq(pass.slimeId, nil, `{pass.id} não dá slime`)
		end
	end)

	test("rodada 8: conformidade (PolicyService, aleatório pago, troca)", function()
		local brazil = Compliance.fromPolicyInfo(config, {
			ArePaidRandomItemsRestricted = true,
			IsPaidItemTradingAllowed = false,
		})
		local open = Compliance.fromPolicyInfo(config, {
			ArePaidRandomItemsRestricted = false,
			IsPaidItemTradingAllowed = true,
		})
		eq(Compliance.canOffer(config, brazil, "ovo_premium_1"), false, "sem Premium no Brasil")
		-- Rodada 10 (S12): carga é item fixo; o pacote aparece também no Brasil.
		eq(Compliance.canOffer(config, brazil, "pacote_cargas_super"), true, "carga Robux é fixa")
		eq(Compliance.canOffer(config, brazil, "slime_escolhido_epico"), true, "alternativa direta")
		eq(Compliance.canOffer(config, brazil, "reroll_escolher"), true, "reroll direto ok")
		eq(Compliance.canOffer(config, open, "ovo_premium_1"), true, "Premium onde pode")
		eq(
			Compliance.canOffer(config, open, "slime_escolhido_epico"),
			false,
			"alternativa só onde restrito"
		)
		eq(Compliance.fromPolicyInfo(config, nil).paidRandomRestricted, true, "erro = restrito")
		local paid = slime("p", "slime_fogo_01", { paidRandom = true })
		eq(Compliance.tradeSlimeDeny(paid, open, brazil), "paid_trade_blocked", "bloqueia")
		eq(Compliance.tradeSlimeDeny(paid, open, open), nil, "libera")
		eq(
			Compliance.tradeSlimeDeny(slime("f", "slime_fogo_01"), brazil, brazil),
			nil,
			"grátis ok"
		)
		for _, key in config.Policy.paidRandomProducts do
			assert(config.devProductsById[key] ~= nil, `produto {key} existe`)
		end
		local choices = Compliance.directSlimeChoices(config, EggRules.pool(config, "chefe", nil))
		assert(#choices > 0, "tem Épicos à escolha")
		-- Recibos: ovo premium, reroll e slime direto.
		local data: any = { coins = 0, charges = {} }
		local options = { historyLimit = 50, boostCapSeconds = 3600 }
		Receipts.applyProduct(data, "e1", config.devProductsById.ovo_premium_3, 0, options)
		eq(data.eggBag.premium, 3, "3 ovos premium")
		Receipts.applyProduct(data, "e1", config.devProductsById.ovo_premium_3, 0, options)
		eq(data.eggBag.premium, 3, "idempotente")
		Receipts.applyProduct(data, "r1", config.devProductsById.reroll_escolher, 0, options)
		eq(data.rerollCredits, 1, "crédito de reroll")
		Receipts.applyProduct(data, "d1", config.devProductsById.slime_escolhido_epico, 0, options)
		eq(data.directSlimeCredits, 1, "crédito de slime direto")
		eq(data.coins, 0, "nada de moedas")
	end)

	test("rodada 8: mutação bate a tabela do Raphael", function()
		local expected = {
			Comum = { 0.02, 0.06 },
			Incomum = { 0.03, 0.09 },
			Raro = { 0.05, 0.15 },
			Epico = { 0.08, 0.24 },
		}
		for rarityId, pair in expected do
			local odds = Breeding.rarityOdds(
				config,
				{ inputOf(rarityId, 5), inputOf(rarityId, 5), inputOf(rarityId, 5) }
			)
			close(odds.Mitico, pair[1], 1e-9, `Mítico {rarityId} 5★`)
			close(odds.Lendario, pair[2], 1e-9, `Lendário {rarityId} 5★`)
			local total = 0
			for id, p in odds do
				total += p
				assert(
					RarityStyle.order(config, id) >= RarityStyle.order(config, rarityId),
					"nunca pior que a menor raridade"
				)
			end
			close(total, 1, 1e-9, "soma 1")
		end
		local legend = Breeding.rarityOdds(
			config,
			{ inputOf("Lendario", 5), inputOf("Lendario", 5), inputOf("Lendario", 5) }
		)
		close(legend.Mitico, 0.10, 1e-9, "teto do Mítico")
		close(legend.Lendario, 0.90, 1e-9, "resto Lendário")
		-- 0★ = 20% do 5★; 2 slimes = 60%.
		local zero = Breeding.rarityOdds(
			config,
			{ inputOf("Raro", 0), inputOf("Raro", 0), inputOf("Raro", 0) }
		)
		close(zero.Mitico, 0.05 * 0.2, 1e-9, "0★")
		local two = Breeding.rarityOdds(config, { inputOf("Raro", 5), inputOf("Raro", 5) })
		close(two.Mitico, 0.05 * 0.6, 1e-9, "2 slimes")
		-- Misturado = média.
		local mixed = Breeding.rarityOdds(
			config,
			{ inputOf("Comum", 5), inputOf("Epico", 5), inputOf("Raro", 5) }
		)
		close(mixed.Mitico, (0.02 + 0.08 + 0.05) / 3, 1e-9, "média")
		assert(mixed.Comum ~= nil or mixed.Raro ~= nil, "resto na raridade média")
		eq(mixed.Comum, nil, "média de Comum/Raro/Épico = Raro (nunca abaixo)")
		-- IV e aura: bônus até 15% e tetos respeitados.
		local boosted = Breeding.rarityOdds(config, {
			inputOf("Epico", 5, { ivAverage = 100, hasAura = true }),
			inputOf("Epico", 5, { ivAverage = 100, hasAura = true }),
			inputOf("Epico", 5, { ivAverage = 100, hasAura = true }),
		})
		close(boosted.Mitico, 0.08 * 1.15, 1e-9, "+15% no máximo")
		assert(boosted.Lendario <= config.Breeding.caps.Lendario + 1e-9, "teto Lendário")
		local legendBoost = Breeding.rarityOdds(config, {
			inputOf("Lendario", 5, { ivAverage = 100, hasAura = true }),
			inputOf("Lendario", 5, { ivAverage = 100, hasAura = true }),
			inputOf("Lendario", 5, { ivAverage = 100, hasAura = true }),
		})
		close(legendBoost.Mitico, 0.10, 1e-9, "teto de 10% mesmo com bônus")
		-- Espécie compatível com os elementos (ou mutante) e nunca a Celestina.
		local inputs = {
			inputOf("Comum", 5, { elementId = "Fogo" }),
			inputOf("Comum", 5, { elementId = "Agua" }),
			inputOf("Comum", 5, { elementId = "Agua" }),
		}
		local odds = Breeding.oddsFor(config, inputs)
		local total = 0
		for _, row in odds.species do
			total += row.probability
			local def = config.slimesById[row.slimeId]
			assert(row.slimeId ~= "slime_fada_04", "nunca Celestina")
			local ok = def.mutant == true
				or table.find(odds.elements, def.elementId) ~= nil
				or def.rarityId == "Raro"
			assert(ok, `espécie compatível {row.slimeId}`)
		end
		close(total, 1, 1e-9, "espécies somam 1")
	end)

	test("rodada 8: reroll de elemento mantém tudo e custa cada vez mais", function()
		local now = 1800000000
		local legend = slime("L", "slime_voador_04", {
			stars = 3,
			ivs = flat(77),
			auraId = "Prisma",
			nickname = "Bolinha",
		})
		local data = profile({ legend, slime("c", "slime_fogo_01") }, 10 ^ 7)
		eq(Reroll.randomDeny(data, config, "c", now), "rarity", "Comum não")
		local targets = Reroll.targets(config, legend)
		eq(#targets, #config.Elements - 1, "todos os outros elementos")
		eq(table.find(targets, "Voador"), nil, "nunca o atual")
		for _, row in Reroll.odds(config, legend) do
			close(row.probability, 1 / #targets, 1e-12, "uniforme")
		end
		local first = Reroll.cost(config, legend, now)
		local entry = Reroll.random(data, config, "L", now, function()
			return 0.5
		end)
		eq(legend.stars, 3, "estrelas")
		eq(legend.ivs.atk, 77, "IV")
		eq(legend.auraId, "Prisma", "aura")
		eq(legend.nickname, "Bolinha", "apelido")
		eq(config.slimesById[legend.slimeId].rarityId, "Lendario", "mesma raridade")
		assert(entry.from == "slime_voador_04" and entry.to == legend.slimeId, "log")
		assert(legend.tradeLockedUntil >= now + config.Trading.lockSeconds, "trava 24 h")
		eq(Reroll.cost(config, legend, now), first * config.Reroll.growth, "crescente")
		eq(Reroll.cost(config, legend, now + 7 * 86400), first, "zera na semana seguinte")
		-- Celestina não entra; Mítico de Fada no reroll é a Feérica.
		eq(
			Reroll.randomDeny(profile({ slime("C", "slime_fada_04") }, 10 ^ 9), config, "C", now),
			"exclusive",
			"Celestina"
		)
		eq(Reroll.equivalents(config, "Mitico").Fada, "slime_fada_06", "Feérica")
		-- Pago: pedido + crédito.
		Reroll.setPending(data, "L", "Fogo", now)
		eq(select(2, Reroll.applyPaid(data, config, now)), "no_credit", "sem crédito")
		data.rerollCredits = 1
		local paid = Reroll.applyPaid(data, config, now + 5)
		assert(paid ~= nil and paid.paid == true, "pago aplicado")
		eq(config.slimesById[legend.slimeId].elementId, "Fogo", "elemento escolhido")
		eq(data.rerollCredits, 0, "gastou o crédito")
		Reroll.setPending(data, "L", "Fogo", now)
		data.rerollCredits = 1
		eq(select(2, Reroll.applyPaid(data, config, now)), "same", "mesmo elemento recusado")
		eq(data.rerollCredits, 1, "crédito guardado")
	end)

	test("rodada 8: venda ao NPC respeita travas e não vira farm de moedas", function()
		local now = 5000
		local data = profile({
			slime("a", "slime_fogo_01"),
			slime("b", "slime_fogo_01"),
			slime("fav", "slime_fogo_01", { favorite = true }),
			slime("lock", "slime_fogo_01", { locked = true }),
			slime("new", "slime_fogo_01", { tradeLockedUntil = now + 10, paid = true }),
			slime("ep", "slime_fogo_04"),
			slime("only", "slime_agua_01"),
		})
		data.team = { "b" }
		eq(SellRules.quote(data, config, { "fav" }, now).denial, "favorite", "favorito")
		eq(SellRules.quote(data, config, { "lock" }, now).denial, "locked", "bloqueado")
		eq(SellRules.quote(data, config, { "b" }, now).denial, "team", "acompanhante")
		eq(
			SellRules.quote(data, config, { "new" }, now).denial,
			"trade_lock",
			"trava 24 h (só pago, rodada 12)"
		)
		eq(
			(SellRules.sell(data, config, { "only" }, now, {})),
			"confirm_last",
			"último da espécie"
		)
		eq(
			(SellRules.sell(data, config, { "ep" }, now, { confirmLast = true })),
			"confirm_warn",
			"Épico pede confirmação"
		)
		local coins = data.coins
		local denial, total = SellRules.sell(data, config, { "a" }, now, {})
		eq(denial, nil, "vendeu")
		eq(data.coins, coins + total, "moedas")
		-- Rodada 13: o preço leva o nível do jogador.
		local PlayerLevelR13 = require("../src/shared/PlayerLevel")
		eq(
			total,
			SellRules.price(config, slime("z", "slime_fogo_01"), PlayerLevelR13.of(data, config)),
			"preço"
		)
		-- Filtro em massa: Comuns 0★ com IV < 60, nunca os protegidos.
		local list = SellRules.filter(
			data,
			config,
			{ rarityIds = { "Comum" }, maxStars = 0, maxIv = 60 },
			now
		)
		for _, uid in list do
			assert(
				uid ~= "fav" and uid ~= "lock" and uid ~= "b" and uid ~= "new",
				"nunca protegido"
			)
		end
		-- Anti-arbitragem (rodada 13: preço sobe com o nível do jogador até ×1,5 e
		-- a Básica tem pacote): preço máximo (IV 100, nível máximo) < 85% do custo
		-- de capturar com a Básica no pacote mais barato; típico (IV 45, nível 1)
		-- acima de 25% do custo com a Básica avulsa.
		local ChargeShop = require("../src/shared/ChargeShop")
		local charge = ChargeShop.cheapestUnit(config, "carga_basica") :: number
		local single = config.chargesById.carga_basica.softCost
		local maxLevel = config.PlayerLevel.maxLevel
		for _, rarity in config.Rarities do
			local chance = rarity.captureBase
			if rarity.id == "Lendario" or rarity.id == "Mitico" then
				chance *= config.Hunting.superRare.captureMultiplier
			end
			local cost = charge / chance
			local singleCost = single / chance
			for stars = 0, 5 do
				local copies = 2 ^ stars
				local def = nil
				for _, candidate in config.AllSlimes do
					if candidate.rarityId == rarity.id and candidate.mutant ~= true then
						def = candidate
						break
					end
				end
				local best = SellRules.price(
					config,
					slime("x", def.id, { stars = stars, ivs = flat(100) }),
					maxLevel
				)
				local typical = SellRules.price(
					config,
					slime("x", def.id, { stars = stars, ivs = flat(45) }),
					1
				)
				local spent = cost * copies
				assert(
					best < 0.85 * spent,
					`{rarity.id} {stars}★ vende demais: {best} de {spent}`
				)
				assert(
					typical > 0.25 * singleCost * copies,
					`{rarity.id} {stars}★ vende pouco: {typical} de {singleCost * copies}`
				)
			end
		end
		-- Ovo comprado com moedas também não dá lucro na venda.
		local CoinRewardsMax =
			require("../src/shared/CoinRewards").sellLevelMult(config, config.PlayerLevel.maxLevel)
		for _, egg in config.Eggs do
			local HatchRoll = require("../src/shared/HatchRoll")
			local zone = config.zonesById[egg.zoneId]
			local prepared =
				HatchRoll.prepare(egg, config.slimesById, config.Rarities, zone.rarityWeights)
			local expected = 0
			for _, rarity in HatchRoll.odds(prepared, 1) do
				for _, row in rarity.slimes do
					expected += row.probability * SellRules.price(
						config,
						slime("x", row.id, { ivs = flat(45) })
					)
				end
			end
			assert(expected < 0.5 * egg.cost, `{egg.id}: venda esperada {expected} de {egg.cost}`)
			-- Rodada 13: no nível máximo (×1,5) continua abaixo de 75%.
			assert(
				expected * CoinRewardsMax < 0.75 * egg.cost,
				`{egg.id}: venda esperada no nível máximo {expected * CoinRewardsMax} de {egg.cost}`
			)
		end
	end)

	test("rodada 8: bolsa (favorito, cadeado, Equipar Melhores, Modo Excluir)", function()
		local data = profile({
			slime("weak", "slime_fogo_01"),
			slime("strong", "slime_fogo_04", { stars = 5 }),
			slime("mid", "slime_fogo_02", { stars = 2 }),
			slime("fav", "slime_agua_01"),
		})
		eq(select(2, BagRules.toggleFlag(data, "fav", "favorite")), true, "favoritou")
		eq(select(2, BagRules.toggleFlag(data, "fav", "favorite")), false, "desfavoritou")
		eq((BagRules.toggleFlag(data, "fav", "hack")), "bad_flag", "flag inválida")
		BagRules.toggleFlag(data, "fav", "locked")
		local best = BagRules.equipBest(data, config, 2)
		eq(best[1], "strong", "o mais forte primeiro")
		eq(#data.team, 2, "time de 2")
		eq(BagRules.releaseDeny(data, { "fav" }, data.team, 50), "locked", "bloqueado não sai")
		eq(BagRules.releaseDeny(data, { "strong" }, data.team, 50), "team", "acompanhante não sai")
		eq(BagRules.releaseDeny(data, { "weak", "weak" }, data.team, 50), "duplicate", "repetido")
		eq(BagRules.releaseDeny(data, { "weak" }, data.team, 50), nil, "ok")
		eq(BagRules.releaseMany(data, { "weak" }), 1, "soltou 1")
		eq(#data.inventory, 3, "sobrou 3")
	end)

	test("rodada 8: migração v5 e campos novos do perfil", function()
		local data: any = {
			dataVersion = 4,
			coins = 100,
			inventory = {
				slime("a", "slime_fogo_01", { breedReadyAt = 99 }),
				slime("b", "slime_fogo_01"),
			},
			incubator = { a = "a", b = "b", readyAt = 10, rarityId = "Raro" },
		}
		Migrations.run(data, config, 0)
		eq(data.dataVersion, Migrations.CURRENT, "versão nova")
		eq(data.incubator, nil, "incubação antiga cancelada")
		eq(data.coins, 2600, "custo antigo devolvido")
		eq(data.inventory[1].breedReadyAt, nil, "recarga antiga some")
		data.eggBag = { premium = 2.7, lixo = -1 }
		data.inventory[1].favorite = "sim"
		ProfileData.sanitize(data, config, 3)
		eq(data.eggBag.premium, 2, "inteiro")
		eq(data.eggBag.lixo, nil, "negativo some")
		eq(data.inventory[1].favorite, nil, "flag inválida some")
	end)
end
