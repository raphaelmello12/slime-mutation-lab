--!strict

-- Rodada 7: EVENTOS SAZONAIS (sistema genérico; o primeiro é o Natal).
-- Regras puras em shared/Seasonal.luau; o SeasonalService liga/desliga sozinho
-- pela data (UTC) — fora do período tudo some sem republicar o jogo.
--
-- Testar no Studio: `forceInStudio = true` aqui, OU o atributo
-- `ForcarEventoSazonal = "natal"` no Workspace (só vale no Studio; nunca no servidor
-- publicado). O atributo "" desliga o forçado.
--
-- Moeda do evento (Flocos): ganha capturando, lutando e nas missões do evento;
-- gasta na Loja de Natal e para recuperar dias perdidos do calendário. Fica no
-- perfil depois do evento (data.events.natal.flocos), mas a loja fecha.
--
-- Nenhum slime do evento fica preso a Robux: todos saem de luta/captura, ovo de
-- Natal (Flocos), calendário ou chefe. O passe só dá mais Flocos e um cosmético.

export type SeasonalEvent = {
	id: string,
	displayName: string,
	-- {ano, mês, dia, hora, min, seg} em UTC (início e fim inclusivos).
	startUtc: { number },
	endUtc: { number },
	forceInStudio: boolean,
	[string]: any,
}

local Seasonal = {
	-- Segundos entre conferências da data no servidor.
	checkSeconds = 30,
	events = {
		{
			id = "natal",
			displayName = "Natal na Vila Nevada",
			startUtc = { 2026, 12, 15, 0, 0, 0 },
			endUtc = { 2027, 1, 6, 23, 59, 59 },
			forceInStudio = false,
			currency = { id = "flocos", displayName = "Flocos", icon = "❄" },
			badgeId = "natal_2026",
			-- Evento global que só sai durante o sazonal (Config/WorldEvents).
			worldEventId = "nevasca",

			-- Zona do evento (posição em WorldLayout.zones.vila_nevada). Entra no
			-- `biomesById` (lutas e XP), mas não em Hunting.biomes (Zonas/viagem).
			biome = {
				id = "vila_nevada",
				displayName = "Vila Nevada",
				elementIds = { "Gelo", "Fada", "Planta" },
				encounterId = "selvagem_natal",
				bossEncounterId = "boss_natal",
				wildCount = 24,
				idleWildCount = 5,
				theme = "natal",
				order = 90,
				-- XP como zona 1 e aberta desde o nível 1 (evento para todos).
				xpZone = 1,
				eventId = "natal",
			},

			-- Flocos por ação (antes dos multiplicadores).
			flocos = {
				wildWin = 1,
				-- Luta vencida dentro da Vila Nevada.
				wildWinEvent = 2,
				capture = 2,
				captureEvent = 5,
				bossWin = 25,
				trainerWin = 3,
				-- Passe de Natal multiplica (a Nevasca dobra via Config/WorldEvents).
				passMult = 1.5,
				-- Teto diário de Flocos vindos de luta/captura (missões e calendário
				-- não contam). ~3 h de jogo enchem o teto.
				dailyCap = 400,
			},

			-- Ovo de Natal (comprado com Flocos): choca na hora.
			egg = {
				loot = {
					{ slimeId = "evt_floquinho", weight = 40 },
					{ slimeId = "evt_biscoitinho", weight = 40 },
					{ slimeId = "evt_pinheirinho", weight = 15 },
					{ slimeId = "evt_sinetinho", weight = 4.5 },
					{ slimeId = "evt_estrelucia", weight = 0.5 },
				},
			},

			-- Loja de Natal. kind: cosmetic (uma vez), egg (repete), decor (uma vez,
			-- enfeite do seu laboratório).
			shop = {
				{ id = "gorro_natal", kind = "cosmetic", cost = 60 },
				{ id = "cachecol_natal", kind = "cosmetic", cost = 60 },
				{ id = "chifre_rena", kind = "cosmetic", cost = 120 },
				{ id = "sueter_natal", kind = "cosmetic", cost = 150 },
				-- Rodada 8 (regra de ouro): o cosmético do Passe de Natal também sai jogando.
				{ id = "manto_noel", kind = "cosmetic", cost = 600 },
				{ id = "ovo_natal", kind = "egg", cost = 80, displayName = "Ovo de Natal" },
				{ id = "arvore_lab", kind = "decor", cost = 100, displayName = "Árvore de Natal" },
				{ id = "guirlanda_lab", kind = "decor", cost = 40, displayName = "Guirlanda" },
				{
					id = "boneco_neve_lab",
					kind = "decor",
					cost = 70,
					displayName = "Boneco de Neve",
				},
				{
					id = "presentes_lab",
					kind = "decor",
					cost = 50,
					displayName = "Pilha de Presentes",
				},
				{ id = "luzes_lab", kind = "decor", cost = 60, displayName = "Luzinhas" },
			},

			-- Calendário do Advento: um presente por dia de 15/12 a 25/12 (11 dias).
			-- Dia perdido pode ser recuperado depois (enquanto o evento durar)
			-- pagando `recoverCost` Flocos. O de hoje é grátis.
			advent = {
				firstDay = { 2026, 12, 15 },
				recoverCost = 30,
				gifts = {
					{ coins = 500, flocos = 20 },
					{ charges = { carga_boa = 3 } },
					{ flocos = 40 },
					{ cosmeticId = "laco_natal" },
					{ coins = 1000, flocos = 20 },
					{ charges = { carga_super = 2 } },
					{ eggs = 1 },
					{ cosmeticId = "pisca_pisca" },
					{ flocos = 60 },
					{ cosmeticId = "estrela_natal", charges = { carga_super = 2 } },
					-- 25/12: presente especial.
					{
						slimeId = "evt_renilho",
						auraId = "aurora_natalina",
						cosmeticId = "rastro_neve",
						flocos = 100,
						special = true,
					},
				},
			},

			-- Missões do evento: `perDay` sorteadas do pool por dia (mesmo sorteio para
			-- todos, pela data). Dão Flocos.
			missions = {
				perDay = 3,
				pool = {
					{
						id = "evt_capturar_natal",
						text = "Capture {target} slimes de Natal",
						kind = "capture_event",
						target = 5,
						flocos = 40,
					},
					{
						id = "evt_lutas_vila",
						text = "Vença {target} lutas na Vila Nevada",
						kind = "battle_event",
						target = 15,
						flocos = 40,
					},
					{
						id = "evt_chefe",
						text = "Derrote o Monarca Natalino",
						kind = "boss_event",
						target = 1,
						flocos = 60,
					},
					{
						id = "evt_capturar",
						text = "Capture {target} slimes",
						kind = "capture",
						target = 10,
						flocos = 30,
					},
					{
						id = "evt_lutas",
						text = "Vença {target} lutas",
						kind = "battle_win",
						target = 20,
						flocos = 30,
					},
					{
						id = "evt_ovo",
						text = "Choque {target} Ovo de Natal",
						kind = "egg_event",
						target = 1,
						flocos = 25,
					},
				},
			},

			-- Passe de Natal (gamepass em Config/Monetization, id "passe_natal").
			passId = "passe_natal",

			-- Decoração automática (hub e laboratório) e neve leve no mapa todo.
			decor = { hubTree = true, labLights = true, snow = true },
		},
	} :: { SeasonalEvent },
}

return Seasonal
