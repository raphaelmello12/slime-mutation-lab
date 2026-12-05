--!strict

-- Regras de "pode chocar?" sem Roblox. O servidor é quem desconta a moeda.

export type EggCost = {
	cost: number,
	zoneId: string,
}

local HatchRules = {}

function HatchRules.hasZone(unlockedZones: { string }, zoneId: string): boolean
	return table.find(unlockedZones, zoneId) ~= nil
end

-- Devolve um código estável, ou nil quando a choca pode acontecer.
function HatchRules.deny(input: {
	coins: number,
	inventoryCount: number,
	maxSlots: number,
	unlockedZones: { string },
	egg: EggCost?,
	eggTokens: number?,
}): string?
	local egg = input.egg
	if egg == nil then
		return "unknown_egg"
	end
	if not HatchRules.hasZone(input.unlockedZones, egg.zoneId) then
		return "locked_zone"
	end
	if input.inventoryCount >= input.maxSlots then
		return "inventory_full"
	end
	local tokens = input.eggTokens
	if type(tokens) ~= "number" or tokens <= 0 then
		if input.coins < egg.cost then
			return "not_enough_coins"
		end
	end
	return nil
end

return HatchRules
