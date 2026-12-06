--!strict

-- Rankings (OrderedDataStore). Regras puras em shared/Rankings; leitura e
-- escrita em Services/LeaderboardService.
--
-- Rodada 6: rankings globais da vida inteira (colecao, estrelas, auras).
-- Rodada 16: mais 4 globais (nivel, capturas, raros, poder), 3 SEMANAIS que
-- zeram toda segunda 00:00 UTC e o prêmio cosmético do top 3 semanal.
--
-- `maxValue` é a sanidade: o servidor nunca grava valor acima disso (perfil
-- estragado ou conta mexida). Valores só saem do perfil no servidor.
-- NÃO existe ranking de moedas nem de gasto em Robux (decisão de design).

local Leaderboards = {
	-- Globais (vida inteira). `group` decide a aba/rotação do placar físico.
	boards = {
		{
			id = "colecao",
			displayName = "Maior Coleção",
			unit = "espécies",
			store = "SlimeLab_LB_Colecao_v1",
			maxValue = 10000,
		},
		{
			id = "estrelas",
			displayName = "Total de Estrelas",
			unit = "★",
			store = "SlimeLab_LB_Estrelas_v1",
			maxValue = 1000000,
		},
		{
			id = "auras",
			displayName = "Capturas com Aura",
			unit = "auras",
			store = "SlimeLab_LB_Auras_v1",
			maxValue = 10000000,
		},
		-- Rodada 16.
		{
			id = "nivel",
			displayName = "Maior Nível",
			unit = "nv",
			store = "SlimeLab_LB_Nivel_v1",
			maxValue = 1000,
		},
		{
			id = "capturas",
			displayName = "Total de Capturas",
			unit = "capturas",
			store = "SlimeLab_LB_Capturas_v1",
			maxValue = 10000000,
		},
		{
			id = "raros",
			displayName = "Lendários e Míticos",
			unit = "raros",
			store = "SlimeLab_LB_Raros_v1",
			maxValue = 1000000,
		},
		{
			-- Poder de luta do melhor slime (shared/Rankings.bestSlime). O placar
			-- mostra jogador + espécie + apelido (o apelido já é a versão filtrada
			-- pelo TextService; nada digitado chega aqui sem filtro).
			id = "poder",
			displayName = "Slime Mais Poderoso",
			unit = "poder",
			store = "SlimeLab_LB_Poder_v1",
			-- DataStore comum com { s = slimeId, k = apelido filtrado } por jogador.
			infoStore = "SlimeLab_LB_PoderInfo_v1",
			maxValue = 100000000,
		},
	},

	-- Rodada 16: semanais. Store por semana: `<storePrefix>_W<ano><semana ISO>`
	-- (ex.: SlimeLab_LB_CapturasSemana_W202649). Semana nova = store nova, sem
	-- apagar nada. `counter` = campo de `data.weekly` (shared/Rankings).
	weekly = {
		{
			id = "capturas_semana",
			displayName = "Capturas da Semana",
			unit = "capturas",
			counter = "captures",
			storePrefix = "SlimeLab_LB_CapturasSemana",
			maxValue = 200000,
		},
		{
			id = "xp_semana",
			displayName = "XP da Semana",
			unit = "XP",
			counter = "xp",
			storePrefix = "SlimeLab_LB_XPSemana",
			maxValue = 100000000,
		},
		{
			id = "raros_semana",
			displayName = "Raros da Semana",
			unit = "raros",
			counter = "rares",
			storePrefix = "SlimeLab_LB_RarosSemana",
			maxValue = 50000,
		},
	},

	-- Raridades que contam como "raro" (global `raros` e semanal `raros_semana`).
	rareRarities = { "Lendario", "Mitico" },

	-- Prêmio cosmético semanal: top `places` de cada semanal ganha título acima
	-- do nome e borda/aura no placar durante a semana seguinte. SÓ cosmético,
	-- nunca vendido (regra de ouro: cosmético de ranking não tem preço).
	weeklyPrize = {
		places = 3,
		-- Valor mínimo para ganhar (0 capturas nunca é pódio).
		minValue = 1,
		-- Espera depois da virada antes de ler o resultado fechado: dá tempo de
		-- todos os servidores gravarem os últimos valores da semana passada.
		graceSeconds = 900,
		-- Quantas posições ler da semana passada (empates no 3º lugar além disso
		-- ficam de fora; ver docs).
		readCount = 25,
		-- Títulos (pt; o en fica no Locale "ranking.prize.<id>").
		titles = {
			capturas_semana = "🎯 Caçador da Semana",
			xp_semana = "📈 Estrela da Semana",
			raros_semana = "💎 Lenda da Semana",
		},
		-- Cor da borda/aura por posição (ouro, prata, bronze).
		colors = {
			{ 255, 210, 80 },
			{ 205, 215, 230 },
			{ 214, 140, 70 },
		},
	},

	topCount = 25,
	-- Escreve o valor do jogador no máximo a cada `writeSeconds` (e ao sair),
	-- e só nos rankings cujo valor mudou desde a última escrita.
	writeSeconds = 180,
	-- Cada ranking é relido a cada `refreshSeconds` (um por vez, em rodízio).
	refreshSeconds = 120,
	-- Studio com Mock (sem DataStore): store na memória e ciclos curtos.
	mockWriteSeconds = 10,
	mockRefreshSeconds = 15,
	-- Placar físico: troca de ranking a cada N segundos.
	rotateSeconds = 8,
}

return Leaderboards
