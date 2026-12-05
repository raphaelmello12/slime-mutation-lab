--!strict

-- Zonas 1–3: Lendário 1,0% e sem Mítico.
-- Zonas 4–6: Lendário 0,9% e Mítico 0,1%. O resto é igual (55/27/12/5).
-- Mapa e portal ainda não existem. O id trava ovo, encontro e a tabela de raridade.

export type ZoneDef = {
	id: string,
	displayName: string,
	order: number,
	rarityWeights: { [string]: number },
}

local EARLY: { [string]: number } = {
	Comum = 550,
	Incomum = 270,
	Raro = 120,
	Epico = 50,
	Lendario = 10,
	Mitico = 0,
}

local LATE: { [string]: number } = {
	Comum = 550,
	Incomum = 270,
	Raro = 120,
	Epico = 50,
	Lendario = 9,
	Mitico = 1,
}

local Zones: { ZoneDef } = {
	{ id = "clareira", displayName = "Clareira", order = 1, rarityWeights = EARLY },
	{ id = "caverna", displayName = "Caverna", order = 2, rarityWeights = EARLY },
	{ id = "abismo", displayName = "Abismo", order = 3, rarityWeights = EARLY },
	{ id = "ruinas", displayName = "Ruínas", order = 4, rarityWeights = LATE },
	{ id = "pico", displayName = "Pico", order = 5, rarityWeights = LATE },
	{ id = "nucleo", displayName = "Núcleo", order = 6, rarityWeights = LATE },
}

return Zones
