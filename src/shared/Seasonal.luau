--!strict

-- Rodada 7: regras puras dos eventos sazonais (Config/Seasonal). Roda no Lune.
-- O SeasonalService decide QUANDO (data UTC) e aplica; aqui fica o O QUÊ:
-- período, Flocos (com teto diário), Loja de Natal, Calendário do Advento e
-- missões do evento. Estado no perfil: data.events[eventId] (ver `state`).
--
-- Tempo sempre em segundos Unix (UTC). Nada aqui lê o relógio: quem chama passa `now`.

local Seasonal = {}

local DAY = 86400

-- Dias desde 1970-01-01 para uma data civil (calendário gregoriano, UTC).
function Seasonal.daysFromCivil(year: number, month: number, day: number): number
	local y = if month <= 2 then year - 1 else year
	local era = math.floor(y / 400)
	local yoe = y - era * 400
	local mp = (month + 9) % 12
	local doy = math.floor((153 * mp + 2) / 5) + day - 1
	local doe = yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy
	return era * 146097 + doe - 719468
end

-- {ano, mês, dia, hora?, min?, seg?} UTC → segundos Unix.
function Seasonal.toUnix(parts: { number }): number
	local days = Seasonal.daysFromCivil(parts[1], parts[2], parts[3])
	return days * DAY + (parts[4] or 0) * 3600 + (parts[5] or 0) * 60 + (parts[6] or 0)
end

-- Número do dia UTC (muda à meia-noite UTC).
function Seasonal.dayKey(now: number): number
	return math.floor(now / DAY)
end

function Seasonal.inPeriod(event: any, now: number): boolean
	return now >= Seasonal.toUnix(event.startUtc) and now <= Seasonal.toUnix(event.endUtc)
end

-- Ativo pela data ou forçado (forçar só vale no Studio: quem chama confere).
function Seasonal.isActive(event: any, now: number, forced: boolean?): boolean
	return forced == true or Seasonal.inPeriod(event, now)
end

-- Primeiro evento ativo agora. `forcedId` = id forçado no Studio ("" ou nil = nenhum);
-- `studio` liga os `forceInStudio` da config.
function Seasonal.active(config: any, now: number, forcedId: string?, studio: boolean?): any?
	for _, event in (config.Seasonal or { events = {} }).events do
		local forced = studio == true and (event.forceInStudio == true or forcedId == event.id)
		if Seasonal.isActive(event, now, forced) then
			return event
		end
	end
	return nil
end

-- Estado do evento no perfil (cria o que faltar).
function Seasonal.state(data: any, eventId: string): any
	if type(data.events) ~= "table" then
		data.events = {}
	end
	local entry = data.events[eventId]
	if type(entry) ~= "table" then
		entry = {}
		data.events[eventId] = entry
	end
	if type(entry.flocos) ~= "number" then
		entry.flocos = 0
	end
	if type(entry.advent) ~= "table" then
		entry.advent = {}
	end
	if type(entry.decor) ~= "table" then
		entry.decor = {}
	end
	if type(entry.missions) ~= "table" then
		entry.missions = { day = -1, progress = {}, claimed = {} }
	end
	if type(entry.earnedDay) ~= "number" then
		entry.earnedDay = -1
		entry.earnedToday = 0
	end
	return entry
end

function Seasonal.flocos(data: any, eventId: string): number
	local events = data.events
	if type(events) == "table" and type(events[eventId]) == "table" then
		return tonumber(events[eventId].flocos) or 0
	end
	return 0
end

-- Flocos de uma ação (antes do teto). `action` = chave de event.flocos
-- (wildWin, wildWinEvent, capture, captureEvent, bossWin, trainerWin).
-- `worldMult` = multiplicador do evento global (Nevasca: WorldEvents flocosMult).
function Seasonal.earnAmount(
	event: any,
	action: string,
	worldMult: number,
	hasPass: boolean
): number
	local rules = event.flocos or {}
	local base = tonumber(rules[action]) or 0
	if base <= 0 then
		return 0
	end
	local mult = math.max(1, worldMult)
	if hasPass then
		mult *= tonumber(rules.passMult) or 1
	end
	return math.max(1, math.floor(base * mult + 0.5))
end

-- Credita Flocos. `capped` = conta no teto diário (luta/captura). Devolve o ganho.
function Seasonal.earn(data: any, event: any, amount: number, now: number, capped: boolean): number
	local entry = Seasonal.state(data, event.id)
	local gain = math.max(0, math.floor(amount))
	if capped then
		local today = Seasonal.dayKey(now)
		if entry.earnedDay ~= today then
			entry.earnedDay = today
			entry.earnedToday = 0
		end
		local cap = tonumber((event.flocos or {}).dailyCap) or math.huge
		gain = math.clamp(cap - entry.earnedToday, 0, gain)
		entry.earnedToday += gain
	end
	entry.flocos += gain
	return gain
end

-- Ação de Flocos para um registro do Progress (ou nil).
function Seasonal.flocosAction(event: any, config: any, kind: string, info: any): string?
	local biome = event.biome or {}
	if kind == "capture" then
		local definition = config.slimesById[info.slimeId or ""]
		if definition ~= nil and definition.eventId == event.id then
			return "captureEvent"
		end
		return "capture"
	elseif kind == "battle_win" then
		if info.kind == "boss" then
			return if info.encounterId == biome.bossEncounterId then "bossWin" else nil
		elseif info.kind == "trainer" then
			return "trainerWin"
		end
		return if info.encounterId == biome.encounterId then "wildWinEvent" else "wildWin"
	end
	return nil
end

-- Tipos de missão do evento que um registro do Progress avança.
function Seasonal.missionKinds(event: any, config: any, kind: string, info: any): { string }
	local biome = event.biome or {}
	local list: { string } = {}
	if kind == "capture" then
		table.insert(list, "capture")
		local definition = config.slimesById[info.slimeId or ""]
		if definition ~= nil and definition.eventId == event.id then
			table.insert(list, "capture_event")
		end
	elseif kind == "battle_win" then
		table.insert(list, "battle_win")
		if info.encounterId == biome.encounterId then
			table.insert(list, "battle_event")
		elseif info.encounterId == biome.bossEncounterId then
			table.insert(list, "boss_event")
		end
	elseif kind == "event_egg" then
		table.insert(list, "egg_event")
	end
	return list
end

-- Missões do dia (mesmo sorteio para todos, pela data).
function Seasonal.missionsFor(event: any, day: number): { any }
	local rules = event.missions or { perDay = 0, pool = {} }
	local pool = table.clone(rules.pool or {})
	local seed = (day * 1103515245 + 12345) % 2147483648
	local picked = {}
	for _ = 1, math.min(rules.perDay or 0, #pool) do
		seed = (seed * 1103515245 + 12345) % 2147483648
		local index = (seed % #pool) + 1
		table.insert(picked, table.remove(pool, index))
	end
	return picked
end

local function missionState(data: any, event: any, now: number): any
	local entry = Seasonal.state(data, event.id)
	local today = Seasonal.dayKey(now)
	if entry.missions.day ~= today then
		entry.missions = { day = today, progress = {}, claimed = {} }
	end
	return entry.missions
end

-- Avança as missões do dia daquele tipo. Devolve true se alguma completou agora.
function Seasonal.progress(
	data: any,
	event: any,
	now: number,
	missionKind: string,
	amount: number
): boolean
	local state = missionState(data, event, now)
	local completed = false
	for _, mission in Seasonal.missionsFor(event, state.day) do
		if mission.kind == missionKind and state.claimed[mission.id] ~= true then
			local before = state.progress[mission.id] or 0
			local after = math.min(mission.target, before + amount)
			state.progress[mission.id] = after
			if before < mission.target and after >= mission.target then
				completed = true
			end
		end
	end
	return completed
end

-- Resgata uma missão do evento. Códigos: "unknown", "claimed", "incomplete".
function Seasonal.claimMission(
	data: any,
	event: any,
	now: number,
	missionId: any
): (string?, number)
	local state = missionState(data, event, now)
	for _, mission in Seasonal.missionsFor(event, state.day) do
		if mission.id == missionId then
			if state.claimed[mission.id] == true then
				return "claimed", 0
			end
			if (state.progress[mission.id] or 0) < mission.target then
				return "incomplete", 0
			end
			state.claimed[mission.id] = true
			return nil, Seasonal.earn(data, event, mission.flocos or 0, now, false)
		end
	end
	return "unknown", 0
end

function Seasonal.missionText(mission: any): string
	return (string.gsub(mission.text, "{target}", tostring(mission.target)))
end

-- Calendário do Advento --------------------------------------------------------

-- Dia do calendário hoje (1 = firstDay). Pode passar de #gifts depois do dia 25.
function Seasonal.adventToday(event: any, now: number): number
	local advent = event.advent
	local first = Seasonal.daysFromCivil(advent.firstDay[1], advent.firstDay[2], advent.firstDay[3])
	return Seasonal.dayKey(now) - first + 1
end

local function hasRoom(data: any, gift: any): boolean
	local needsSlot = type(gift.slimeId) == "string" or (tonumber(gift.eggs) or 0) > 0
	if not needsSlot then
		return true
	end
	local inventory = if type(data.inventory) == "table" then data.inventory else {}
	return #inventory < (tonumber(data.maxSlots) or 0)
end

-- Códigos: "unknown", "future", "claimed", "full", "flocos". Também devolve o custo.
function Seasonal.adventDeny(data: any, event: any, day: any, now: number): (string?, number)
	local gifts = (event.advent or {}).gifts or {}
	if type(day) ~= "number" or day % 1 ~= 0 or gifts[day] == nil then
		return "unknown", 0
	end
	local today = Seasonal.adventToday(event, now)
	if day > today then
		return "future", 0
	end
	local entry = Seasonal.state(data, event.id)
	if entry.advent[tostring(day)] == true then
		return "claimed", 0
	end
	if not hasRoom(data, gifts[day]) then
		return "full", 0
	end
	local cost = if day < today then tonumber(event.advent.recoverCost) or 0 else 0
	if entry.flocos < cost then
		return "flocos", cost
	end
	return nil, cost
end

-- Sorteia uma espécie do Ovo de Natal.
function Seasonal.rollEgg(event: any, rng: () -> number): string
	local loot = (event.egg or {}).loot or {}
	local total = 0
	for _, row in loot do
		total += row.weight
	end
	local roll = rng() * total
	for _, row in loot do
		roll -= row.weight
		if roll < 0 then
			return row.slimeId
		end
	end
	return loot[#loot].slimeId
end

-- Entrega um presente. `makeSlime(slimeId, auraId)` (do servidor) cria o slime no
-- inventário. Moedas/cargas/cosméticos vão direto. Devolve o texto.
function Seasonal.applyGift(
	data: any,
	config: any,
	event: any,
	gift: any,
	now: number,
	rng: () -> number,
	makeSlime: (string, string) -> ()
): string
	local parts: { string } = {}
	local currency = (event.currency or {}).displayName or "Flocos"
	local coins = tonumber(gift.coins) or 0
	if coins > 0 then
		data.coins = (data.coins or 0) + coins
		table.insert(parts, `{coins} moedas`)
	end
	local flocos = tonumber(gift.flocos) or 0
	if flocos > 0 then
		Seasonal.earn(data, event, flocos, now, false)
		table.insert(parts, `{flocos} {currency}`)
	end
	for chargeId, amount in gift.charges or {} do
		if type(data.charges) ~= "table" then
			data.charges = {}
		end
		data.charges[chargeId] = (tonumber(data.charges[chargeId]) or 0) + amount
		local charge = config.chargesById[chargeId]
		table.insert(parts, `{amount}x {if charge ~= nil then charge.displayName else chargeId}`)
	end
	if type(gift.cosmeticId) == "string" then
		if type(data.cosmetics) ~= "table" then
			data.cosmetics = {}
		end
		local item = config.cosmeticsById[gift.cosmeticId]
		if table.find(data.cosmetics, gift.cosmeticId) == nil then
			table.insert(data.cosmetics, gift.cosmeticId)
			table.insert(
				parts,
				`Cosmético {if item ~= nil then item.displayName else gift.cosmeticId}`
			)
		else
			-- Já tinha: vira Flocos.
			Seasonal.earn(data, event, 20, now, false)
			table.insert(parts, `20 {currency} (cosmético repetido)`)
		end
	end
	for _ = 1, tonumber(gift.eggs) or 0 do
		local slimeId = Seasonal.rollEgg(event, rng)
		makeSlime(slimeId, "")
		local definition = config.slimesById[slimeId]
		table.insert(
			parts,
			`Ovo de Natal: {if definition ~= nil then definition.displayName else slimeId}`
		)
	end
	if type(gift.slimeId) == "string" then
		local auraId = if type(gift.auraId) == "string" then gift.auraId else ""
		makeSlime(gift.slimeId, auraId)
		local definition = config.slimesById[gift.slimeId]
		local aura = config.aurasById[auraId]
		table.insert(
			parts,
			`{if definition ~= nil then definition.displayName else gift.slimeId}{if aura
					~= nil
				then ` com aura {aura.displayName}`
				else ""}`
		)
	end
	return table.concat(parts, " + ")
end

-- Resgata o dia (já conferido por adventDeny). Devolve o texto.
function Seasonal.claimAdvent(
	data: any,
	config: any,
	event: any,
	day: number,
	now: number,
	rng: () -> number,
	makeSlime: (string, string) -> ()
): string
	local _, cost = Seasonal.adventDeny(data, event, day, now)
	local entry = Seasonal.state(data, event.id)
	entry.flocos -= cost
	entry.advent[tostring(day)] = true
	return Seasonal.applyGift(data, config, event, event.advent.gifts[day], now, rng, makeSlime)
end

-- Loja de Natal -----------------------------------------------------------------

function Seasonal.shopItem(event: any, itemId: any): any?
	for _, item in event.shop or {} do
		if item.id == itemId then
			return item
		end
	end
	return nil
end

-- Códigos: "unknown", "owned", "full", "flocos".
function Seasonal.shopDeny(data: any, config: any, event: any, itemId: any): string?
	local item = Seasonal.shopItem(event, itemId)
	if item == nil then
		return "unknown"
	end
	local entry = Seasonal.state(data, event.id)
	if item.kind == "cosmetic" then
		if config.cosmeticsById[item.id] == nil then
			return "unknown"
		end
		if type(data.cosmetics) == "table" and table.find(data.cosmetics, item.id) ~= nil then
			return "owned"
		end
	elseif item.kind == "decor" then
		if entry.decor[item.id] == true then
			return "owned"
		end
	elseif item.kind == "egg" then
		if not hasRoom(data, { eggs = 1 }) then
			return "full"
		end
	else
		return "unknown"
	end
	if entry.flocos < item.cost then
		return "flocos"
	end
	return nil
end

-- Compra (já conferida). Devolve (texto, slimeId chocado ou nil).
function Seasonal.buy(
	data: any,
	config: any,
	event: any,
	itemId: string,
	rng: () -> number,
	makeSlime: (string, string) -> ()
): (string, string?)
	local item = Seasonal.shopItem(event, itemId) :: any
	local entry = Seasonal.state(data, event.id)
	entry.flocos -= item.cost
	if item.kind == "cosmetic" then
		if type(data.cosmetics) ~= "table" then
			data.cosmetics = {}
		end
		table.insert(data.cosmetics, item.id)
		return `Comprou {config.cosmeticsById[item.id].displayName}! Equipe na Bolsa.`, nil
	elseif item.kind == "decor" then
		entry.decor[item.id] = true
		return `{item.displayName} enfeita o seu laboratório!`, nil
	end
	local slimeId = Seasonal.rollEgg(event, rng)
	makeSlime(slimeId, "")
	local definition = config.slimesById[slimeId]
	return `O Ovo de Natal chocou: {definition.displayName}! Está num frasco.`, slimeId
end

-- Nome para mostrar de um item da loja.
function Seasonal.itemName(config: any, item: any): string
	if item.kind == "cosmetic" then
		local cosmetic = config.cosmeticsById[item.id]
		return if cosmetic ~= nil then cosmetic.displayName else item.id
	end
	return item.displayName or item.id
end

-- Linhas para a UI (painel Natal). `ownsPass` = tem o Passe de Natal.
function Seasonal.view(data: any, config: any, event: any, now: number, ownsPass: boolean): any
	local entry = Seasonal.state(data, event.id)
	local today = Seasonal.adventToday(event, now)
	local advent = {}
	for day, gift in (event.advent or {}).gifts or {} do
		local claimed = entry.advent[tostring(day)] == true
		table.insert(advent, {
			day = day,
			date = event.advent.firstDay[3] + day - 1,
			claimed = claimed,
			available = not claimed and day <= today,
			late = not claimed and day < today,
			special = gift.special == true,
			cost = if day < today then event.advent.recoverCost else 0,
		})
	end
	local shop = {}
	for _, item in event.shop or {} do
		local deny = Seasonal.shopDeny(data, config, event, item.id)
		table.insert(shop, {
			id = item.id,
			kind = item.kind,
			name = Seasonal.itemName(config, item),
			cost = item.cost,
			owned = deny == "owned",
			canBuy = deny == nil,
		})
	end
	local state = missionState(data, event, now)
	local missions = {}
	for _, mission in Seasonal.missionsFor(event, state.day) do
		table.insert(missions, {
			id = mission.id,
			text = Seasonal.missionText(mission),
			target = mission.target,
			progress = state.progress[mission.id] or 0,
			claimed = state.claimed[mission.id] == true,
			flocos = mission.flocos,
		})
	end
	local cap = tonumber((event.flocos or {}).dailyCap) or 0
	local earnedToday = if entry.earnedDay == Seasonal.dayKey(now) then entry.earnedToday else 0
	return {
		id = event.id,
		displayName = event.displayName,
		currency = event.currency,
		flocos = entry.flocos,
		endsAt = Seasonal.toUnix(event.endUtc),
		adventToday = today,
		advent = advent,
		shop = shop,
		missions = missions,
		dailyCap = cap,
		earnedToday = earnedToday,
		ownsPass = ownsPass,
		passId = event.passId or "",
		decor = table.clone(entry.decor),
	}
end

return Seasonal
