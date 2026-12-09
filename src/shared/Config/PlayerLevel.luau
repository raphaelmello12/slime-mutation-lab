--!strict

-- Rodada 7: NÍVEL DO JOGADOR (não existe nível de slime no v1: as estrelas fazem
-- esse papel). Regras puras em shared/PlayerLevel.luau; ritmo em tools/simulate_xp.
--
-- Curva (tabela do Raphael): XP para subir do nível L para L+1 =
--   arredondar_10(44 × L^1,5), e a partir do nível 40 × (1 + 0,04 × (L − 39)).
-- Âncoras (XP total acumulado): nv5 740 · nv10 4.880 · nv15 14.070 · nv20 29.530 ·
-- nv30 83.150 · nv40 172.530 · nv50 333.580 · nv60 622.280 · nv80 1.771.750 ·
-- nv100 4.042.080. Alvo: 3 h/dia chega no nv20 no 7º dia.
--
-- Se o ritmo real de batalhas no jogo for diferente de 40/h, ajuste o XP das
-- FONTES (`sources`), não a curva.

local PlayerLevel = {
	maxLevel = 100,
	curve = {
		coefficient = 44,
		exponent = 1.5,
		roundTo = 10,
		-- A partir deste nível, × (1 + endgameSlope × (L − (endgameFrom − 1))).
		endgameFrom = 40,
		endgameSlope = 0.04,
	},

	sources = {
		-- Derrotar um selvagem (base por raridade).
		wildByRarity = {
			Comum = 10,
			Incomum = 15,
			Raro = 25,
			Epico = 40,
			Lendario = 70,
			Mitico = 120,
		},
		superRareMultiplier = 3,
		-- Multiplicador de zona: 1 + zoneStep × (zona − 1). Zona = ordem do bioma.
		zoneStep = 0.35,
		-- Rodada 9 (pendência das rodadas 7/8: fim de jogo mais rápido que as âncoras):
		-- tabela por zona no lugar do zoneStep. Zonas 1–4 iguais à fórmula
		-- (1 + 0,35·(z−1)); 5 e 6 sobem menos (2,4 → 2,2 e 2,75 → 2,3).
		zoneMultipliers = { 1, 1.35, 1.7, 2.05, 2.2, 2.3 },
		-- Captura bem-sucedida: +50% do XP da derrota (além da derrota).
		captureBonus = 0.5,
		-- Chefe: bossPerZone × nº da zona.
		bossPerZone = 150,
		-- Missões.
		dailyMission = 150,
		weeklyMission = 600,
		-- Treinador NPC por zona: 1ª vitória (1x por conta) e revanche (1x por dia
		-- por treinador, 00:00 UTC). ~30% / ~10% do XP de um nível na entrada da zona.
		trainerFirst = { 150, 300, 770, 1650, 3470, 11290 },
		-- Rodada 9: revanche das zonas 5/6 baixou (1.160 → 600, 3.760 → 900); era a
		-- fonte que fazia o fim de jogo correr na frente das âncoras.
		trainerRematch = { 50, 100, 260, 550, 600, 900 },
	},

	-- Anti-farm: lutas entre jogadores (e qualquer duelo amistoso) NÃO dão XP nem
	-- moedas no v1. Se um dia ligar: XP só pela 1ª vitória contra o mesmo
	-- adversário por dia, com teto diário baixo e nada para contas novas.
	pvpXp = 0,
	pvpDailyCap = 0,
	pvpMinAccountAgeDays = 30,
	-- Sem XP vendido por Robux. Só o gamepass VIP: +10%.
	vipXpBonus = 0.1,

	-- Nível mínimo para ENTRAR em cada zona (zona = ordem do bioma, 1..6).
	-- Premissas: zona 1 até nv7, zona 2 nv8–14, zona 3 nv15–24, zona 4 nv25–39,
	-- zona 5 nv40–59, zona 6 nv60+.
	zoneLevels = { 1, 8, 15, 25, 40, 60 },

	-- Nível mínimo para colocar o slime no TIME DE BATALHA (raridade × estrelas 0..5).
	-- Abaixo dele dá para capturar, guardar, trocar, fundir e levar de acompanhante.
	teamLevels = {
		Comum = { 1, 4, 7, 9, 12, 15 },
		Incomum = { 4, 7, 10, 13, 16, 20 },
		Raro = { 10, 13, 16, 20, 24, 28 },
		Epico = { 20, 24, 28, 33, 38, 44 },
		Lendario = { 35, 40, 46, 52, 58, 65 },
		Mitico = { 50, 56, 62, 68, 74, 80 },
	},

	-- Nível para comprar cada slot novo da prateleira (índice = slot baseSlots + i).
	shelfSlotLevels = { 3, 8, 14, 20, 28, 38, 50 },
	-- Nível para comprar cada carga na loja (ausente = nv 1).
	chargeLevels = {
		carga_basica = 1,
		carga_boa = 6,
		carga_super = 12,
		carga_mestra = 25,
	},
}

return PlayerLevel
