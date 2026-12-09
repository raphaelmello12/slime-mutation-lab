-- Rodada 14: Lendário e Mítico selvagens por jogador. Raros aparecem mais
-- (sorteio no renascimento depois de derrota + anti-azar individual), captura
-- mais difícil (4%/2%, pity 35/60), pity 100% individual, reserva e avisos.

local Capture = require("../src/shared/Capture")
local WildRare = require("../src/shared/WildRare")
local RareHunt = require("../src/shared/RareHunt")
local GunRules = require("../src/shared/GunRules")
local ChargeShop = require("../src/shared/ChargeShop")
local Battle = require("../src/shared/Battle")
local Spawning = require("../src/shared/Spawning")

-- Tentativas médias até capturar com chance p por tentativa e pity no n-ésimo.
local function expectedAttempts(p: number, pityAt: number): number
	local total = 0
	for k = 0, pityAt - 1 do
		total += (1 - p) ^ k
	end
	return total
end

local function stunnedChance(config: any, rarityId: string, chargeId: string): number
	return Capture.chargeChance(config, {
		rarityId = rarityId,
		superRare = true,
		hpFraction = 0,
		stunned = true,
	}, chargeId, 1, 1)
end

return function(test, eq, close, config)
	local rules = config.Hunting.wildRare
	local sr = config.Hunting.superRare

	-- Rodada 15 (B1): base 3,2%/1,6% com pity 45/75 e bônus amortecidos.
	test("r14 captura mais difícil: base <= 4%/2%, pity >= 35/60", function()
		eq(sr.captureBase.Lendario <= 0.04, true, "base lendário")
		eq(sr.captureBase.Mitico <= 0.02, true, "base mítico")
		eq(sr.capturePity.Lendario >= 35, true, "pity lendário >= 35")
		eq(sr.capturePity.Mitico >= 60, true, "pity mítico >= 60")
		eq(Capture.pityAt(config, "Lendario", true), sr.capturePity.Lendario, "pityAt lendário")
		eq(Capture.pityAt(config, "Mitico", true), sr.capturePity.Mitico, "pityAt mítico")
	end)

	test("r14 tentativas médias: Lendário 15-25, Mítico 30-45 (Básica)", function()
		local legend = expectedAttempts(
			stunnedChance(config, "Lendario", "carga_basica"),
			sr.capturePity.Lendario
		)
		local myth =
			expectedAttempts(stunnedChance(config, "Mitico", "carga_basica"), sr.capturePity.Mitico)
		eq(legend >= 15 and legend <= 25, true, `lendário médio {legend}`)
		eq(myth >= 30 and myth <= 45, true, `mítico médio {myth}`)
		-- Cargas melhores ajudam, mas não zeram a dificuldade.
		local boa = expectedAttempts(
			stunnedChance(config, "Lendario", "carga_boa"),
			sr.capturePity.Lendario
		)
		local mestra = expectedAttempts(
			stunnedChance(config, "Lendario", "carga_mestra"),
			sr.capturePity.Lendario
		)
		eq(boa < legend and mestra < boa, true, "Boa e Mestra reduzem")
		eq(mestra >= 8, true, `Mestra ainda pede várias tentativas ({mestra})`)
	end)

	test("r14 raro custa dezenas de cargas compráveis com moedas", function()
		local unit = ChargeShop.cheapestUnit(config, "carga_basica")
			or config.chargesById.carga_basica.softCost
		-- Pior caso (pity inteira) do Mítico com Básicas: abaixo de 1 h de caça no nv 1-10
		-- (~4.000 moedas/h, docs/economia.md).
		eq(unit * sr.capturePity.Mitico < 4000, true, "mítico no pior caso cabe em < 1 h")
		eq(config.chargesById.carga_basica.softCost > 0, true, "Básica por moedas")
		eq(config.chargesById.carga_boa.softCost > 0, true, "Boa por moedas")
	end)

	test("r14 raros aparecem mais: sorteio sem divisão e anti-azar", function()
		eq(rules.crowdExponent, 0, "sem divisão pela lotação")
		local one = WildRare.chances(config, { players = 1 })
		local thirty = WildRare.chances(config, { players = 30 })
		eq(one.Lendario, thirty.Lendario, "30 no bioma = mesma chance por renascimento")
		-- Por hora: ~77 derrotas (rodada 14) contra ~160 nascimentos vistos na
		-- rodada 12 a 1/600 e 1/3500. Tem que ser mais.
		eq(77 * rules.chance.Lendario > 160 / 600, true, "mais Lendários por hora")
		eq(77 * rules.chance.Mitico > 160 / 3500, true, "mais Míticos por hora")
		-- Garantia: no máximo ~1 h de caça (77 derrotas/h) para Lendário e ~4 h para Mítico.
		eq(rules.antiAzar.Lendario <= 77, true, "anti-azar lendário <= 1 h")
		eq(rules.antiAzar.Mitico <= 4 * 77, true, "anti-azar mítico <= 4 h")
		eq(rules.antiAzar.Mitico > rules.antiAzar.Lendario, true, "mítico mais raro")
		-- Canto escondido não vira farm (o renascimento é em 3 s).
		eq(rules.hiddenMult <= 1, true, "canto escondido sem bônus (acampar não vira farm)")
		local maxed = WildRare.chances(config, { luck = 1000, hidden = true, eventMult = 100 })
		eq(maxed.Lendario <= 0.05 and maxed.Mitico <= 0.01, true, "tetos por sorteio")
	end)

	test("r14 anti-azar: conta, garante, Mítico tem prioridade, reset por raridade", function()
		local data: any = {}
		local L, M = rules.antiAzar.Lendario, rules.antiAzar.Mitico
		for _ = 1, L - 1 do
			eq(RareHunt.onDefeat(data, config), nil, "antes do limite")
		end
		eq(RareHunt.left(data, config, "Lendario"), 1, "falta 1")
		eq(RareHunt.onDefeat(data, config), "Lendario", "garantido no limite")
		-- Teto lotado: o contador fica no limite e tenta de novo.
		eq(RareHunt.onDefeat(data, config), "Lendario", "continua devido sem reset")
		eq(data.rareHunt.Lendario, L, "não passa do limite")
		RareHunt.reset(data, "Lendario")
		eq(data.rareHunt.Lendario, 0, "reset lendário")
		eq(data.rareHunt.Mitico, L + 1, "mítico não zera com lendário")
		data.rareHunt.Mitico = M - 1
		data.rareHunt.Lendario = L - 1
		eq(RareHunt.onDefeat(data, config), "Mitico", "mítico primeiro")
		RareHunt.reset(data, "Mitico")
		eq(RareHunt.onDefeat(data, config), "Lendario", "depois o lendário")
	end)

	test("r14 AFK não conta para o anti-azar", function()
		local data: any = { afkFarm = { active = true } }
		for _ = 1, 500 do
			eq(RareHunt.onDefeat(data, config), nil, "afk")
		end
		eq(RareHunt.state(data).Lendario, 0, "contador parado")
		data.afkFarm.active = false
		RareHunt.onDefeat(data, config)
		eq(data.rareHunt.Lendario, 1, "voltou a contar")
	end)

	test("r14 save antigo sem rareHunt e valores ruins", function()
		local data: any = { rareHunt = { Lendario = -3, Mitico = 0 / 0 } }
		local state = RareHunt.state(data)
		eq(state.Lendario, 0, "negativo vira 0")
		eq(state.Mitico, 0, "NaN vira 0")
		local empty: any = {}
		eq(RareHunt.left(empty, config, "Mitico"), rules.antiAzar.Mitico, "perfil novo")
	end)

	-- Pedido do Raphael: "meu personagem precisa ter derrotado 30 lendários para
	-- pegar um como garantia, não importa se foram derrotados 9000 lendários por
	-- outros nesse tempo".
	test("r14 pity 100% individual com 2 jogadores (captura e anti-azar)", function()
		local ana: any = { capturePity = {}, rareHunt = {} }
		local bia: any = { capturePity = {}, rareHunt = {} }
		local key = Capture.pityKey("Lendario", true)
		local pityAt = Capture.pityAt(config, "Lendario", true) :: number
		local function never(): number
			return 0.999
		end
		local function try(data: any): boolean
			local count = data.capturePity[key] or 0
			local success, nextPity = Capture.attempt(0.04, never, count, pityAt)
			data.capturePity[key] = Capture.pityAfter(count, success, nextPity, true)
			return success
		end
		-- Bia "derrota" 9000 Lendários e tenta capturar todos (todos falham ou capturam):
		-- nada disso pode mexer no contador da Ana.
		for _ = 1, 9000 do
			try(bia)
			RareHunt.onDefeat(bia, config)
		end
		eq(ana.capturePity[key], nil, "pity da Ana intocado")
		eq(RareHunt.state(ana).Lendario, 0, "anti-azar da Ana intocado")
		-- Ana acumula em encontros diferentes (o raro some no meio, ela sai e volta).
		for attempt = 1, pityAt - 1 do
			eq(try(ana), false, `tentativa {attempt} da Ana falha`)
		end
		eq(ana.capturePity[key], pityAt - 1, "acumulou")
		-- A Bia tenta mais (e a Ana não muda).
		try(bia)
		eq(ana.capturePity[key], pityAt - 1, "Bia não altera a Ana")
		eq(try(ana), true, "Ana capturou na tentativa garantida")
		eq(ana.capturePity[key], 0, "zera só a da Ana")
		-- Tentativa fora do atordoado não conta.
		local count = 5
		local _, nextPity = Capture.attempt(0.04, never, count, pityAt)
		eq(Capture.pityAfter(count, false, nextPity, false), 5, "HP cheio não conta")
	end)

	test("r14 reserva: só o dono luta até acabar o tempo", function()
		local wild = { reservedFor = 111, reservedUntil = 100 }
		eq(RareHunt.reservedFor(wild, 111, 50), nil, "dono pode")
		close(RareHunt.reservedFor(wild, 222, 50) :: number, 50, 1e-9, "outro espera")
		eq(RareHunt.reservedFor(wild, 222, 100), nil, "acabou a reserva")
		eq(RareHunt.reservedFor({}, 222, 0), nil, "sem dono = livre")
		local seconds = RareHunt.reserveSeconds(config)
		eq(seconds >= 60 and seconds <= 90, true, "reserva 60-90 s")
		eq(RareHunt.clock(45), "0:45", "relógio")
		eq(RareHunt.clock(75), "1:15", "relógio 1:15")
	end)

	test("r14 raro não foge: arremessos sem fim e atordoado mais longo", function()
		local input = {
			hasSession = true,
			kind = "wild",
			sameTarget = true,
			stunned = true,
			stunnedLeft = 3,
			distance = 10,
			range = 30,
			chargeKnown = true,
			chargeOwned = 1,
			throwsLeft = 9999,
			space = true,
		}
		eq(GunRules.aspireStartDeny(config, input), nil, "raro aceita mais uma tentativa")
		eq(RareHunt.stunSeconds(config) > config.Hunting.stunSeconds, true, "atordoado mais longo")
		eq(RareHunt.expired(config, 0, rules.lifetimeSeconds - 1), false, "vivo")
		eq(RareHunt.expired(config, 0, rules.lifetimeSeconds), true, "expirou (livre)")
	end)

	test("r14 tetos por bioma e avisos sem spam", function()
		eq(RareHunt.fits(config, rules.maxAlivePerBiome - 1, "sorteio"), true, "cabe")
		eq(RareHunt.fits(config, rules.maxAlivePerBiome, "sorteio"), false, "sorteio lotado")
		eq(RareHunt.fits(config, rules.maxAlivePerBiome, "garantia"), true, "garantido passa")
		eq(RareHunt.fits(config, rules.hardMaxPerBiome, "garantia"), false, "teto duro")
		eq(RareHunt.noticeScope(config, "Mitico"), "server", "Mítico para todos")
		eq(RareHunt.noticeScope(config, "Lendario"), "near", "Lendário só perto")
		eq(
			RareHunt.noticeRadius(config) > 0 and RareHunt.noticeRadius(config) <= 80,
			true,
			"raio curto"
		)
	end)

	test("r14 todo bioma tem Lendário e Mítico para o anti-azar", function()
		for _, biome in config.Hunting.biomes do
			eq(#WildRare.pool(config, biome, "Lendario") > 0, true, `{biome.id} lendário`)
			eq(#WildRare.pool(config, biome, "Mitico") > 0, true, `{biome.id} mítico`)
		end
	end)

	-- Playtest da rodada 14: o Lendário da Clareira vencia um time inicial em
	-- segundos e até Épicos 2-3★ perdiam para a maioria dos raros (Míticos ~0%).
	test("r14 luta contra o raro selvagem é vencível (dificuldade fica na captura)", function()
		local function slime(id: string, stars: number): any
			return Battle.fighterFromSlime({
				uid = id,
				slimeId = id,
				stars = stars,
				mutations = {},
				ivs = { hp = 50, atk = 50, def = 50, spAtk = 50, spDef = 50, spd = 50 },
			}, config, id)
		end
		local worst = 1
		for _, biome in config.Hunting.biomes do
			local encounter = config.encountersById[biome.encounterId]
			local difficulty = Spawning.difficulty(encounter, true, config)
			for _, rarityId in WildRare.RARITIES do
				for _, slimeId in WildRare.pool(config, biome, rarityId) do
					local hpScale, damageScale =
						Battle.rareWildScale(config, encounter, slimeId, difficulty)
					eq(hpScale <= 1 and damageScale <= 1, true, `{slimeId} nunca mais forte`)
					local wins = 0
					for seed = 1, 20 do
						local enemy = Battle.wildFighter(slimeId, difficulty, config)
						enemy.hpScale, enemy.damageScale = hpScale, damageScale
						local team = {
							slime("slime_fogo_04", 2),
							slime("slime_agua_04", 2),
							slime("slime_fada_03", 3),
						}
						if
							Battle.resolve(team, { enemy }, seed * 7919, config).winner == "player"
						then
							wins += 1
						end
					end
					worst = math.min(worst, wins / 20)
				end
			end
		end
		eq(worst >= 0.5, true, `time de Épicos 2-3★ vence >= 50% de todo raro (pior {worst})`)
	end)
end
