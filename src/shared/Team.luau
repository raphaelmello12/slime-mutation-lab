--!strict

-- Time de luta: até `size` uids escolhidos no Laboratório.
-- Time vazio (ou só com slimes liberados) cai nos primeiros do inventário,
-- para quem nunca abriu o painel continuar lutando.

local Team = {}

local function findSlime(inventory: { any }, uid: string): any?
	for _, slime in inventory do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end

-- Remove uid duplicado, que não está mais no inventário ou que passa do tamanho.
function Team.prune(data: any, size: number)
	if type(data.team) ~= "table" then
		data.team = {}
		return
	end
	local kept: { string } = {}
	for _, uid in data.team do
		if
			#kept < size
			and type(uid) == "string"
			and table.find(kept, uid) == nil
			and findSlime(data.inventory, uid) ~= nil
		then
			table.insert(kept, uid)
		end
	end
	data.team = kept
end

-- Instâncias que vão para a luta, na ordem escolhida.
function Team.resolve(inventory: { any }, teamUids: any, size: number): { any }
	local picked: { any } = {}
	if type(teamUids) == "table" then
		for _, uid in teamUids do
			if #picked >= size then
				break
			end
			if type(uid) == "string" then
				local slime = findSlime(inventory, uid)
				if slime ~= nil and table.find(picked, slime) == nil then
					table.insert(picked, slime)
				end
			end
		end
	end
	if #picked == 0 then
		for _, slime in inventory do
			if #picked >= size then
				break
			end
			table.insert(picked, slime)
		end
	end
	return picked
end

-- Põe ou tira do time. Devolve (código de recusa ou nil, entrou no time?).
function Team.toggle(data: any, uid: any, size: number): (string?, boolean)
	if type(uid) ~= "string" or findSlime(data.inventory, uid) == nil then
		return "missing", false
	end
	Team.prune(data, size)
	local index = table.find(data.team, uid)
	if index ~= nil then
		table.remove(data.team, index)
		return nil, false
	end
	if #data.team >= size then
		return "full", false
	end
	table.insert(data.team, uid)
	return nil, true
end

return Team
