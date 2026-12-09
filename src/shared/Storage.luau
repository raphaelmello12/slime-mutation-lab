--!strict

-- Rodada 12: laboratório x Depósito e o limite de slimes. Puro (Lune).
-- Números em Config/Storage.

local Storage = {}

local function list(data: any, key: string): { any }
	if type(data[key]) ~= "table" then
		data[key] = {}
	end
	return data[key]
end

-- Vagas extras que o nível dá.
function Storage.levelSlots(config: any, level: number): number
	local rules = (config.Storage or {}).levelSlots
	if type(rules) ~= "table" then
		return 0
	end
	local steps = math.floor(math.max(0, level) / math.max(1, rules.every or 1))
	return math.clamp(steps * (rules.amount or 1), 0, rules.maxBonus or 0)
end

-- Aplica no save as vagas do nível (só a diferença; idempotente).
-- `data.levelSlots` guarda quanto já foi somado em `maxSlots`.
function Storage.syncLevelSlots(data: any, config: any, level: number): number
	local target = Storage.levelSlots(config, level)
	local given = if type(data.levelSlots) == "number" then data.levelSlots else 0
	if target > given then
		data.maxSlots = (tonumber(data.maxSlots) or 0) + (target - given)
		data.levelSlots = target
		return target - given
	end
	return 0
end

function Storage.depotMax(config: any): number
	return (config.Storage or {}).depotSlots or 0
end

function Storage.used(data: any): number
	return if type(data.inventory) == "table" then #data.inventory else 0
end

function Storage.depotUsed(data: any): number
	return if type(data.depot) == "table" then #data.depot else 0
end

function Storage.isFull(data: any): boolean
	return Storage.used(data) >= (tonumber(data.maxSlots) or 0)
end

-- "ok" | "near" | "full" (cor do contador "Slimes x/y").
function Storage.fillState(config: any, used: number, max: number): string
	if used >= max then
		return "full"
	end
	if max - used <= ((config.Storage or {}).nearFree or 3) then
		return "near"
	end
	return "ok"
end

-- Onde um slime novo de captura entra: "inventory", "depot" ou nil (os dois cheios).
function Storage.captureTarget(data: any, config: any): string?
	if not Storage.isFull(data) then
		return "inventory"
	end
	if Storage.depotUsed(data) < Storage.depotMax(config) then
		return "depot"
	end
	return nil
end

-- Guarda um slime novo onde couber. Devolve o destino (ou nil sem espaço).
function Storage.addNew(data: any, config: any, slime: any): string?
	local target = Storage.captureTarget(data, config)
	if target == "inventory" then
		table.insert(list(data, "inventory"), slime)
	elseif target == "depot" then
		slime.inFlask = false
		table.insert(list(data, "depot"), slime)
	end
	return target
end

local function indexOf(items: { any }, uid: string): number?
	for index, slime in items do
		if slime.uid == uid then
			return index
		end
	end
	return nil
end

function Storage.findAnywhere(data: any, uid: any): (any?, string?)
	if type(uid) ~= "string" then
		return nil, nil
	end
	for _, key in { "inventory", "depot" } do
		local items = data[key]
		if type(items) == "table" then
			local index = indexOf(items, uid)
			if index ~= nil then
				return items[index], key
			end
		end
	end
	return nil, nil
end

local function cleanUids(uids: any, maxCount: number): { string }?
	if type(uids) ~= "table" or #uids == 0 or #uids > maxCount then
		return nil
	end
	local seen: { [string]: boolean } = {}
	for _, uid in uids do
		if type(uid) ~= "string" or seen[uid] then
			return nil
		end
		seen[uid] = true
	end
	return uids
end

-- Laboratório → Depósito. Códigos: "bad", "missing", "team", "last_slime",
-- "trading", "incubating", "depot_full".
-- `blocked(uid)` (opcional) devolve um código para slime em troca/incubadora.
function Storage.depositDeny(
	data: any,
	config: any,
	uids: any,
	fighters: { string },
	blocked: ((string) -> string?)?
): string?
	local clean = cleanUids(uids, 100)
	if clean == nil then
		return "bad"
	end
	for _, uid in clean do
		if indexOf(list(data, "inventory"), uid) == nil then
			return "missing"
		end
		if table.find(fighters, uid) ~= nil then
			return "team"
		end
		if blocked ~= nil then
			local code = blocked(uid)
			if code ~= nil then
				return code
			end
		end
	end
	if Storage.used(data) - #clean < 1 then
		return "last_slime"
	end
	if Storage.depotUsed(data) + #clean > Storage.depotMax(config) then
		return "depot_full"
	end
	return nil
end

function Storage.deposit(data: any, uids: { string }): number
	local moving: { [string]: boolean } = {}
	for _, uid in uids do
		moving[uid] = true
	end
	local kept = {}
	local depot = list(data, "depot")
	for _, slime in list(data, "inventory") do
		if moving[slime.uid] then
			slime.inFlask = false
			table.insert(depot, slime)
		else
			table.insert(kept, slime)
		end
	end
	local moved = #data.inventory - #kept
	data.inventory = kept
	if type(data.shelf) == "table" then
		for slot, placed in data.shelf do
			if moving[placed] then
				data.shelf[slot] = ""
			end
		end
	end
	if type(data.team) == "table" then
		local team = {}
		for _, uid in data.team do
			if not moving[uid] then
				table.insert(team, uid)
			end
		end
		data.team = team
	end
	return moved
end

-- Depósito → laboratório. Códigos: "bad", "missing", "full".
function Storage.withdrawDeny(data: any, uids: any): string?
	local clean = cleanUids(uids, 100)
	if clean == nil then
		return "bad"
	end
	for _, uid in clean do
		if indexOf(list(data, "depot"), uid) == nil then
			return "missing"
		end
	end
	if Storage.used(data) + #clean > (tonumber(data.maxSlots) or 0) then
		return "full"
	end
	return nil
end

function Storage.withdraw(data: any, uids: { string }): number
	local moving: { [string]: boolean } = {}
	for _, uid in uids do
		moving[uid] = true
	end
	local kept = {}
	local inventory = list(data, "inventory")
	local moved = 0
	for _, slime in list(data, "depot") do
		if moving[slime.uid] then
			slime.inFlask = true
			table.insert(inventory, slime)
			moved += 1
		else
			table.insert(kept, slime)
		end
	end
	data.depot = kept
	return moved
end

-- Tira slimes (vendidos/soltos) do laboratório E do Depósito, da prateleira, do
-- time e dos cosméticos equipados. Devolve quantos saíram.
function Storage.removeMany(data: any, uids: { string }): number
	local removing: { [string]: boolean } = {}
	for _, uid in uids do
		removing[uid] = true
	end
	local removed = 0
	for _, key in { "inventory", "depot" } do
		local kept = {}
		for _, slime in list(data, key) do
			if removing[slime.uid] then
				removed += 1
			else
				table.insert(kept, slime)
			end
		end
		data[key] = kept
	end
	if type(data.shelf) == "table" then
		for slot, placed in data.shelf do
			if removing[placed] then
				data.shelf[slot] = ""
			end
		end
	end
	if type(data.team) == "table" then
		local team = {}
		for _, uid in data.team do
			if not removing[uid] then
				table.insert(team, uid)
			end
		end
		data.team = team
	end
	if type(data.equipped) == "table" then
		for uid in removing do
			data.equipped[uid] = nil
		end
	end
	return removed
end

return Storage
