--!strict

-- Zonas de caça (biomas). Cada bioma tem um encontro "wild" (tabela de spawn
-- em Encounters.slimePool) e, se tiver, um chefe (Encounters kind "boss").
-- Posição e tamanho ficam em WorldLayout; o visual por tema fica no WorldService.
--
-- Super raros (rodada 12, modelo "shiny", regras em shared/WildRare): sem vaga
-- fixa nem garantida. Cada slime normal que nasce tem `wildRare.chance` de ser
-- trocado por um Lendário/Mítico DAQUELE bioma, no mesmo ponto. O sorteio
-- antigo (super raro de qualquer elemento, `superRare.spawnChance`) está
-- desligado (0). A captura deles usa a base da raridade × `captureMultiplier`.

export type BiomeDef = {
	id: string,
	displayName: string,
	-- Elementos que dominam a tabela (só para mostrar).
	elementIds: { string },
	encounterId: string,
	-- "" = sem chefe.
	bossEncounterId: string,
	-- Teto de selvagens do bioma (rodada 9: bioma 2x maior e até 30 jogadores).
	-- Sem jogador no bioma ficam só `idleWildCount` (espalhados pelas sub-regiões);
	-- com jogador, sobe `perPlayerWilds` por jogador (até o teto), perto deles.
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
	-- Rodada 9: respawn rápido (com muita gente, ninguém fica sem slime por perto).
	wildRespawnSeconds = 3,
	-- Rodada 7: andar e correr (Shift / botão Correr no toque).
	walkSpeed = 16,
	sprintSpeed = 26,
	-- Rodada 9 (terrenos enormes, 30 jogadores). Densidade por jogador e tetos:
	--   desejado do bioma = idle + perPlayerWilds × jogadores no bioma (até wildCount);
	--   soma dos biomas <= serverWildCap; com aperto, cada um garante minPerPlayer.
	-- Os nascimentos vão para o jogador com MENOS livres a até `nearbyRadius`.
	-- 30 jogadores × 9 = 270 > 240: o teto do servidor segura (~8 por pessoa).
	maxServerPlayers = 30,
	perPlayerWilds = 9,
	serverWildCap = 240,
	minPerPlayer = 5,
	nearbyRadius = 60,
	-- Quantos nascem por bioma em cada rodada do gerente (evita engasgo).
	maxSpawnsPerTick = 12,
	-- Selvagem livre a mais que isso de todo jogador some (e renasce perto de alguém).
	despawnDistance = 120,
	-- A cada quantos segundos o servidor ajusta os selvagens (rodada 9: 3 → 1,5).
	wildTickSeconds = 1.5,
	-- Cantos escondidos (WorldLayout.pois.hidden): 1 vaga cada; a chance do raro
	-- é wildRare.hiddenMult (x12). Rodada 12: o ocupante parado troca a cada
	-- `idleRerollSeconds` (um raro não fica "morando" no canto).
	hiddenSpot = { superRareMult = 12, idleRerollSeconds = 600 },
	-- Área secreta de cada bioma (WorldLayout.pois.secret): vagas próprias.
	-- Rodada 12: sem bônus de raro (era x8 e virava ponto fixo de Lendário).
	secret = { wildCount = 2, superRareMult = 1 },
	-- Rodada 12: Lendário/Mítico selvagem estilo "shiny" (shared/WildRare).
	-- Rodada 14 (shared/RareHunt): POR JOGADOR. Dois sistemas somados:
	--   (a) sorteio do bioma: cada slime DERROTADO renasce e, com `chance`, renasce
	--       como Lendário/Mítico do bioma perto de quem derrotou. Sem dividir pelos
	--       jogadores (mais gente derrotando = mais raros no servidor);
	--   (b) anti-azar: `antiAzar[raridade]` derrotas do próprio jogador sem um raro
	--       dele = um garantido perto dele (contador salvo no perfil, data.rareHunt).
	-- Calibrado com tools/simulate_legendary (rodada 14): com 77-94 derrotas por
	-- hora de caça ativa → 1 Lendário a cada ~38-46 min (garantido em até 75
	-- derrotas, 48-58 min) e 1 Mítico a cada ~2,6-3,2 h (até 300, 3,2-3,9 h).
	wildRare = {
		-- Por renascimento depois de derrota. Antes (rodada 12): 1/600 e 1/3500 por
		-- QUALQUER nascimento, ÷ (jogadores no bioma)^0,7. Por hora isto equivale a
		-- ~1/300 e ~1/1600 por nascimento (um jogador vê ~160 nascimentos/h e
		-- derrota ~77-94).
		chance = { Lendario = 1 / 150, Mitico = 1 / 750 },
		-- Rodada 14: 0 = sem divisão pela lotação (o raro é de quem derrotou).
		crowdExponent = 0,
		-- Derrota de um slime de canto escondido: sem bônus (era x12 por
		-- nascimento). Com o renascimento em 3 s, acampar o canto com x2 dava ~2x
		-- mais Lendários que caçar normal (tools/simulate_journey, rodada 14).
		hiddenMult = 1,
		-- Teto por sorteio (sorte máxima × canto × evento não passa disto).
		maxChance = { Lendario = 0.03, Mitico = 0.006 },
		excludeSlimeIds = { "slime_fada_04" },
		-- Anti-azar: derrotas do próprio jogador desde o último raro dele.
		antiAzar = { Lendario = 75, Mitico = 300 },
		-- Rodada 17: garantido também por TEMPO DE CAÇA ATIVA desde o último raro
		-- daquela raridade, o que vier primeiro (shared/RareHunt.onDefeat). Só
		-- anda numa derrota real: soma o intervalo desde a derrota anterior (no
		-- máximo `creditCapSeconds`; acima de `breakSeconds` é pausa e soma 0) e
		-- exige `minDefeats` derrotas. AFK não derrota ninguém, então não anda.
		-- Calibrado com `lune run tools/simulate_legendary 200 9 ritmos`.
		activeTime = {
			seconds = { Lendario = 55 * 60, Mitico = 210 * 60 },
			minDefeats = { Lendario = 25, Mitico = 100 },
			creditCapSeconds = 150,
			breakSeconds = 300,
		},
		-- Raros vivos por bioma: o sorteio respeita o primeiro; o garantido, só o duro.
		maxAlivePerBiome = 8,
		hardMaxPerBiome = 16,
		-- Reserva para quem fez o raro nascer (os outros não podem começar a luta).
		reserveSeconds = 75,
		-- Raro livre (ninguém lutando) some depois disto. Nunca some em luta.
		lifetimeSeconds = 480,
		-- Depois de cada luta (perdeu, fugiu, acordou) ele fica pelo menos isto.
		graceAfterFightSeconds = 120,
		-- Raro atordoado: não foge ao falhar; o tempo renova a cada tentativa e a
		-- cada compra de cargas. Se o jogador sair ou o tempo acabar, ele acorda e
		-- volta a andar (não some).
		stunSeconds = 60,
		-- Avisos: Mítico para o servidor todo (~10/h com 30 jogadores); Lendário só
		-- para o dono e quem está colado nele (60 studs). Com 200 studs, 30 na
		-- Clareira recebiam ~53 avisos/h cada. O farol fica visível de longe.
		announce = { serverWide = { "Mitico" }, nearRadius = 60 },
		beaconDistance = 450,
	},
	wildSpeed = 5,
	superRare = {
		-- Rodada 12: 0 (o raro agora vem do wildRare, por bioma). Era 0,4%.
		spawnChance = 0,
		rarityWeights = { Lendario = 9, Mitico = 1 },
		-- Exclusivos de chefe ficam fora (não nascem soltos).
		excludeSlimeIds = { "slime_fada_04" },
		-- Captura do super raro = base da raridade × isto (0,7% × 0,45 ≈ 0,3%),
		-- a não ser que a raridade esteja em `captureBase` abaixo.
		captureMultiplier = 0.45,
		-- Rodada 12: base e pity próprias do super raro (7%/3,5%, pity 6/8). A pity
		-- só conta tentativas no atordoado (contador `_super` da rodada 11), por
		-- jogador e por raridade, salva no perfil.
		-- Rodada 14 (raros aparecem mais, captura mais difícil): 7%/3,5% com pity
		-- 6/8 → 4%/2% com pity 35/60. Com a Básica: ~19 tentativas em média no
		-- Lendário e ~35 no Mítico (Boa: ~16 e ~30). O raro não foge ao falhar.
		-- Rodada 15 (B1): a média fica na meta para TODO perfil (Básica nv 1 até
		-- Mestra + pistola nv 10 + sorte): 3,2%/1,6% com pity 45/75 e bônus de
		-- carga × sorte × pistola amortecidos (raiz, teto ×1,8). Tentativas em
		-- média: Lendário ~24 (Básica nv 1) a ~16 (bônus no teto); Mítico ~44 a ~31.
		captureBase = { Lendario = 0.032, Mitico = 0.016 },
		capturePity = { Lendario = 45, Mitico = 75 },
		bonusExponent = 0.5,
		maxBonus = 1.8,
		-- Raridades que só aparecem soltas como super raro (chances na loja).
		wildRarities = { "Lendario", "Mitico" },
		-- O super raro nasce com a dificuldade do bioma + isto (não é nível de slime).
		difficultyBonus = 3,
		-- Rodada 14: força da LUTA contra o raro selvagem, relativa à média dos
		-- normais do bioma (shared/Battle.rareWildScale): HP efetivo ×hpVsNormal e
		-- dano ×damageVsNormal. Antes ele era invencível para times normais (um
		-- Lendário da Clareira vencia times de Épicos 2-3★). A dificuldade fica na
		-- captura (4%/2%, pity 35/60), como pedido.
		fight = { hpVsNormal = 2.5, damageVsNormal = 1.5 },
	},
	biomes = {
		{
			id = "clareira",
			displayName = "Clareira",
			elementIds = { "Planta", "Normal", "Inseto" },
			encounterId = "selvagem_clareira",
			bossEncounterId = "",
			wildCount = 90,
			idleWildCount = 10,
			theme = "floresta",
			order = 1,
		},
		{
			id = "vulcao",
			displayName = "Vulcão",
			elementIds = { "Fogo", "Dragao" },
			encounterId = "selvagem_vulcao",
			bossEncounterId = "boss_vulcao",
			wildCount = 80,
			idleWildCount = 8,
			theme = "vulcao",
			order = 2,
		},
		{
			id = "pantano",
			displayName = "Pântano Alagado",
			elementIds = { "Agua", "Veneno" },
			encounterId = "selvagem_pantano",
			bossEncounterId = "boss_pantano",
			wildCount = 80,
			idleWildCount = 8,
			theme = "pantano",
			order = 3,
		},
		{
			id = "caverna",
			displayName = "Caverna de Cristal",
			elementIds = { "Pedra", "Terra", "Metal" },
			encounterId = "selvagem_caverna",
			bossEncounterId = "boss_caverna",
			wildCount = 80,
			idleWildCount = 8,
			theme = "caverna",
			order = 4,
		},
		{
			id = "geleira",
			displayName = "Geleira",
			elementIds = { "Gelo" },
			encounterId = "selvagem_geleira",
			bossEncounterId = "",
			wildCount = 70,
			idleWildCount = 7,
			theme = "gelo",
			order = 5,
		},
		{
			id = "planalto",
			displayName = "Planalto Elétrico",
			elementIds = { "Eletrico", "Voador" },
			encounterId = "selvagem_planalto",
			bossEncounterId = "",
			wildCount = 70,
			idleWildCount = 7,
			theme = "eletrico",
			order = 6,
		},
	} :: { BiomeDef },
}

return Hunting
