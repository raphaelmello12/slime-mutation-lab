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
	RarityAuras: { any }?,
	Skills: any?,
	Fusion: any?,
	Pacing: any?,
	SlimeLooks: any?,
}): any
	-- Os quatro últimos são opcionais para os testes montarem configs parciais.
	local hunting = parts.Hunting or { biomes = {} }
	local cosmetics = parts.Cosmetics or {}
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
	return {
		Rarities = parts.Rarities,
		Mutations = parts.Mutations,
		Elements = parts.Elements,
		Zones = parts.Zones,
		Slimes = parts.Slimes,
		Eggs = parts.Eggs,
		Auras = parts.Auras,
		Charges = parts.Charges,
		Encounters = parts.Encounters,
		DevProducts = parts.DevProducts,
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
		biomesById = Index.byId(hunting.biomes, "Bioma"),
		cosmeticsById = Index.byId(cosmetics, "Cosmético"),
		rarityAurasByRarity = rarityAurasByRarity,
		raritiesById = Index.byId(parts.Rarities, "Raridade"),
		mutationsById = Index.byId(parts.Mutations, "Mutação"),
		elementsById = Index.byId(parts.Elements, "Elemento"),
		zonesById = Index.byId(parts.Zones, "Zona"),
		slimesById = Index.byId(parts.Slimes, "Slime"),
		eggsById = Index.byId(parts.Eggs, "Ovo"),
		aurasById = Index.byId(parts.Auras, "Aura"),
		chargesById = Index.byId(parts.Charges, "Carga"),
		encountersById = Index.byId(parts.Encounters, "Encontro"),
		devProductsById = Index.byId(parts.DevProducts, "Produto"),
	}
end

return Index
