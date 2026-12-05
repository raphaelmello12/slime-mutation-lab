--!strict

-- Premissas da simulação de ritmo (tools/simulate_stars.luau). Não muda o jogo:
-- só descreve o "jogador normal" usado para estimar horas até 1–5★.
-- Os números de jogo de verdade ficam em Rarities, Charges, Fusion, Eggs etc.

local Pacing = {
	playHoursPerDay = 1,
	-- Segundos médios andando até o próximo selvagem e apertando E.
	secondsToEngage = 12,
	-- Segundos para trocar de selvagem quando nenhum alvo está visível
	-- (andar pelo bioma até nascer/achar outro).
	secondsPerSearch = 20,
	-- Tempo extra por luta (abrir painel, mirar a pistola, animações).
	secondsOverheadPerFight = 6,
	-- Time de referência do jogador normal (para a duração das lutas).
	referenceTeam = {
		{ slimeId = "slime_fogo_02", level = 4, stars = 1 },
		{ slimeId = "slime_agua_02", level = 4, stars = 1 },
		{ slimeId = "slime_planta_03", level = 3, stars = 2 },
	},
	-- Inventário de referência (renda passiva do jogador normal na 1ª semana).
	referenceInventory = {
		{ rarityId = "Comum", count = 10, level = 3 },
		{ rarityId = "Incomum", count = 5, level = 3 },
		{ rarityId = "Raro", count = 2, level = 3 },
		{ rarityId = "Epico", count = 1, level = 1 },
	},
	-- Uma espécie-alvo por raridade (onde ela nasce e qual ovo a tem).
	targets = {
		{ rarityId = "Comum", slimeId = "slime_fogo_01", biomeId = "vulcao" },
		{ rarityId = "Incomum", slimeId = "slime_fogo_02", biomeId = "vulcao" },
		{ rarityId = "Raro", slimeId = "slime_dragao_03", biomeId = "vulcao" },
		{ rarityId = "Epico", slimeId = "slime_fogo_04", biomeId = "vulcao" },
		{ rarityId = "Lendario", slimeId = "slime_dragao_04", biomeId = "vulcao" },
		{ rarityId = "Mitico", slimeId = "slime_sombrio_04", biomeId = "vulcao" },
	},
	-- Jogador pagante: usa a carga premium em todo arremesso.
	payerChargeId = "carga_super",
	normalChargeId = "carga_basica",
	-- Rodadas de Monte Carlo por cenário.
	runs = 200,
	-- Para de simular depois disto (horas de jogo).
	maxHours = 3000,
}

return Pacing
