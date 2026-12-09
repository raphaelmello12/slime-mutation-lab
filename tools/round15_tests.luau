-- Rodada 15: correções pendentes da rodada 14 (A2, A3, B1) e a bateria de
-- testes de bugs (casos limite, exploits, concorrência e fluxos completos).

local Capture = require("../src/shared/Capture")
local StarterOdds = require("./starter_odds")

return function(test, eq, close, config)
	-- A2: o inicial de Água vencia 32% das lutas sozinho na Clareira e o de
	-- Elétrico 18%. Com a ajuda leve até a 3ª captura, todo inicial vence >= 60%.
	test("r15 A2 todo inicial vence >= 60% sozinho na Clareira até a 3ª captura", function()
		local rules = config.Tutorial.firstCapture
		eq(rules.assistUntilCaptures >= 3, true, "ajuda até a 3ª captura")
		for _, choice in config.Tutorial.choices do
			for captures = 0, rules.assistUntilCaptures - 1 do
				local rate = StarterOdds.winRate(config, choice.slimeId, captures, 60)
				eq(rate >= 0.6, true, `{choice.elementId} com {captures} captura(s): {rate}`)
			end
		end
	end)

	test("r15 A2 ajuda: forte na 1ª, leve na 2ª e 3ª, some depois; valores ruins", function()
		local rules = config.Tutorial.firstCapture
		local first = Capture.beginnerAssist(config, "Comum", 0)
		local later = Capture.beginnerAssist(config, "Comum", 1)
		eq(first ~= nil and later ~= nil, true, "ajuda na 1ª e na 2ª")
		eq(later.hpScale > first.hpScale, true, "a 2ª é mais leve")
		eq(
			Capture.beginnerAssist(config, "Comum", rules.assistUntilCaptures - 1) ~= nil,
			true,
			"3ª"
		)
		eq(Capture.beginnerAssist(config, "Comum", rules.assistUntilCaptures), nil, "some")
		eq(Capture.beginnerAssist(config, "Raro", 1), nil, "Raro sem ajuda")
		eq(Capture.beginnerAssist(config, "Lendario", 0), nil, "raro selvagem sem ajuda")
		-- Contador estragado no perfil (NaN) não pode dar ajuda eterna nem quebrar.
		eq(Capture.beginnerAssist(config, "Comum", 0 / 0) ~= nil, true, "NaN = perfil novo")
		eq(Capture.beginnerAssist(config, "Comum", math.huge), nil, "infinito sem ajuda")
		-- A 1ª captura garantida continua só na 1ª.
		eq(Capture.firstGuaranteed(config, "Comum", true, 1), false, "garantia só na 1ª")
	end)

	-- B1: o jogador evoluído (Boa + pistola nv 5+, sorte) capturava com ~13
	-- tentativas no Lendário e ~25 no Mítico. A meta vale para todo perfil.
	test(
		"r15 B1 tentativas médias na meta para todo perfil (Básica nv1 até Mestra+sorte)",
		function()
			local sr = config.Hunting.superRare
			eq(sr.capturePity.Lendario >= 35 and sr.capturePity.Mitico >= 60, true, "pity >= 35/60")
			local function mean(
				rarityId: string,
				chargeId: string,
				luck: number,
				gun: number
			): number
				local p = Capture.chargeChance(config, {
					rarityId = rarityId,
					superRare = true,
					hpFraction = 0,
					stunned = true,
				}, chargeId, luck, gun)
				local pityAt = sr.capturePity[rarityId]
				local total = 0
				for k = 0, pityAt - 1 do
					total += (1 - p) ^ k
				end
				return total
			end
			local profiles = {
				{ "carga_basica", 1, 1 },
				{ "carga_basica", 1, 10 },
				{ "carga_boa", 1, 5 },
				{ "carga_boa", 1, 10 },
				{ "carga_boa", 1.5, 10 },
				{ "carga_super", 2, 10 },
				{ "carga_mestra", 8, 10 },
			}
			for _, profile in profiles do
				local label = `{profile[1]} sorte {profile[2]} pistola {profile[3]}`
				local legend = mean("Lendario", profile[1], profile[2], profile[3])
				local myth = mean("Mitico", profile[1], profile[2], profile[3])
				eq(legend >= 15 and legend <= 25, true, `Lendário {label}: {legend}`)
				eq(myth >= 30 and myth <= 45, true, `Mítico {label}: {myth}`)
			end
			-- Carga melhor ainda ajuda (nunca piora) e o bônus nunca passa do teto.
			eq(
				mean("Lendario", "carga_boa", 1, 1) < mean("Lendario", "carga_basica", 1, 1),
				true,
				"Boa ajuda"
			)
			close(Capture.superBonus(config.Hunting, 100), sr.maxBonus, 1e-9, "teto")
			eq(Capture.superBonus(config.Hunting, 0.5), 0.5, "bônus < 1 passa")
			eq(
				Capture.superBonus(config.Hunting, 0 / 0)
					~= Capture.superBonus(config.Hunting, 0 / 0),
				true,
				"NaN não vira bônus"
			)
			-- Selvagem normal continua com a fórmula de sempre (sorte cheia).
			local normal = Capture.chargeChance(config, {
				rarityId = "Comum",
				superRare = false,
				hpFraction = 0,
				stunned = true,
			}, "carga_basica", 2, 1)
			local base = Capture.chargeChance(config, {
				rarityId = "Comum",
				superRare = false,
				hpFraction = 0,
				stunned = true,
			}, "carga_basica", 1, 1)
			close(
				normal,
				math.min(base * 2, config.Combat.capture.chanceCap),
				1e-9,
				"normal sem amortecer"
			)
		end
	)

	-- A3: raros por jogador enchiam a prateleira e as moedas/h do regular subiam
	-- +105% (nv 20-50) e +41% (nv 50-100). Frascos 55/140 → 35/85.
	test("r15 A3 frascos do raro mais baixos, mas o raro segue valioso", function()
		local per = config.Flasks.perMinute
		eq(per.Lendario <= 40 and per.Mitico <= 100, true, "Lendário/Mítico mais baixos")
		eq(per.Lendario > per.Epico, true, "Lendário rende mais que Épico")
		eq(per.Mitico > per.Lendario * 2, true, "Mítico rende bem mais que Lendário")
		-- Mítico 5★ na prateleira: ainda a melhor renda por slot.
		local mythic5 = per.Mitico * (1 + config.Flasks.starBonus * 5)
		eq(mythic5 > 150, true, `Mítico 5★ {mythic5}/min`)
	end)
end
