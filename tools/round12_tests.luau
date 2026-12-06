-- Rodada 12: pistola no centro da caça, nível das áreas, Lendário/Mítico
-- "shiny" e limite de slimes (venda com laboratório cheio, Depósito).

local Storage = require("../src/shared/Storage")
local SellRules = require("../src/shared/SellRules")
local BagRules = require("../src/shared/BagRules")
local GunRules = require("../src/shared/GunRules")
local ZoneGate = require("../src/shared/ZoneGate")
local Hints = require("../src/shared/Hints")
local WildRare = require("../src/shared/WildRare")
local Capture = require("../src/shared/Capture")
local PlayerLevel = require("../src/shared/PlayerLevel")

return function(test, eq, _close, config)
	local commonId = nil
	for _, slime in config.Slimes do
		if slime.rarityId == "Comum" then
			commonId = slime.id
			break
		end
	end
	assert(commonId ~= nil, "sem slime Comum")

	local NOW = 1_000_000

	-- Laboratório cheio: 20 slimes recém-capturados (com a trava antiga de 24 h).
	local function fullLab(count: number, max: number): any
		local data = {
			inventory = {},
			depot = {},
			team = {},
			shelf = {},
			maxSlots = max,
			coins = 0,
			xp = 0,
		}
		for index = 1, count do
			table.insert(data.inventory, {
				uid = `s{index}`,
				slimeId = commonId,
				tradeLockedUntil = NOW + 3600,
				inFlask = true,
			})
		end
		return data
	end

	test("r12 venda: laboratório cheio vende capturas novas (trava só de pago)", function()
		local data = fullLab(20, 20)
		eq(Storage.isFull(data), true, "cheio")
		local err, total = SellRules.sell(
			data,
			config,
			{ "s1", "s2", "s3" },
			NOW,
			{ confirmLast = true, confirmWarn = true }
		)
		eq(err, nil, "vendeu com o laboratório cheio")
		eq(total > 0, true, "pagou moedas")
		eq(#data.inventory, 17, "saíram 3")
		eq(data.coins, total, "moedas creditadas")
		-- Pago com Robux continua travado 24 h.
		data.inventory[1].paid = true
		eq(SellRules.slimeDeny(data, data.inventory[1], NOW, nil), "trade_lock", "pago travado")
		eq(
			SellRules.slimeDeny(data, data.inventory[1], NOW + 7200, nil),
			nil,
			"pago depois da trava"
		)
	end)

	test("r12 venda: nunca favoritos, cadeado nem time; nem o último slime", function()
		local data = fullLab(4, 20)
		data.inventory[1].favorite = true
		data.inventory[2].locked = true
		data.team = { "s3" }
		eq(SellRules.slimeDeny(data, data.inventory[1], NOW, nil), "favorite", "favorito")
		eq(SellRules.slimeDeny(data, data.inventory[2], NOW, nil), "locked", "cadeado")
		eq(SellRules.slimeDeny(data, data.inventory[3], NOW, nil), "team", "time")
		eq(SellRules.slimeDeny(data, data.inventory[4], NOW, nil), nil, "livre")
		local filtered = SellRules.filter(data, config, { rarityIds = { "Comum" } }, NOW, nil)
		eq(#filtered, 1, "filtro 'todos os Comuns' só pega o livre")
		local single = fullLab(1, 20)
		local quote = SellRules.quote(single, config, { "s1" }, NOW, nil)
		eq(quote.denial, "last_slime", "não vende o último")
	end)

	test("r12 depósito: captura com laboratório cheio vai para o Depósito", function()
		local data = fullLab(20, 20)
		eq(Storage.captureTarget(data, config), "depot", "destino depósito")
		local target =
			Storage.addNew(data, config, { uid = "novo", slimeId = commonId, inFlask = true })
		eq(target, "depot", "foi para o depósito")
		eq(#data.inventory, 20, "laboratório igual")
		eq(#data.depot, 1, "depósito +1")
		eq(data.depot[1].inFlask, false, "fora do frasco")
		-- Depósito cheio também: não perde nada, só recusa.
		for index = 2, Storage.depotMax(config) do
			table.insert(data.depot, { uid = `d{index}`, slimeId = commonId })
		end
		eq(Storage.captureTarget(data, config), nil, "os dois cheios")
		eq(Storage.addNew(data, config, { uid = "x", slimeId = commonId }), nil, "recusa")
		-- Vender do Depósito funciona e conta como espaço livre.
		local err = SellRules.sell(
			data,
			config,
			{ "novo" },
			NOW,
			{ confirmLast = true, confirmWarn = true }
		)
		eq(err, nil, "vende do depósito")
		eq(Storage.depotUsed(data), Storage.depotMax(config) - 1, "liberou 1 no depósito")
	end)

	test("r12 depósito: guardar e trazer com as regras", function()
		local data = fullLab(5, 5)
		data.team = { "s1" }
		data.shelf = { "s2", "" }
		eq(Storage.depositDeny(data, config, { "s1" }, { "s1" }), "team", "time não guarda")
		eq(Storage.depositDeny(data, config, { "zz" }, {}), "missing", "inexistente")
		eq(Storage.depositDeny(data, config, { "s2", "s2" }, {}), "bad", "duplicado")
		eq(
			Storage.depositDeny(data, config, { "s1", "s2", "s3", "s4", "s5" }, {}),
			"last_slime",
			"último"
		)
		eq(
			Storage.depositDeny(data, config, { "s2" }, {}, function(uid)
				return if uid == "s2" then "incubating" else nil
			end),
			"incubating",
			"incubadora"
		)
		eq(Storage.depositDeny(data, config, { "s2", "s3" }, {}), nil, "pode guardar")
		eq(Storage.deposit(data, { "s2", "s3" }), 2, "guardou 2")
		eq(data.shelf[1], "", "saiu da prateleira")
		eq(Storage.used(data), 3, "laboratório 3")
		eq(Storage.withdrawDeny(data, { "s2" }), nil, "trazer com vaga")
		eq(Storage.withdraw(data, { "s2" }), 1, "trouxe 1")
		eq(data.inventory[#data.inventory].inFlask, true, "volta ao frasco")
		data.maxSlots = 4
		eq(Storage.withdrawDeny(data, { "s3" }), "full", "sem vaga")
	end)

	test("r12 soltar: funciona com laboratório cheio e do Depósito", function()
		local data = fullLab(20, 20)
		table.insert(data.depot, { uid = "d1", slimeId = commonId })
		eq(BagRules.releaseDeny(data, { "s1", "d1" }, {}, 50), nil, "solta do lab e do depósito")
		eq(BagRules.releaseMany(data, { "s1", "d1" }), 2, "soltou 2")
		eq(#data.depot, 0, "depósito vazio")
		data.inventory[1].favorite = true
		eq(BagRules.releaseDeny(data, { "s2" }, {}, 50), "favorite", "favorito")
	end)

	test("r12 espaço: vagas por nível, contador colorido", function()
		local rules = config.Storage
		-- Rodada 17: every = 1 (+1 por nível); o nível 1 já ganha 1 vaga.
		eq(
			Storage.levelSlots(config, 1),
			math.floor(1 / rules.levelSlots.every) * rules.levelSlots.amount,
			"nível 1"
		)
		eq(
			Storage.levelSlots(config, rules.levelSlots.every * 3),
			rules.levelSlots.amount * 3,
			"3 degraus"
		)
		eq(Storage.levelSlots(config, 10_000), rules.levelSlots.maxBonus, "teto")
		local data = { inventory = {}, maxSlots = 20 }
		local added = Storage.syncLevelSlots(data, config, 10)
		eq(data.maxSlots, 20 + added, "somou")
		eq(Storage.syncLevelSlots(data, config, 10), 0, "não soma duas vezes")
		eq(Storage.fillState(config, 10, 20), "ok", "ok")
		eq(Storage.fillState(config, 20 - rules.nearFree, 20), "near", "perto")
		eq(Storage.fillState(config, 20, 20), "full", "cheio")
	end)

	test("r12 pistola: validações do servidor (luta e aspirar)", function()
		local data = { gunUpgrades = {} }
		local range = GunRules.range(config, data)
		eq(range, config.Gun.range.base, "alcance base")
		local tolerance = config.Gun.rangeTolerance
		local fight =
			{ alive = true, busy = false, fighting = false, distance = range, range = range }
		eq(GunRules.fightDeny(config, fight), nil, "dentro do alcance")
		fight.distance = range + tolerance + 1
		eq(GunRules.fightDeny(config, fight), "far", "longe")
		fight.distance = 5
		fight.busy = true
		eq(GunRules.fightDeny(config, fight), "busy", "outro jogador já luta (trava)")
		fight.busy = false
		fight.alive = false
		eq(GunRules.fightDeny(config, fight), "gone", "sumiu")

		local ok = {
			hasSession = true,
			kind = "wild",
			sameTarget = true,
			stunned = true,
			stunnedLeft = 3,
			distance = 10,
			range = range,
			chargeKnown = true,
			chargeOwned = 2,
			throwsLeft = 3,
			space = true,
		}
		eq(GunRules.aspireStartDeny(config, ok), nil, "pode aspirar")
		local cases = {
			{ "hasSession", false, "no_fight" },
			{ "kind", "boss", "not_wild" },
			{ "sameTarget", false, "not_yours" },
			{ "stunned", false, "not_stunned" },
			{ "stunnedLeft", 0, "woke" },
			{ "distance", range + tolerance + 1, "far" },
			{ "chargeKnown", false, "bad_charge" },
			{ "chargeOwned", 0, "no_charge" },
			{ "throwsLeft", 0, "no_throws" },
			{ "space", false, "no_space" },
		}
		for _, case in cases do
			local input = table.clone(ok)
			input[case[1]] = case[2]
			eq(GunRules.aspireStartDeny(config, input), case[3], case[1])
		end
		local seconds = GunRules.aspireSeconds(config, data)
		eq(seconds, config.Gun.aspire.baseSeconds, "tempo base")
		eq(GunRules.aspireFinishDeny(config, nil, 10, seconds), "not_started", "sem início")
		eq(
			GunRules.aspireFinishDeny(config, 10, 10.2, seconds),
			"too_soon",
			"soltou cedo / cliente apressado"
		)
		eq(GunRules.aspireFinishDeny(config, 10, 10 + seconds, seconds), nil, "segurou o tempo")
		eq(
			GunRules.aspireFinishDeny(config, 10, 10 + seconds + 60, seconds),
			"timeout",
			"esquecido"
		)
	end)

	test("r12 pistola: melhorias com moedas (custo crescente, teto, nível)", function()
		for _, track in GunRules.TRACKS do
			local rules = config.Gun[track]
			local last = 0
			for level = 0, rules.maxLevel - 1 do
				local cost = GunRules.upgradeCost(config, track, level)
				eq(cost ~= nil and cost > last, true, `{track} custo cresce {level}`)
				last = cost
			end
			eq(GunRules.upgradeCost(config, track, rules.maxLevel), nil, `{track} teto`)
		end
		local data = { gunUpgrades = {}, coins = 0 }
		eq(GunRules.upgradeDeny(data, config, "range", 1), "level", "nível baixo")
		eq(GunRules.upgradeDeny(data, config, "range", 99), "coins", "sem moedas")
		eq(GunRules.upgradeDeny(data, config, "voar", 99), "bad_track", "trilha inválida")
		data.coins = 1_000_000
		eq(GunRules.upgradeDeny(data, config, "range", 99), nil, "pode")
		local spent = GunRules.buyUpgrade(data, config, "range")
		eq(spent, GunRules.upgradeCost(config, "range", 0), "gastou")
		eq(
			GunRules.range(config, data),
			config.Gun.range.base + config.Gun.range.perLevel,
			"alcance +1 nível"
		)
		data.gunUpgrades.aspire = 999
		eq(GunRules.aspireSeconds(config, data), config.Gun.aspire.minSeconds, "tempo mínimo")
		eq(GunRules.chargeForKey(config, 1), config.Charges[1].id, "tecla 1")
		eq(GunRules.chargeForKey(config, 99), nil, "tecla inválida")
	end)

	test("r12 áreas: próxima área, aviso da barreira e liberação", function()
		local data = { xp = 0 }
		local area = ZoneGate.nextArea(data, config)
		eq(area ~= nil, true, "tem próxima área")
		eq(area.level > 1, true, "nível > 1")
		eq(area.xpMissing, PlayerLevel.totalFor(config, area.level), "XP que falta do zero")
		local biome = config.biomesById[area.biomeId]
		local text = ZoneGate.lockMessage(config, biome, data)
		eq(string.find(text, `nível {area.level}`, 1, true) ~= nil, true, "texto com o nível")
		eq(
			string.find(text, "você é nível 1", 1, true) ~= nil,
			true,
			"texto com o nível do jogador"
		)
		eq(string.find(text, biome.displayName, 1, true) ~= nil, true, "texto com a zona")
		local unlocked = ZoneGate.unlockedBetween(config, area.level - 1, area.level)
		local found = false
		for _, item in unlocked do
			found = found or item.id == area.biomeId
		end
		eq(found, true, "libera ao subir")
		data.xp = PlayerLevel.totalFor(config, area.level)
		local after = ZoneGate.nextArea(data, config)
		eq(after == nil or after.biomeId ~= area.biomeId, true, "avança para a seguinte")
		for _, row in ZoneGate.rows({ xp = 0 }, config) do
			eq(row.unlocked, row.level <= 1, `linha {row.biomeId}`)
		end
	end)

	test("r12 dicas: zonas depois da 1ª captura, limite perto de cheio, uma vez", function()
		local data = fullLab(2, 20)
		data.tutorialDone = true
		data.lifetime = { captures = 0 }
		-- Rodada 13: a dica das cargas vem antes de tudo (testada no round13).
		data.hintsSeen = { cargas = true }
		eq(Hints.next(data, config), nil, "sem captura, sem dica")
		data.lifetime.captures = 1
		eq(Hints.next(data, config).id, "zonas", "dica de zonas")
		eq(Hints.markSeen(data, "zonas"), true, "marcou")
		eq(Hints.next(data, config), nil, "não repete")
		for index = 3, 20 - config.Storage.hintFree do
			table.insert(data.inventory, { uid = `x{index}`, slimeId = commonId })
		end
		eq(Hints.next(data, config).id, "limite", "dica do limite")
		eq(Hints.markSeen(data, "hack"), false, "id desconhecido")
	end)

	test("r12 lendário: só troca nascimento normal, pool do bioma, tetos", function()
		local rules = config.Hunting.wildRare
		eq(config.Hunting.superRare.spawnChance, 0, "sem vaga fixa de super raro")
		for _, biome in config.Hunting.biomes do
			for _, rarityId in WildRare.RARITIES do
				for _, slimeId in WildRare.pool(config, biome, rarityId) do
					local def = config.slimesById[slimeId] or {}
					eq(def.rarityId, rarityId, `{biome.id} {slimeId} raridade`)
					eq(
						table.find(biome.elementIds, def.elementId) ~= nil
							or table.find(biome.elementIds, def.secondaryElementId or "") ~= nil,
						true,
						`{slimeId} elemento do bioma`
					)
					eq(table.find(rules.excludeSlimeIds, slimeId), nil, `{slimeId} não excluído`)
				end
			end
		end
		local base = WildRare.chances(config, {})
		eq(base.Lendario, rules.chance.Lendario, "base lendário")
		eq(base.Mitico, rules.chance.Mitico, "base mítico")
		local hidden = WildRare.chances(config, { hidden = true })
		eq(
			math.abs(hidden.Lendario - rules.chance.Lendario * rules.hiddenMult) < 1e-12,
			true,
			"canto escondido"
		)
		local luckCap = config.LabUpgrades.luckCap
		local lucky = WildRare.chances(config, { luck = 1000 })
		eq(
			math.abs(
				lucky.Lendario - math.min(rules.chance.Lendario * luckCap, rules.maxChance.Lendario)
			) < 1e-12,
			true,
			"sorte com teto combinado"
		)
		local crazy = WildRare.chances(config, { luck = 1000, hidden = true, eventMult = 100 })
		eq(crazy.Lendario, rules.maxChance.Lendario, "teto final lendário")
		eq(crazy.Mitico, rules.maxChance.Mitico, "teto final mítico")
		local crowd = WildRare.chances(config, { players = 10 })
		-- Rodada 14: o raro é de quem derrotou; a lotação não divide mais.
		eq(crowd.Lendario, base.Lendario, "bioma lotado não divide (rodada 14)")
		-- Sorteio: rng baixo troca, alto não troca.
		local biome = config.Hunting.biomes[1]
		local calls = 0
		local id, rarity = WildRare.roll(config, biome, function()
			calls += 1
			return if calls == 1 then 0 else 0.5
		end, {})
		if #WildRare.pool(config, biome, "Mitico") > 0 then
			eq(rarity, "Mitico", "rng 0 = mítico")
			eq(id ~= nil, true, "com slime")
		end
		local none = WildRare.roll(config, biome, function()
			return 0.99
		end, {})
		eq(none, nil, "rng alto não troca")
	end)

	test("r12 lendário selvagem: captura e pity próprios, coerentes", function()
		local sr = config.Hunting.superRare
		eq(
			Capture.pityAt(config, "Lendario", true),
			sr.capturePity.Lendario,
			"pity lendário selvagem"
		)
		eq(Capture.pityAt(config, "Mitico", true), sr.capturePity.Mitico, "pity mítico selvagem")
		eq(sr.captureBase.Mitico < sr.captureBase.Lendario, true, "mítico mais difícil")
		eq(sr.capturePity.Mitico >= sr.capturePity.Lendario, true, "pity mítico maior")
	end)
end
