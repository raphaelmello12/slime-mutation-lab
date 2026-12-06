--!strict

-- Monta os mapas id → definição. Puro, para o servidor e para os testes no Lune.

export type IdList = { { id: string } }

local Index = {}

function Index.byId(list: { any }, label: string): { [string]: any }
	local map: { [string]: any } = {}
	for _, item in list do
		local id = item.id
		if type(id) ~= "string" or id == "" then
			error(`{label} com id inválido`, 2)
		end
		if map[id] ~= nil then
			error(`{label} duplicado: "{id}"`, 2)
		end
		map[id] = item
	end
	return map
end

-- Chave sem ordem para um par de elementos ("Agua|Fogo" == "Fogo|Agua").
function Index.pairKey(a: string, b: string): string
	if a > b then
		a, b = b, a
	end
	return `{a}|{b}`
end

function Index.build(parts: {
	Rarities: { any },
	Mutations: { any },
	Elements: { any },
	Zones: { any },
	Slimes: { any },
	Eggs: { any },
	Auras: { any },
	Charges: { any },
	Encounters: { any },
	DevProducts: { any },
	TypeChart: any,
	Combat: any,
	Gun: any,
	Showcase: any,
	Hunting: any?,
	Tutorial: any?,
	Cosmetics: { any }?,
	CosmeticCatalog: any?,
	RarityAuras: { any }?,
	Skills: any?,
	Fusion: any?,
	Pacing: any?,
	SlimeLooks: any?,
	Mutants: { any }?,
	Breeding: any?,
	Trading: any?,
	Flasks: any?,
	WorldEvents: any?,
	Nicknames: any?,
	Potential: any?,
	Missions: any?,
	DexRewards: any?,
	Trainers: any?,
	Monetization: any?,
	Badges: any?,
	Leaderboards: any?,
	Audio: any?,
	PlayerLevel: any?,
	EventSlimes: { any }?,
	Seasonal: any?,
	ApexSlimes: { any }?,
	EggTiers: any?,
	RarityStyle: any?,
	Selling: any?,
	Reroll: any?,
	Policy: any?,
	Engagement: any?,
	LabUpgrades: any?,
	Shop: any?,
	Storage: any?,
	Economy: any?,
}): any
	-- Os quatro últimos são opcionais para os testes montarem configs parciais.
	local hunting = parts.Hunting or { biomes = {} }
	local cosmetics = parts.Cosmetics or {}
	-- Rodada 8: catálogo de cosméticos. Itens de slime entram em `Cosmetics`;
	-- trajes/skins em `Outfits`; os dois em `cosmeticsById`; produtos Robux do
	-- catálogo (ids em Config/CosmeticProductIds) somam em `DevProducts`.
	local catalog = parts.CosmeticCatalog
	local outfits: { any } = if catalog ~= nil then catalog.outfits else {}
	local devProducts: { any } = parts.DevProducts
	if catalog ~= nil then
		cosmetics = table.clone(cosmetics)
		for _, item in catalog.slimeItems do
			table.insert(cosmetics, item)
		end
		devProducts = table.clone(parts.DevProducts)
		for _, product in catalog.products do
			table.insert(devProducts, product)
		end
	end
	local allCosmetics: { any } = table.clone(cosmetics)
	for _, item in outfits do
		table.insert(allCosmetics, item)
	end
	local rarityAuras = parts.RarityAuras or {}
	local rarityAurasByRarity: { [string]: any } = {}
	for _, aura in rarityAuras do
		rarityAurasByRarity[aura.rarityId] = aura
	end
	local skills = parts.Skills or { list = {}, statuses = {}, unlock = {}, basePower = 40 }
	-- elementId → { basic = def, strong = def, utility = def }
	local skillsByElement: { [string]: { [string]: any } } = {}
	for _, skill in skills.list do
		local kit = skillsByElement[skill.elementId]
		if kit == nil then
			kit = {}
			skillsByElement[skill.elementId] = kit
		end
		kit[skill.kind] = skill
	end
	-- Rodada 5: mutantes entram em slimesById/AllSlimes, mas NÃO em `Slimes`
	-- (ovos, biomas e super raros continuam iterando só os 72 base).
	local mutants = parts.Mutants or {}
	local allSlimes: { any } = table.clone(parts.Slimes)
	local mutantsByPair: { [string]: any } = {}
	for _, mutant in mutants do
		table.insert(allSlimes, mutant)
		local parents = mutant.parents
		if type(parents) == "table" and #parents == 2 then
			mutantsByPair[Index.pairKey(parents[1], parents[2])] = mutant
		end
	end
	-- Rodada 8: Lendário/Mítico "ápice" de cada elemento (fora de `Slimes`, que
	-- continua com os 72 base; entram em AllSlimes e no super raro).
	local apexSlimes = parts.ApexSlimes or {}
	for _, apex in apexSlimes do
		table.insert(allSlimes, apex)
	end
	-- Rodada 7: espécies de evento sazonal também só em slimesById/AllSlimes.
	local eventSlimes = parts.EventSlimes or {}
	for _, eventSlime in eventSlimes do
		table.insert(allSlimes, eventSlime)
	end
	-- Rodada 7: biomas de evento entram em biomesById (lutas, XP), mas não em
	-- Hunting.biomes (painel Zonas, viagem e montagem fixa do mundo).
	local seasonal = parts.Seasonal or { events = {} }
	local allBiomes: { any } = table.clone(hunting.biomes)
	for _, event in seasonal.events do
		if type(event.biome) == "table" then
			table.insert(allBiomes, event.biome)
		end
	end
	return {
		-- Rodada 8.
		ApexSlimes = apexSlimes,
		EggTiers = parts.EggTiers,
		RarityStyle = parts.RarityStyle,
		Selling = parts.Selling,
		Reroll = parts.Reroll,
		Policy = parts.Policy,
		-- Rodada 10.
		Engagement = parts.Engagement,
		LabUpgrades = parts.LabUpgrades,
		Shop = parts.Shop,
		-- Rodada 12: espaço (vagas por nível, Depósito).
		Storage = parts.Storage or {},
		-- Rodada 13: moedas por nível e mercado de cargas.
		Economy = parts.Economy or {},
		Mutants = mutants,
		EventSlimes = eventSlimes,
		Seasonal = seasonal,
		seasonalById = Index.byId(seasonal.events, "Evento sazonal"),
		AllSlimes = allSlimes,
		mutantsByPair = mutantsByPair,
		Breeding = parts.Breeding or {},
		Trading = parts.Trading or {},
		Flasks = parts.Flasks or {},
		WorldEvents = parts.WorldEvents or { events = {} },
		Nicknames = parts.Nicknames or { maxLength = 20, cooldownSeconds = 10 },
		Potential = parts.Potential or {},
		Missions = parts.Missions or { daily = {}, weekly = {}, login = {} },
		DexRewards = parts.DexRewards or {},
		Trainers = parts.Trainers or {},
		Monetization = parts.Monetization or { gamePasses = {}, codes = {} },
		Badges = parts.Badges or {},
		Leaderboards = parts.Leaderboards or { boards = {} },
		-- Rodada 7: nível do jogador.
		PlayerLevel = parts.PlayerLevel,
		Audio = parts.Audio or { music = { soundId = 0, volume = 0 }, effects = { volume = 0 } },
		trainersById = Index.byId(parts.Trainers or {}, "Treinador"),
		gamePassesById = Index.byId(
			(parts.Monetization or { gamePasses = {} }).gamePasses or {},
			"Gamepass"
		),
		badgesById = Index.byId(parts.Badges or {}, "Insígnia"),
		Rarities = parts.Rarities,
		Mutations = parts.Mutations,
		Elements = parts.Elements,
		Zones = parts.Zones,
		Slimes = parts.Slimes,
		Eggs = parts.Eggs,
		Auras = parts.Auras,
		Charges = parts.Charges,
		Encounters = parts.Encounters,
		DevProducts = devProducts,
		CosmeticCatalog = catalog,
		Outfits = outfits,
		TypeChart = parts.TypeChart,
		Combat = parts.Combat,
		Gun = parts.Gun,
		Showcase = parts.Showcase,
		Hunting = hunting,
		Tutorial = parts.Tutorial or { choices = {} },
		Cosmetics = cosmetics,
		RarityAuras = rarityAuras,
		Skills = skills,
		Fusion = parts.Fusion or { maxStars = 5, byRarity = {}, robuxBrackets = {} },
		Pacing = parts.Pacing or {},
		SlimeLooks = parts.SlimeLooks or {},
		skillsById = Index.byId(skills.list, "Golpe"),
		skillsByElement = skillsByElement,
		biomesById = Index.byId(allBiomes, "Bioma"),
		cosmeticsById = Index.byId(allCosmetics, "Cosmético"),
		rarityAurasByRarity = rarityAurasByRarity,
		raritiesById = Index.byId(parts.Rarities, "Raridade"),
		mutationsById = Index.byId(parts.Mutations, "Mutação"),
		elementsById = Index.byId(parts.Elements, "Elemento"),
		zonesById = Index.byId(parts.Zones, "Zona"),
		slimesById = Index.byId(allSlimes, "Slime"),
		eggsById = Index.byId(parts.Eggs, "Ovo"),
		aurasById = Index.byId(parts.Auras, "Aura"),
		chargesById = Index.byId(parts.Charges, "Carga"),
		encountersById = Index.byId(parts.Encounters, "Encontro"),
		devProductsById = Index.byId(devProducts, "Produto"),
	}
end

return Index
