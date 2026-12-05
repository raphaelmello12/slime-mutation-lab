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
}): any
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
