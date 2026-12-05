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
-- Custo de referência de 1 cópia 0★ capturada com Carga Básica (20 moedas) e o
-- selvagem derrotado: Comum 20/8% = 250 · Incomum 400 · Raro 667 · Épico 1.333 ·
-- Lendário (super raro) 6.349 · Mítico (super raro) 14.815.

local Selling = {
	baseByRarity = {
		Comum = 90,
		Incomum = 150,
		Raro = 240,
		Epico = 480,
		Lendario = 2300,
		Mitico = 5500,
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
