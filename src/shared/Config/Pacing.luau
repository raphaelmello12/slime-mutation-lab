--!strict

-- Premissas da simulação de ritmo (tools/simulate_stars.luau). Não muda o jogo:
-- só descreve o "jogador normal" usado para estimar horas até 1–5★.
-- Os números de jogo de verdade ficam em Rarities, Charges, Fusion, Eggs etc.

local Pacing = {
	playHoursPerDay = 1,
	-- Segundos médios andando até o próximo selvagem e apertando E.
	secondsToEngage = 15,
	-- Segundos para trocar de selvagem quando nenhum alvo está visível
	-- (andar pelo bioma até nascer/achar outro).
	secondsPerSearch = 20,
	-- Tempo extra por luta (abrir painel, mirar a pistola, animações).
	secondsOverheadPerFight = 8,
	-- Segundos por ovo chocado (clique + animação).
	secondsPerHatch = 3,
	-- Nível da Pistola de Vácuo do jogador normal (upgrades com moedas).
	gunLevel = 3,
	-- Time de referência do jogador normal (para a duração das lutas).
	referenceTeam = {
		{ slimeId = "slime_fogo_02", level = 5, stars = 1 },
		{ slimeId = "slime_agua_02", level = 5, stars = 1 },
		{ slimeId = "slime_planta_03", level = 5, stars = 2 },
	},
	-- Time de quem já caça super raros (Lendário/Mítico): mais nível e estrelas.
	lateTeam = {
		{ slimeId = "slime_fogo_04", level = 10, stars = 2 },
		{ slimeId = "slime_agua_04", level = 10, stars = 2 },
		{ slimeId = "slime_fada_03", level = 10, stars = 3 },
	},
	-- Inventário de referência (renda passiva do jogador normal na 1ª semana).
	referenceInventory = {
		{ rarityId = "Comum", count = 10, level = 3 },
		{ rarityId = "Incomum", count = 5, level = 3 },
		{ rarityId = "Raro", count = 2, level = 3 },
		{ rarityId = "Epico", count = 1, level = 1 },
	},
	-- Rodada 5: só a prateleira rende. Raridades expostas pelo jogador normal na
	-- 1ª semana (3 slots base + 1 comprado).
	referenceShelf = { "Epico", "Raro", "Raro", "Incomum" },
	-- Incubadora: o jogador normal deixa 1 ovo rodando quando sai do jogo (1/dia)
	-- e, jogando, reinicia sempre que fica pronto.
	breedingOnline = true,
	breedingOfflinePerDay = 1,
	-- Uma espécie-alvo por raridade (onde ela nasce e qual ovo a tem).
	targets = {
		{ rarityId = "Comum", slimeId = "slime_fogo_01", biomeId = "vulcao" },
		{ rarityId = "Incomum", slimeId = "slime_fogo_02", biomeId = "vulcao" },
		{ rarityId = "Raro", slimeId = "slime_terra_03", biomeId = "caverna" },
		{ rarityId = "Epico", slimeId = "slime_fogo_04", biomeId = "vulcao" },
		{ rarityId = "Lendario", slimeId = "slime_dragao_04", biomeId = "vulcao", team = "late" },
		-- Mítico: o exclusivo do Guardião da Caverna (drop com pity).
		{ rarityId = "Mitico", slimeId = "slime_fada_04", biomeId = "caverna", team = "late" },
	},
	-- Jogador pagante: usa a carga premium em todo arremesso.
	payerChargeId = "carga_super",
	normalChargeId = "carga_basica",
	-- Rodadas de Monte Carlo por cenário.
	runs = 100,
	-- Para de simular depois disto (horas de jogo).
	maxHours = 1500,
}

return Pacing
