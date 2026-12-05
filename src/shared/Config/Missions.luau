--!strict

-- Rodada 6: missões diárias (3), semanais (3) e bônus de login em sequência (7 dias).
-- Reset por UTC: o dia vira à 00:00 UTC e a semana na segunda-feira 00:00 UTC.
--
-- `track` é o tipo de evento do Progress (server/Services/Progress) que conta:
--   capture, capture_rare (Raro ou melhor), capture_aura, hatch, battle_win,
--   boss_win, trainer_win, fusion, mutation, train, coins_earned, trade.
-- Recompensa: { coins = n, charges = { id = n }, eggTokens = { id = n }, cosmeticId = id }.
-- Cosmético já possuído vira `cosmeticFallbackCoins` moedas.

local Missions = {
	dailyCount = 3,
	weeklyCount = 3,
	-- Reroll: troca 1 missão não concluída por outra do mesmo grupo.
	-- O primeiro do período é grátis; depois custa moedas.
	reroll = {
		freePerPeriod = { daily = 1, weekly = 1 },
		cost = { daily = 250, weekly = 1000 },
	},
	cosmeticFallbackCoins = 2500,
	daily = {
		{
			id = "d_capture_3",
			text = "Capture 3 slimes",
			track = "capture",
			goal = 3,
			reward = { coins = 200 },
		},
		{
			id = "d_battle_10",
			text = "Vença 10 lutas contra selvagens",
			track = "battle_win",
			goal = 10,
			reward = { coins = 200, charges = { carga_boa = 1 } },
		},
		{
			id = "d_hatch_3",
			text = "Choque 3 ovos",
			track = "hatch",
			goal = 3,
			reward = { coins = 250 },
		},
		{
			id = "d_coins_2000",
			text = "Ganhe 2.000 moedas",
			track = "coins_earned",
			goal = 2000,
			reward = { charges = { carga_boa = 2 } },
		},
		{
			id = "d_train_2",
			text = "Treine slimes 2 vezes",
			track = "train",
			goal = 2,
			reward = { coins = 300 },
		},
		{
			id = "d_capture_rare",
			text = "Capture 1 slime Raro ou melhor",
			track = "capture_rare",
			goal = 1,
			reward = { coins = 300, charges = { carga_boa = 1 } },
		},
		{
			id = "d_boss_1",
			text = "Derrote 1 chefe",
			track = "boss_win",
			goal = 1,
			reward = { coins = 400 },
		},
	},
	weekly = {
		{
			id = "w_capture_30",
			text = "Capture 30 slimes",
			track = "capture",
			goal = 30,
			reward = { coins = 1500, charges = { carga_super = 1 } },
		},
		{
			id = "w_fusion_5",
			text = "Faça 5 fusões de estrelas",
			track = "fusion",
			goal = 5,
			reward = { coins = 2500 },
		},
		{
			id = "w_mutation_3",
			text = "Colete 3 ovos da Incubadora de Mutação",
			track = "mutation",
			goal = 3,
			reward = { coins = 2500, charges = { carga_boa = 3 } },
		},
		{
			id = "w_battle_100",
			text = "Vença 100 lutas",
			track = "battle_win",
			goal = 100,
			reward = { coins = 2000, charges = { carga_boa = 3 } },
		},
		{
			id = "w_trainer_1",
			text = "Vença um Treinador de Elemento",
			track = "trainer_win",
			goal = 1,
			reward = { coins = 2000 },
		},
		{
			id = "w_hatch_25",
			text = "Choque 25 ovos",
			track = "hatch",
			goal = 25,
			reward = { coins = 1500, eggTokens = { ovo_caverna = 1 } },
		},
		{
			id = "w_aura_1",
			text = "Capture 1 slime com aura",
			track = "capture_aura",
			goal = 1,
			reward = { charges = { carga_super = 1 } },
		},
	},
	-- Bônus de login: dia 1..7 da sequência. Perdeu um dia, volta ao 1.
	-- Depois do 7º, recomeça no 1 (a capa vira moedas a partir da 2ª vez).
	login = {
		{ coins = 300 },
		{ charges = { carga_boa = 2 } },
		{ eggTokens = { ovo_clareira = 1 } },
		{ coins = 800 },
		{ charges = { carga_super = 1 } },
		{ coins = 1200, eggTokens = { ovo_caverna = 1 } },
		{ cosmeticId = "capa_constancia", charges = { carga_mestra = 1 } },
	},
}

return Missions
