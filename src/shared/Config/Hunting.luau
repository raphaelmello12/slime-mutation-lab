--!strict

-- Zonas de caça (biomas). Cada bioma tem um encontro "wild" (tabela de spawn
-- em Encounters.slimePool) e, se tiver, um chefe (Encounters kind "boss").
-- Posição e tamanho ficam em WorldLayout; o visual por tema fica no WorldService.
--
-- Super raros: em QUALQUER bioma, cada slime que nasce tem `spawnChance` de ser
-- um super raro (Lendário ou Mítico de qualquer elemento). A raridade dentro do
-- super raro segue `rarityWeights`; dentro da raridade, todos têm o mesmo peso.
-- A captura deles usa a base da raridade vezes `captureMultiplier`.

export type BiomeDef = {
	id: string,
	displayName: string,
	-- Elementos que dominam a tabela (só para mostrar).
	elementIds: { string },
	encounterId: string,
	-- "" = sem chefe.
	bossEncounterId: string,
	wildCount: number,
	-- Tema visual usado pelo WorldService.
	theme: string,
	-- Ordem no painel Zonas.
	order: number,
}

local Hunting = {
	-- Segundos entre rodadas da luta automática (cada rodada todos agem uma vez).
	battleRoundSeconds = 1,
	-- Quanto tempo o selvagem vencido fica atordoado esperando a pistola.
	stunSeconds = 25,
	-- Intervalo mínimo entre dois disparos da pistola na mesma luta.
	captureCooldownSeconds = 1,
	-- Rodada 4: arremessos de carga por luta. Com 1, se a captura falhar o
	-- selvagem rompe o feixe e foge (a carga é gasta). Isso deixa as cópias
	-- escassas por TEMPO de jogo, não por moedas (ver tools/simulate_stars).
	throwsPerFight = 1,
	wildRespawnSeconds = 8,
	wildSpeed = 5,
	superRare = {
		-- 0,4% de cada slime que nasce num bioma.
		spawnChance = 0.004,
		rarityWeights = { Lendario = 9, Mitico = 1 },
		-- Exclusivos de chefe ficam fora (não nascem soltos).
		excludeSlimeIds = { "slime_fada_04" },
		-- Captura do super raro = base da raridade × isto
		-- (Lendário 0,7% × 0,45 ≈ 0,3% derrotado; Mítico ≈ 0,14%).
		captureMultiplier = 0.45,
		-- O super raro nasce com a dificuldade do bioma + isto (não é nível de slime).
		difficultyBonus = 3,
	},
	biomes = {
		{
			id = "clareira",
			displayName = "Clareira",
			elementIds = { "Planta", "Normal", "Inseto" },
			encounterId = "selvagem_clareira",
			bossEncounterId = "",
			wildCount = 6,
			theme = "floresta",
			order = 1,
		},
		{
			id = "vulcao",
			displayName = "Vulcão",
			elementIds = { "Fogo", "Dragao" },
			encounterId = "selvagem_vulcao",
			bossEncounterId = "boss_vulcao",
			wildCount = 6,
			theme = "vulcao",
			order = 2,
		},
		{
			id = "pantano",
			displayName = "Pântano Alagado",
			elementIds = { "Agua", "Veneno" },
			encounterId = "selvagem_pantano",
			bossEncounterId = "boss_pantano",
			wildCount = 6,
			theme = "pantano",
			order = 3,
		},
		{
			id = "caverna",
			displayName = "Caverna de Cristal",
			elementIds = { "Pedra", "Terra", "Metal" },
			encounterId = "selvagem_caverna",
			bossEncounterId = "boss_caverna",
			wildCount = 6,
			theme = "caverna",
			order = 4,
		},
		{
			id = "geleira",
			displayName = "Geleira",
			elementIds = { "Gelo" },
			encounterId = "selvagem_geleira",
			bossEncounterId = "",
			wildCount = 5,
			theme = "gelo",
			order = 5,
		},
		{
			id = "planalto",
			displayName = "Planalto Elétrico",
			elementIds = { "Eletrico", "Voador" },
			encounterId = "selvagem_planalto",
			bossEncounterId = "",
			wildCount = 5,
			theme = "eletrico",
			order = 6,
		},
	} :: { BiomeDef },
}

return Hunting
