--!strict

-- Liberar um slime do laboratório. Puro; o servidor confirma e grava.
-- O slime sai também da prateleira (o slot fica vazio) e do time.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Breeding = loadSibling("Breeding")

local Inventory = {}

function Inventory.indexOf(inventory: { any }, uid: string): number?
	for index, slime in inventory do
		if slime.uid == uid then
			return index
		end
	end
	return nil
end

-- Devolve (código de recusa ou nil, slime removido).
-- Códigos: "missing", "last_slime", "incubating" (pai de ovo na incubadora).
function Inventory.release(data: any, uid: any): (string?, any)
	if type(uid) ~= "string" or uid == "" then
		return "missing", nil
	end
	local index = Inventory.indexOf(data.inventory, uid)
	if index == nil then
		return "missing", nil
	end
	if #data.inventory <= 1 then
		return "last_slime", nil
	end
	if Breeding.isIncubating(data, uid) then
		return "incubating", nil
	end
	local removed = table.remove(data.inventory, index)
	if type(data.shelf) == "table" then
		for slot, placed in data.shelf do
			if placed == uid then
				data.shelf[slot] = ""
			end
		end
	end
	if type(data.team) == "table" then
		local teamIndex = table.find(data.team, uid)
		while teamIndex ~= nil do
			table.remove(data.team, teamIndex)
			teamIndex = table.find(data.team, uid)
		end
	end
	return nil, removed
end

return Inventory
