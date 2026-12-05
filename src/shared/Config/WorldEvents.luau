--!strict

-- Rodada 5: eventos globais rotativos do servidor. Regras puras em
-- shared/WorldEvents.luau; EventService agenda e publica.
--
-- A cada `intervalSeconds` (sorteado na faixa) começa um evento sorteado por
-- `weight`, que dura `durationSeconds` (faixa). Sazonais (`season`) só entram no
-- sorteio dentro da janela de datas (UTC); com `forceInSeason` eles substituem os
-- normais na janela (a rodada 7 liga o Natal assim).
--
-- Modificadores (todos opcionais, 1 = sem efeito):
--   superRareSpawnMult        × chance de nascer super raro
--   elementSpawnMult {el = x} × peso dos selvagens daquele elemento no bioma
--   elementCaptureMult {el=x} × chance de captura de slimes daquele elemento
--   bonusAura {auraId, chance} chance de aura extra na captura/incubadora
--   flaskIncomeMult           × renda dos frascos (online)
--   mutantChanceMult          × chance de mutante na incubadora
--   flocosMult                × Flocos do evento sazonal (Nevasca)
-- `seasonalId`: só sorteia com aquele evento sazonal ativo (Config/Seasonal).
-- `sky`: visual no cliente (cor do ambiente, névoa, partículas, estrelas cadentes).

local WorldEvents = {
	intervalSeconds = { 30 * 60, 45 * 60 },
	-- Primeiro evento depois do servidor subir.
	firstDelaySeconds = { 5 * 60, 10 * 60 },
	-- Aviso na tela antes de começar.
	warningSeconds = 30,
	events = {
		{
			id = "chuva_meteoros",
			displayName = "Chuva de Meteoros",
			description = "Super raros nascem 3x mais!",
			weight = 3,
			durationSeconds = { 5 * 60, 8 * 60 },
			modifiers = { superRareSpawnMult = 3 },
			sky = {
				ambient = { 90, 70, 120 },
				fogColor = { 60, 40, 90 },
				clockTime = 0,
				meteors = true,
				color = { 255, 170, 80 },
			},
		},
		{
			id = "tempestade_eletrica",
			displayName = "Tempestade Elétrica",
			description = "Slimes Elétricos aparecem 3x mais e são mais fáceis de capturar.",
			weight = 3,
			durationSeconds = { 5 * 60, 10 * 60 },
			modifiers = {
				elementSpawnMult = { Eletrico = 3 },
				elementCaptureMult = { Eletrico = 1.5 },
			},
			sky = {
				ambient = { 80, 90, 130 },
				fogColor = { 70, 80, 110 },
				clockTime = 18,
				lightning = true,
				color = { 255, 230, 90 },
			},
		},
		{
			id = "lua_prisma",
			displayName = "Lua Prisma",
			description = "Capturas e ovos da incubadora podem ganhar a aura Prisma (5%).",
			weight = 2,
			durationSeconds = { 5 * 60, 8 * 60 },
			modifiers = { bonusAura = { auraId = "Prisma", chance = 0.05 } },
			sky = {
				ambient = { 150, 110, 170 },
				fogColor = { 120, 90, 150 },
				clockTime = 0,
				moon = true,
				color = { 255, 170, 214 },
			},
		},
		{
			id = "neblina_assombrada",
			displayName = "Neblina Assombrada",
			description = "Slimes Fantasma e Sombrio aparecem 3x mais.",
			weight = 2,
			durationSeconds = { 5 * 60, 8 * 60 },
			modifiers = { elementSpawnMult = { Fantasma = 3, Sombrio = 3 } },
			sky = {
				ambient = { 90, 90, 110 },
				fogColor = { 150, 150, 170 },
				fogEnd = 180,
				clockTime = 20,
				color = { 180, 160, 230 },
			},
		},
		{
			id = "mare_dourada",
			displayName = "Maré Dourada",
			description = "Os frascos da prateleira rendem 2x!",
			weight = 2,
			durationSeconds = { 5 * 60, 7 * 60 },
			modifiers = { flaskIncomeMult = 2 },
			sky = {
				ambient = { 170, 150, 90 },
				fogColor = { 230, 200, 120 },
				clockTime = 17,
				color = { 255, 210, 90 },
			},
		},
		{
			id = "eclipse_mutante",
			displayName = "Eclipse Mutante",
			description = "Chance de mutante na incubadora 2x.",
			weight = 1,
			durationSeconds = { 5 * 60, 10 * 60 },
			modifiers = { mutantChanceMult = 2 },
			sky = {
				ambient = { 70, 110, 80 },
				fogColor = { 50, 90, 60 },
				clockTime = 12,
				eclipse = true,
				color = { 120, 255, 150 },
			},
		},
		-- Rodada 7: Nevasca. Só entra no sorteio enquanto o evento sazonal "natal"
		-- (Config/Seasonal) estiver ativo — `seasonalId` liga ao período do evento,
		-- sem precisar de datas aqui. Peso alto: sai com frequência no Natal.
		{
			id = "nevasca",
			displayName = "Nevasca",
			description = "Neve no mapa todo: Flocos em dobro e slimes de Gelo 2x mais.",
			weight = 6,
			seasonalId = "natal",
			durationSeconds = { 8 * 60, 10 * 60 },
			modifiers = { elementSpawnMult = { Gelo = 2 }, flocosMult = 2 },
			sky = {
				ambient = { 170, 190, 220 },
				fogColor = { 220, 230, 255 },
				clockTime = 19,
				snow = true,
				color = { 200, 230, 255 },
			},
		},
	},
}

return WorldEvents
