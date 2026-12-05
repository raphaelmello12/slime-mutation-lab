--!strict

-- Sorteio ponderado puro. `luck = 1` preserva os pesos.
-- `luckExponent` maior faz a sorte puxar aquela entrada com mais força:
-- peso efetivo = weight * (luck ^ luckExponent).

export type WeightedEntry = {
	id: string,
	weight: number,
	luckExponent: number?,
}

export type Probability = {
	id: string,
	probability: number,
}

local RNG = {}

local function exponentOf(entry: WeightedEntry): number
	local exponent = entry.luckExponent
	if exponent == nil then
		return 0
	end
	return exponent
end

function RNG.adjustedWeight(entry: WeightedEntry, luck: number): number
	if entry.weight < 0 then
		error(`Peso negativo para "{entry.id}"`, 2)
	end
	if luck ~= luck or luck <= 0 then
		error("Luck deve ser um número maior que zero", 2)
	end
	if entry.weight == 0 then
		return 0
	end
	return entry.weight * (luck ^ exponentOf(entry))
end

function RNG.probabilities(entries: { WeightedEntry }, luck: number): { Probability }
	if #entries == 0 then
		error("A tabela de pesos está vazia", 2)
	end

	local weights = table.create(#entries)
	local total = 0
	for index, entry in entries do
		local weight = RNG.adjustedWeight(entry, luck)
		weights[index] = weight
		total += weight
	end
	if total <= 0 then
		error("A soma dos pesos precisa ser maior que zero", 2)
	end

	local result: { Probability } = table.create(#entries)
	for index, entry in entries do
		result[index] = {
			id = entry.id,
			probability = weights[index] / total,
		}
	end
	return result
end

-- `rng` devolve um número em [0, 1).
function RNG.roll(entries: { WeightedEntry }, luck: number, rng: () -> number): string
	local probabilities = RNG.probabilities(entries, luck)
	local sample = rng()
	if sample ~= sample or sample < 0 or sample >= 1 then
		error("O gerador precisa devolver um número no intervalo [0, 1)", 2)
	end

	local cursor = 0
	for index, probability in probabilities do
		cursor += probability.probability
		if sample < cursor or index == #probabilities then
			return probability.id
		end
	end

	return probabilities[#probabilities].id
end

function RNG.chance(baseChance: number, luck: number): number
	if baseChance < 0 or baseChance > 1 then
		error("A chance base precisa estar entre 0 e 1", 2)
	end
	if luck ~= luck or luck <= 0 then
		error("Luck deve ser um número maior que zero", 2)
	end
	return math.clamp(baseChance * luck, 0, 1)
end

-- Rolagem independente (mutações). Não compete com as outras.
function RNG.rollChance(baseChance: number, luck: number, rng: () -> number): boolean
	local sample = rng()
	if sample ~= sample or sample < 0 or sample >= 1 then
		error("O gerador precisa devolver um número no intervalo [0, 1)", 2)
	end
	return sample < RNG.chance(baseChance, luck)
end

-- Gerador determinístico [0, 1). O mesmo seed produz a mesma sequência no Lune e no servidor.
function RNG.makeStream(seed: number): () -> number
	local state = math.floor(seed) % 2147483647
	if state <= 0 then
		state += 2147483646
	end
	return function(): number
		state = (state * 48271) % 2147483647
		return (state - 1) / 2147483646
	end
end

return RNG
