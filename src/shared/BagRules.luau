--!strict

-- Rodada 8 (parte 0.4): ações da nova Bolsa/Armazém. Puro (Lune).
--   favorito / bloqueado (cadeado), "Equipar Melhores", "Modo Excluir" (soltar
--   vários de uma vez: nunca favoritos, bloqueados, acompanhantes nem o último).

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Power = loadSibling("Power")
local Potential = loadSibling("Potential")
local PlayerLevel = loadSibling("PlayerLevel")

local BagRules = {}

local function find(data: any, uid: any): any?
	if type(uid) ~= "string" or type(data.inventory) ~= "table" then
		return nil
	end
	for _, slime in data.inventory do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end

-- flag "favorite" ou "locked". Devolve (código ou nil, valor novo).
function BagRules.toggleFlag(data: any, uid: any, flag: any): (string?, boolean)
	if flag ~= "favorite" and flag ~= "locked" then
		return "bad_flag", false
	end
	local slime = find(data, uid)
	if slime == nil then
		return "missing", false
	end
	local value = slime[flag] ~= true
	slime[flag] = if value then true else nil
	return nil, value
end

function BagRules.powerOf(config: any, slime: any): number
	local def = config.slimesById[slime.slimeId]
	if def == nil then
		return 0
	end
	return Power.of(
		def.baseStats,
		0,
		def.rarityId,
		if type(slime.mutations) == "table" then slime.mutations else {},
		config,
		if type(slime.stars) == "number" then slime.stars else 0,
		Potential.of(slime)
	)
end

-- Os `size` mais fortes que o nível do jogador deixa lutar (uids).
function BagRules.best(data: any, config: any, size: number): { string }
	local list = {}
	for _, slime in data.inventory do
		if PlayerLevel.canBattle(data, config, slime) then
			table.insert(list, { uid = slime.uid, power = BagRules.powerOf(config, slime) })
		end
	end
	table.sort(list, function(a, b)
		if a.power ~= b.power then
			return a.power > b.power
		end
		return a.uid < b.uid
	end)
	local uids = {}
	for index = 1, math.min(size, #list) do
		table.insert(uids, list[index].uid)
	end
	return uids
end

function BagRules.equipBest(data: any, config: any, size: number): { string }
	local uids = BagRules.best(data, config, size)
	data.team = table.clone(uids)
	return uids
end

-- Rodada 9 (auditoria S8): lista que veio do cliente → lista limpa de strings
-- (sem buracos, sem chaves estranhas). nil se não for uma lista válida.
function BagRules.cleanList(raw: any, maxCount: number): { string }?
	if type(raw) ~= "table" then
		return nil
	end
	local count = 0
	for key, value in raw do
		count += 1
		if count > maxCount or type(key) ~= "number" or type(value) ~= "string" or #value > 80 then
			return nil
		end
	end
	local list: { string } = {}
	for index = 1, count do
		local value = raw[index]
		if type(value) ~= "string" then
			return nil
		end
		list[index] = value
	end
	return list
end

-- Modo Excluir. Códigos: "empty", "too_many", "missing", "favorite", "locked",
-- "team", "last_slime", "duplicate".
function BagRules.releaseDeny(data: any, uids: any, fighters: { string }, maxCount: number): string?
	if type(uids) ~= "table" or #uids == 0 then
		return "empty"
	end
	if #uids > maxCount then
		return "too_many"
	end
	local seen: { [string]: boolean } = {}
	for _, uid in uids do
		if type(uid) ~= "string" or seen[uid] then
			return "duplicate"
		end
		seen[uid] = true
		local slime = find(data, uid)
		if slime == nil then
			return "missing"
		end
		if slime.favorite == true then
			return "favorite"
		end
		if slime.locked == true then
			return "locked"
		end
		if table.find(fighters, uid) ~= nil then
			return "team"
		end
	end
	if #data.inventory - #uids < 1 then
		return "last_slime"
	end
	return nil
end

function BagRules.releaseMany(data: any, uids: { string }): number
	local removing: { [string]: boolean } = {}
	for _, uid in uids do
		removing[uid] = true
	end
	local kept = {}
	for _, slime in data.inventory do
		if not removing[slime.uid] then
			table.insert(kept, slime)
		end
	end
	local removed = #data.inventory - #kept
	data.inventory = kept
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

return BagRules
