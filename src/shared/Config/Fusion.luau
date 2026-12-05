--!strict

-- Estrelas e fusão (sistema de estrelas por cópias).
--
-- Funde 2 slimes da MESMA espécie e com as MESMAS estrelas: sai 1 slime dessa
-- espécie com +1 estrela. Estrelas vão de 0 a `maxStars` (5). Um 5★ custa
-- 2^5 = 32 cópias no total. Sempre 100% de sucesso, sem chance de falha.
--
-- Bônus por estrela (linear): ATK e HP × (1 + statPerStar × estrelas).
-- Custo em moedas: baseCost da raridade × estrela de destino.
--   Ex.: Comum 500 → 0→1 = 500, 4→5 = 2500. Um 5★ Comum soma 28.500 moedas.
-- Bases na proporção 1 : 1,5 : 3 : 4 : 6 : 12 (Comum..Mítico).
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
		Comum = { statPerStar = 0.02, baseCost = 500 },
		Incomum = { statPerStar = 0.04, baseCost = 750 },
		Raro = { statPerStar = 0.06, baseCost = 1500 },
		Epico = { statPerStar = 0.08, baseCost = 2000 },
		Lendario = { statPerStar = 0.10, baseCost = 3000 },
		Mitico = { statPerStar = 0.15, baseCost = 6000 },
	} :: { [string]: RarityFusion },
	-- Em ordem crescente de maxCoins.
	robuxBrackets = {
		{
			id = "fusao_p",
			displayName = "Fusão P",
			maxCoins = 1500,
			productKey = "fusao_robux_p",
			robuxLabel = "25 R$",
		},
		{
			id = "fusao_m",
			displayName = "Fusão M",
			maxCoins = 4000,
			productKey = "fusao_robux_m",
			robuxLabel = "49 R$",
		},
		{
			id = "fusao_g",
			displayName = "Fusão G",
			maxCoins = 10000,
			productKey = "fusao_robux_g",
			robuxLabel = "99 R$",
		},
		{
			id = "fusao_xg",
			displayName = "Fusão XG",
			maxCoins = 30000,
			productKey = "fusao_robux_xg",
			robuxLabel = "199 R$",
		},
	} :: { RobuxBracket },
	-- Uma fusão pendente (esperando recibo) expira depois disto.
	pendingSeconds = 10 * 60,
}

return Fusion
