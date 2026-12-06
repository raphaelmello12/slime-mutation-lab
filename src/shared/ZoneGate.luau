--!strict

-- Rodada 12: deixar claro o nível de cada área (playtest: com nível 2 as outras
-- áreas pareciam "só fechadas ou bugadas"). Puro (Lune).
-- Textos da barreira, da HUD "Próxima área" e da celebração ao liberar.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local PlayerLevel = loadSibling("PlayerLevel")

local ZoneGate = {}

function ZoneGate.zoneOf(biome: any): number
	return if type(biome.xpZone) == "number" then biome.xpZone else biome.order
end

function ZoneGate.levelFor(config: any, biome: any): number
	return PlayerLevel.zoneLevel(config, ZoneGate.zoneOf(biome))
end

-- Biomas normais em ordem de nível (sem os de evento).
local function ordered(config: any): { any }
	local list = {}
	for _, biome in config.Hunting.biomes do
		table.insert(list, biome)
	end
	table.sort(list, function(a, b)
		local la, lb = ZoneGate.levelFor(config, a), ZoneGate.levelFor(config, b)
		if la ~= lb then
			return la < lb
		end
		return a.order < b.order
	end)
	return list
end

-- XP que falta para chegar ao nível `level`.
function ZoneGate.xpMissing(config: any, xp: number?, level: number): number
	local total = if type(xp) == "number" and xp == xp then xp else 0
	return math.max(0, PlayerLevel.totalFor(config, level) - total)
end

-- Próxima área travada: { biomeId, name, level, playerLevel, xpMissing,
-- fraction } ou nil se tudo já foi liberado. `fraction` vai do nível da área
-- anterior (ou do nv 1) até o nível da próxima, em XP.
function ZoneGate.nextArea(data: any, config: any): any?
	local playerLevel = PlayerLevel.of(data, config)
	local previous = 1
	for _, biome in ordered(config) do
		local level = ZoneGate.levelFor(config, biome)
		if playerLevel < level then
			local xp = if type(data.xp) == "number" then data.xp else 0
			local from = PlayerLevel.totalFor(config, previous)
			local to = PlayerLevel.totalFor(config, level)
			return {
				biomeId = biome.id,
				name = biome.displayName,
				level = level,
				playerLevel = playerLevel,
				xpMissing = ZoneGate.xpMissing(config, xp, level),
				fraction = if to > from then math.clamp((xp - from) / (to - from), 0, 1) else 1,
			}
		end
		previous = level
	end
	return nil
end

-- Aviso ao encostar na barreira (ou ao ser devolvido).
function ZoneGate.lockMessage(config: any, biome: any, data: any): string
	local level = ZoneGate.levelFor(config, biome)
	local playerLevel = PlayerLevel.of(data, config)
	local missing = ZoneGate.xpMissing(config, data.xp, level)
	return `🔒 Você precisa ser nível {level} para entrar em {biome.displayName} (você é nível {playerLevel}). Faltam {missing} XP: lute, capture e faça missões.`
end

-- Biomas liberados ao passar do nível `before` para `after`.
function ZoneGate.unlockedBetween(config: any, before: number, after: number): { any }
	local list = {}
	for _, biome in ordered(config) do
		local level = ZoneGate.levelFor(config, biome)
		if level > before and level <= after then
			table.insert(list, biome)
		end
	end
	return list
end

-- Linhas do mapa/viagem: { biomeId, name, level, unlocked }.
function ZoneGate.rows(data: any, config: any): { any }
	local playerLevel = PlayerLevel.of(data, config)
	local rows = {}
	for _, biome in ordered(config) do
		local level = ZoneGate.levelFor(config, biome)
		table.insert(rows, {
			biomeId = biome.id,
			name = biome.displayName,
			level = level,
			unlocked = playerLevel >= level,
		})
	end
	return rows
end

return ZoneGate
