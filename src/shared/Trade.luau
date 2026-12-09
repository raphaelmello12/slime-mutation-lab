--!strict

-- Trocas entre jogadores (rodada 5). Puro (roda no Lune); o TradeService só
-- chama estas funções. Regras em Config/Trading.
--
-- Oferta: { coins = n, uids = { uid, ... }, materials = { [id] = n } }.
-- Só moedas, slimes e materiais de chefe. Nada comprado com Robux, nada aleatório.
--
-- Sessão (máquina de estados):
--   setOffer  → troca a oferta de um lado, ZERA os dois aceites e a contagem
--   accept    → marca o lado; com os dois, contagem = now + countdownSeconds
--   unaccept  → desmarca e zera a contagem
--   ready     → contagem acabou e nada mudou → o servidor chama `execute`
-- `execute` revalida TUDO antes de mexer em qualquer dado e depois move tudo de
-- uma vez, sem ceder a thread: ou a troca inteira acontece, ou nada muda.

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
local Inventory = loadSibling("Inventory")

local Trade = {}

export type Offer = {
	coins: number,
	uids: { string },
	materials: { [string]: number },
}

function Trade.emptyOffer(): Offer
	return { coins = 0, uids = {}, materials = {} }
end

local function find(data: any, uid: string): any?
	for _, slime in data.inventory do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end

-- Segundos de trava restantes (0 = pode trocar).
function Trade.lockLeft(slime: any, now: number): number
	local untilAt = slime.tradeLockedUntil
	if type(untilAt) ~= "number" then
		return 0
	end
	return math.max(0, untilAt - now)
end

-- Por que este slime não pode entrar numa troca. Códigos: "missing", "locked",
-- "incubating".
function Trade.slimeDeny(data: any, uid: any, now: number): string?
	if type(uid) ~= "string" then
		return "missing"
	end
	local slime = find(data, uid)
	if slime == nil then
		return "missing"
	end
	if Trade.lockLeft(slime, now) > 0 then
		return "locked"
	end
	if Breeding.isIncubating(data, uid) then
		return "incubating"
	end
	return nil
end

-- Normaliza o que veio do cliente (tipos, inteiros, duplicados). Nunca confia.
function Trade.sanitizeOffer(raw: any, rules: any): Offer?
	if type(raw) ~= "table" then
		return nil
	end
	local coins = raw.coins
	if type(coins) ~= "number" or coins ~= coins or coins < 0 or coins == math.huge then
		return nil
	end
	coins = math.floor(coins)
	if coins > (rules.maxCoinsPerSide or math.huge) then
		return nil
	end
	local uids: { string } = {}
	if raw.uids ~= nil then
		if type(raw.uids) ~= "table" then
			return nil
		end
		for _, uid in raw.uids do
			if type(uid) ~= "string" or #uid > 80 then
				return nil
			end
			if table.find(uids, uid) == nil then
				table.insert(uids, uid)
				-- Rodada 9 (auditoria): recusa cedo (lista gigante custaria n²).
				if #uids > (rules.maxSlimesPerSide or 6) then
					return nil
				end
			end
		end
	end
	if #uids > (rules.maxSlimesPerSide or 6) then
		return nil
	end
	local materials: { [string]: number } = {}
	if raw.materials ~= nil then
		if type(raw.materials) ~= "table" then
			return nil
		end
		for materialId, amount in raw.materials do
			if
				type(materialId) ~= "string"
				or table.find(rules.tradableMaterials or {}, materialId) == nil
				or type(amount) ~= "number"
				or amount ~= amount
				or amount < 0
				or amount == math.huge
			then
				return nil
			end
			amount = math.floor(amount)
			if amount > 0 then
				materials[materialId] = amount
			end
		end
	end
	return { coins = coins, uids = uids, materials = materials }
end

-- A oferta cabe no perfil de quem oferece? Códigos: "coins", "materials",
-- "last_slime" e os de `slimeDeny`.
function Trade.offerDeny(data: any, offer: Offer, now: number): string?
	if type(data.coins) ~= "number" or data.coins < offer.coins then
		return "coins"
	end
	for materialId, amount in offer.materials do
		local owned = if type(data.materials) == "table" then data.materials[materialId] else nil
		if type(owned) ~= "number" or owned < amount then
			return "materials"
		end
	end
	for _, uid in offer.uids do
		local denial = Trade.slimeDeny(data, uid, now)
		if denial ~= nil then
			return denial
		end
	end
	if #offer.uids > 0 and #offer.uids >= #data.inventory then
		return "last_slime"
	end
	return nil
end

-- Taxa sobre as moedas (arredonda para cima: some da economia).
function Trade.fee(coins: number, rate: number): number
	if coins <= 0 or rate <= 0 then
		return 0
	end
	return math.min(coins, math.ceil(coins * rate - 1e-9))
end

-- Cabe no laboratório de quem recebe? (depois de sair o que ele mesmo dá)
function Trade.capacityDeny(data: any, incoming: number, outgoing: number): string?
	local after = #data.inventory - outgoing + incoming
	if after > (data.maxSlots or math.huge) then
		return "full"
	end
	return nil
end

-- Sessão ---------------------------------------------------------------------

function Trade.newSession(id: string, userA: number, userB: number): any
	return {
		id = id,
		users = { userA, userB },
		offers = { Trade.emptyOffer(), Trade.emptyOffer() },
		accepted = { false, false },
		countdownEndsAt = nil,
		version = 0,
		offerVersion = 0,
	}
end

function Trade.sideOf(session: any, userId: number): number?
	if session.users[1] == userId then
		return 1
	elseif session.users[2] == userId then
		return 2
	end
	return nil
end

local function resetAccepts(session: any)
	session.accepted = { false, false }
	session.seen = {}
	session.countdownEndsAt = nil
	session.version += 1
end

function Trade.setOffer(session: any, side: number, offer: Offer)
	session.offers[side] = offer
	-- Rodada 11: versão das ofertas. O aceite traz a versão que o cliente mostrou;
	-- se a outra pessoa trocou a oferta um instante antes, o aceite é recusado.
	session.offerVersion = (session.offerVersion or 0) + 1
	resetAccepts(session)
end

-- true se o aceite foi dado vendo as ofertas atuais.
function Trade.acceptMatches(session: any, seenVersion: any): boolean
	return type(seenVersion) == "number" and seenVersion == (session.offerVersion or 0)
end

-- Rodada 9 (auditoria): "foto" dos slimes oferecidos. Se um slime mudar depois
-- do aceite (reroll de elemento, fusão, treino, apelido...), a troca é cancelada.
local function slimePrint(slime: any): string
	local ivs = slime.ivs or {}
	local parts = {
		tostring(slime.slimeId),
		tostring(slime.stars or 0),
		tostring(slime.auraId or ""),
		tostring(slime.nickname or ""),
		tostring(slime.paidRandom == true),
	}
	for _, key in { "hp", "atk", "def", "spAtk", "spDef", "spd" } do
		table.insert(parts, tostring(ivs[key] or 0))
	end
	local mutations = {}
	for _, mutation in slime.mutations or {} do
		table.insert(mutations, tostring(mutation))
	end
	table.sort(mutations)
	table.insert(parts, table.concat(mutations, ","))
	return table.concat(parts, ":")
end

function Trade.fingerprint(dataA: any, dataB: any, session: any): string
	local sides = {}
	for side, data in { dataA, dataB } do
		local offer: Offer = session.offers[side]
		local list = { tostring(offer.coins) }
		for _, uid in offer.uids do
			local slime = find(data, uid)
			table.insert(list, uid .. "=" .. (if slime ~= nil then slimePrint(slime) else "?"))
		end
		local materials = {}
		for materialId, amount in offer.materials do
			table.insert(materials, `{materialId}x{amount}`)
		end
		table.sort(materials)
		table.insert(list, table.concat(materials, ","))
		sides[side] = table.concat(list, ";")
	end
	return sides[1] .. "|" .. sides[2]
end

function Trade.accept(
	session: any,
	side: number,
	now: number,
	countdownSeconds: number,
	seenPrint: string?
)
	session.accepted[side] = true
	-- O que este lado viu quando aceitou (conferido de novo na execução).
	session.seen = session.seen or {}
	session.seen[side] = seenPrint
	if session.accepted[1] and session.accepted[2] then
		session.countdownEndsAt = now + countdownSeconds
	end
	session.version += 1
end

function Trade.unaccept(session: any, side: number)
	session.accepted[side] = false
	session.countdownEndsAt = nil
	session.version += 1
end

-- Qualquer mudança externa (moedas gastas, slime liberado...) também zera.
function Trade.invalidate(session: any)
	resetAccepts(session)
end

function Trade.ready(session: any, now: number): boolean
	return session.accepted[1] == true
		and session.accepted[2] == true
		and type(session.countdownEndsAt) == "number"
		and now >= session.countdownEndsAt
end

-- Execução atômica -------------------------------------------------------------

local function takeSlime(data: any, uid: string): any
	local slime = find(data, uid) :: any
	local index = Inventory.indexOf(data.inventory, uid) :: number
	table.remove(data.inventory, index)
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
	-- Cosméticos equipados continuam do dono antigo (só desequipa).
	if type(data.equipped) == "table" then
		data.equipped[uid] = nil
	end
	return slime
end

-- Resumo de um lado para o log (sem uids de outro jogador).
local function describe(data: any, offer: Offer): any
	local slimes = {}
	for _, uid in offer.uids do
		local slime = find(data, uid)
		if slime ~= nil then
			table.insert(slimes, {
				uid = uid,
				slimeId = slime.slimeId,
				stars = slime.stars or 0,
				auraId = slime.auraId or "",
				ivs = slime.ivs,
			})
		end
	end
	return { coins = offer.coins, slimes = slimes, materials = table.clone(offer.materials) }
end

-- Revalida e move tudo. Devolve (código de recusa, registro do log).
-- Códigos: "a_<código>" / "b_<código>" (lado que falhou), "empty", "dup_uid".
function Trade.execute(
	dataA: any,
	dataB: any,
	session: any,
	now: number,
	rules: any
): (string?, any)
	local offerA: Offer = session.offers[1]
	local offerB: Offer = session.offers[2]
	if
		offerA.coins == 0
		and offerB.coins == 0
		and #offerA.uids == 0
		and #offerB.uids == 0
		and next(offerA.materials) == nil
		and next(offerB.materials) == nil
	then
		return "empty", nil
	end
	local denial = Trade.offerDeny(dataA, offerA, now)
	if denial ~= nil then
		return "a_" .. denial, nil
	end
	denial = Trade.offerDeny(dataB, offerB, now)
	if denial ~= nil then
		return "b_" .. denial, nil
	end
	-- Rodada 9 (auditoria): algo mudou depois que alguém aceitou.
	if type(session.seen) == "table" then
		local now_print = Trade.fingerprint(dataA, dataB, session)
		for side = 1, 2 do
			local seen = session.seen[side]
			if seen ~= nil and seen ~= now_print then
				return "changed", nil
			end
		end
	end
	denial = Trade.capacityDeny(dataA, #offerB.uids, #offerA.uids)
	if denial ~= nil then
		return "a_" .. denial, nil
	end
	denial = Trade.capacityDeny(dataB, #offerA.uids, #offerB.uids)
	if denial ~= nil then
		return "b_" .. denial, nil
	end
	-- Um uid nunca pode existir nos dois perfis (proteção contra duplicação).
	for _, uid in offerA.uids do
		if find(dataB, uid) ~= nil then
			return "dup_uid", nil
		end
	end
	for _, uid in offerB.uids do
		if find(dataA, uid) ~= nil then
			return "dup_uid", nil
		end
	end

	local rate = rules.feeRate or 0
	local feeA = Trade.fee(offerA.coins, rate)
	local feeB = Trade.fee(offerB.coins, rate)
	local record = {
		id = session.id,
		at = now,
		users = { session.users[1], session.users[2] },
		gave = { describe(dataA, offerA), describe(dataB, offerB) },
		fees = { feeA, feeB },
	}

	-- Daqui para baixo nada falha: só move.
	local movingA = {}
	for _, uid in offerA.uids do
		table.insert(movingA, takeSlime(dataA, uid))
	end
	local movingB = {}
	for _, uid in offerB.uids do
		table.insert(movingB, takeSlime(dataB, uid))
	end
	local relock = if rules.relockOnTrade == false then 0 else rules.lockSeconds or 0
	for _, slime in movingA do
		slime.tradeLockedUntil = now + relock
		table.insert(dataB.inventory, slime)
	end
	for _, slime in movingB do
		slime.tradeLockedUntil = now + relock
		table.insert(dataA.inventory, slime)
	end
	dataA.coins = dataA.coins - offerA.coins + (offerB.coins - feeB)
	dataB.coins = dataB.coins - offerB.coins + (offerA.coins - feeA)
	for _, pair in { { dataA, dataB, offerA }, { dataB, dataA, offerB } } do
		local from, to, offer = pair[1], pair[2], pair[3]
		for materialId, amount in offer.materials do
			from.materials[materialId] -= amount
			if type(to.materials) ~= "table" then
				to.materials = {}
			end
			to.materials[materialId] = (to.materials[materialId] or 0) + amount
		end
	end
	return nil, record
end

-- Guarda o registro no perfil (mais novo primeiro, com limite).
function Trade.appendLog(data: any, record: any, side: number, limit: number)
	if type(data.tradeLog) ~= "table" then
		data.tradeLog = {}
	end
	local other = if side == 1 then 2 else 1
	table.insert(data.tradeLog, 1, {
		id = record.id,
		at = record.at,
		with = record.users[other],
		gave = record.gave[side],
		got = record.gave[other],
		fee = record.fees[side],
	})
	while #data.tradeLog > limit do
		table.remove(data.tradeLog)
	end
end

return Trade
