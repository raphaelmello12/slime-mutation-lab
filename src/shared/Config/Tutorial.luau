--!strict

-- Tutorial do primeiro acesso (perfil novo). O jogador fica preso no laboratório
-- até chocar o primeiro ovo. Ele escolhe o elemento; o resultado é 100% o slime
-- Comum listado aqui, sem mutação, sem aura e sem sorte.
-- Perfis antigos (com slime ou com lastSeen) pulam o tutorial.

export type TutorialChoice = {
	elementId: string,
	slimeId: string,
}

local Tutorial = {
	choices = {
		{ elementId = "Fogo", slimeId = "slime_fogo_01" },
		{ elementId = "Agua", slimeId = "slime_agua_01" },
		{ elementId = "Planta", slimeId = "slime_planta_01" },
		{ elementId = "Eletrico", slimeId = "slime_eletrico_01" },
		{ elementId = "Gelo", slimeId = "slime_gelo_01" },
		{ elementId = "Pedra", slimeId = "slime_pedra_01" },
	} :: { TutorialChoice },
	-- Zona para onde a dica aponta depois da choca.
	firstZoneId = "clareira",
	-- Segundos que a seta guia fica visível.
	guideSeconds = 90,
	-- Folga (studs) fora do laboratório antes de puxar o jogador de volta.
	leashMargin = 2,
	-- Rodada 10 (parte 2): primeira captura em menos de 1 minuto. Sem isso, com
	-- 1 arremesso por luta, 8% num Comum atordoado e pity de 30, a 1ª captura
	-- levava em média ~12 lutas. Agora: jogador sem nenhuma captura acerta com
	-- certeza o 1º tiro num Comum/Incomum ATORDOADO (vence a luta e aspira).
	-- A UI da luta mostra 100%. Só vale uma vez (a contagem de capturas sobe).
	firstCapture = {
		guaranteed = true,
		-- Ordem máxima da raridade (Config/Rarities: Comum 1, Incomum 2).
		maxRarityOrder = 2,
		-- Ajuda de iniciante até a 1ª captura (playtest da rodada 10: o inicial
		-- perdia 33–86% das lutas na Clareira para Comum/Incomum de tipo forte,
		-- ex.: Água contra Planta). O selvagem luta com menos HP e causa menos
		-- dano. Com estes valores, todo inicial vence todo Comum/Incomum da
		-- Clareira (tools/round10_tests).
		assist = {
			Comum = { hpScale = 0.45, damageScale = 0.35 },
			Incomum = { hpScale = 0.3, damageScale = 0.2 },
		},
		-- Rodada 15 (A2): a ajuda continua, mais leve, até a 3ª captura. Sem ela,
		-- sozinho na Clareira o inicial de Água vencia 32% das lutas e o de
		-- Elétrico 18% (Planta e Inseto anulam os dois). Com estes valores todo
		-- inicial vence >= 60% sozinho (Água ~71%, o pior; tools/simulate_starters).
		-- `assistUntilCaptures` = a ajuda vale enquanto capturas < este número.
		assistUntilCaptures = 3,
		assistLater = {
			Comum = { hpScale = 0.55, damageScale = 0.4 },
			Incomum = { hpScale = 0.45, damageScale = 0.3 },
		},
	},
}

return Tutorial
