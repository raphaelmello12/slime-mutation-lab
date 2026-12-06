--!strict

-- Rodada 13: economia por nível e mercado de cargas com moedas.
-- Regras puras em shared/CoinRewards (moedas de luta e venda) e
-- shared/ChargeShop (pacotes e cargas grátis de emergência).
-- Simulação: `lune run tools/simulate_economy` (ver docs/economia.md).

local Economy = {
	-- NÍVEL DO SELVAGEM = nível de entrada da zona (PlayerLevel.zoneLevels) +
	-- bônus da raridade. Clareira Comum = nv 1; Planalto Comum = nv 60;
	-- Mítico do Planalto = nv 72. Aparece na luta ("Nv 15").
	wildLevel = {
		rarityBonus = {
			Comum = 0,
			Incomum = 1,
			Raro = 3,
			Epico = 5,
			Lendario = 8,
			Mitico = 12,
		},
	},

	-- Moedas por luta contra selvagem:
	--   vitória = winBase × (1 + perLevel × (nível do selvagem − 1)), sempre;
	--   o drop "moedas" da tabela de drops (~71% das vitórias) vira bônus de
	--   bonusShare × vitória; derrota (o time caiu) paga lossShare × vitória.
	--   Fugir não paga nada.
	-- Antes: só o drop (Clareira 15, Vulcão/Pântano 25, Caverna/Geleira 40,
	-- Planalto 60), igual para todas as raridades e nada na derrota.
	wild = {
		winBase = 12,
		perLevel = 0.1,
		bonusShare = 0.5,
		lossShare = 0.25,
	},

	-- Chefes: moedas do drop × (1 + zoneStep × (zona − 1)).
	boss = {
		zoneStep = 0.75,
	},

	-- Venda ao Comprador: preço × min(levelCap, 1 + perLevel × (nível do jogador − 1)).
	-- O resto (raridade, estrelas, IV, aura, mutação) continua em Config/Selling.
	sellLevel = {
		perLevel = 0.01,
		levelCap = 1.5,
	},

	-- Mercado de cargas (moedas). Preço do pacote = preço unitário × quantidade ×
	-- (1 − desconto), arredondado para 5. Só cargas com softCost > 0.
	chargeShop = {
		bundles = {
			{ amount = 1, discount = 0 },
			{ amount = 10, discount = 0.1 },
			{ amount = 50, discount = 0.2 },
		},
		-- "Pouca carga": abaixo disto o painel da luta mostra "Comprar mais".
		lowAt = 3,
		-- Nunca travado: com 0 cargas (de qualquer tipo) e sem moedas para 1
		-- Básica, o jogador pega `amount` Básicas grátis, uma vez a cada
		-- `cooldownSeconds`.
		rescue = {
			chargeId = "carga_basica",
			amount = 5,
			cooldownSeconds = 180,
		},
	},
}

return Economy
