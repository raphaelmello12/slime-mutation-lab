--!strict

-- Rodada 6: rankings globais (OrderedDataStore). Um store por ranking.
--   colecao   espécies registradas na Slimedex
--   estrelas  soma das estrelas de todos os slimes da bolsa
--   auras     capturas com aura (total da vida)
-- Placar físico na praça central e aba no painel Rankings.

local Leaderboards = {
	boards = {
		{
			id = "colecao",
			displayName = "Maior Coleção",
			unit = "espécies",
			store = "SlimeLab_LB_Colecao_v1",
		},
		{
			id = "estrelas",
			displayName = "Total de Estrelas",
			unit = "★",
			store = "SlimeLab_LB_Estrelas_v1",
		},
		{
			id = "auras",
			displayName = "Capturas com Aura",
			unit = "auras",
			store = "SlimeLab_LB_Auras_v1",
		},
	},
	topCount = 25,
	-- Escreve o valor do jogador no máximo a cada `writeSeconds` (e ao sair).
	writeSeconds = 180,
	-- Lê o top N a cada `refreshSeconds`.
	refreshSeconds = 120,
}

return Leaderboards
