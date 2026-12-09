--!strict

-- Eventos globais rotativos (rodada 5). Puro (roda no Lune). O EventService
-- agenda; os outros serviços só leem os modificadores do evento atual.
-- Config em Config/WorldEvents. Sem evento ativo, tudo vale 1 (sem efeito).

local WorldEvents = {}

local function between(range: { number }, rng: () -> number): number
	local low = range[1]
	local high = range[2] or low
	return math.floor(low + (high - low) * rng() + 0.5)
end

-- Data dentro da janela {mês, dia} → {mês, dia}? (aceita virar o ano).
function WorldEvents.inSeason(season: any, month: number, day: number): boolean
	if type(season) ~= "table" then
		return true
	end
	local value = month * 100 + day
	local from = season.from[1] * 100 + season.from[2]
	local to = season.to[1] * 100 + season.to[2]
	if from <= to then
		return value >= from and value <= to
	end
	return value >= from or value <= to
end

-- Eventos que podem sair nesta data. Sazonal com forceInSeason na janela
-- substitui todos os outros. Rodada 7: `seasonalId` só entra com aquele evento
-- sazonal ativo (`seasonalId` do parâmetro, "" ou nil = nenhum).
function WorldEvents.eligible(config: any, month: number, day: number, seasonalId: string?): { any }
	local list = {}
	local forced = {}
	for _, event in config.WorldEvents.events do
		if event.enabled ~= false then
			if event.seasonalId ~= nil then
				if event.seasonalId == seasonalId then
					table.insert(list, event)
				end
			elseif event.season ~= nil then
				if WorldEvents.inSeason(event.season, month, day) then
					table.insert(list, event)
					if event.forceInSeason == true then
						table.insert(forced, event)
					end
				end
			else
				table.insert(list, event)
			end
		end
	end
	return if #forced > 0 then forced else list
end

-- Sorteia o próximo evento (por weight), evitando repetir o anterior se der.
function WorldEvents.pick(
	config: any,
	month: number,
	day: number,
	rng: () -> number,
	previousId: string?,
	seasonalId: string?
): any?
	local list = WorldEvents.eligible(config, month, day, seasonalId)
	if #list > 1 and previousId ~= nil then
		local filtered = {}
		for _, event in list do
			if event.id ~= previousId then
				table.insert(filtered, event)
			end
		end
		list = filtered
	end
	local total = 0
	for _, event in list do
		total += event.weight or 1
	end
	if total <= 0 then
		return nil
	end
	local roll = rng() * total
	for _, event in list do
		roll -= event.weight or 1
		if roll < 0 then
			return event
		end
	end
	return list[#list]
end

function WorldEvents.duration(event: any, rng: () -> number): number
	return between(event.durationSeconds, rng)
end

function WorldEvents.interval(config: any, rng: () -> number, first: boolean?): number
	local rules = config.WorldEvents
	local range = if first == true and rules.firstDelaySeconds ~= nil
		then rules.firstDelaySeconds
		else rules.intervalSeconds
	return between(range, rng)
end

local function mods(event: any?): any
	if type(event) == "table" and type(event.modifiers) == "table" then
		return event.modifiers
	end
	return {}
end

function WorldEvents.superRareMult(event: any?): number
	return tonumber(mods(event).superRareSpawnMult) or 1
end

function WorldEvents.elementSpawnMult(event: any?, elementId: string): number
	local map = mods(event).elementSpawnMult
	return if type(map) == "table" then tonumber(map[elementId]) or 1 else 1
end

function WorldEvents.captureMult(event: any?, elementId: string): number
	local map = mods(event).elementCaptureMult
	return if type(map) == "table" then tonumber(map[elementId]) or 1 else 1
end

function WorldEvents.bonusAura(event: any?): any?
	local bonus = mods(event).bonusAura
	return if type(bonus) == "table" then bonus else nil
end

function WorldEvents.flaskMult(event: any?): number
	return tonumber(mods(event).flaskIncomeMult) or 1
end

function WorldEvents.flocosMult(event: any?): number
	return tonumber(mods(event).flocosMult) or 1
end

function WorldEvents.mutantMult(event: any?): number
	return tonumber(mods(event).mutantChanceMult) or 1
end

-- Modificadores no formato que o Spawning entende.
function WorldEvents.spawnMods(event: any?): any?
	if event == nil then
		return nil
	end
	local m = mods(event)
	return {
		superRareMult = tonumber(m.superRareSpawnMult) or 1,
		elementSpawnMult = if type(m.elementSpawnMult) == "table" then m.elementSpawnMult else {},
	}
end

-- Modificadores no formato que o Breeding entende.
function WorldEvents.breedingMods(event: any?): any?
	if event == nil then
		return nil
	end
	return {
		mutantChanceMult = WorldEvents.mutantMult(event),
		bonusAura = WorldEvents.bonusAura(event),
	}
end

-- Aura extra numa captura (Lua Prisma). Só se o slime ainda não tem aura.
function WorldEvents.rollBonusAura(event: any?, currentAuraId: string, rng: () -> number): string
	local bonus = WorldEvents.bonusAura(event)
	if bonus == nil or currentAuraId ~= "" then
		return currentAuraId
	end
	if rng() < (tonumber(bonus.chance) or 0) then
		return bonus.auraId
	end
	return currentAuraId
end

return WorldEvents
