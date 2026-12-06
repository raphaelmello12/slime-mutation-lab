--!strict

-- Sorteio de drop. Pity é opcional e persistida pelo caller.
-- Com pity desligado, a chance é peso ajustado pela sorte / soma.

local Drops = {}

local function loadRng(): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent.RNG)
	end
	return (require :: any)("./RNG")
end

local RngModule = loadRng()

function Drops.roll(
	entries: { any },
	luck: number,
	rng: () -> number,
	pity: { [string]: number }?,
	usePity: boolean
): (any, { [string]: number })
	local nextPity: { [string]: number } = {}
	if pity ~= nil then
		for group, count in pity do
			nextPity[group] = count
		end
	end

	local groups: { [string]: boolean } = {}
	for _, entry in entries do
		if type(entry.pityGroup) == "string" then
			groups[entry.pityGroup] = true
			if nextPity[entry.pityGroup] == nil then
				nextPity[entry.pityGroup] = 0
			end
		end
	end

	local chosen = nil
	if usePity then
		local bestWeight = math.huge
		for _, entry in entries do
			local group = entry.pityGroup
			local pityAt = entry.pityAt
			if type(group) == "string" and type(pityAt) == "number" then
				if (nextPity[group] or 0) + 1 >= pityAt and entry.weight < bestWeight then
					chosen = entry
					bestWeight = entry.weight
				end
			end
		end
	end

	if chosen == nil then
		local weighted = {}
		for _, entry in entries do
			table.insert(weighted, {
				id = entry.id,
				weight = entry.weight,
				luckExponent = entry.luckExponent or 0,
			})
		end
		local rolledId = RngModule.roll(weighted, luck, rng)
		for _, entry in entries do
			if entry.id == rolledId then
				chosen = entry
				break
			end
		end
	end

	if usePity then
		for group in groups do
			if chosen ~= nil and chosen.pityGroup == group then
				nextPity[group] = 0
			else
				nextPity[group] = (nextPity[group] or 0) + 1
			end
		end
	end

	return chosen, nextPity
end

-- Rodada 15 (bateria de bugs): drop de slime com Laboratório E Depósito cheios.
-- Com pity (pityGroup/pityAt), o slime volta na próxima vitória (fila da pity).
-- Sem pity (ex.: Estrelúcia do chefe de Natal) ele sumia e o texto ainda dizia
-- "continua na fila". Agora devolve "coins": o servidor paga o preço de venda.
function Drops.whenFull(entry: any, dropPity: any): string
	if
		type(entry.pityGroup) == "string"
		and type(entry.pityAt) == "number"
		and type(dropPity) == "table"
	then
		dropPity[entry.pityGroup] = entry.pityAt - 1
		return "queued"
	end
	return "coins"
end

return Drops
