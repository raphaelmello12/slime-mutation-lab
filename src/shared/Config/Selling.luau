--!strict

-- Rodada 8 (parte 0.8): vender slimes para o NPC "Comprador" (laboratório).
-- Regras em shared/SellRules.
--
-- Valor = base da raridade × estrelas × IV médio × aura × mutante/mutação.
--
-- REGRA ANTI-ARBITRAGEM: o preço tem que ficar ABAIXO do custo esperado em moedas
-- para conseguir o slime (cargas gastas / chance de captura, ovo comprado com
-- moedas, custo de mutação e de fusão). Alvo: ~30–50% desse custo. Vender serve
-- para limpar o armazém, não para farmar moedas (tools/round8_tests confere).
--
-- Rodada 13: a Carga Básica ficou mais barata (15; 12 no pacote x50) e o preço
-- passou a subir com o NÍVEL DO JOGADOR (+1% por nível, até ×1,5 no nv 51;
-- Config/Economy.sellLevel). Base = ~36% do custo com a carga avulsa.
-- Custo de referência de 1 cópia 0★ com a Básica no pacote x50 (12 moedas):
-- Comum 12/8% = 150 · Incomum 240 · Raro 400 · Épico 800 · Lendário (super
-- raro) 3.810 · Mítico (super raro) 8.889. Regra (tools/round8 e round13): o
-- preço máximo (IV 100, ×1,5 de nível) fica abaixo de 85% desse custo e o típico
-- (IV 45, nível 1) acima de 25% do custo com a carga avulsa.

local Selling = {
	baseByRarity = {
		Comum = 65,
		Incomum = 105,
		Raro = 175,
		Epico = 350,
		Lendario = 1700,
		Mitico = 4000,
	},
	-- Cada estrela dobra as cópias gastas; o preço acompanha (2^estrelas).
	starBase = 2,
	-- IV médio 0 → ×0,8 ... 100 → ×1,2.
	ivMin = 0.8,
	ivMax = 1.2,
	auraMult = { Brilho = 1.3, Prisma = 1.6, aurora_natalina = 1.8 },
	mutantMult = 1.4,
	-- Slime com mutação de cor (Dourado etc.).
	mutationMult = 1.25,
	-- Confirmação extra (0.8): Épico ou melhor, com aura ou IV médio alto.
	warnRarity = "Epico",
	warnIvAverage = 70,
	-- Máximo de slimes numa venda em massa.
	maxBulk = 200,
}

return Selling
