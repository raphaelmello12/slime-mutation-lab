--!strict

-- Estrelas e fusão (sistema de estrelas por cópias).
--
-- Funde 2 slimes da MESMA espécie e com as MESMAS estrelas: sai 1 slime dessa
-- espécie com +1 estrela. Estrelas vão de 0 a `maxStars` (5). Um 5★ custa
-- 2^5 = 32 cópias no total. Sempre 100% de sucesso, sem chance de falha.
--
-- Bônus por estrela (linear): ATK e HP × (1 + statPerStar × estrelas).
-- Custo em moedas: baseCost da raridade × estrela de destino.
--   Ex. do pedido: Comum 500 → 0→1 = 500, 4→5 = 2500. Rodada 4 afinou a base
--   para 1000 (o dobro) pela simulação: Comum 0→1 = 1000, 4→5 = 5000; um 5★
--   Comum soma 57.000 moedas. Bases na proporção 1 : 1,5 : 3 : 4 : 6 : 12.
--
-- Resultado: fica o slime escolhido primeiro (uid dele), com o MELHOR dos dois
-- em aura (maior `rank` em Auras), mutação (maior `rank`), nível (maior) e o
-- `obtainedAt` mais antigo. Os cosméticos equipados no slime consumido voltam
-- para o inventário de cosméticos (o jogador continua dono, só desequipa).
--
-- Pagar com Robux: troca SÓ o custo em moedas. Os dois slimes continuam
-- obrigatórios, então estrela não se compra. Cada faixa de custo tem um
-- Developer Product (ids PLACEHOLDER em DevProducts, campo fusionCredit).
-- O recibo credita 1 "crédito de fusão" da faixa; a fusão pendente roda só
-- depois do recibo confirmado (ReceiptService → FusionService).
-- Um crédito de faixa maior também paga uma fusão de faixa menor.

export type RarityFusion = {
	statPerStar: number,
	baseCost: number,
}

export type RobuxBracket = {
	id: string,
	displayName: string,
	-- Fusões com custo em moedas até este valor usam esta faixa.
	maxCoins: number,
	-- id em DevProducts.
	productKey: string,
	-- Só texto para a UI (o preço real fica no Creator Dashboard).
	robuxLabel: string,
}

local Fusion = {
	maxStars = 5,
	byRarity = {
		Comum = { statPerStar = 0.02, baseCost = 1000 },
		Incomum = { statPerStar = 0.04, baseCost = 1500 },
		Raro = { statPerStar = 0.06, baseCost = 3000 },
		Epico = { statPerStar = 0.08, baseCost = 4000 },
		Lendario = { statPerStar = 0.10, baseCost = 6000 },
		Mitico = { statPerStar = 0.15, baseCost = 12000 },
	} :: { [string]: RarityFusion },
	-- Em ordem crescente de maxCoins.
	robuxBrackets = {
		{
			id = "fusao_p",
			displayName = "Fusão P",
			maxCoins = 2500,
			productKey = "fusao_robux_p",
			robuxLabel = "25 Robux",
		},
		{
			id = "fusao_m",
			displayName = "Fusão M",
			maxCoins = 6000,
			productKey = "fusao_robux_m",
			robuxLabel = "49 Robux",
		},
		{
			id = "fusao_g",
			displayName = "Fusão G",
			maxCoins = 15000,
			productKey = "fusao_robux_g",
			robuxLabel = "99 Robux",
		},
		{
			id = "fusao_xg",
			displayName = "Fusão XG",
			maxCoins = 60000,
			productKey = "fusao_robux_xg",
			robuxLabel = "199 Robux",
		},
		-- Rodada 8: o 5★ virou marco caro (milestoneMult); Lendário/Mítico 4→5 passa de 60 mil.
		{
			id = "fusao_xxg",
			displayName = "Fusão XXG",
			maxCoins = 200000,
			productKey = "fusao_robux_xxg",
			robuxLabel = "399 Robux",
		},
	} :: { RobuxBracket },
	-- Rodada 8 (0.9): multiplicador extra do custo por estrela de DESTINO. O 5★ é
	-- o marco caro: 4→5 custa ×3 (Comum 15.000; Mítico 180.000).
	milestoneMult = { [5] = 3 } :: { [number]: number },
	-- Uma fusão pendente (esperando recibo) expira depois disto.
	pendingSeconds = 10 * 60,
}

return Fusion
