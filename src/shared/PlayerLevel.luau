--!strict

-- Rodada 7: nível do JOGADOR (Config/PlayerLevel). Puro (roda no Lune).
-- Salvo em `data.xp` (XP total acumulado); o nível é derivado do XP, então não
-- dá para dessincronizar nível e barra.

local PlayerLevel = {}

local function cfg(config: any): any
	return config.PlayerLevel
end

local function round10(value: number, step: number): number
	return math.floor(value / step + 0.5) * step
end

-- XP para subir do nível `level` para `level + 1`.
function PlayerLevel.xpToNext(config: any, level: number): number
	local c = cfg(config).curve
	local raw = c.coefficient * level ^ c.exponent
	if level >= c.endgameFrom then
		raw *= 1 + c.endgameSlope * (level - (c.endgameFrom - 1))
	end
	return round10(raw, c.roundTo)
end

-- Tabela cumulativa (cache por config): total[L] = XP total para estar no nível L.
local cache: { [any]: { number } } = setmetatable({}, { __mode = "k" }) :: any

local function totals(config: any): { number }
	local key = cfg(config)
	local cached = cache[key]
	if cached ~= nil then
		return cached
	end
	local list = { 0 }
	for level = 1, key.maxLevel - 1 do
		list[level + 1] = list[level] + PlayerLevel.xpToNext(config, level)
	end
	cache[key] = list
	return list
end

-- XP total acumulado para chegar ao nível `level`.
function PlayerLevel.totalFor(config: any, level: number): number
	local list = totals(config)
	local clamped = math.clamp(math.floor(level), 1, #list)
	return list[clamped]
end

-- Nível a partir do XP total.
function PlayerLevel.levelOf(config: any, xp: number?): number
	local list = totals(config)
	local total = if type(xp) == "number" and xp == xp then xp else 0
	local level = 1
	for index = 2, #list do
		if total >= list[index] then
			level = index
		else
			break
		end
	end
	return level
end

function PlayerLevel.of(data: any, config: any): number
	return PlayerLevel.levelOf(config, data.xp)
end

-- Progresso dentro do nível (para a barra do HUD).
function PlayerLevel.progress(config: any, xp: number?): any
	local total = if type(xp) == "number" then xp else 0
	local level = PlayerLevel.levelOf(config, total)
	local maxLevel = cfg(config).maxLevel
	if level >= maxLevel then
		return { level = level, into = 0, need = 0, fraction = 1, total = total, max = true }
	end
	local floorXp = PlayerLevel.totalFor(config, level)
	local need = PlayerLevel.xpToNext(config, level)
	local into = total - floorXp
	return {
		level = level,
		into = into,
		need = need,
		fraction = math.clamp(into / need, 0, 1),
		total = total,
		max = false,
	}
end

-- Soma XP (já com bônus) e devolve (nível antes, nível depois, XP somado).
function PlayerLevel.add(data: any, config: any, amount: number): (number, number, number)
	local before = PlayerLevel.of(data, config)
	local gain = math.max(0, math.floor(amount))
	local cap = PlayerLevel.totalFor(config, cfg(config).maxLevel)
	local current = if type(data.xp) == "number" and data.xp == data.xp then data.xp else 0
	data.xp = math.min(cap, current + gain)
	return before, PlayerLevel.of(data, config), data.xp - current
end

-- Multiplicador do jogador (VIP +10%). `vip` vem dos gamepasses.
function PlayerLevel.multiplier(config: any, vip: boolean): number
	return if vip then 1 + (cfg(config).vipXpBonus or 0) else 1
end

local function zoneMultiplier(config: any, zone: number): number
	local sources = cfg(config).sources
	-- Rodada 9: tabela por zona (fim de jogo calibrado com as âncoras); sem ela,
	-- a fórmula linear antiga.
	local list = sources.zoneMultipliers
	if type(list) == "table" and #list > 0 then
		return list[math.clamp(math.floor(zone), 1, #list)]
	end
	return 1 + sources.zoneStep * (math.max(1, zone) - 1)
end

-- XP base por derrotar um selvagem (sem o VIP). `zone` = ordem do bioma.
function PlayerLevel.wildXp(config: any, rarityId: string, zone: number, superRare: boolean): number
	local sources = cfg(config).sources
	local base = sources.wildByRarity[rarityId] or 0
	local value = base * zoneMultiplier(config, zone)
	if superRare then
		value *= sources.superRareMultiplier
	end
	return math.floor(value + 0.5)
end

-- XP extra da captura (fração do XP da derrota).
function PlayerLevel.captureXp(
	config: any,
	rarityId: string,
	zone: number,
	superRare: boolean
): number
	return math.floor(
		PlayerLevel.wildXp(config, rarityId, zone, superRare) * cfg(config).sources.captureBonus
			+ 0.5
	)
end

function PlayerLevel.bossXp(config: any, zone: number): number
	return cfg(config).sources.bossPerZone * math.max(1, zone)
end

-- XP do treinador da zona `zone`: 1ª vitória ou revanche.
function PlayerLevel.trainerXp(config: any, zone: number, first: boolean): number
	local sources = cfg(config).sources
	local list = if first then sources.trainerFirst else sources.trainerRematch
	return list[math.clamp(zone, 1, #list)] or 0
end

-- XP de luta contra outro jogador (v1: sempre 0 com pvpXp = 0).
function PlayerLevel.pvpXp(
	config: any,
	accountAgeDays: number,
	alreadyBeatToday: boolean,
	todayTotal: number
): number
	local c = cfg(config)
	local amount = c.pvpXp or 0
	if amount <= 0 or alreadyBeatToday or accountAgeDays < (c.pvpMinAccountAgeDays or 0) then
		return 0
	end
	return math.max(0, math.min(amount, (c.pvpDailyCap or 0) - todayTotal))
end

-- Nível para entrar numa zona (ordem 1..6). Zonas fora da tabela = sem trava.
function PlayerLevel.zoneLevel(config: any, zone: number): number
	return cfg(config).zoneLevels[zone] or 1
end

function PlayerLevel.canEnterZone(data: any, config: any, zone: number): boolean
	return PlayerLevel.of(data, config) >= PlayerLevel.zoneLevel(config, zone)
end

-- Nível para pôr no time de batalha (raridade + estrelas).
function PlayerLevel.teamLevel(config: any, rarityId: string, stars: number?): number
	local row = cfg(config).teamLevels[rarityId]
	if row == nil then
		return 1
	end
	local count = if type(stars) == "number" then math.clamp(math.floor(stars), 0, #row - 1) else 0
	return row[count + 1]
end

function PlayerLevel.slimeTeamLevel(config: any, slime: any): number
	local definition = config.slimesById[slime.slimeId]
	if definition == nil then
		return 1
	end
	return PlayerLevel.teamLevel(config, definition.rarityId, slime.stars)
end

function PlayerLevel.canBattle(data: any, config: any, slime: any): boolean
	return PlayerLevel.of(data, config) >= PlayerLevel.slimeTeamLevel(config, slime)
end

-- Nível para comprar o slot `slotNumber` da prateleira (1-based, total de slots).
function PlayerLevel.shelfSlotLevel(config: any, slotNumber: number): number
	local index = slotNumber - config.Showcase.baseSlots
	if index < 1 then
		return 1
	end
	return cfg(config).shelfSlotLevels[index] or 1
end

function PlayerLevel.chargeLevel(config: any, chargeId: string): number
	return cfg(config).chargeLevels[chargeId] or 1
end

-- Zonas de ovo (Config/Zones, por `order`) liberadas pelo nível. Só acrescenta.
function PlayerLevel.syncZones(data: any, config: any)
	if type(data.unlockedZones) ~= "table" then
		data.unlockedZones = {}
	end
	local level = PlayerLevel.of(data, config)
	for _, zone in config.Zones do
		if
			level >= PlayerLevel.zoneLevel(config, zone.order)
			and table.find(data.unlockedZones, zone.id) == nil
		then
			table.insert(data.unlockedZones, zone.id)
		end
	end
end

return PlayerLevel
