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
	-- Rodada 7: teto de selvagens do bioma (5x a rodada 6, para o mapa 5x maior).
	-- Sem jogador no bioma ficam só `idleWildCount`; com jogador, sobe
	-- `perPlayerWilds` por jogador (até o teto), nascendo perto deles.
	wildCount: number,
	idleWildCount: number,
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
	-- Rodada 7: andar e correr (Shift / botão Correr no toque).
	walkSpeed = 16,
	sprintSpeed = 26,
	-- Rodada 7 (mapa 5x): densidade parecida com a da rodada 6 perto do jogador.
	-- ~1 selvagem a cada ~850 studs² → ~18 num raio de 70; com os já existentes,
	-- 14 por jogador mantém a densidade sem encher o servidor.
	perPlayerWilds = 14,
	-- Selvagem livre a mais que isso de todo jogador some (e renasce perto de alguém),
	-- quando o bioma tem mais do que o mínimo ocioso.
	despawnDistance = 120,
	-- A cada quantos segundos o servidor ajusta os selvagens de cada bioma.
	wildTickSeconds = 3,
	-- Área secreta de cada bioma (WorldLayout.pois.secret): vagas próprias e chance
	-- de super raro multiplicada (0,4% × 8 = 3,2% por nascimento lá dentro).
	secret = { wildCount = 2, superRareMult = 8 },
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
			wildCount = 30,
			idleWildCount = 6,
			theme = "floresta",
			order = 1,
		},
		{
			id = "vulcao",
			displayName = "Vulcão",
			elementIds = { "Fogo", "Dragao" },
			encounterId = "selvagem_vulcao",
			bossEncounterId = "boss_vulcao",
			wildCount = 30,
			idleWildCount = 6,
			theme = "vulcao",
			order = 2,
		},
		{
			id = "pantano",
			displayName = "Pântano Alagado",
			elementIds = { "Agua", "Veneno" },
			encounterId = "selvagem_pantano",
			bossEncounterId = "boss_pantano",
			wildCount = 30,
			idleWildCount = 6,
			theme = "pantano",
			order = 3,
		},
		{
			id = "caverna",
			displayName = "Caverna de Cristal",
			elementIds = { "Pedra", "Terra", "Metal" },
			encounterId = "selvagem_caverna",
			bossEncounterId = "boss_caverna",
			wildCount = 30,
			idleWildCount = 6,
			theme = "caverna",
			order = 4,
		},
		{
			id = "geleira",
			displayName = "Geleira",
			elementIds = { "Gelo" },
			encounterId = "selvagem_geleira",
			bossEncounterId = "",
			wildCount = 25,
			idleWildCount = 5,
			theme = "gelo",
			order = 5,
		},
		{
			id = "planalto",
			displayName = "Planalto Elétrico",
			elementIds = { "Eletrico", "Voador" },
			encounterId = "selvagem_planalto",
			bossEncounterId = "",
			wildCount = 25,
			idleWildCount = 5,
			theme = "eletrico",
			order = 6,
		},
	} :: { BiomeDef },
}

return Hunting
