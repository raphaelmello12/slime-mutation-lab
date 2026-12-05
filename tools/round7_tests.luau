-- Testes da rodada 7: sem nível de slime, nível do jogador (curva, fontes de XP,
-- travas de time/zona/prateleira/carga), migração v4 e anti-farm.

local Battle = require("../src/shared/Battle")
local Power = require("../src/shared/Power")
local PlayerLevel = require("../src/shared/PlayerLevel")
local Migrations = require("../src/shared/Migrations")

return function(test: any, eq: any, _close: any, config: any)
	test("rodada 7: curva do jogador bate com as âncoras do Raphael", function()
		local anchors = {
			[5] = 740,
			[10] = 4880,
			[15] = 14070,
			[20] = 29530,
			[30] = 83150,
			[40] = 172530,
			[50] = 333580,
			[60] = 622280,
			[80] = 1771750,
			[100] = 4042080,
		}
		for level, total in anchors do
			eq(PlayerLevel.totalFor(config, level), total, `XP total do nv{level}`)
		end
		eq(PlayerLevel.xpToNext(config, 1), 40, "nv1→2 = arred10(44)")
		eq(PlayerLevel.levelOf(config, 0), 1, "começa no nv1")
		eq(PlayerLevel.levelOf(config, 739), 4, "739 XP = nv4")
		eq(PlayerLevel.levelOf(config, 740), 5, "740 XP = nv5")
		eq(PlayerLevel.levelOf(config, 10 ^ 9), config.PlayerLevel.maxLevel, "teto nv100")
	end)

	test("rodada 7: somar XP, teto e barra", function()
		local data: any = { xp = 0 }
		local before, after, gained = PlayerLevel.add(data, config, 750)
		eq(before, 1, "antes")
		eq(after, 5, "depois")
		eq(gained, 750, "somado")
		local bar = PlayerLevel.progress(config, data.xp)
		eq(bar.level, 5, "barra nv5")
		eq(bar.into, 10, "10 XP dentro do nível")
		eq(bar.need, PlayerLevel.xpToNext(config, 5), "XP do nível")
		PlayerLevel.add(data, config, 10 ^ 9)
		eq(data.xp, PlayerLevel.totalFor(config, 100), "XP não passa do nv100")
		eq(PlayerLevel.progress(config, data.xp).max, true, "barra cheia no máximo")
		eq(select(3, PlayerLevel.add(data, config, -50)), 0, "XP negativo ignorado")
	end)

	test("rodada 7: fontes de XP", function()
		eq(PlayerLevel.wildXp(config, "Comum", 1, false), 10, "Comum zona 1")
		eq(PlayerLevel.wildXp(config, "Mitico", 1, false), 120, "Mítico zona 1")
		eq(PlayerLevel.wildXp(config, "Raro", 3, false), 43, "Raro zona 3 = 25 × 1,7")
		eq(PlayerLevel.wildXp(config, "Lendario", 1, true), 210, "super raro ×3")
		eq(PlayerLevel.captureXp(config, "Comum", 1, false), 5, "captura +50%")
		eq(PlayerLevel.bossXp(config, 4), 600, "chefe 150 × zona")
		eq(PlayerLevel.trainerXp(config, 1, true), 150, "treinador 1 1ª vitória")
		eq(PlayerLevel.trainerXp(config, 6, false), 3760, "treinador 6 revanche")
		eq(PlayerLevel.multiplier(config, true), 1.1, "VIP +10%")
		eq(PlayerLevel.multiplier(config, false), 1, "sem VIP")
	end)

	test("rodada 7: anti-farm de PvP (v1 = sem XP)", function()
		eq(config.PlayerLevel.pvpXp, 0, "pvpXp desligado")
		eq(PlayerLevel.pvpXp(config, 365, false, 0), 0, "duelo não dá XP")
		local custom = table.clone(config)
		custom.PlayerLevel = table.clone(config.PlayerLevel)
		custom.PlayerLevel.pvpXp = 20
		custom.PlayerLevel.pvpDailyCap = 50
		eq(PlayerLevel.pvpXp(custom, 365, false, 0), 20, "ligado: 1ª vitória do dia")
		eq(PlayerLevel.pvpXp(custom, 365, true, 0), 0, "mesmo adversário no dia: 0")
		eq(PlayerLevel.pvpXp(custom, 365, false, 40), 10, "teto diário")
		eq(PlayerLevel.pvpXp(custom, 2, false, 0), 0, "conta nova: 0")
	end)

	test("rodada 7: trava de time por raridade + estrelas", function()
		eq(PlayerLevel.teamLevel(config, "Comum", 0), 1, "Comum 0★ nv1")
		eq(PlayerLevel.teamLevel(config, "Comum", 5), 15, "Comum 5★ nv15")
		eq(PlayerLevel.teamLevel(config, "Raro", 0), 10, "Raro 0★ nv10")
		eq(PlayerLevel.teamLevel(config, "Lendario", 0), 35, "Lendário 0★ nv35")
		eq(PlayerLevel.teamLevel(config, "Mitico", 5), 80, "Mítico 5★ nv80")
		for rarityId, row in config.PlayerLevel.teamLevels do
			for index = 2, #row do
				eq(row[index] >= row[index - 1], true, `{rarityId} não cai com estrela`)
			end
		end
		local data: any = { xp = 0 }
		local legend = { uid = "x", slimeId = "slime_voador_04", stars = 0 }
		eq(PlayerLevel.canBattle(data, config, legend), false, "Lendário bloqueado no nv1")
		data.xp = PlayerLevel.totalFor(config, 35)
		eq(PlayerLevel.canBattle(data, config, legend), true, "Lendário liberado no nv35")
	end)

	test("rodada 7: zonas, prateleira e cargas pelo nível", function()
		local data: any = { xp = 0, unlockedZones = { "clareira" } }
		eq(PlayerLevel.canEnterZone(data, config, 1), true, "zona 1 livre")
		eq(PlayerLevel.canEnterZone(data, config, 2), false, "zona 2 trava")
		data.xp = PlayerLevel.totalFor(config, 15)
		eq(PlayerLevel.canEnterZone(data, config, 3), true, "zona 3 no nv15")
		eq(PlayerLevel.canEnterZone(data, config, 4), false, "zona 4 ainda não")
		PlayerLevel.syncZones(data, config)
		eq(table.find(data.unlockedZones, "caverna") ~= nil, true, "ovo da zona 2 liberado")
		eq(table.find(data.unlockedZones, "ruinas"), nil, "ovo da zona 4 não")
		eq(PlayerLevel.shelfSlotLevel(config, config.Showcase.baseSlots), 1, "slots base")
		eq(
			PlayerLevel.shelfSlotLevel(config, config.Showcase.baseSlots + 1),
			config.PlayerLevel.shelfSlotLevels[1],
			"1º slot comprado"
		)
		eq(PlayerLevel.chargeLevel(config, "carga_basica"), 1, "carga básica nv1")
		eq(PlayerLevel.chargeLevel(config, "carga_mestra") > 1, true, "Mestra pede nível")
	end)

	test("rodada 7: sem nível de slime na fórmula", function()
		-- O mesmo slime com `level` velho no save luta igual (o campo é ignorado).
		local a = { uid = "a", slimeId = "slime_fogo_01", mutations = {}, stars = 0 }
		local b = table.clone(a)
		b.level = 30
		local fa = Battle.fighterFromSlime(a, config, "p1")
		local fb = Battle.fighterFromSlime(b, config, "p1")
		eq(fa.difficulty, 0, "slime do jogador sem dificuldade")
		eq(fb.difficulty, 0, "nível velho ignorado")
		local base = config.slimesById.slime_fogo_01.baseStats
		local s0 = Power.effectiveStats(base, 0, "Comum", {}, config, 0)
		local s2 = Power.effectiveStats(base, 0, "Comum", {}, config, 2)
		eq(s2.hp > s0.hp, true, "estrelas sobem os atributos")
		eq(
			Battle.combatLevel(0, "Comum", config),
			config.Combat.damage.baseLevel,
			"L = base fixa para Comum"
		)
	end)

	test("rodada 7: migração v4 tira nível de slime e dá XP por treinador vencido", function()
		local old: any = {
			dataVersion = 3,
			inventory = { { uid = "u1", slimeId = "slime_fogo_01", level = 9, mutations = {} } },
			quarantine = {},
			trainers = {
				[config.Trainers[1].id] = { wins = 1 },
				[config.Trainers[2].id] = { wins = 3 },
			},
		}
		Migrations.run(old, config, 0)
		eq(old.dataVersion, Migrations.CURRENT, "versão nova")
		eq(old.inventory[1].level, nil, "nível de slime removido")
		eq(
			PlayerLevel.levelOf(config, old.xp),
			config.PlayerLevel.zoneLevels[3],
			"2 treinadores = entrada da zona 3"
		)
		local fresh: any = { dataVersion = 3, inventory = {} }
		Migrations.run(fresh, config, 0)
		eq(fresh.xp, 0, "perfil sem treinador começa com 0 XP")
	end)
end
