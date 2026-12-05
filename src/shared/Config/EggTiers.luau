--!strict

-- Rodada 8 (parte 0.1): ovos por TIER. Regras puras em shared/EggRules.
--
-- Todos os tiers sorteiam do MESMO tipo de pool (espécies de um bioma ou o pool
-- global); o que muda entre tiers são as chances de raridade.
--
--   basico  Ovo Básico      cai de qualquer selvagem derrotado (`drops.basicoChance`),
--                           pool do bioma onde caiu, raridades altas reduzidas.
--   bioma   Ovo de Bioma    um por região, cai nos biomas mais altos
--                           (`drops.biomaChanceByOrder`), chances melhores por zona.
--   chefe   Ovo de Chefe    GARANTIDO 1x por dia por chefe por jogador (dia UTC,
--                           servidor confere). Pool global e EXATAMENTE as chances
--                           do Premium, contando no MESMO contador de pity.
--   premium Ovo Premium     loja (Robux, dev products em DevProducts). Mesmo pool
--                           e chances do de Chefe, pity e piso de IV um pouco maior.
--
-- Regra de ouro: o pool do Premium é igual ao do Ovo de Chefe (grátis). O pago só
-- tem velocidade (comprar mais) e o piso de IV; nenhum slime/aura exclusivo
-- (tools/round8_tests confere).
--
-- Pesos de raridade somam 1000 (1 = 0,1%). Raridade sem espécie no pool fica de
-- fora e as outras são renormalizadas (a tela "Chances" mostra o valor final,
-- por slime, somando 100%).

local GLOBAL_WEIGHTS = {
	Comum = 400,
	Incomum = 320,
	Raro = 170,
	Epico = 99,
	Lendario = 10, -- 1%
	Mitico = 1, -- 0,1%
}

local EggTiers = {
	tiers = {
		basico = {
			id = "basico",
			displayName = "Ovo Básico",
			pool = "biome",
			rarityWeights = {
				Comum = 700,
				Incomum = 230,
				Raro = 55,
				Epico = 14,
				Lendario = 1,
				Mitico = 0,
			},
			auraChance = 0.01,
			ivFloor = 0,
			pity = false,
			paid = false,
			color = { 230, 220, 200 },
			spots = { 190, 170, 140 },
		},
		bioma = {
			id = "bioma",
			displayName = "Ovo de Bioma",
			pool = "biome",
			-- Pela ordem do bioma (1 = Clareira ... 6 = Planalto).
			rarityWeightsByOrder = {
				[1] = {
					Comum = 560,
					Incomum = 290,
					Raro = 110,
					Epico = 36,
					Lendario = 4,
					Mitico = 0,
				},
				[2] = {
					Comum = 540,
					Incomum = 295,
					Raro = 120,
					Epico = 40,
					Lendario = 5,
					Mitico = 0,
				},
				[3] = {
					Comum = 520,
					Incomum = 300,
					Raro = 128,
					Epico = 45,
					Lendario = 6,
					Mitico = 0.5,
				},
				[4] = {
					Comum = 500,
					Incomum = 305,
					Raro = 135,
					Epico = 52,
					Lendario = 7,
					Mitico = 0.5,
				},
				[5] = {
					Comum = 480,
					Incomum = 310,
					Raro = 142,
					Epico = 59,
					Lendario = 8,
					Mitico = 0.8,
				},
				[6] = {
					Comum = 460,
					Incomum = 315,
					Raro = 150,
					Epico = 65,
					Lendario = 9,
					Mitico = 1,
				},
			},
			auraChance = 0.02,
			ivFloor = 0,
			pity = false,
			paid = false,
			color = { 140, 210, 150 },
			spots = { 70, 150, 90 },
		},
		chefe = {
			id = "chefe",
			displayName = "Ovo de Chefe",
			pool = "global",
			rarityWeights = GLOBAL_WEIGHTS,
			auraChance = 0.03,
			ivFloor = 0,
			pity = true,
			paid = false,
			color = { 200, 80, 70 },
			spots = { 255, 200, 60 },
		},
		premium = {
			id = "premium",
			displayName = "Ovo Premium",
			pool = "global",
			rarityWeights = GLOBAL_WEIGHTS,
			auraChance = 0.03,
			-- Piso do meio do IV (igual à Carga Super). Não mexe na cauda > 90.
			ivFloor = 8,
			pity = true,
			paid = true,
			color = { 255, 210, 90 },
			spots = { 170, 90, 255 },
		},
	},
	order = { "basico", "bioma", "chefe", "premium" },
	-- Raridade garantida ao chegar em N aberturas sem ela (ou melhor) no contador
	-- compartilhado de Ovo de Chefe + Ovo Premium. 0 = sem pity.
	pity = { Epico = 10, Lendario = 60, Mitico = 400 },
	drops = {
		-- Por selvagem derrotado, em qualquer bioma.
		basicoChance = 0.03,
		-- Por selvagem derrotado, pela ordem do bioma (1 = Clareira).
		biomaChanceByOrder = { [1] = 0, [2] = 0, [3] = 0.006, [4] = 0.008, [5] = 0.01, [6] = 0.012 },
	},
	-- Aura sorteada à parte (peso entre as auras).
	auraWeights = { Brilho = 85, Prisma = 15 },
	-- Espécies fora de todo ovo (drop exclusivo de chefe continua exclusivo).
	excludeSlimeIds = { "slime_fada_04" },
	-- Inventário de ovos grátis. Ovos Premium comprados não ocupam espaço.
	bag = {
		base = 20,
		step = 10,
		max = 100,
		-- Custo em moedas de cada expansão (+step), em ordem.
		expandCosts = { 2500, 6000, 12000, 20000, 32000, 50000, 75000, 110000 },
	},
	openCounts = { 1, 3, 8 },
	-- Dev products que dão Ovos Premium (DevProducts.premiumEggs).
	premiumProducts = { "ovo_premium_1", "ovo_premium_3", "ovo_premium_10" },
}

return EggTiers
