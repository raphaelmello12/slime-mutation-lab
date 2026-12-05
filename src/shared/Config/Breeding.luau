--!strict

-- Rodada 5: Laboratório de Mutação (incubadora de 2 pais). Regras puras em
-- shared/Breeding.luau; o servidor (BreedingService) só aplica.
--
-- 1. O jogador põe 2 slimes dele (uids diferentes, fora de recarga) e paga `cost`
--    da maior raridade dos pais. O timer (`seconds`) também é o da maior raridade.
-- 2. Quando o timer acaba, ele coleta o ovo e o resultado é sorteado no servidor:
--    - mutante: chance `mutantChance` SE o par de elementos tiver um mutante
--      (Config/Mutants, `parents`); senão essa fatia volta para os pais;
--    - senão, a espécie de um dos pais (50% cada).
--    Em seguida, um teste à parte de aura (`auraChance`, pesos em `auraWeights`).
-- 3. Os pais NÃO são consumidos. Ficam presos na incubadora até a coleta (não dá
--    para trocar, fundir ou liberar) e depois em recarga por `cooldown` segundos
--    (contados do fim do timer).
-- 4. Pular o timer com Robux: produto `pular_incubadora` (DevProducts). Não muda o
--    sorteio, só deixa o ovo pronto.
-- O filhote nasce 0★, nível 1, com trava de troca (Trading.lockSeconds).
--
-- Ritmo (tools/simulate_stars): Comum 5★ fica em 1–2 semanas a 1 h/dia.

export type RarityBreeding = {
	seconds: number,
	cooldown: number,
	cost: number,
}

local Breeding = {
	byRarity = {
		Comum = { seconds = 30 * 60, cooldown = 30 * 60, cost = 250 },
		Incomum = { seconds = 60 * 60, cooldown = 60 * 60, cost = 500 },
		Raro = { seconds = 2 * 3600, cooldown = 2 * 3600, cost = 1200 },
		Epico = { seconds = 4 * 3600, cooldown = 6 * 3600, cost = 3000 },
		Lendario = { seconds = 8 * 3600, cooldown = 12 * 3600, cost = 7000 },
		Mitico = { seconds = 12 * 3600, cooldown = 24 * 3600, cost = 15000 },
	} :: { [string]: RarityBreeding },
	-- Timer extra quando o par pode gerar mutante (o ovo "estranho" demora mais).
	mutantPairExtraSeconds = 30 * 60,
	mutantChance = 0.15,
	auraChance = 0.04,
	auraWeights = { Brilho = 85, Prisma = 15 },
	skipProductKey = "pular_incubadora",
	-- Quantas incubadoras o jogador tem (uma na rodada 5).
	slots = 1,
}

return Breeding
