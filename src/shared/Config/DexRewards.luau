--!strict

-- Rodada 6: recompensas da Slimedex.
-- Completar um elemento = ter registrado as 4 espécies base daquele elemento
-- (mutantes não contam no elemento). Prêmio: título, rastro do elemento e
-- +`slotsPerElement` espaço na bolsa.
-- Completar tudo = as 72 base + os mutantes. Prêmio grande abaixo.
-- O resgate é pelo painel Slimedex (botão "Resgatar"); o servidor confere.

local ELEMENT_TITLES: { [string]: string } = {
	Normal = "Colecionador Gelatinoso",
	Fogo = "Domador das Brasas",
	Agua = "Guardião das Marés",
	Planta = "Jardineiro de Slimes",
	Eletrico = "Mestre da Faísca",
	Gelo = "Coração Glacial",
	Lutador = "Faixa Preta Molenga",
	Veneno = "Alquimista Tóxico",
	Terra = "Escavador de Lama",
	Voador = "Navegante do Vento",
	Psiquico = "Mente Brilhante",
	Inseto = "Amigo do Enxame",
	Pedra = "Lapidador",
	Fantasma = "Caçador de Penumbras",
	Dragao = "Herdeiro Ancestral",
	Sombrio = "Vulto da Noite",
	Metal = "Engenheiro Cromado",
	Fada = "Guardião do Encanto",
}

local DexRewards = {
	slotsPerElement = 1,
	titles = ELEMENT_TITLES,
	-- Rastro do elemento: id `rastro_dex_<elemento minúsculo>` (Config/Cosmetics).
	cosmeticPrefix = "rastro_dex_",
	elementCoins = 1000,
	complete = {
		title = "Lenda da Slimedex",
		cosmeticId = "coroa_slimedex",
		slots = 5,
		coins = 25000,
		charges = { carga_mestra = 3 },
	},
}

return DexRewards
