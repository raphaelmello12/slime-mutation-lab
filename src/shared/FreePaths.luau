--!strict

-- Rodada 8 (parte 0.1): REGRA DE OURO. Tudo que sai de uma compra com Robux
-- (dev product ou gamepass) também precisa sair de graça jogando. Puro (Lune);
-- tools/round8_tests chama `violations` e falha se a lista não vier vazia.
--
-- Fontes grátis olhadas: tabelas de spawn, drops de luta/chefe, ovos grátis
-- (Básico, Bioma, Chefe), super raros, mutação, evento sazonal (loja de Flocos,
-- calendário, missões, ovo), missões e login, Slimedex, códigos e grupo,
-- cosméticos com preço em moedas ou `freeSource`.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local EggRules = loadSibling("EggRules")
local Reroll = loadSibling("Reroll")
local Compliance = loadSibling("Compliance")

local FreePaths = {}

export type Sets = {
	slimes: { [string]: boolean },
	cosmetics: { [string]: boolean },
	auras: { [string]: boolean },
	charges: { [string]: boolean },
}

local function newSets(): Sets
	return { slimes = {}, cosmetics = {}, auras = {}, charges = {} }
end

-- Varre uma tabela de recompensas atrás de cosmeticId / slimeId / auraId /
-- chargeId / charges = {id = n} e itens de loja { kind = "cosmetic", id }.
local function walk(value: any, sets: Sets, seen: { [any]: boolean })
	if type(value) ~= "table" or seen[value] then
		return
	end
	seen[value] = true
	for key, item in value do
		if key == "cosmeticId" and type(item) == "string" and item ~= "" then
			sets.cosmetics[item] = true
		elseif key == "slimeId" and type(item) == "string" then
			sets.slimes[item] = true
		elseif key == "auraId" and type(item) == "string" and item ~= "" then
			sets.auras[item] = true
		elseif key == "chargeId" and type(item) == "string" then
			sets.charges[item] = true
		elseif key == "charges" and type(item) == "table" then
			for chargeId in item do
				if type(chargeId) == "string" then
					sets.charges[chargeId] = true
				end
			end
		end
		walk(item, sets, seen)
	end
	if value.kind == "cosmetic" and type(value.id) == "string" and value.cosmeticId == nil then
		sets.cosmetics[value.id] = true
	end
end

local FREE_COSMETIC_SOURCES = { chefe = true, drop = true, loja = true, dex = true, evento = true }

function FreePaths.free(config: any): Sets
	local sets = newSets()
	local seen = {}
	for _, list in
		{
			config.Encounters,
			config.Seasonal,
			config.Missions,
			config.DexRewards,
			config.Trainers,
			(config.Monetization or {}).codes,
			(config.Monetization or {}).group,
		}
	do
		walk(list, sets, seen)
	end
	-- Ovos grátis (o Ovo de Chefe tem o pool global = o mesmo do Premium).
	for tierId, tier in config.EggTiers.tiers do
		if tier.paid ~= true then
			if tier.pool == "global" then
				for _, entry in EggRules.pool(config, tierId, nil) do
					sets.slimes[entry.slimeId] = true
				end
			else
				for _, biome in config.Hunting.biomes do
					for _, entry in EggRules.pool(config, tierId, biome.id) do
						sets.slimes[entry.slimeId] = true
					end
				end
			end
			if (tier.auraChance or 0) > 0 then
				for auraId in config.EggTiers.auraWeights do
					sets.auras[auraId] = true
				end
			end
		end
	end
	-- Super raros (base + ápice, menos os exclusivos) e mutantes (mutação).
	local excludedSuper = (config.Hunting.superRare or {}).excludeSlimeIds or {}
	local rarityWeights = (config.Hunting.superRare or {}).rarityWeights or {}
	for _, list in { config.Slimes, config.ApexSlimes or {} } do
		for _, def in list do
			if rarityWeights[def.rarityId] ~= nil and table.find(excludedSuper, def.id) == nil then
				sets.slimes[def.id] = true
			end
		end
	end
	for _, mutant in config.Mutants or {} do
		sets.slimes[mutant.id] = true
	end
	for auraId in config.Breeding.auraWeights or {} do
		sets.auras[auraId] = true
	end
	-- Cargas compráveis com moedas (e as auras que elas dão).
	for _, charge in config.Charges do
		if (charge.softCost or 0) > 0 then
			sets.charges[charge.id] = true
		end
	end
	for _, charge in config.Charges do
		if sets.charges[charge.id] and charge.auraId ~= "" then
			sets.auras[charge.auraId] = true
		end
	end
	-- Cosméticos com caminho grátis declarado (rodada 8: + trajes e skins).
	local everyCosmetic = table.clone(config.Cosmetics)
	for _, item in config.Outfits or {} do
		table.insert(everyCosmetic, item)
	end
	for _, item in everyCosmetic do
		if
			(type(item.coins) == "number" and item.coins > 0)
			or type(item.freeSource) == "table"
			or (FREE_COSMETIC_SOURCES[item.source] == true and item.source ~= "loja")
		then
			sets.cosmetics[item.id] = true
		end
	end
	-- Trilhas da Slimedex (rastro_dex_<elemento>).
	local prefix = (config.DexRewards or {}).cosmeticPrefix
	if type(prefix) == "string" then
		for _, element in config.Elements do
			sets.cosmetics[prefix .. string.lower(element.id)] = true
		end
	end
	return sets
end

function FreePaths.paid(config: any): Sets
	local sets = newSets()
	for _, product in config.DevProducts do
		for _, grant in product.grants or {} do
			sets.charges[grant.chargeId] = true
		end
		for _, id in product.cosmeticIds or {} do
			sets.cosmetics[id] = true
		end
		if type(product.premiumEggs) == "number" and product.premiumEggs > 0 then
			for _, entry in EggRules.pool(config, "premium", nil) do
				sets.slimes[entry.slimeId] = true
			end
			for auraId in config.EggTiers.auraWeights do
				sets.auras[auraId] = true
			end
		end
		if product.rerollCredit == true then
			for rarityId, enabled in config.Reroll.rarities do
				if enabled then
					for _, slimeId in Reroll.equivalents(config, rarityId) do
						sets.slimes[slimeId] = true
					end
				end
			end
		end
		if product.directSlimeCredit == true then
			local pool = EggRules.pool(config, "chefe", nil)
			for _, slimeId in Compliance.directSlimeChoices(config, pool) do
				sets.slimes[slimeId] = true
			end
		end
	end
	for _, pass in (config.Monetization or {}).gamePasses or {} do
		if type(pass.cosmeticId) == "string" then
			sets.cosmetics[pass.cosmeticId] = true
		end
		if type(pass.slimeId) == "string" then
			sets.slimes[pass.slimeId] = true
		end
	end
	-- Cargas pagas dão a aura da carga.
	for _, charge in config.Charges do
		if sets.charges[charge.id] and charge.auraId ~= "" then
			sets.auras[charge.auraId] = true
		end
	end
	-- Cosméticos com preço em Robux (rodada 8: + trajes e skins).
	for _, list in { config.Cosmetics, config.Outfits or {} } do
		for _, item in list do
			if type(item.productKey) == "string" and item.productKey ~= "" then
				sets.cosmetics[item.id] = true
			end
		end
	end
	return sets
end

-- Rodada 8: só os cosméticos (slime, traje, skin, pacotes, passes).
function FreePaths.cosmeticViolations(config: any): { string }
	local list = {}
	for _, problem in FreePaths.violations(config) do
		if string.sub(problem, 1, 10) == "cosmetics:" then
			table.insert(list, problem)
		end
	end
	return list
end

-- Lista legível do que é pago e NÃO tem caminho grátis (vazia = ok).
function FreePaths.violations(config: any): { string }
	local free = FreePaths.free(config)
	local paid = FreePaths.paid(config)
	local problems = {}
	for _, kind in { "slimes", "cosmetics", "auras", "charges" } do
		for id in (paid :: any)[kind] do
			if not (free :: any)[kind][id] then
				table.insert(problems, `{kind}:{id}`)
			end
		end
	end
	table.sort(problems)
	return problems
end

return FreePaths
