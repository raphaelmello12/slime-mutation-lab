--!strict

-- Rodada 7: regras dos pontos de viagem (puro, roda no Lune).
-- data.waypoints[id] = true quando o jogador já passou perto do ponto.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local WorldLayout = loadSibling("WorldLayout")
local PlayerLevel = loadSibling("PlayerLevel")

local TravelRules = {}

function TravelRules.nameOf(config: any, point: any): string
	if point.zoneId == nil then
		return "Praça do Laboratório"
	end
	local biome = config.biomesById[point.zoneId]
	local base = if biome ~= nil then biome.displayName else point.id
	-- Rodada 9: segundo ponto do bioma ("Vulcão · Campo de Lava").
	if type(point.name) == "string" then
		return `{base} · {point.name}`
	end
	return base
end

function TravelRules.zoneOf(config: any, point: any): number
	local biome = if point.zoneId ~= nil then config.biomesById[point.zoneId] else nil
	if biome == nil then
		return 1
	end
	return if type(biome.xpZone) == "number" then biome.xpZone else biome.order
end

function TravelRules.discovered(data: any, id: string): boolean
	return id == "hub" or (type(data.waypoints) == "table" and data.waypoints[id] == true)
end

function TravelRules.find(id: any): any?
	for _, point in WorldLayout.waypoints() do
		if point.id == id then
			return point
		end
	end
	return nil
end

-- Pode viajar para `id`? Códigos: "unknown", "locked" (não descoberto), "level".
function TravelRules.deny(data: any, config: any, id: any): (string?, number)
	local point = TravelRules.find(id)
	if point == nil then
		return "unknown", 0
	end
	if not TravelRules.discovered(data, point.id) then
		return "locked", 0
	end
	local needed = PlayerLevel.zoneLevel(config, TravelRules.zoneOf(config, point))
	if PlayerLevel.of(data, config) < needed then
		return "level", needed
	end
	return nil, 0
end

-- Linhas para o painel Viagem.
function TravelRules.rows(data: any, config: any): { any }
	local level = PlayerLevel.of(data, config)
	local rows = {}
	for _, point in WorldLayout.waypoints() do
		local needed = PlayerLevel.zoneLevel(config, TravelRules.zoneOf(config, point))
		table.insert(rows, {
			id = point.id,
			name = TravelRules.nameOf(config, point),
			discovered = TravelRules.discovered(data, point.id),
			requiredLevel = needed,
			levelOk = level >= needed,
		})
	end
	return rows
end

return TravelRules
