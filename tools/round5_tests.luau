-- Testes da rodada 5: nomes próprios, mutantes, apelidos, trocas atômicas,
-- incubadora de mutação, frascos que rendem e eventos globais.

local Breeding = require("../src/shared/Breeding")
local Fusion = require("../src/shared/Fusion")
local Income = require("../src/shared/Income")
local Inventory = require("../src/shared/Inventory")
local Locale = require("../src/shared/Locale")
local Nickname = require("../src/shared/Nickname")
local ProfileData = require("../src/shared/ProfileData")
local Receipts = require("../src/shared/Receipts")
local Spawning = require("../src/shared/Spawning")
local Trade = require("../src/shared/Trade")
local ValidateConfig = require("../src/shared/ValidateConfig")
local WorldEvents = require("../src/shared/WorldEvents")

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

local function profile(slimes: { any }, coins: number?): any
	return {
		coins = coins or 0,
		inventory = slimes,
		maxSlots = 25,
		team = {},
		shelf = { "", "", "" },
		shelfSlots = 3,
		cosmetics = {},
		equipped = {},
		materials = {},
		purchaseHistory = {},
	}
end

local function fixed(values: { number }): () -> number
	local index = 0
	return function()
		index += 1
		return values[((index - 1) % #values) + 1]
	end
end

return function(test, eq, close, config)
	test("config da rodada 5 valida", function()
		local problems: { string } = {}
		ValidateConfig.round5(config, problems)
		eq(#problems, 0, table.concat(problems, "; "))
	end)

	test("72 espécies com nome próprio, único e sem número", function()
		eq(#config.Slimes, 72, "base continua com 72")
		local seen = {}
		for _, s in config.AllSlimes do
			assert(string.find(s.displayName, "%d") == nil, `{s.id} ainda tem número`)
			local key = string.lower(s.displayName)
			assert(seen[key] == nil, `nome repetido {s.displayName}`)
			seen[key] = true
			assert(#s.displayName <= 14, `{s.displayName} longo demais`)
		end
		eq(config.slimesById.slime_fogo_01.displayName, "Brasinha", "fogo comum")
		eq(config.slimesById.slime_agua_01.displayName, "Gotícula", "água comum")
		eq(config.slimesById.slime_eletrico_01.displayName, "Faiscote", "elétrico comum")
	end)

	test("12 a 18 mutantes híbridos, só na incubadora", function()
		local count = #config.Mutants
		assert(count >= 12 and count <= 18, `mutantes: {count}`)
		eq(#config.AllSlimes, 72 + count + #config.EventSlimes, "AllSlimes")
		for _, mutant in config.Mutants do
			assert(config.slimesById[mutant.id] ~= nil, "mutante indexado")
			assert(config.SlimeLooks.species[mutant.id] ~= nil, `sem visual {mutant.id}`)
			for _, egg in config.Eggs do
				for _, loot in egg.loot do
					assert(loot.slimeId ~= mutant.id, `{mutant.id} em ovo`)
				end
			end
		end
		for _, entry in Spawning.superRarePool(config) do
			assert(config.slimesById[entry.id].mutant ~= true, "mutante virou super raro")
		end
		eq(config.mutantsByPair["Agua|Fogo"].id, "mut_vaporelo", "par sem ordem")
	end)

	test("apelido: limpa, limita 20 e volta ao nome da espécie", function()
		local cleaned, denial = Nickname.validate("  Bolinha \n de  Fogo ", 20)
		eq(denial, nil, "válido")
		eq(cleaned, "Bolinha de Fogo", "espaços")
		local _, long = Nickname.validate(string.rep("a", 21), 20)
		eq(long, "too_long", "21 letras")
		local accent, ok = Nickname.validate(string.rep("ã", 20), 20)
		eq(ok, nil, "20 letras acentuadas cabem")
		eq(Nickname.length(accent), 20, "conta letras, não bytes")
		local _, bad = Nickname.validate(123, 20)
		eq(bad, "bad_text", "não-texto")
		eq(
			Nickname.display({ nickname = "Bolinha" }, "Brasinha"),
			"Bolinha (Brasinha)",
			"com apelido"
		)
		eq(Nickname.display({}, "Brasinha"), "Brasinha", "sem apelido")
		eq(Nickname.fullyFiltered("#### ##"), true, "tudo filtrado")
		eq(Nickname.fullyFiltered("Bo##"), false, "parcial")
	end)

	test("troca atômica move slimes, moedas e cobra 5%", function()
		local a = profile({ slime("a1", "slime_fogo_01"), slime("a2", "slime_agua_01") }, 1000)
		local b = profile({ slime("b1", "slime_planta_01"), slime("b2", "slime_gelo_01") }, 50)
		a.shelf[1] = "a1"
		a.team = { "a1" }
		a.equipped = { a1 = { cabeca = "x" } }
		local session = Trade.newSession("t1", 1, 2)
		Trade.setOffer(session, 1, { coins = 200, uids = { "a1" }, materials = {} })
		Trade.setOffer(session, 2, { coins = 0, uids = { "b1" }, materials = {} })
		Trade.accept(session, 1, 100, 3)
		eq(Trade.ready(session, 200), false, "só um aceitou")
		Trade.accept(session, 2, 100, 3)
		eq(Trade.ready(session, 102), false, "contagem")
		eq(Trade.ready(session, 103), true, "pronto em 3s")
		local denial, record = Trade.execute(a, b, session, 1000, config.Trading)
		eq(denial, nil, "executou")
		eq(a.coins, 800, "A pagou 200")
		eq(b.coins, 50 + 190, "B recebeu 200 - 5%")
		eq(record.fees[1], 10, "taxa 5% some")
		eq(Inventory.indexOf(a.inventory, "a1"), nil, "a1 saiu de A")
		assert(Inventory.indexOf(b.inventory, "a1") ~= nil, "a1 entrou em B")
		assert(Inventory.indexOf(a.inventory, "b1") ~= nil, "b1 entrou em A")
		eq(a.shelf[1], "", "saiu da prateleira")
		eq(#a.team, 0, "saiu do time")
		eq(a.equipped.a1, nil, "cosmético desequipado (fica com o dono)")
		eq(Trade.lockLeft(b.inventory[2], 1000), config.Trading.lockSeconds, "nova trava")
	end)

	test("troca: qualquer mudança zera os aceites", function()
		local session = Trade.newSession("t2", 1, 2)
		Trade.accept(session, 1, 0, 3)
		Trade.accept(session, 2, 0, 3)
		eq(session.countdownEndsAt, 3, "contagem ligada")
		Trade.setOffer(session, 2, { coins = 1, uids = {}, materials = {} })
		eq(session.accepted[1], false, "zerou A")
		eq(session.accepted[2], false, "zerou B")
		eq(session.countdownEndsAt, nil, "zerou contagem")
		eq(Trade.ready(session, 100), false, "não executa")
	end)

	test("troca recusa trava, incubadora, último slime e duplicação", function()
		local now = 5000
		local a = profile({
			slime("a1", "slime_fogo_01", { tradeLockedUntil = now + 10 }),
			slime("a2", "slime_agua_01"),
			slime("a3", "slime_agua_01"),
		}, 100)
		local b = profile({ slime("b1", "slime_planta_01") }, 0)
		eq(Trade.slimeDeny(a, "a1", now), "locked", "recém-capturado")
		eq(Trade.slimeDeny(a, "a1", now + 10), nil, "trava acabou")
		a.incubator = { a = "a2", b = "a3", readyAt = now + 50 }
		eq(Trade.slimeDeny(a, "a2", now), "incubating", "pai na incubadora")
		a.incubator = nil
		eq(
			Trade.offerDeny(b, { coins = 0, uids = { "b1" }, materials = {} }, now),
			"last_slime",
			"último"
		)
		eq(
			Trade.offerDeny(a, { coins = 101, uids = {}, materials = {} }, now),
			"coins",
			"sem moeda"
		)
		-- uid repetido nos dois perfis: nunca executa.
		table.insert(b.inventory, slime("a2", "slime_agua_01"))
		local session = Trade.newSession("t3", 1, 2)
		Trade.setOffer(session, 1, { coins = 0, uids = { "a2" }, materials = {} })
		local before = #a.inventory
		local denial = Trade.execute(a, b, session, now, config.Trading)
		eq(denial, "dup_uid", "dup")
		eq(#a.inventory, before, "nada mudou")
		-- Falha no lado B não mexe em A.
		local c = profile({ slime("c1", "slime_fogo_01"), slime("c2", "slime_fogo_01") }, 10)
		local d = profile({ slime("d1", "slime_fogo_01") }, 0)
		local s2 = Trade.newSession("t4", 1, 2)
		Trade.setOffer(s2, 1, { coins = 10, uids = { "c1" }, materials = {} })
		Trade.setOffer(s2, 2, { coins = 5, uids = {}, materials = {} })
		eq(Trade.execute(c, d, s2, now, config.Trading), "b_coins", "B sem moedas")
		eq(c.coins, 10, "A intacto")
		eq(#c.inventory, 2, "A intacto")
	end)

	test("oferta do cliente é sanitizada", function()
		local rules = config.Trading
		eq(Trade.sanitizeOffer({ coins = -1 }, rules), nil, "negativo")
		eq(Trade.sanitizeOffer({ coins = 0 / 0 }, rules), nil, "NaN")
		eq(
			Trade.sanitizeOffer({ coins = 1, materials = { gema_robux = 1 } }, rules),
			nil,
			"material proibido"
		)
		local offer = Trade.sanitizeOffer({ coins = 10.7, uids = { "x", "x", "y" } }, rules)
		eq(offer.coins, 10, "inteiro")
		eq(#offer.uids, 2, "sem repetidos")
		local many = {}
		for index = 1, rules.maxSlimesPerSide + 1 do
			table.insert(many, `u{index}`)
		end
		eq(Trade.sanitizeOffer({ coins = 0, uids = many }, rules), nil, "slimes demais")
		eq(Trade.fee(1, 0.05), 1, "taxa mínima arredonda para cima")
		eq(Trade.fee(0, 0.05), 0, "sem moedas sem taxa")
	end)

	test("incubadora: plano, chances, recarga e pais presos", function()
		local now = 1000
		local data = profile({
			slime("f", "slime_fogo_01"),
			slime("w", "slime_agua_01"),
			slime("x", "slime_fogo_01"),
		}, 10000)
		local fogo = config.slimesById.slime_fogo_01
		local agua = config.slimesById.slime_agua_01
		local plan = Breeding.plan(config, fogo, agua)
		eq(plan.mutantId, "mut_vaporelo", "fogo+água = Vaporelo")
		eq(
			plan.seconds,
			config.Breeding.byRarity.Comum.seconds + config.Breeding.mutantPairExtraSeconds,
			"timer"
		)
		local odds = Breeding.odds(config, fogo, agua)
		local total = 0
		for _, row in odds.species do
			total += row.probability
		end
		close(total, 1, 1e-9, "soma 1")
		close(odds.mutantChance, config.Breeding.mutantChance, 1e-9, "mutante")
		local same = Breeding.odds(config, fogo, fogo)
		eq(#same.species, 1, "mesma espécie = 100% ela")
		local boosted = Breeding.odds(config, fogo, agua, { mutantChanceMult = 2 })
		close(boosted.mutantChance, config.Breeding.mutantChance * 2, 1e-9, "eclipse")
		-- Raridade maior = timer maior.
		local last = 0
		for _, rarity in config.Rarities do
			local entry = config.Breeding.byRarity[rarity.id]
			assert(entry.seconds > last, `timer de {rarity.id} deveria crescer`)
			last = entry.seconds
		end

		eq(Breeding.deny(data, config, "f", "f", now), "same", "mesmo")
		eq(Breeding.deny(data, config, "f", "zz", now), "missing", "ausente")
		table.insert(data.inventory, slime("boss", "slime_fada_04"))
		eq(Breeding.deny(data, config, "f", "boss", now), "exclusive", "exclusivo do chefe")
		table.remove(data.inventory)
		eq(Breeding.deny(data, config, "f", "w", now), nil, "ok")
		Breeding.start(data, config, "f", "w", now)
		eq(data.coins, 10000 - config.Breeding.byRarity.Comum.cost, "pagou")
		eq(Breeding.deny(data, config, "x", "w", now), "busy", "uma incubadora")
		eq(Inventory.release(data, "f"), "incubating", "não libera pai")
		local fusionDenial = Fusion.deny(data, config, "x", "f")
		eq(fusionDenial, "incubating", "não funde pai")
		eq(Breeding.collect(data, config, now + 1, fixed({ 0 }), "kid"), "not_ready", "cedo")
		-- 0.99 = última fatia (mutante), 0.99 = sem aura.
		local denial, child =
			Breeding.collect(data, config, data.incubator.readyAt, fixed({ 0.99, 0.99 }), "kid")
		eq(denial, nil, "coletou")
		eq(child.slimeId, "mut_vaporelo", "nasceu mutante")
		eq(child.stars, 0, "0 estrelas")
		assert(Trade.lockLeft(child, now) > 0, "filhote com trava de troca")
		eq(data.incubator, nil, "vazia")
		eq(#data.inventory, 4, "pais NÃO consumidos")
		local readyAt = data.inventory[1].breedReadyAt
		assert(readyAt ~= nil and readyAt > now, "pai em recarga")
		eq(Breeding.deny(data, config, "f", "x", now + 10), "cooldown", "recarga")
	end)

	test("pular incubadora com Robux é idempotente e não sorteia", function()
		local data = profile({ slime("f", "slime_fogo_01"), slime("w", "slime_fogo_01") }, 5000)
		Breeding.start(data, config, "f", "w", 100)
		local productId = config.devProductsById.pular_incubadora.productId
		local options = { historyLimit = 10, boostCapSeconds = 3600 }
		eq(
			Receipts.apply(data, "p1", productId, config.DevProducts, 150, options),
			"granted",
			"1ª"
		)
		eq(data.incubator.readyAt, 150, "pronto na hora")
		eq(
			Receipts.apply(data, "p1", productId, config.DevProducts, 150, options),
			"duplicate",
			"2ª"
		)
		-- Sem ovo incubando: guarda um pulo.
		data.incubator = nil
		Receipts.apply(data, "p2", productId, config.DevProducts, 160, options)
		eq(data.incubatorSkips, 1, "pulo guardado")
		Breeding.start(data, config, "f", "w", 10000)
		eq(Breeding.useSkip(data, 10000), true, "usou")
		eq(data.incubatorSkips, 0, "gastou")
	end)

	test("frascos: só a prateleira rende, com estrelas e offline com teto", function()
		local data = profile({
			slime("c", "slime_fogo_01"),
			slime("e", "slime_fogo_04", { stars = 2 }),
			slime("fora", "slime_fogo_04"),
		})
		data.shelf = { "c", "e", "" }
		local flasks = config.Flasks
		local comum = flasks.perMinute.Comum
		local epico = flasks.perMinute.Epico * (1 + flasks.starBonus * 2)
		close(Income.shelfPerSecond(data, config) * 60, comum + epico, 1e-9, "por minuto")
		close(
			Income.shelfPerSecond(data, config, 2) * 60,
			(comum + epico) * 2,
			1e-9,
			"maré dourada"
		)
		local whole = Income.offlineFlasks(data, config, 24 * 3600)
		local expected = math.floor(
			(comum + epico) / 60 * flasks.offlineCapSeconds * flasks.offlineFactor + 1e-8
		)
		eq(whole, expected, "teto de 8h")
		eq(Income.offlineFlasks(data, config, -5), 0, "tempo negativo")
		data.shelf = { "", "", "" }
		eq(Income.shelfPerSecond(data, config), 0, "bolsa não rende")
	end)

	test("eventos: sorteio, janela sazonal e modificadores", function()
		local events = config.WorldEvents.events
		assert(#events >= 4, "eventos suficientes")
		for _, event in events do
			local range = event.durationSeconds
			assert(range[1] >= 5 * 60 and range[2] <= 10 * 60, `{event.id}: 5–10 min`)
		end
		local interval = config.WorldEvents.intervalSeconds
		eq(interval[1], 30 * 60, "30 min")
		eq(interval[2], 45 * 60, "45 min")
		eq(WorldEvents.inSeason({ from = { 12, 15 }, to = { 12, 31 } }, 12, 20), true, "natal")
		eq(WorldEvents.inSeason({ from = { 12, 15 }, to = { 12, 31 } }, 7, 1), false, "julho")
		eq(WorldEvents.inSeason({ from = { 12, 20 }, to = { 1, 5 } }, 1, 2), true, "vira o ano")
		for _, event in WorldEvents.eligible(config, 12, 20) do
			assert(event.enabled ~= false, "desligado não entra")
		end
		local picked = WorldEvents.pick(config, 6, 1, fixed({ 0 }), nil)
		assert(picked ~= nil, "sorteou")
		local again = WorldEvents.pick(config, 6, 1, fixed({ 0 }), picked.id)
		assert(again.id ~= picked.id, "não repete o anterior")

		local storm = config.WorldEvents.events[2]
		eq(storm.id, "tempestade_eletrica", "ordem")
		eq(WorldEvents.elementSpawnMult(storm, "Eletrico"), 3, "elétrico 3x")
		eq(WorldEvents.elementSpawnMult(storm, "Fogo"), 1, "fogo normal")
		eq(WorldEvents.superRareMult(nil), 1, "sem evento")
		local meteor = config.WorldEvents.events[1]
		local encounter = config.encountersById[config.Hunting.biomes[1].encounterId]
		local function superTotal(mods: any): number
			local total = 0
			for _, row in Spawning.odds(encounter, config, mods) do
				if row.superRare then
					total += row.probability
				end
			end
			return total
		end
		close(superTotal(WorldEvents.spawnMods(meteor)), superTotal(nil) * 3, 1e-9, "meteoros 3x")
		local prism = config.WorldEvents.events[3]
		eq(WorldEvents.rollBonusAura(prism, "", fixed({ 0 })), "Prisma", "lua prisma")
		eq(WorldEvents.rollBonusAura(prism, "Brilho", fixed({ 0 })), "Brilho", "não troca aura")
		eq(WorldEvents.rollBonusAura(nil, "", fixed({ 0 })), "", "sem evento")
	end)

	test("perfil antigo ganha os campos da rodada 5", function()
		local data =
			profile({ slime("a", "slime_fogo_01", { nickname = 5, tradeLockedUntil = "x" }) })
		data.zones = nil
		data.unlockedZones = {}
		data.incubator = { a = "a", b = "sumiu", readyAt = 10 }
		data.dex = { slime_fogo_01 = true, slime_inexistente = true }
		ProfileData.sanitize(data, config, 3)
		eq(data.inventory[1].nickname, nil, "apelido inválido some")
		eq(data.inventory[1].tradeLockedUntil, nil, "trava inválida some")
		eq(data.incubator, nil, "incubadora quebrada esvazia")
		eq(data.dex.slime_fogo_01, true, "dex mantém")
		eq(data.dex.slime_inexistente, nil, "dex limpa")
		eq(data.flaskPending, 0, "frascos")
		eq(type(data.tradeLog), "table", "log")
	end)

	test("textos novos têm chave pt-BR e EN", function()
		for key, entry in Locale.keys() do
			assert(type(entry.pt) == "string" and entry.pt ~= "", `{key} sem pt`)
			assert(type(entry.en) == "string" and entry.en ~= "", `{key} sem en`)
		end
		eq(Locale.t("flasks.collect", { coins = 10 }), "Coletar 10 moedas", "troca {coins}")
		Locale.language = "en"
		eq(Locale.t("flasks.collect", { coins = 10 }), "Collect 10 coins", "inglês")
		Locale.language = "pt"
	end)
end
