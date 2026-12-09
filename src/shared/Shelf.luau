--!strict

-- Regras da prateleira. O servidor aplica; os testes cobrem os códigos.

local Shelf = {}

function Shelf.upgradeCost(slotsNow: number, showcase: any): number
	-- Rodada 5: tabela de preços por slot (fallback: base × slots).
	local costs = showcase.upgradeCosts
	if type(costs) == "table" then
		local price = costs[slotsNow - showcase.baseSlots + 1]
		if type(price) == "number" then
			return price
		end
	end
	return showcase.upgradeBaseCost * slotsNow
end

function Shelf.gunUpgradeCost(gunLevel: number, gun: any): number
	return gun.upgradeBaseCost * gunLevel
end

local function findSlime(inventory: { any }, uid: string): any?
	for _, slime in inventory do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end

function Shelf.deny(data: any, slotIndex: number, uid: string): string?
	local slots = data.shelfSlots
	if
		type(slots) ~= "number"
		or slotIndex < 1
		or slotIndex > slots
		or slotIndex ~= math.floor(slotIndex)
	then
		return "bad_slot"
	end
	if type(data.shelf) ~= "table" then
		return "bad_slot"
	end
	if uid == "" then
		return nil
	end
	if type(uid) ~= "string" then
		return "missing"
	end
	local slime = findSlime(data.inventory, uid)
	if slime == nil then
		return "missing"
	end
	if slime.inFlask ~= true then
		return "not_in_flask"
	end
	for index, placed in data.shelf do
		if index ~= slotIndex and placed == uid then
			return "duplicate"
		end
	end
	return nil
end

return Shelf
