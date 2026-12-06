-- Testes da rodada 3: captura em luta, biomas, super raros, chefes, tutorial e cosméticos.

local Capture = require("../src/shared/Capture")
local Spawning = require("../src/shared/Spawning")
local Onboarding = require("../src/shared/Onboarding")
local CosmeticRules = require("../src/shared/CosmeticRules")
local Battle = require("../src/shared/Battle")
local Receipts = require("../src/shared/Receipts")
local ProfileData = require("../src/shared/ProfileData")
local Inventory = require("../src/shared/Inventory")
local WorldLayout = require("../src/shared/WorldLayout")
local RNG = require("../src/shared/RNG")

local OPTIONS = { historyLimit = 10, boostCapSeconds = 3600 }

local function slime(uid: string, slimeId: string?): any
	return {
		uid = uid,
		slimeId = slimeId or "slime_normal_01",
		mutations = {},
		obtainedAt = 0,
		auraId = "",
		inFlask = true,
	}
end

local function newProfile(): any
	return {
		coins = 150,
		coinRemainder = 0,
		inventory = {},
		maxSlots = 25,
		unlockedZones = { "clareira" },
		lastSeen = 0,
		stats = { hatches = 0 },
		charges = {},
		shelfSlots = 3,
		shelf = { "", "", "" },
		team = {},
		cosmetics = {},
		equipped = {},
	}
end

return function(test, eq, close, config)
	local rules = config.Combat.capture

	test("captura sobe quando o HP cai e é máxima atordoado", function()
		local basic = Capture.chargeFactor(config.chargesById.carga_basica, rules)
		local previous = -1
		for step = 10, 0, -1 do
			local hp = step / 10
			local chance = Capture.chance(0.1, basic, hp, false, 1, 1, rules, config.Gun)
			if chance <= previous then
				error(`chance não subiu em hp {hp}`)
			end
			previous = chance
		end
		local stunned = Capture.chance(0.1, basic, 0, true, 1, 1, rules, config.Gun)
		if stunned < previous then
			error("atordoado deveria ser a maior chance")
		end
		local capped = Capture.chance(0.9, 3, 0, true, 5, 10, rules, config.Gun)
		close(capped, rules.chanceCap, 1e-9, "teto")
	end)

	test("raridade maior tem chance base menor", function()
		local previous = math.huge
		for _, rarity in config.Rarities do
			if rarity.captureBase >= previous then
				error(`{rarity.id} deveria ser mais difícil`)
			end
			previous = rarity.captureBase
		end
	end)

	test("carga premium multiplica a chance (~1,9x) e garante aura (rodada 4)", function()
		eq(rules.premiumAffectsChance, true, "decisão do Raphael")
		local basic = Capture.chargeFactor(config.chargesById.carga_basica, rules)
		for _, charge in config.Charges do
			if charge.devProductId > 0 then
				eq(charge.premium, true, `{charge.id} vendida por Robux é premium`)
				if charge.auraId == "" then
					error(`{charge.id} premium precisa garantir aura`)
				end
			end
		end
		local super = Capture.chargeFactor(config.chargesById.carga_super, rules)
		close(super / basic, 1.9, 0.05, "super ~1,9x")
		local premiumOff = table.clone(rules)
		premiumOff.premiumAffectsChance = false
		eq(
			Capture.chargeFactor(config.chargesById.carga_super, premiumOff),
			1,
			"flag desligada volta a só mudar aura"
		)
	end)

	test("linhas de captura mostram pity e cargas", function()
		local target = { rarityId = "Comum", superRare = false, hpFraction = 0.5, stunned = false }
		local rows = Capture.rows(config, target, 1, 1, 0, { carga_basica = 3 })
		eq(#rows, #config.Charges, "uma linha por carga")
		eq(rows[1].owned, 3, "quantidade")
		local pityAt = config.raritiesById.Comum.capturePity
		local pityRows = Capture.rows(config, target, 1, 1, pityAt - 1, {})
		eq(pityRows[1].chance, 1, "pity armada mostra 100%")
		local superTarget =
			{ rarityId = "Lendario", superRare = true, hpFraction = 0, stunned = true }
		local normalTarget =
			{ rarityId = "Lendario", superRare = false, hpFraction = 0, stunned = true }
		local superRow = Capture.rows(config, superTarget, 1, 1, 0, {})[1]
		local _normalRow = Capture.rows(config, normalTarget, 1, 1, 0, {})[1]
		-- Rodada 12: Lendário/Mítico selvagem só existe como super raro (shiny) e
		-- tem base própria (Hunting.superRare.captureBase); continua mais difícil
		-- que qualquer raridade comum de bioma e abaixo de 10% atordoado.
		local commonRow = Capture.rows(
			config,
			{ rarityId = "Comum", superRare = false, hpFraction = 0, stunned = true },
			1,
			1,
			0,
			{}
		)[1]
		if superRow.chance >= commonRow.chance then
			error("super raro deveria ser mais difícil de capturar que um Comum")
		end
		if superRow.chance > 0.1 then
			error("super raro atordoado deveria ficar abaixo de 10%")
		end
	end)

	test("cada bioma soma 100% e o elemento dele domina", function()
		eq(#config.Hunting.biomes >= 6, true, "seis biomas")
		for _, biome in config.Hunting.biomes do
			local encounter = config.encountersById[biome.encounterId]
			local total = 0
			local superTotal = 0
			local dominant = 0
			for _, row in Spawning.odds(encounter, config) do
				total += row.probability
				local definition = config.slimesById[row.slimeId]
				if row.superRare then
					superTotal += row.probability
					if row.slimeId == "slime_fada_04" then
						error("exclusivo de chefe nasceu solto")
					end
				elseif
					table.find(biome.elementIds, definition.elementId) ~= nil
					and (definition.rarityId == "Comum" or definition.rarityId == "Incomum")
				then
					dominant += row.probability
				end
			end
			close(total, 1, 1e-9, `{biome.id} soma`)
			close(superTotal, config.Hunting.superRare.spawnChance, 1e-9, `{biome.id} super`)
			if dominant < 0.75 then
				error(`{biome.id}: comum/incomum do elemento só {dominant}`)
			end
		end
	end)

	test("super raros nascem em qualquer bioma, na taxa da config", function()
		local pool = Spawning.superRarePool(config)
		if #pool < 5 then
			error("poucos super raros")
		end
		for _, entry in pool do
			local rarityId = config.slimesById[entry.id].rarityId
			if rarityId ~= "Lendario" and rarityId ~= "Mitico" then
				error(`{entry.id} não é super raro`)
			end
		end
		local encounter = config.encountersById.selvagem_clareira
		local rng = RNG.makeStream(4242)
		local supers = 0
		local runs = 200000
		for _ = 1, runs do
			local _, isSuper = Spawning.roll(encounter, config, rng)
			if isSuper then
				supers += 1
			end
		end
		close(supers / runs, config.Hunting.superRare.spawnChance, 0.0008, "taxa observada")
		eq(
			Spawning.difficulty(encounter, true, config),
			encounter.difficulty + config.Hunting.superRare.difficultyBonus,
			"dificuldade"
		)
	end)

	test("luta passo a passo bate com o resolve e o HP só cai", function()
		local team = Battle.teamFromInventory({ slime("a"), slime("b") }, config)
		local wild = Battle.wildFighter("slime_fogo_01", 2, config)
		local resolved = Battle.resolve(team, { wild }, 77, config)
		local sim = Battle.newSim(team, { wild }, 77, config)
		local last = Battle.enemyHpFraction(sim)
		eq(last, 1, "começa cheio")
		while Battle.outcome(sim) == "ongoing" do
			Battle.stepRound(sim)
			local now = Battle.enemyHpFraction(sim)
			if now > last then
				error("HP subiu")
			end
			last = now
		end
		eq(Battle.outcome(sim), resolved.winner, "mesmo vencedor")
		eq(sim.rounds, resolved.rounds, "mesmas rodadas")
		local view = Battle.view(sim)
		eq(#view.players, 2, "time na tela")
		eq(#view.enemies, 1, "um selvagem")
	end)

	test("chefes: gigantes, com acessórios, muito HP e sem captura", function()
		local bosses = 0
		for _, encounter in config.Encounters do
			if encounter.kind == "boss" then
				bosses += 1
				local boss = encounter.boss
				if boss.scale < 4 or boss.scale > 6 then
					error(`{encounter.id} fora da escala 4-6`)
				end
				if #boss.accessories < 2 then
					error(`{encounter.id} com poucos acessórios`)
				end
				-- Rodada 7: chefe de evento sazonal abre no nível 1 (piso menor).
				local biome = config.biomesById[encounter.zoneId]
				local floorHp = if biome ~= nil and biome.eventId ~= nil then 250 else 400
				if encounter.baseStats.hp < floorHp then
					error(`{encounter.id} com pouco HP`)
				end
				eq(Battle.bossFighter(encounter).capturable, false, "chefe não é capturável")
				local total = 0
				for _, row in RNG.probabilities(encounter.drops, 1) do
					total += row.probability
				end
				close(total, 1, 1e-9, `{encounter.id} drops somam 100%`)
				if WorldLayout.bossSpots[encounter.zoneId] == nil then
					error(`{encounter.id} sem lugar no mapa`)
				end
				local spot = WorldLayout.bossSpots[encounter.zoneId]
				if not WorldLayout.contains(WorldLayout.zones[encounter.zoneId], spot, 0) then
					error(`{encounter.id} fora do bioma`)
				end
			end
		end
		if bosses < 3 then
			error("precisa de pelo menos 3 chefes")
		end
	end)

	test("mapa: todo bioma tem área, portal e não encosta em outro", function()
		for _, biome in config.Hunting.biomes do
			if WorldLayout.zones[biome.id] == nil or WorldLayout.entryOf(biome.id) == nil then
				error(`{biome.id} sem área ou trilha`)
			end
		end
		for idA, a in WorldLayout.zones do
			for idB, b in WorldLayout.zones do
				if idA < idB then
					local apartX = math.abs(a.center[1] - b.center[1]) > a.half[1] + b.half[1]
					local apartZ = math.abs(a.center[3] - b.center[3]) > a.half[3] + b.half[3]
					if not (apartX or apartZ) then
						error(`{idA} encosta em {idB}`)
					end
				end
			end
			if WorldLayout.contains(WorldLayout.labBounds(), a.center, 0) then
				error(`{idA} dentro do laboratório`)
			end
		end
		local volcano = WorldLayout.zones.vulcao.center
		eq(WorldLayout.zoneAt({ volcano[1], 2, volcano[3] }, 0), "vulcao", "zoneAt")
		eq(WorldLayout.zoneAt({ 0, 2, 0 }, 0), nil, "laboratório não é bioma")
	end)

	test("tutorial: perfil novo fica preso, antigo pula", function()
		local fresh = newProfile()
		Onboarding.initFlag(fresh)
		eq(fresh.tutorialDone, false, "novo")
		eq(Onboarding.isLocked(fresh), true, "preso")
		local old = newProfile()
		table.insert(old.inventory, slime("x"))
		Onboarding.initFlag(old)
		eq(old.tutorialDone, true, "antigo com slime")
		local seen = newProfile()
		seen.lastSeen = 100
		Onboarding.initFlag(seen)
		eq(seen.tutorialDone, true, "antigo com lastSeen")
		local kept = newProfile()
		kept.tutorialDone = false
		table.insert(kept.inventory, slime("y"))
		Onboarding.initFlag(kept)
		eq(kept.tutorialDone, false, "flag gravada não muda")
	end)

	test("tutorial: escolha vira Comum do elemento, sem sorte", function()
		eq(#config.Tutorial.choices >= 4, true, "várias escolhas")
		for _, choice in config.Tutorial.choices do
			local data = newProfile()
			Onboarding.initFlag(data)
			eq(Onboarding.deny(data, config, choice.elementId), nil, "pode")
			local made = Onboarding.complete(data, config, choice.elementId, "u1", 5)
			local definition = config.slimesById[made.slimeId]
			eq(definition.rarityId, "Comum", "sempre Comum")
			eq(definition.elementId, choice.elementId, "elemento escolhido")
			eq(#made.mutations, 0, "sem mutação")
			eq(made.auraId, "", "sem aura")
			eq(data.tutorialDone, true, "porta abre")
			eq(data.team[1], "u1", "vira acompanhante")
			eq(data.shelf[1], "u1", "vai pro frasco")
			eq(Onboarding.deny(data, config, choice.elementId), "done", "só uma vez")
		end
		eq(Onboarding.deny(newProfile(), config, "Inexistente"), "unknown_element", "elemento")
	end)

	test("cosméticos: 12+ itens, todos os slots, só visual", function()
		local slots: { [string]: number } = {}
		local sold = 0
		for _, item in config.Cosmetics do
			slots[item.slot] = (slots[item.slot] or 0) + 1
			if item.source == "loja" or item.source == "robux" then
				sold += 1
			end
			for _, field in { "atk", "hp", "def", "spd", "multiplier", "luck", "income" } do
				if item[field] ~= nil then
					error(`{item.id} tem campo de atributo {field}`)
				end
			end
		end
		if sold < 12 then
			error(`só {sold} itens à venda`)
		end
		for _, slot in CosmeticRules.SLOTS do
			if (slots[slot] or 0) == 0 then
				error(`slot {slot} vazio`)
			end
		end
	end)

	test("cosméticos: comprar, equipar e podar", function()
		local data = newProfile()
		data.coins = 1000
		table.insert(data.inventory, slime("a"))
		table.insert(data.inventory, slime("b"))
		-- Rodada 8 (regra de ouro): item de Robux também sai com moedas (caro).
		eq(CosmeticRules.buyDeny(data, config, "coroa_dourada"), "not_enough_coins", "robux")
		eq(CosmeticRules.buyDeny(data, config, "coroa_magma"), "not_for_coins", "chefe")
		eq(CosmeticRules.buyDeny(data, config, "nada"), "unknown", "desconhecido")
		eq(CosmeticRules.buyDeny(data, config, "cartola"), nil, "pode")
		CosmeticRules.buy(data, config, "cartola")
		eq(data.coins, 1000 - config.cosmeticsById.cartola.coins, "cobrou")
		eq(CosmeticRules.buyDeny(data, config, "cartola"), "owned", "já tem")
		data.coins = 0
		eq(CosmeticRules.buyDeny(data, config, "bigode"), "not_enough_coins", "sem moeda")

		eq(CosmeticRules.equipDeny(data, config, "a", "rosto", "cartola"), "wrong_slot", "slot")
		eq(CosmeticRules.equipDeny(data, config, "a", "cabeca", "aureola"), "not_owned", "não tem")
		eq(
			CosmeticRules.equipDeny(data, config, "z", "cabeca", "cartola"),
			"missing_slime",
			"slime"
		)
		eq(CosmeticRules.equipDeny(data, config, "a", "pe", "cartola"), "bad_slot", "slot ruim")
		eq(CosmeticRules.equipDeny(data, config, "a", "cabeca", "cartola"), nil, "pode")
		CosmeticRules.equip(data, "a", "cabeca", "cartola")
		CosmeticRules.equip(data, "b", "cabeca", "cartola")
		eq(CosmeticRules.equippedFor(data, "a").cabeca, "cartola", "equipado")
		local visual = CosmeticRules.visual(data.inventory[1], data, config)
		eq(visual.cosmetics[1], "cartola", "aparece no visual")

		Inventory.release(data, "b")
		CosmeticRules.prune(data, config)
		eq(data.equipped.b, nil, "liberado perde o equipamento")
		CosmeticRules.equip(data, "a", "cabeca", "")
		eq(data.equipped.a, nil, "tirar limpa")
	end)

	test("cosméticos por Robux creditam pelo recibo, sem duplicar", function()
		local data = newProfile()
		local product = config.devProductsById.pacote_realeza
		local first = Receipts.apply(data, "r1", product.productId, config.DevProducts, 0, OPTIONS)
		eq(first, "granted", "entregou")
		eq(#data.cosmetics, #product.cosmeticIds, "itens do pacote")
		local single = config.devProductsById.cosm_coroa_dourada
		Receipts.apply(data, "r2", single.productId, config.DevProducts, 0, OPTIONS)
		eq(#data.cosmetics, #product.cosmeticIds, "já tinha, não duplica")
		eq(
			Receipts.apply(data, "r1", product.productId, config.DevProducts, 0, OPTIONS),
			"duplicate",
			"recibo repetido"
		)
		local text = Receipts.describe(product, config.chargesById, config.cosmeticsById)
		if string.find(text, "Coroa Dourada", 1, true) == nil then
			error("descrição sem o item")
		end
	end)

	test("aura de raridade: Lendário e Mítico sempre têm", function()
		for _, slimeDef in config.Slimes do
			local visual = CosmeticRules.visual(slime("q", slimeDef.id), newProfile(), config)
			local expects = slimeDef.rarityId == "Lendario" or slimeDef.rarityId == "Mitico"
			eq(visual.rarityAuraId ~= "", expects, `{slimeDef.id} aura de raridade`)
		end
		local lend = config.rarityAurasByRarity.Lendario
		local mit = config.rarityAurasByRarity.Mitico
		if lend.style == mit.style then
			error("as duas auras deveriam ter visual diferente")
		end
	end)

	test("perfil carregado ganha campos da rodada 3", function()
		local data = newProfile()
		data.equipped = { fantasma = { cabeca = "cartola" }, a = { rosto = "cartola" } }
		table.insert(data.inventory, slime("a"))
		data.cosmetics = { "cartola", "cartola", "inexistente_ok" }
		ProfileData.sanitize(data, config, config.Combat.teamSize)
		eq(data.tutorialDone, true, "tinha slime, pula tutorial")
		eq(data.equipped.fantasma, nil, "slime inexistente sai")
		eq(data.equipped.a, nil, "slot errado sai")
		eq(#data.cosmetics, 2, "sem repetição")
		eq(type(data.materials), "table", "materiais")
	end)
	test("selvagem não nasce na arena do chefe", function()
		local seed = 7
		local function rng(): number
			seed = (seed * 1103515245 + 12345) % 2147483648
			return seed / 2147483648
		end
		for zoneId, spot in WorldLayout.bossSpots do
			for _ = 1, 300 do
				local p = WorldLayout.wildPoint(zoneId, 6, rng)
				local d = math.sqrt((p[1] - spot[1]) ^ 2 + (p[3] - spot[3]) ^ 2)
				if d < WorldLayout.bossClearance - 0.01 then
					error(`{zoneId}: selvagem a {d} do chefe`)
				end
				if not WorldLayout.contains(WorldLayout.zones[zoneId], p, 0) then
					error(`{zoneId}: ponto fora da zona`)
				end
			end
		end
		local free = WorldLayout.wildPoint("clareira", 6, rng)
		eq(WorldLayout.contains(WorldLayout.zones.clareira, free, 0), true, "sem chefe: dentro")
	end)
end
