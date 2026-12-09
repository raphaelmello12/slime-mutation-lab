--!strict

-- Cosméticos de slime: comprar com moedas, equipar por slot e montar o
-- "visual" que o cliente desenha (acompanhante, prateleira, luta, bolsa).
-- Puro (roda no Lune). Nada aqui mexe em atributo, renda ou captura.

local CosmeticRules = {}

-- Rodada 8: traje do personagem e conjuntos (CosmeticShop requer este módulo,
-- então o require é feito só na hora de usar).
local function pruneOutfit(data: any, config: any)
	local ok, className = pcall(function()
		return script.ClassName
	end)
	local shop = if ok and className == "ModuleScript"
		then require(script.Parent.CosmeticShop) :: any
		else (require :: any)("./CosmeticShop")
	shop.prune(data, config)
end

-- Rodada 8: + "corpo" (cor/estampa) e "efeito" (partículas).
CosmeticRules.SLOTS = { "cabeca", "rosto", "costas", "corpo", "rastro", "efeito" }

CosmeticRules.SLOT_NAMES = {
	cabeca = "Cabeça",
	rosto = "Rosto",
	costas = "Costas",
	corpo = "Corpo",
	rastro = "Rastro",
	efeito = "Efeito",
}

local function findSlime(data: any, uid: string): any?
	if type(data.inventory) ~= "table" then
		return nil
	end
	for _, slime in data.inventory do
		if slime.uid == uid then
			return slime
		end
	end
	-- Rodada 12: slime no Depósito mantém os cosméticos equipados.
	for _, slime in (if type(data.depot) == "table" then data.depot else {}) do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end

function CosmeticRules.owns(data: any, cosmeticId: string): boolean
	return type(data.cosmetics) == "table" and table.find(data.cosmetics, cosmeticId) ~= nil
end

-- Dá os itens (recibo ou drop). Já ter não duplica. Devolve quantos eram novos.
function CosmeticRules.grant(data: any, ids: { string }): number
	if type(data.cosmetics) ~= "table" then
		data.cosmetics = {}
	end
	local added = 0
	for _, id in ids do
		if table.find(data.cosmetics, id) == nil then
			table.insert(data.cosmetics, id)
			added += 1
		end
	end
	return added
end

-- Códigos: "unknown", "owned", "not_for_coins", "not_enough_coins".
function CosmeticRules.buyDeny(data: any, config: any, cosmeticId: any): string?
	if type(cosmeticId) ~= "string" then
		return "unknown"
	end
	local item = config.cosmeticsById[cosmeticId]
	if item == nil then
		return "unknown"
	end
	if CosmeticRules.owns(data, cosmeticId) then
		return "owned"
	end
	-- Rodada 8 (regra de ouro): todo item com preço em moedas se compra com
	-- moedas, mesmo os que também têm Robux. Temporada: CosmeticShop.buyDeny.
	if type(item.coins) ~= "number" or item.coins <= 0 then
		return "not_for_coins"
	end
	if type(data.coins) ~= "number" or data.coins < item.coins then
		return "not_enough_coins"
	end
	return nil
end

function CosmeticRules.buy(data: any, config: any, cosmeticId: string)
	local item = config.cosmeticsById[cosmeticId]
	data.coins -= item.coins
	CosmeticRules.grant(data, { cosmeticId })
end

-- `cosmeticId` "" tira o item do slot.
-- Códigos: "missing_slime", "bad_slot", "unknown", "not_owned", "wrong_slot".
function CosmeticRules.equipDeny(
	data: any,
	config: any,
	uid: any,
	slot: any,
	cosmeticId: any
): string?
	if type(uid) ~= "string" or findSlime(data, uid) == nil then
		return "missing_slime"
	end
	if type(slot) ~= "string" or table.find(CosmeticRules.SLOTS, slot) == nil then
		return "bad_slot"
	end
	if cosmeticId == "" then
		return nil
	end
	if type(cosmeticId) ~= "string" or config.cosmeticsById[cosmeticId] == nil then
		return "unknown"
	end
	if not CosmeticRules.owns(data, cosmeticId) then
		return "not_owned"
	end
	if config.cosmeticsById[cosmeticId].slot ~= slot then
		return "wrong_slot"
	end
	return nil
end

function CosmeticRules.equip(data: any, uid: string, slot: string, cosmeticId: string)
	if type(data.equipped) ~= "table" then
		data.equipped = {}
	end
	local entry = data.equipped[uid]
	if type(entry) ~= "table" then
		entry = {}
		data.equipped[uid] = entry
	end
	if cosmeticId == "" then
		entry[slot] = nil
	else
		entry[slot] = cosmeticId
	end
	if next(entry) == nil then
		data.equipped[uid] = nil
	end
end

function CosmeticRules.equippedFor(data: any, uid: string): { [string]: string }
	local result: { [string]: string } = {}
	local entry = if type(data.equipped) == "table" then data.equipped[uid] else nil
	if type(entry) == "table" then
		for slot, id in entry do
			if type(slot) == "string" and type(id) == "string" then
				result[slot] = id
			end
		end
	end
	return result
end

-- Tira o que não vale mais: slime liberado, item que não tem, slot errado.
function CosmeticRules.prune(data: any, config: any)
	if type(data.cosmetics) ~= "table" then
		data.cosmetics = {}
	end
	local owned: { string } = {}
	for _, id in data.cosmetics do
		if type(id) == "string" and table.find(owned, id) == nil then
			table.insert(owned, id)
		end
	end
	data.cosmetics = owned
	if type(data.equipped) ~= "table" then
		data.equipped = {}
		pruneOutfit(data, config)
		return
	end
	local kept: { [string]: any } = {}
	for uid, entry in data.equipped do
		if type(uid) == "string" and type(entry) == "table" and findSlime(data, uid) ~= nil then
			local clean: { [string]: string } = {}
			for slot, id in entry do
				local item = if type(id) == "string" then config.cosmeticsById[id] else nil
				if item ~= nil and item.slot == slot and table.find(owned, id) ~= nil then
					clean[slot] = id
				end
			end
			if next(clean) ~= nil then
				kept[uid] = clean
			end
		end
	end
	data.equipped = kept
	pruneOutfit(data, config)
end

-- Acessórios padrão da espécie (Config/EventSlimes.defaultCosmetics) nos slots
-- que `equipped` (slot → id) deixou livres.
function CosmeticRules.defaultsFor(
	config: any,
	slimeId: string,
	equipped: { [string]: string }?
): { string }
	local definition = config.slimesById[slimeId]
	local list: { string } = {}
	if definition == nil or type(definition.defaultCosmetics) ~= "table" then
		return list
	end
	local taken = equipped or {}
	for _, id in definition.defaultCosmetics do
		local item = config.cosmeticsById[id]
		if item ~= nil and taken[item.slot] == nil then
			table.insert(list, id)
		end
	end
	return list
end

-- O que o cliente precisa para desenhar o slime (pequeno, vai em atributo).
function CosmeticRules.visual(slime: any, data: any, config: any): any
	local definition = config.slimesById[slime.slimeId]
	local rarityId = if definition ~= nil then definition.rarityId else ""
	local rarityAura = config.rarityAurasByRarity[rarityId]
	local equipped = CosmeticRules.equippedFor(data, slime.uid)
	local cosmetics: { string } = {}
	for _, slot in CosmeticRules.SLOTS do
		local id = equipped[slot]
		if id ~= nil then
			table.insert(cosmetics, id)
		end
	end
	-- Rodada 7: espécie de evento já vem com acessório (gorro, cachecol...), que
	-- some se o jogador equipar outro item no mesmo slot.
	for _, id in CosmeticRules.defaultsFor(config, slime.slimeId, equipped) do
		table.insert(cosmetics, id)
	end
	-- Mutação que aparece no corpo: a de maior rank (igual à renda e ao Poder).
	local mutationId = ""
	local bestRank = -math.huge
	if type(slime.mutations) == "table" then
		for _, id in slime.mutations do
			local mutation = config.mutationsById[id]
			if mutation ~= nil and (mutation.rank or 0) > bestRank then
				bestRank = mutation.rank or 0
				mutationId = id
			end
		end
	end
	return {
		uid = slime.uid,
		slimeId = slime.slimeId,
		elementId = if definition ~= nil then definition.elementId else "",
		rarityId = rarityId,
		stars = if type(slime.stars) == "number" then slime.stars else 0,
		mutationId = mutationId,
		auraId = if type(slime.auraId) == "string" then slime.auraId else "",
		rarityAuraId = if rarityAura ~= nil then rarityAura.id else "",
		cosmetics = cosmetics,
	}
end

return CosmeticRules
