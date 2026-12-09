--!strict

-- kind "wild": slime selvagem de um bioma (Hunting.biomes). Capturável só em luta.
--   slimePool é a tabela de spawn do bioma (os super raros vêm por cima,
--   ver Hunting.superRare).
-- kind "boss": chefe gigante. NÃO é capturável: só dá drop. Fica num ponto fixo
--   do bioma e volta depois de `boss.respawnSeconds`.
-- coopPlayers > 1 marca o chefe como cooperativo; a luta com vários jogadores
-- ainda é um stub (veja CoopBoss). Solo usa o mesmo resolver.
-- slime_fada_04 é o drop mais raro e não está em ovo nem em produto pago.
-- Nenhum drop daqui é vendido por Robux (materiais e cosméticos de chefe são só de chefe).

export type DropDef = {
	id: string,
	displayName: string,
	kind: string,
	weight: number,
	luckExponent: number,
	amount: number?,
	chargeId: string?,
	capsuleId: string?,
	eggId: string?,
	slimeId: string?,
	cosmeticId: string?,
	catalystId: string?,
	materialId: string?,
	pityGroup: string?,
	pityAt: number?,
	-- Rodada 7: slime de drop que já vem com aura (ex.: Aurora Natalina).
	auraId: string?,
}

export type BossDef = {
	-- Tamanho do slime gigante em relação a um slime comum.
	scale: number,
	-- Cosméticos (ids de Cosmetics) usados como acessórios do chefe.
	accessories: { string },
	respawnSeconds: number,
	color: { number },
}

export type EncounterDef = {
	id: string,
	displayName: string,
	zoneId: string,
	kind: string,
	coopPlayers: number,
	-- Rodada 7: dificuldade do NPC (0 = neutro). Não é nível de slime.
	difficulty: number,
	slimePool: { { slimeId: string, weight: number } }?,
	elementId: string?,
	rarityId: string?,
	baseStats: {
		hp: number,
		atk: number,
		def: number,
		spAtk: number,
		spDef: number,
		spd: number,
	}?,
	boss: BossDef?,
	-- Rodada 7: XP fixo do chefe (sobrepõe bossPerZone × zona). Opcional.
	xp: number?,
	drops: { DropDef },
}

local function coins(id: string, weight: number, amount: number): DropDef
	return {
		id = id,
		displayName = `{amount} moedas`,
		kind = "currency",
		weight = weight,
		luckExponent = 0,
		amount = amount,
	}
end

local function charge(
	id: string,
	weight: number,
	chargeId: string,
	name: string,
	exp: number
): DropDef
	return {
		id = id,
		displayName = name,
		kind = "charge",
		weight = weight,
		luckExponent = exp,
		chargeId = chargeId,
		amount = 1,
	}
end

local function egg(id: string, weight: number, eggId: string, name: string): DropDef
	return {
		id = id,
		displayName = name,
		kind = "egg",
		weight = weight,
		luckExponent = 1,
		eggId = eggId,
		amount = 1,
	}
end

local function cosmetic(id: string, weight: number, cosmeticId: string, name: string): DropDef
	return {
		id = id,
		displayName = name,
		kind = "cosmetic",
		weight = weight,
		luckExponent = 2,
		cosmeticId = cosmeticId,
		amount = 1,
	}
end

local function material(id: string, weight: number, materialId: string, name: string): DropDef
	return {
		id = id,
		displayName = name,
		kind = "material",
		weight = weight,
		luckExponent = 1,
		materialId = materialId,
		amount = 1,
	}
end

local function wildDrops(prefix: string, coinAmount: number): { DropDef }
	return {
		coins(`{prefix}_moedas`, 700, coinAmount),
		charge(`{prefix}_carga`, 220, "carga_basica", "Carga de Contenção Básica", 0.5),
		egg(`{prefix}_ovo`, 60, "ovo_clareira", "Ovo da Clareira"),
	}
end

local function pool(list: { any }): { { slimeId: string, weight: number } }
	local out = {}
	for _, pair in list do
		table.insert(out, { slimeId = pair[1], weight = pair[2] })
	end
	return out
end

local clareiraDrops = wildDrops("clareira", 15)
table.insert(clareiraDrops, cosmetic("clareira_folhinha", 20, "folhinha", "Folhinha (cosmético)"))

local Encounters: { EncounterDef } = {
	-- Selvagens -----------------------------------------------------------------
	{
		id = "selvagem_clareira",
		displayName = "Selvagem da Clareira",
		zoneId = "clareira",
		kind = "wild",
		coopPlayers = 1,
		difficulty = 0,
		slimePool = pool({
			{ "slime_planta_01", 30 },
			{ "slime_planta_03", 30 },
			{ "slime_normal_01", 25 },
			{ "slime_normal_03", 20 },
			{ "slime_inseto_01", 25 },
			{ "slime_planta_02", 10 },
			{ "slime_normal_02", 8 },
			{ "slime_inseto_02", 6 },
			{ "slime_inseto_03", 2 },
		}),
		drops = clareiraDrops,
	},
	{
		id = "selvagem_vulcao",
		displayName = "Selvagem do Vulcão",
		zoneId = "vulcao",
		kind = "wild",
		coopPlayers = 1,
		difficulty = 2,
		slimePool = pool({
			{ "slime_fogo_01", 35 },
			{ "slime_fogo_03", 35 },
			{ "slime_fogo_02", 14 },
			{ "slime_dragao_01", 8 },
			{ "slime_dragao_02", 4 },
			{ "slime_dragao_03", 2 },
			{ "slime_fogo_04", 0.5 },
		}),
		drops = wildDrops("vulcao", 25),
	},
	{
		id = "selvagem_pantano",
		displayName = "Selvagem do Pântano",
		zoneId = "pantano",
		kind = "wild",
		coopPlayers = 1,
		difficulty = 2,
		slimePool = pool({
			{ "slime_agua_01", 35 },
			{ "slime_agua_03", 35 },
			{ "slime_agua_02", 14 },
			{ "slime_veneno_01", 12 },
			{ "slime_veneno_02", 5 },
			{ "slime_veneno_03", 2 },
			{ "slime_agua_04", 0.5 },
		}),
		drops = wildDrops("pantano", 25),
	},
	{
		id = "selvagem_caverna",
		displayName = "Selvagem da Caverna",
		zoneId = "caverna",
		kind = "wild",
		coopPlayers = 1,
		difficulty = 4,
		slimePool = pool({
			{ "slime_pedra_01", 35 },
			{ "slime_terra_01", 30 },
			{ "slime_pedra_02", 12 },
			{ "slime_terra_02", 10 },
			{ "slime_metal_01", 8 },
			{ "slime_pedra_03", 3 },
			{ "slime_terra_03", 3 },
		}),
		drops = wildDrops("caverna_selvagem", 40),
	},
	{
		id = "selvagem_geleira",
		displayName = "Selvagem da Geleira",
		zoneId = "geleira",
		kind = "wild",
		coopPlayers = 1,
		difficulty = 4,
		slimePool = pool({
			{ "slime_gelo_01", 40 },
			{ "slime_gelo_03", 40 },
			{ "slime_gelo_02", 15 },
			{ "slime_normal_01", 5 },
			{ "slime_gelo_04", 0.5 },
		}),
		drops = wildDrops("geleira", 40),
	},
	{
		id = "selvagem_planalto",
		displayName = "Selvagem do Planalto",
		zoneId = "planalto",
		kind = "wild",
		coopPlayers = 1,
		difficulty = 6,
		slimePool = pool({
			{ "slime_eletrico_01", 40 },
			{ "slime_eletrico_03", 35 },
			{ "slime_eletrico_02", 14 },
			{ "slime_voador_01", 12 },
			{ "slime_voador_02", 5 },
			{ "slime_voador_03", 2 },
		}),
		drops = wildDrops("planalto", 60),
	},
	-- Chefes (não capturáveis) ------------------------------------------------------
	{
		id = "boss_vulcao",
		displayName = "Rei Magma",
		zoneId = "vulcao",
		kind = "boss",
		coopPlayers = 4,
		difficulty = 4,
		elementId = "Fogo",
		rarityId = "Epico",
		baseStats = { hp = 500, atk = 13, def = 5, spAtk = 16, spDef = 6, spd = 6 },
		boss = {
			scale = 5,
			accessories = { "coroa_magma", "chifres_magma" },
			respawnSeconds = 180,
			color = { 255, 100, 50 },
		},
		drops = {
			coins("vulcao_boss_moedas", 520, 120),
			charge("vulcao_boss_boa", 200, "carga_boa", "Carga de Contenção Boa", 0.5),
			charge("vulcao_boss_super", 120, "carga_super", "Carga de Contenção Super", 1),
			material("vulcao_boss_nucleo", 100, "nucleo_magma", "Núcleo de Magma (material)"),
			cosmetic("vulcao_boss_coroa", 30, "coroa_magma", "Coroa de Magma (cosmético)"),
			cosmetic("vulcao_boss_chifres", 25, "chifres_magma", "Chifres de Magma (cosmético)"),
			charge("vulcao_boss_mestra", 5, "carga_mestra", "Carga de Contenção Mestra", 2),
		},
	},
	{
		id = "boss_pantano",
		displayName = "Matriarca do Lodo",
		zoneId = "pantano",
		kind = "boss",
		coopPlayers = 4,
		difficulty = 4,
		elementId = "Agua",
		rarityId = "Epico",
		-- Rodada 10 (balanço final): era hp 560/atk 11/def 7/spAtk 13/spDef 8. No nv 15–19
		-- (Raro até 1★) só o Raro de Veneno vencia: Água não tem Raro de Planta nem de
		-- Elétrico. Com -10% em tudo, 3 espécies de Raro 1★ vencem (tools/round10_tests).
		baseStats = { hp = 504, atk = 10, def = 6, spAtk = 12, spDef = 7, spd = 5 },
		boss = {
			scale = 5.5,
			accessories = { "chapeu_vitoria_regia", "oculos_redondos" },
			respawnSeconds = 180,
			color = { 70, 150, 200 },
		},
		drops = {
			coins("pantano_boss_moedas", 520, 120),
			charge("pantano_boss_boa", 200, "carga_boa", "Carga de Contenção Boa", 0.5),
			charge("pantano_boss_super", 120, "carga_super", "Carga de Contenção Super", 1),
			material("pantano_boss_perola", 100, "perola_lodo", "Pérola do Lodo (material)"),
			cosmetic(
				"pantano_boss_chapeu",
				35,
				"chapeu_vitoria_regia",
				"Chapéu Vitória-régia (cosmético)"
			),
			charge("pantano_boss_mestra", 5, "carga_mestra", "Carga de Contenção Mestra", 2),
		},
	},
	{
		id = "boss_caverna",
		displayName = "Guardião da Caverna",
		zoneId = "caverna",
		kind = "boss",
		coopPlayers = 4,
		difficulty = 6,
		elementId = "Pedra",
		rarityId = "Epico",
		baseStats = { hp = 620, atk = 16, def = 12, spAtk = 12, spDef = 7, spd = 4 },
		boss = {
			scale = 6,
			accessories = { "elmo_cristal", "armadura_pedra" },
			respawnSeconds = 240,
			color = { 150, 140, 125 },
		},
		drops = {
			coins("caverna_moedas", 480, 160),
			charge("caverna_carga_boa", 200, "carga_boa", "Carga de Contenção Boa", 0.5),
			charge("caverna_carga_super", 120, "carga_super", "Carga de Contenção Super", 1),
			egg("caverna_ovo", 60, "ovo_caverna", "Ovo da Caverna"),
			material("caverna_cristal", 80, "cristal_ancestral", "Cristal Ancestral (material)"),
			cosmetic("caverna_elmo", 25, "elmo_cristal", "Elmo de Cristal (cosmético)"),
			cosmetic("caverna_armadura", 20, "armadura_pedra", "Armadura de Pedra (cosmético)"),
			{
				id = "caverna_catalisador",
				displayName = "Catalisador de mutação",
				kind = "catalyst",
				weight = 30,
				luckExponent = 2,
				catalystId = "catalisador_mutacao",
				amount = 1,
				pityGroup = "catalisador_caverna",
				pityAt = 25,
			},
			charge("caverna_carga_mestra", 5, "carga_mestra", "Carga de Contenção Mestra", 2),
			{
				id = "caverna_exclusivo",
				displayName = "Celestina (slime exclusivo)",
				kind = "slime",
				weight = 10,
				luckExponent = 3,
				slimeId = "slime_fada_04",
				amount = 1,
				pityGroup = "exclusivo_caverna",
				-- Rodada 4: 40 → 150 (cópias de Mítico escassas por causa da fusão).
				pityAt = 150,
			},
		},
	},
	-- Rodada 7: evento de Natal (Vila Nevada). Só existem no mundo durante o
	-- evento (Config/Seasonal); fora dele ninguém nasce nem luta aqui.
	{
		id = "selvagem_natal",
		displayName = "Selvagem da Vila Nevada",
		zoneId = "vila_nevada",
		kind = "wild",
		coopPlayers = 1,
		difficulty = 0,
		slimePool = pool({
			{ "evt_floquinho", 36 },
			{ "evt_biscoitinho", 32 },
			{ "evt_pinheirinho", 16 },
			{ "slime_gelo_01", 8 },
			{ "evt_sinetinho", 6 },
			{ "evt_estrelucia", 1 },
		}),
		drops = wildDrops("natal", 30),
	},
	{
		id = "boss_natal",
		displayName = "Monarca Natalino",
		zoneId = "vila_nevada",
		kind = "boss",
		coopPlayers = 4,
		difficulty = 2,
		elementId = "Gelo",
		rarityId = "Epico",
		baseStats = { hp = 280, atk = 10, def = 6, spAtk = 12, spDef = 7, spd = 5 },
		boss = {
			scale = 5.5,
			accessories = { "coroa_natalina", "cachecol_natal" },
			respawnSeconds = 180,
			color = { 235, 245, 255 },
		},
		drops = {
			coins("natal_boss_moedas", 480, 150),
			charge("natal_boss_boa", 220, "carga_boa", "Carga de Contenção Boa", 0.5),
			charge("natal_boss_super", 110, "carga_super", "Carga de Contenção Super", 1),
			cosmetic("natal_boss_coroa", 40, "coroa_natalina", "Coroa Natalina (cosmético)"),
			{
				id = "natal_boss_estrelucia",
				displayName = "Estrelúcia (slime de Natal)",
				kind = "slime",
				weight = 20,
				luckExponent = 2,
				slimeId = "evt_estrelucia",
				amount = 1,
			},
			{
				id = "natal_boss_renilho",
				displayName = "Renilho com aura Aurora Natalina",
				kind = "slime",
				weight = 8,
				luckExponent = 3,
				slimeId = "evt_renilho",
				auraId = "aurora_natalina",
				amount = 1,
				pityGroup = "aurora_natalina",
				pityAt = 60,
			},
		},
	},
}

return Encounters
