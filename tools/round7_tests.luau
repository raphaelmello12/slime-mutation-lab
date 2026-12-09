-- Testes da rodada 7: sem nível de slime, nível do jogador (curva, fontes de XP,
-- travas de time/zona/prateleira/carga), migração v4 e anti-farm.

local Battle = require("../src/shared/Battle")
local Power = require("../src/shared/Power")
local PlayerLevel = require("../src/shared/PlayerLevel")
local Migrations = require("../src/shared/Migrations")
local WorldLayout = require("../src/shared/WorldLayout")
local TravelRules = require("../src/shared/TravelRules")
local RNG = require("../src/shared/RNG")
local Seasonal = require("../src/shared/Seasonal")
local WorldEvents = require("../src/shared/WorldEvents")
local CosmeticRules = require("../src/shared/CosmeticRules")
local Dex = require("../src/shared/Dex")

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
		-- Rodada 9: revanche das zonas 5/6 e multiplicador das zonas 5/6 recalibrados
		-- (fim de jogo batendo as âncoras da curva).
		eq(PlayerLevel.trainerXp(config, 6, false), 900, "treinador 6 revanche")
		eq(PlayerLevel.wildXp(config, "Comum", 6, false), 23, "Comum zona 6 = 10 × 2,3")
		eq(PlayerLevel.wildXp(config, "Comum", 4, false), 21, "zona 4 igual à fórmula antiga")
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

	test(
		"rodada 7/9: mapa maior (área por bioma >= 2x a da rodada 7, ~9x+ a da rodada 6)",
		function()
			local old = {
				clareira = { 40, 32 },
				vulcao = { 42, 40 },
				pantano = { 42, 40 },
				caverna = { 42, 40 },
				geleira = { 42, 40 },
				planalto = { 40, 40 },
			}
			for zoneId, half in old do
				local bounds = WorldLayout.zones[zoneId]
				local ratio = (bounds.half[1] * bounds.half[3]) / (half[1] * half[2])
				-- Rodada 7 era ~4,8x; a rodada 9 pede pelo menos o dobro disso.
				eq(ratio >= 9 and ratio <= 14, true, `{zoneId}: área {ratio}x`)
			end
		end
	)

	test("rodada 7: pontos de interesse dentro do bioma, longe da entrada", function()
		for _, biome in config.Hunting.biomes do
			local poi = WorldLayout.pois[biome.id]
			eq(poi ~= nil, true, `{biome.id} tem POIs`)
			local bounds = WorldLayout.zones[biome.id]
			local function inside(point: { number }, label: string)
				eq(
					WorldLayout.contains(bounds, { point[1], 0, point[2] }, 0),
					true,
					`{biome.id}: {label} dentro`
				)
			end
			inside(poi.waypoint, "ponto de viagem")
			inside(poi.trainer, "treinador")
			inside(poi.landmark, "marco")
			inside({ poi.secret[1], poi.secret[2] }, "área secreta")
			for _, clearing in poi.clearings do
				inside(clearing, "clareira")
			end
			for _, path in poi.paths do
				for _, point in path do
					eq(
						WorldLayout.contains(bounds, { point[1], 0, point[2] }, 1),
						true,
						`{biome.id}: caminho dentro`
					)
				end
			end
			local entry = WorldLayout.entryOf(biome.id) :: any
			local function far(point: { number }, label: string, minimum: number)
				local d = math.sqrt((point[1] - entry[1]) ^ 2 + (point[2] - entry[3]) ^ 2)
				eq(d >= minimum, true, `{biome.id}: {label} a {math.floor(d)} studs da entrada`)
			end
			far(poi.trainer, "treinador", 80)
			far({ poi.secret[1], poi.secret[2] }, "área secreta", 90)
			local boss = WorldLayout.bossSpots[biome.id]
			if boss ~= nil then
				far({ boss[1], boss[3] }, "chefe", 100)
			end
			-- Nenhum caminho passa por dentro da área secreta.
			for _, path in poi.paths do
				for _, point in path do
					eq(
						WorldLayout.inSecret(biome.id, point[1], point[2], 0),
						false,
						`{biome.id}: caminho fora do segredo`
					)
				end
			end
		end
	end)

	test("rodada 7: caminhada máxima entre pontos importantes ≤ 90 s", function()
		local speed = config.Hunting.walkSpeed
		local function trailLength(zoneId: string): number
			local total = 0
			for _, trail in WorldLayout.trails do
				if trail.zoneId == zoneId then
					for index = 1, #trail.points - 1 do
						local a, b = trail.points[index], trail.points[index + 1]
						total += math.sqrt((a[1] - b[1]) ^ 2 + (a[2] - b[2]) ^ 2)
					end
				end
			end
			return total
		end
		for _, biome in config.Hunting.biomes do
			local poi = WorldLayout.pois[biome.id]
			-- Do ponto de viagem do bioma até o ponto mais distante (chefe, treinador, segredo).
			local targets = { poi.trainer, { poi.secret[1], poi.secret[2] } }
			local boss = WorldLayout.bossSpots[biome.id]
			if boss ~= nil then
				table.insert(targets, { boss[1], boss[3] })
			end
			for _, target in targets do
				local d =
					math.sqrt((target[1] - poi.waypoint[1]) ^ 2 + (target[2] - poi.waypoint[2]) ^ 2)
				eq(
					d / speed <= 60,
					true,
					`{biome.id}: {math.floor(d / speed)} s do ponto de viagem`
				)
			end
			-- Trilha do hub (ou do bioma anterior) até a entrada.
			eq(
				trailLength(biome.id) / speed <= 90,
				true,
				`{biome.id}: trilha {math.floor(trailLength(biome.id) / speed)} s`
			)
		end
	end)

	test("rodada 7: nascer perto do jogador, na área secreta e andar em volta", function()
		local rng = RNG.makeStream(77)
		for _, biome in config.Hunting.biomes do
			local bounds = WorldLayout.zones[biome.id]
			local poi = WorldLayout.pois[biome.id]
			for _ = 1, 200 do
				local p = WorldLayout.nearPoint(
					biome.id,
					bounds.center,
					WorldLayout.nearSpawnRadius,
					rng,
					18
				)
				if not WorldLayout.contains(bounds, p, 0) then
					error(`{biome.id}: ponto perto fora do bioma`)
				end
				if WorldLayout.inSecret(biome.id, p[1], p[3], 0) then
					error(`{biome.id}: selvagem normal na área secreta`)
				end
				local s = WorldLayout.secretPoint(biome.id, rng) :: any
				if not WorldLayout.inSecret(biome.id, s[1], s[3], 0) then
					error(`{biome.id}: ponto secreto fora da área`)
				end
			end
			eq(poi.secret[3] > 4, true, "área secreta cabe um slime")
		end
		-- Rodada 9: o teto do bioma subiu para 30 jogadores (ver round9_tests).
		eq(
			config.Hunting.biomes[1].wildCount >= config.Hunting.biomes[1].idleWildCount * 5,
			true,
			"teto pelo menos 5x o ocioso"
		)
	end)

	test("rodada 7: pontos de viagem (descoberta e nível)", function()
		local data: any = { xp = 0, waypoints = {} }
		eq(TravelRules.deny(data, config, "hub"), nil, "hub sempre liberado")
		eq(TravelRules.deny(data, config, "clareira"), "locked", "não descoberto")
		eq(TravelRules.deny(data, config, "nao_existe"), "unknown", "desconhecido")
		data.waypoints.vulcao = true
		local denial, needed = TravelRules.deny(data, config, "vulcao")
		eq(denial, "level", "zona 2 trava no nv1")
		eq(needed, config.PlayerLevel.zoneLevels[2], "nível da zona 2")
		data.xp = PlayerLevel.totalFor(config, needed)
		eq(TravelRules.deny(data, config, "vulcao"), nil, "liberado no nível")
		-- Rodada 9: cada bioma ganhou um segundo ponto de viagem.
		eq(#TravelRules.rows(data, config), #config.Hunting.biomes * 2 + 1, "hub + 2 por bioma")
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

	-- Evento de Natal ----------------------------------------------------------------

	local natal = config.seasonalById.natal
	local function at(y: number, m: number, d: number, h: number?): number
		return Seasonal.toUnix({ y, m, d, h or 12, 0, 0 })
	end
	local function newData(): any
		return { coins = 0, inventory = {}, maxSlots = 50, cosmetics = {}, charges = {} }
	end
	local function fixedRng(value: number): () -> number
		return function()
			return value
		end
	end

	test("natal: datas UTC e liga/desliga sozinho", function()
		eq(Seasonal.toUnix({ 1970, 1, 1, 0, 0, 0 }), 0, "época")
		eq(Seasonal.toUnix({ 2026, 12, 15, 0, 0, 0 }), 1797292800, "15/12/2026 00:00 UTC")
		eq(Seasonal.active(config, at(2026, 12, 14, 23), nil, false), nil, "antes: desligado")
		eq(Seasonal.active(config, at(2026, 12, 15, 0), nil, false), natal, "15/12 liga")
		eq(Seasonal.active(config, at(2027, 1, 6, 23), nil, false), natal, "06/01 ainda ligado")
		eq(Seasonal.active(config, at(2027, 1, 7, 0), nil, false), nil, "07/01 desligado")
		-- Forçar só vale no Studio.
		eq(
			Seasonal.active(config, at(2026, 6, 1), "natal", false),
			nil,
			"forçado fora do Studio: ignora"
		)
		eq(Seasonal.active(config, at(2026, 6, 1), "natal", true), natal, "forçado no Studio")
		eq(natal.forceInStudio, false, "config publicada não força")
	end)

	test("natal: espécies, zona, chefe e Slimedex", function()
		local count = 0
		for _, slime in config.EventSlimes do
			count += 1
			eq(slime.eventId, "natal", "eventId")
			assert(config.slimesById[slime.id] ~= nil, "indexado")
			assert(config.SlimeLooks.species[slime.id] ~= nil, `visual {slime.id}`)
			assert(#CosmeticRules.defaultsFor(config, slime.id, nil) >= 1, `acessório {slime.id}`)
			for _, egg in config.Eggs do
				for _, row in egg.loot do
					assert(row.slimeId ~= slime.id, "slime de Natal não entra em ovo comum")
				end
			end
		end
		assert(count >= 5 and count <= 6, "5-6 espécies")
		local biome = config.biomesById.vila_nevada
		assert(biome ~= nil, "Vila Nevada em biomesById")
		for _, normal in config.Hunting.biomes do
			assert(normal.id ~= "vila_nevada", "não entra em Hunting.biomes")
		end
		assert(WorldLayout.zones.vila_nevada ~= nil, "área no mapa")
		eq(config.encountersById.boss_natal.zoneId, "vila_nevada", "chefe na vila")
		-- Slimedex completa não exige espécie de evento.
		local data: any = { dex = {} }
		for _, slime in config.AllSlimes do
			if slime.eventId == nil then
				data.dex[slime.id] = true
			end
		end
		assert(Dex.isComplete(data, config, "complete"), "completa sem as de Natal")
		-- Equipar outro chapéu tira o gorro padrão.
		local floquinho = CosmeticRules.defaultsFor(config, "evt_floquinho", { cabeca = "cartola" })
		eq(#floquinho, 0, "gorro some com cartola")
	end)

	test("natal: Flocos, multiplicadores e teto diário", function()
		local data = newData()
		local now = at(2026, 12, 16)
		eq(Seasonal.earnAmount(natal, "wildWin", 1, false), 1, "luta comum")
		eq(Seasonal.earnAmount(natal, "captureEvent", 2, false), 10, "Nevasca 2x")
		eq(Seasonal.earnAmount(natal, "captureEvent", 1, true), 8, "passe 1,5x (arredonda)")
		eq(
			Seasonal.flocosAction(natal, config, "capture", { slimeId = "evt_floquinho" }),
			"captureEvent",
			"captura Natal"
		)
		eq(
			Seasonal.flocosAction(
				natal,
				config,
				"battle_win",
				{ kind = "wild", encounterId = "selvagem_natal" }
			),
			"wildWinEvent",
			"luta na vila"
		)
		eq(
			Seasonal.flocosAction(
				natal,
				config,
				"battle_win",
				{ kind = "boss", encounterId = "boss_natal" }
			),
			"bossWin",
			"chefe"
		)
		eq(
			Seasonal.flocosAction(
				natal,
				config,
				"battle_win",
				{ kind = "boss", encounterId = "boss_vulcao" }
			),
			nil,
			"outro chefe: nada"
		)
		local cap = natal.flocos.dailyCap
		eq(Seasonal.earn(data, natal, cap - 5, now, true), cap - 5, "abaixo do teto")
		eq(Seasonal.earn(data, natal, 50, now, true), 5, "corta no teto")
		eq(Seasonal.earn(data, natal, 50, now, false), 50, "missão/calendário fora do teto")
		eq(Seasonal.earn(data, natal, 10, now + 86400, true), 10, "teto zera no dia seguinte")
		eq(Seasonal.flocos(data, "natal"), cap + 60, "saldo")
	end)

	test("natal: calendário do Advento (hoje grátis, perdido custa, futuro não)", function()
		local data = newData()
		local today = at(2026, 12, 16)
		eq(Seasonal.adventToday(natal, today), 2, "16/12 = dia 2")
		eq(#natal.advent.gifts, 11, "15 a 25/12")
		local made = {}
		local function make(slimeId: string, auraId: string)
			table.insert(made, { slimeId, auraId })
			table.insert(data.inventory, { slimeId = slimeId, auraId = auraId })
		end
		eq((Seasonal.adventDeny(data, natal, 3, today)), "future", "amanhã")
		eq((Seasonal.adventDeny(data, natal, 0, today)), "unknown", "dia 0")
		local code, cost = Seasonal.adventDeny(data, natal, 2, today)
		eq(code, nil, "hoje liberado")
		eq(cost, 0, "hoje grátis")
		Seasonal.claimAdvent(data, config, natal, 2, today, fixedRng(0.5), make)
		eq((Seasonal.adventDeny(data, natal, 2, today)), "claimed", "não repete")
		local lateCode, lateCost = Seasonal.adventDeny(data, natal, 1, today)
		eq(lateCode, "flocos", "perdido sem Flocos")
		eq(lateCost, natal.advent.recoverCost, "custo de recuperar")
		Seasonal.earn(data, natal, 100, today, false)
		eq((Seasonal.adventDeny(data, natal, 1, today)), nil, "com Flocos libera")
		Seasonal.claimAdvent(data, config, natal, 1, today, fixedRng(0.5), make)
		eq(
			Seasonal.flocos(data, "natal"),
			100 - natal.advent.recoverCost + natal.advent.gifts[1].flocos,
			"pagou e ganhou"
		)
		-- Dia 25: Renilho com Aurora Natalina.
		local christmas = at(2026, 12, 25)
		eq(Seasonal.adventToday(natal, christmas), 11, "25/12 = dia 11")
		Seasonal.claimAdvent(data, config, natal, 11, christmas, fixedRng(0.5), make)
		eq(made[#made][1], "evt_renilho", "presente especial")
		eq(made[#made][2], "aurora_natalina", "com aura")
		assert(table.find(data.cosmetics, "rastro_neve") ~= nil, "rastro de neve")
		-- Bolsa cheia não recebe slime.
		data.maxSlots = #data.inventory
		local full = newData()
		full.maxSlots = 0
		eq((Seasonal.adventDeny(full, natal, 7, at(2026, 12, 21))), "full", "ovo com bolsa cheia")
	end)

	test("natal: loja de Natal (cosmético, enfeite, ovo)", function()
		local data = newData()
		local now = at(2026, 12, 20)
		eq(Seasonal.shopDeny(data, config, natal, "gorro_natal"), "flocos", "sem Flocos")
		eq(Seasonal.shopDeny(data, config, natal, "nada"), "unknown", "item desconhecido")
		Seasonal.earn(data, natal, 1000, now, false)
		eq(Seasonal.shopDeny(data, config, natal, "gorro_natal"), nil, "pode comprar")
		Seasonal.buy(data, config, natal, "gorro_natal", fixedRng(0.1), function() end)
		eq(Seasonal.shopDeny(data, config, natal, "gorro_natal"), "owned", "uma vez só")
		Seasonal.buy(data, config, natal, "arvore_lab", fixedRng(0.1), function() end)
		eq(data.events.natal.decor.arvore_lab, true, "enfeite salvo")
		local hatched = {}
		local _, slimeId = Seasonal.buy(
			data,
			config,
			natal,
			"ovo_natal",
			fixedRng(0.1),
			function(id: string)
				table.insert(hatched, id)
			end
		)
		eq(slimeId, "evt_floquinho", "ovo choca espécie de Natal")
		eq(#hatched, 1, "um slime")
		eq(Seasonal.shopDeny(data, config, natal, "ovo_natal"), nil, "ovo repete")
		-- Toda espécie do ovo é de Natal e nenhuma é paga.
		for _, row in natal.egg.loot do
			eq(config.slimesById[row.slimeId].eventId, "natal", "ovo só de Natal")
		end
	end)

	test("natal: missões do dia e Nevasca só no evento", function()
		local data = newData()
		local now = at(2026, 12, 18)
		local missions = Seasonal.missionsFor(natal, Seasonal.dayKey(now))
		eq(#missions, natal.missions.perDay, "3 por dia")
		eq(
			Seasonal.missionsFor(natal, Seasonal.dayKey(now))[1].id,
			missions[1].id,
			"mesmo sorteio no dia"
		)
		local mission = missions[1]
		for _ = 1, mission.target do
			Seasonal.progress(data, natal, now, mission.kind, 1)
		end
		local code, gained = Seasonal.claimMission(data, natal, now, mission.id)
		eq(code, nil, "resgata")
		eq(gained, mission.flocos, "Flocos da missão")
		eq((Seasonal.claimMission(data, natal, now, mission.id)), "claimed", "uma vez")
		local kinds = Seasonal.missionKinds(
			natal,
			config,
			"battle_win",
			{ kind = "wild", encounterId = "selvagem_natal" }
		)
		assert(table.find(kinds, "battle_event") ~= nil, "luta na vila conta")
		-- Nevasca: só entra no sorteio com o Natal ativo.
		local function has(list: { any }, id: string): boolean
			for _, event in list do
				if event.id == id then
					return true
				end
			end
			return false
		end
		assert(
			not has(WorldEvents.eligible(config, 12, 20, nil), "nevasca"),
			"sem Natal: sem Nevasca"
		)
		assert(has(WorldEvents.eligible(config, 12, 20, "natal"), "nevasca"), "com Natal: Nevasca")
		eq(
			WorldEvents.flocosMult(config.WorldEvents.events[#config.WorldEvents.events]),
			2,
			"Flocos em dobro"
		)
		-- Passe opcional: não trava nenhum slime.
		local pass = config.gamePassesById.passe_natal
		assert(pass ~= nil and pass.seasonalId == "natal", "passe sazonal")
		eq(pass.slimeId, nil, "passe não dá slime exclusivo")
	end)
end
