--!strict

-- Laboratório de Mutação. Rodada 8 (parte 0.10, DECISÃO FINAL do Raphael, que
-- substitui o modelo da rodada 5): regras puras em shared/Breeding.luau.
--
-- 1. Entrada: mínimo 2 e máximo 3 slimes do jogador. TODOS são CONSUMIDOS, com
--    qualquer resultado (a UI avisa; confirmação extra para Épico+, aura ou IV alto;
--    favoritos e bloqueados não entram).
-- 2. Paga `cost` (pela MAIOR raridade da entrada) e espera `seconds`. O resultado
--    é sorteado NA HORA de começar (pular o timer com Robux nunca muda nada).
-- 3. Resultado: sempre 1 slime novo, de espécie compatível com os elementos da
--    entrada (ou um mutante híbrido do par), com raridade sorteada pela qualidade
--    da entrada e NUNCA pior que a menor raridade usada.
--
-- Chances de Mítico/Lendário (referência: 3 slimes da MESMA raridade, todos 5★):
--   Comum 2% / 6% · Incomum 3% / 9% · Raro 5% / 15% · Épico 8% / 24%
--   Lendário 10% (teto do Mítico) / resto Lendário
-- Estrelas: multiplicador = 0,2 + 0,16 × estrelas (0★ = 20% da chance do 5★).
-- Raridades misturadas = média das chances de cada slime da entrada.
-- IV médio e aura: bônus relativo pequeno (até +15%).
-- 2 slimes em vez de 3 = 60% da chance. Tetos: Mítico 10%, Lendário 30%.
-- O que sobra fica na raridade média da entrada (nunca abaixo da menor), com
-- `upgradeChance` × estrelas de subir 1 degrau (até Épico).
--
-- O slime que sai da mutação não pode voltar ao laboratório por `resultCooldown`
-- (o "cooldown dos pais": impede encadear mutações sem parar).

export type RarityBreeding = {
	seconds: number,
	cost: number,
	-- Tempo em que o RESULTADO não pode entrar em outra mutação.
	resultCooldown: number,
}

local Breeding = {
	minInputs = 2,
	maxInputs = 3,
	twoInputFactor = 0.6,
	-- [raridade] = { mitico, lendario } com 3 slimes 5★ daquela raridade.
	apexChances = {
		Comum = { mitico = 0.02, lendario = 0.06 },
		Incomum = { mitico = 0.03, lendario = 0.09 },
		Raro = { mitico = 0.05, lendario = 0.15 },
		Epico = { mitico = 0.08, lendario = 0.24 },
		Lendario = { mitico = 0.10, lendario = 0 },
		Mitico = { mitico = 1, lendario = 0 },
	},
	starMult = { base = 0.2, perStar = 0.16 },
	-- Bônus relativo: IV médio (0..100) até `ivBonus`, aura (fração da entrada
	-- com aura) até `auraBonus`. Soma limitada a `maxBonus`.
	ivBonus = 0.10,
	auraBonus = 0.05,
	maxBonus = 0.15,
	caps = { Mitico = 0.10, Lendario = 0.30 },
	-- Chance (× multiplicador de estrelas médio) de subir 1 degrau a partir da
	-- raridade média, na parte que não virou Mítico/Lendário. Só até Épico.
	upgradeChance = 0.25,
	-- Se o par de elementos tiver um mutante (Config/Mutants) da raridade sorteada,
	-- esta é a chance de sair o mutante em vez de uma espécie comum.
	mutantChance = 0.15,
	-- Custo e timer pela maior raridade da entrada.
	byRarity = {
		Comum = { seconds = 20 * 60, cost = 600, resultCooldown = 2 * 3600 },
		Incomum = { seconds = 60 * 60, cost = 1500, resultCooldown = 6 * 3600 },
		Raro = { seconds = 4 * 3600, cost = 4000, resultCooldown = 12 * 3600 },
		Epico = { seconds = 12 * 3600, cost = 10000, resultCooldown = 24 * 3600 },
		Lendario = { seconds = 24 * 3600, cost = 25000, resultCooldown = 48 * 3600 },
		Mitico = { seconds = 48 * 3600, cost = 50000, resultCooldown = 72 * 3600 },
	} :: { [string]: RarityBreeding },
	-- Espécies que NÃO entram nem saem (drop exclusivo de chefe continua exclusivo).
	excludedSlimeIds = { "slime_fada_04" },
	-- Confirmação extra na UI (0.10): Épico ou melhor, aura ou IV médio >= isto.
	warnRarity = "Epico",
	warnIvAverage = 70,
	auraChance = 0.04,
	auraWeights = { Brilho = 85, Prisma = 15 },
	skipProductKey = "pular_incubadora",
	slots = 1,
}

return Breeding
