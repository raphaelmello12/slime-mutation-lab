-- Testes de tipo, poder, luta, drop, captura, pistola e prateleira.

local Power = require("../src/shared/Power")
local Battle = require("../src/shared/Battle")
local Drops = require("../src/shared/Drops")
local Capture = require("../src/shared/Capture")
local TypeChart = require("../src/shared/TypeChart")
local Shelf = require("../src/shared/Shelf")
local CoopBoss = require("../src/shared/CoopBoss")

return function(test, eq, close, config)
	test("zonas 1-3 e pity de choca", function()
		local early = config.zonesById.clareira.rarityWeights
		local late = config.zonesById.ruinas.rarityWeights
		eq(early.Lendario, 10, "lendário 1%")
		eq(early.Mitico, 0, "sem mítico")
		eq(late.Lendario, 9, "lendário 0,9%")
		eq(late.Mitico, 1, "mítico 0,1%")
		eq(
			early.Comum + early.Incomum + early.Raro + early.Epico + early.Lendario + early.Mitico,
			1000,
			"soma cedo"
		)
		local egg = config.eggsById.ovo_ruinas
		local prepared = require("../src/shared/HatchRoll").prepare(
			egg,
			config.slimesById,
			config.Rarities,
			late
		)
		local floors = {}
		for _, rarity in config.Rarities do
			if rarity.hatchPity > 0 then
				table.insert(
					floors,
					{ id = rarity.id, order = rarity.order, hatchPity = rarity.hatchPity }
				)
			end
		end
		local forced = require("../src/shared/HatchRoll").roll(
			prepared,
			config.Mutations,
			1,
			function()
				return 0
			end,
			{ Epico = 39, Lendario = 249, Mitico = 0 },
			floors
		)
		eq(forced.rarityId, "Lendario", "piso lendário ganha do épico")
		eq(forced.pity.Lendario, 0, "pity lendária zera")
		eq(forced.pity.Epico, 0, "épico+ também zera")
		eq(forced.pity.Mitico, 1, "mítico continua")
		local both = require("../src/shared/HatchRoll").roll(
			prepared,
			{
				{ id = "Dourado", chance = 1, rank = 1 },
				{ id = "Cosmico", chance = 1, rank = 3 },
				{ id = "ArcoIris", chance = 1, rank = 2 },
			},
			1,
			function()
				return 0
			end
		)
		eq(#both.mutations, 1, "uma mutação")
		eq(both.mutations[1], "Cosmico", "a mais alta")
	end)

	test("dezoito elementos e 72 slimes", function()
		eq(#config.Elements, 18, "elementos")
		eq(#config.Slimes, 72, "slimes")
		eq(config.elementsById.Fada.displayName, "Fada", "fada")
		eq(config.elementsById.Agua.displayName, "Água", "água")
	end)

	test("multiplicador de tipo", function()
		eq(TypeChart.multiplier(config.TypeChart, "Fogo", "Planta"), 2, "fogo planta")
		eq(TypeChart.multiplier(config.TypeChart, "Agua", "Fogo"), 2, "água fogo")
		eq(TypeChart.multiplier(config.TypeChart, "Fogo", "Agua"), 0.5, "fogo água")
		eq(TypeChart.multiplier(config.TypeChart, "Normal", "Fogo"), 1, "neutro")
		eq(TypeChart.multiplier(config.TypeChart, "Eletrico", "Terra"), 0, "elétrico terra")
		-- Rodada 6: fórmula clássica (nível, poder, A/D, mesmo elemento, tipo, variação).
		local damage = { divisor = 25, flat = 2 }
		eq(Battle.damage(1, 40, 10, 10, 1, 1, 1, damage), 5, "neutro: 2,4×40/25+2 = 5,84")
		eq(Battle.damage(1, 40, 10, 10, 1, 2, 1, damage), 11, "super eficaz dobra")
		eq(Battle.damage(1, 40, 10, 10, 1.25, 2, 1, damage), 14, "mesmo elemento ×1,25")
		eq(Battle.damage(1, 40, 10, 10, 1, 0.5, 1, damage), 2, "pouco eficaz")
		eq(Battle.damage(1, 40, 10, 10, 1, 0, 1, damage), 0, "imune = 0")
		eq(Battle.damage(1, 40, 1, 1000, 1, 0.5, 0.85, damage), 1, "dano mínimo 1")
		eq(Battle.damage(11, 40, 10, 10, 1, 1, 1, damage), 12, "nível alto bate mais")
	end)

	test("poder empilha raridade e mutação e ignora aura", function()
		eq(config.raritiesById.Comum.statMultiplier, 1, "comum")
		eq(config.raritiesById.Mitico.statMultiplier, 1.25, "mítico")
		eq(config.mutationsById.Dourado.statMultiplier, 1.1, "dourado")
		eq(config.mutationsById.ArcoIris.statMultiplier, 1.2, "arco")
		eq(config.mutationsById.Cosmico.statMultiplier, 1.35, "cósmico")
		close(
			Power.statMultiplier("Mitico", { "Dourado", "Cosmico" }, config),
			1.25 * 1.35,
			1e-9,
			"só a mutação mais alta"
		)
		local stats = config.slimesById.slime_normal_01.baseStats
		-- 6 atributos × pesos, com IV neutro (50% = +10%): 64 × 1,1 = 70.
		eq(Power.of(stats, 1, "Comum", {}, config), 70, "poder base")
		local withMutation = Power.of(stats, 1, "Comum", { "Dourado" }, config)
		eq(withMutation, Power.of(stats, 1, "Comum", { "Dourado" }, config), "estável")
		if withMutation <= 70 then
			error("mutação deveria aumentar o poder")
		end
	end)

	test("luta determinística e chefe cooperativo", function()
		local function fighter(key: string, element: string, side: string)
			return {
				key = key,
				name = key,
				elementId = element,
				level = 1,
				rarityId = "Comum",
				mutationIds = {},
				baseStats = { hp = 80, atk = 20, def = 6, spd = if side == "player" then 30 else 8 },
				side = side,
				capturable = side == "enemy",
			}
		end
		local player = fighter("heroi", "Fogo", "player")
		local enemy = fighter("alvo", "Planta", "enemy")
		local first = Battle.resolve({ player }, { enemy }, 9, config)
		local second = Battle.resolve({ player }, { enemy }, 9, config)
		eq(first.winner, second.winner, "vencedor")
		eq(first.rounds, second.rounds, "rodadas")
		eq(first.log[1], second.log[1], "primeiro golpe")
		if string.find(first.log[1], "x2.00", 1, true) == nil then
			error(`golpe deveria ser x2: {first.log[1]}`)
		end
		eq(first.poderPlayer > 0, true, "poder")

		local solo = CoopBoss.resolve({ { player } }, { enemy }, 9, config)
		eq(solo.status, "ok", "solo")
		local coop = CoopBoss.resolve({ { player }, { player } }, { enemy }, 9, config)
		eq(coop.status, "not_implemented", "coop")
	end)

	test("pity de drop e sorte nas cargas", function()
		local entries = {
			{ id = "comum", weight = 100, luckExponent = 0 },
			{ id = "raro", weight = 1, luckExponent = 3, pityGroup = "raro", pityAt = 3 },
		}
		local pity = {}
		local entry
		for _ = 1, 2 do
			entry, pity = Drops.roll(entries, 1, function()
				return 0
			end, pity, true)
			eq(entry.id, "comum", "ainda comum")
		end
		entry, pity = Drops.roll(entries, 1, function()
			return 0
		end, pity, true)
		eq(entry.id, "raro", "pity")
		eq(pity.raro, 0, "zerou")

		local atOne = 0
		local atTwo = 0
		for _, probability in require("../src/shared/RNG").probabilities(entries, 1) do
			if probability.id == "raro" then
				atOne = probability.probability
			end
		end
		for _, probability in require("../src/shared/RNG").probabilities(entries, 2) do
			if probability.id == "raro" then
				atTwo = probability.probability
			end
		end
		if atTwo <= atOne then
			error("sorte 2 deveria favorecer o drop raro")
		end
	end)

	test("captura com carga, pistola e pity", function()
		local rules = config.Combat.capture
		local basic = Capture.chargeFactor(config.chargesById.carga_basica, rules)
		local full = Capture.chance(0.45, basic, 1, false, 1, 1, rules, config.Gun)
		local low = Capture.chance(0.45, basic, 0, false, 1, 1, rules, config.Gun)
		local stunned = Capture.chance(0.45, basic, 0, true, 1, 1, rules, config.Gun)
		local upgraded = Capture.chance(0.45, basic, 1, false, 1, 4, rules, config.Gun)
		close(full, 0.45 * rules.hpFactorFull, 1e-9, "hp cheio")
		close(low, 0.45 * rules.hpFactorLow, 1e-9, "hp quase zero")
		close(stunned, math.min(rules.chanceCap, 0.45 * rules.stunnedFactor), 1e-9, "atordoado")
		close(Capture.gunFactor(1, config.Gun), 1, 1e-9, "nível 1")
		close(Capture.gunFactor(4, config.Gun), 1.09, 1e-9, "nível 4")
		close(upgraded, 0.45 * rules.hpFactorFull * 1.09, 1e-9, "pistola")
		local boa = Capture.chargeFactor(config.chargesById.carga_boa, rules)
		if boa <= basic then
			error("carga boa (moedas) deveria capturar mais")
		end
		eq(Capture.displayed(0.2, 7, 8), 1, "pity visível")
		local success, nextPity = Capture.attempt(0, function()
			return 0.5
		end, 7, 8)
		eq(success, true, "pity garante")
		eq(nextPity, 0, "pity zera")
		local failed, counted = Capture.attempt(0, function()
			return 0.5
		end, 0, 8)
		eq(failed, false, "falha")
		eq(counted, 1, "conta")
		eq(config.chargesById.carga_super.auraId, "Brilho", "aura super")
		eq(config.chargesById.carga_mestra.auraId, "Prisma", "aura mestra")
		eq(config.chargesById.carga_basica.auraId, "", "básica sem aura")
	end)

	test("prateleira só aceita frasco e não duplica", function()
		local data = {
			shelfSlots = 2,
			shelf = { "", "" },
			inventory = {
				{ uid = "a", inFlask = true },
				{ uid = "b", inFlask = false },
			},
		}
		eq(Shelf.deny(data, 1, "a"), nil, "coloca")
		eq(Shelf.deny(data, 1, ""), nil, "tira")
		eq(Shelf.deny(data, 1, "b"), "not_in_flask", "sem frasco")
		eq(Shelf.deny(data, 1, "z"), "missing", "ausente")
		eq(Shelf.deny(data, 3, "a"), "bad_slot", "slot")
		data.shelf[1] = "a"
		eq(Shelf.deny(data, 2, "a"), "duplicate", "duplicado")
		eq(
			Shelf.upgradeCost(3, config.Showcase),
			config.Showcase.upgradeCosts[1],
			"custo (rodada 5: tabela)"
		)
		eq(Shelf.upgradeCost(3, { baseSlots = 3, upgradeBaseCost = 200 }), 600, "custo sem tabela")
	end)

	test("slime exclusivo do chefe não está em ovo", function()
		for _, egg in config.Eggs do
			for _, loot in egg.loot do
				if loot.slimeId == "slime_fada_04" then
					error(`{egg.id} contém o exclusivo`)
				end
			end
		end
		local found = false
		for _, entry in config.encountersById.boss_caverna.drops do
			if entry.slimeId == "slime_fada_04" then
				found = true
			end
		end
		eq(found, true, "drop")
	end)
end
