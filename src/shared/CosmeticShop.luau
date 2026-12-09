--!strict

-- Rodada 8: regras puras do Ateliê 2.0 (Config/CosmeticCatalog). Roda no Lune.
-- Eventos sazonais dos itens (janela que volta todo ano), loja do dia (mesmo
-- sorteio para todos por dia UTC), destaques, pacotes com desconto, compra com
-- moedas, pedido de compra com Robux, traje do personagem, guarda-roupa com
-- filtros e conjuntos favoritos.
--
-- Nada aqui lê o relógio: quem chama passa `now` (segundos Unix, UTC).
-- `forced` = { [eventId] = true } só no Studio (quem chama confere).
-- Estado no perfil (todos opcionais; nil = vazio):
--   data.cosmetics      lista de ids (slime + traje), como nas rodadas anteriores
--   data.outfit         { [slot] = id } traje do personagem
--   data.outfitHidden   true = não mostra o traje (pistola continua com a skin)
--   data.cosmeticSets   { { outfit = {slot=id}, slime = {slot=id} } } (até shop.maxSets)
-- Cosmético é só visual: nada aqui toca em atributo, renda, captura ou luta.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Seasonal = loadSibling("Seasonal")
local RNG = loadSibling("RNG")
local CosmeticRules = loadSibling("CosmeticRules")
local CosmeticAnchors = loadSibling("CosmeticAnchors")

local CosmeticShop = {}

local DAY = 86400

CosmeticShop.OUTFIT_SLOTS = CosmeticAnchors.OUTFIT_SLOTS
CosmeticShop.SLIME_SLOTS = CosmeticRules.SLOTS

CosmeticShop.OUTFIT_SLOT_NAMES = {
	chapeu = "Chapéu",
	oculos = "Óculos",
	roupa = "Roupa",
	mochila = "Mochila",
	luvas = "Luvas",
	pistola = "Pistola",
}

-- Índices do catálogo (feitos uma vez por config).
local indexCache: { [any]: any } = setmetatable({}, { __mode = "k" }) :: any

local function catalogOf(config: any): any
	return config.CosmeticCatalog
		or { events = {}, themes = {}, bundles = {}, shop = {}, slimeItems = {}, outfits = {} }
end

local function index(config: any): any
	local cached = indexCache[config]
	if cached ~= nil then
		return cached
	end
	local catalog = catalogOf(config)
	local built = { events = {}, themes = {}, bundles = {} }
	for _, event in catalog.events do
		built.events[event.id] = event
	end
	for _, theme in catalog.themes do
		built.themes[theme.id] = theme
	end
	for _, bundle in catalog.bundles do
		built.bundles[bundle.id] = bundle
	end
	indexCache[config] = built
	return built
end

function CosmeticShop.event(config: any, eventId: string?): any?
	if eventId == nil then
		return nil
	end
	return index(config).events[eventId]
end

function CosmeticShop.theme(config: any, themeId: string?): any?
	if themeId == nil then
		return nil
	end
	return index(config).themes[themeId]
end

function CosmeticShop.bundle(config: any, bundleId: any): any?
	if type(bundleId) ~= "string" then
		return nil
	end
	return index(config).bundles[bundleId]
end

-- Tema do item (itens antigos sem tema = "classico").
function CosmeticShop.themeOf(item: any): string
	return if type(item.theme) == "string" then item.theme else "classico"
end

-- Evento sazonal do item (nil = vende o ano todo).
function CosmeticShop.eventOf(config: any, item: any): string?
	local theme = CosmeticShop.theme(config, CosmeticShop.themeOf(item))
	return if theme ~= nil then theme.eventId else nil
end

-- "slime" ou "traje".
function CosmeticShop.kindOf(item: any): string
	return if item.kind == "traje" then "traje" else "slime"
end

-- Datas ---------------------------------------------------------------------------

-- Domingo de Páscoa (dias desde 1970-01-01), algoritmo gregoriano anônimo.
function CosmeticShop.easterDay(year: number): number
	local a = year % 19
	local b = math.floor(year / 100)
	local c = year % 100
	local d = math.floor(b / 4)
	local e = b % 4
	local f = math.floor((b + 8) / 25)
	local g = math.floor((b - f + 1) / 3)
	local h = (19 * a + b - d - g + 15) % 30
	local i = math.floor(c / 4)
	local k = c % 4
	local l = (32 + 2 * e + 2 * i - h - k) % 7
	local m = math.floor((a + 11 * h + 22 * l) / 451)
	local month = math.floor((h + l - 7 * m + 114) / 31)
	local day = ((h + l - 7 * m + 114) % 31) + 1
	return Seasonal.daysFromCivil(year, month, day)
end

local function approxYear(now: number): number
	return 1970 + math.floor(now / DAY / 365.2425)
end

-- Janelas (início, fim) em segundos Unix que podem conter `now`.
function CosmeticShop.windows(event: any, now: number): { { number } }
	local list: { { number } } = {}
	local year = approxYear(now)
	for candidate = year - 1, year + 1 do
		if type(event.window) == "table" then
			local start, finish = event.window.start, event.window.finish
			local finishYear = candidate
			if finish[1] < start[1] or (finish[1] == start[1] and finish[2] < start[2]) then
				finishYear += 1
			end
			table.insert(list, {
				Seasonal.toUnix({ candidate, start[1], start[2], 0, 0, 0 }),
				Seasonal.toUnix({ finishYear, finish[1], finish[2], 23, 59, 59 }),
			})
		elseif type(event.easter) == "table" then
			local easter = CosmeticShop.easterDay(candidate)
			table.insert(list, {
				(easter + event.easter[1]) * DAY,
				(easter + event.easter[2]) * DAY + DAY - 1,
			})
		end
	end
	return list
end

-- Evento ativo agora? Desligado (`enabled = false`) só liga forçado no Studio.
function CosmeticShop.eventActive(
	config: any,
	eventId: string?,
	now: number,
	forced: { [string]: boolean }?
): boolean
	local event = CosmeticShop.event(config, eventId)
	if event == nil then
		return false
	end
	if forced ~= nil and forced[event.id] == true then
		return true
	end
	if event.enabled ~= true then
		return false
	end
	for _, window in CosmeticShop.windows(event, now) do
		if now >= window[1] and now <= window[2] then
			return true
		end
	end
	local seasonal = if type(event.seasonalId) == "string" and config.seasonalById ~= nil
		then config.seasonalById[event.seasonalId]
		else nil
	if seasonal ~= nil and Seasonal.inPeriod(seasonal, now) then
		return true
	end
	return false
end

-- Ids dos eventos ativos agora (na ordem da config).
function CosmeticShop.activeEvents(
	config: any,
	now: number,
	forced: { [string]: boolean }?
): { string }
	local list: { string } = {}
	for _, event in catalogOf(config).events do
		if CosmeticShop.eventActive(config, event.id, now, forced) then
			table.insert(list, event.id)
		end
	end
	return list
end

-- O item pode ser comprado agora (fora de temporada = não)?
function CosmeticShop.inSeason(
	config: any,
	item: any,
	now: number,
	forced: { [string]: boolean }?
): boolean
	local eventId = CosmeticShop.eventOf(config, item)
	return eventId == nil or CosmeticShop.eventActive(config, eventId, now, forced)
end

-- Loja do dia ---------------------------------------------------------------------

function CosmeticShop.dayKey(now: number): number
	return math.floor(now / DAY)
end

-- Segundos até a próxima troca (meia-noite UTC).
function CosmeticShop.secondsToReset(now: number): number
	return (CosmeticShop.dayKey(now) + 1) * DAY - now
end

-- Semana que troca na segunda 00:00 UTC (01/01/1970 foi quinta).
function CosmeticShop.weekKey(now: number): number
	return math.floor((CosmeticShop.dayKey(now) + 3) / 7)
end

local function weightedPick(
	list: { any },
	weights: { [string]: number },
	count: number,
	rng: () -> number
): { string }
	local pool = table.clone(list)
	local picked: { string } = {}
	while #picked < count and #pool > 0 do
		local total = 0
		for _, item in pool do
			total += weights[item.rarityId] or 1
		end
		local roll = rng() * total
		local chosen = #pool
		for position, item in pool do
			roll -= weights[item.rarityId] or 1
			if roll < 0 then
				chosen = position
				break
			end
		end
		table.insert(picked, pool[chosen].id)
		table.remove(pool, chosen)
	end
	return picked
end

-- Itens da loja do dia (ids). Determinístico pelo dia UTC: todo servidor mostra
-- o mesmo. Só itens que vendem o ano todo (sazonais ficam nos Destaques).
function CosmeticShop.dailyShop(config: any, day: number): { string }
	local catalog = catalogOf(config)
	local shop = catalog.shop
	local count = math.clamp(shop.dailyCount or 8, 6, 8)
	local outfitsCount = math.clamp(shop.dailyOutfits or 2, 0, count)
	local slimePool, outfitPool = {}, {}
	for _, item in catalog.slimeItems do
		if CosmeticShop.eventOf(config, item) == nil then
			table.insert(slimePool, item)
		end
	end
	for _, item in catalog.outfits do
		if CosmeticShop.eventOf(config, item) == nil then
			table.insert(outfitPool, item)
		end
	end
	local rng = RNG.makeStream(day * 7919 + 104729)
	-- Descarta os primeiros números (o gerador "esquenta").
	for _ = 1, 3 do
		rng()
	end
	local weights = shop.dailyWeights or {}
	local picked = weightedPick(outfitPool, weights, outfitsCount, rng)
	for _, id in weightedPick(slimePool, weights, count - #picked, rng) do
		table.insert(picked, id)
	end
	return picked
end

function CosmeticShop.isDaily(config: any, itemId: string, now: number): boolean
	return table.find(CosmeticShop.dailyShop(config, CosmeticShop.dayKey(now)), itemId) ~= nil
end

-- Preço em moedas agora (com o desconto da loja do dia).
function CosmeticShop.coinPrice(config: any, item: any, now: number): number
	local coins = if type(item.coins) == "number" then item.coins else 0
	if coins > 0 and item.catalog == true and CosmeticShop.isDaily(config, item.id, now) then
		local discount = catalogOf(config).shop.dailyDiscount or 0
		return math.max(1, math.floor(coins * (1 - discount) + 0.5))
	end
	return coins
end

-- Destaques: tema da semana + temas dos eventos ativos + itens fixos.
function CosmeticShop.featured(config: any, now: number, forced: { [string]: boolean }?): any
	local catalog = catalogOf(config)
	local yearRound: { string } = {}
	for _, theme in catalog.themes do
		if theme.eventId == nil and theme.id ~= "classico" then
			table.insert(yearRound, theme.id)
		end
	end
	local weekTheme = if #yearRound > 0
		then yearRound[CosmeticShop.weekKey(now) % #yearRound + 1]
		else nil
	local eventThemes: { string } = {}
	for _, theme in catalog.themes do
		if
			theme.eventId ~= nil and CosmeticShop.eventActive(config, theme.eventId, now, forced)
		then
			table.insert(eventThemes, theme.id)
		end
	end
	local itemIds: { string } = {}
	for _, id in catalog.shop.featuredExtra or {} do
		local item = config.cosmeticsById[id]
		if item ~= nil and CosmeticShop.inSeason(config, item, now, forced) then
			table.insert(itemIds, id)
		end
	end
	local secondsToWeek = (CosmeticShop.weekKey(now) + 1) * 7 * DAY - 3 * DAY - now
	return {
		weekTheme = weekTheme,
		eventThemes = eventThemes,
		itemIds = itemIds,
		secondsToWeek = secondsToWeek,
	}
end

-- Compra com moedas -----------------------------------------------------------------

-- Códigos: "unknown", "owned", "not_for_coins", "off_season", "not_enough_coins".
function CosmeticShop.buyDeny(
	data: any,
	config: any,
	itemId: any,
	now: number,
	forced: { [string]: boolean }?
): string?
	if type(itemId) ~= "string" then
		return "unknown"
	end
	local item = config.cosmeticsById[itemId]
	if item == nil then
		return "unknown"
	end
	if CosmeticRules.owns(data, itemId) then
		return "owned"
	end
	if type(item.coins) ~= "number" or item.coins <= 0 then
		return "not_for_coins"
	end
	if not CosmeticShop.inSeason(config, item, now, forced) then
		return "off_season"
	end
	if type(data.coins) ~= "number" or data.coins < CosmeticShop.coinPrice(config, item, now) then
		return "not_enough_coins"
	end
	return nil
end

-- Compra já conferida. Devolve o preço cobrado.
function CosmeticShop.buy(data: any, config: any, itemId: string, now: number): number
	local item = config.cosmeticsById[itemId]
	local price = CosmeticShop.coinPrice(config, item, now)
	data.coins -= price
	CosmeticRules.grant(data, { itemId })
	return price
end

-- Pedido de compra com Robux (o servidor só abre o prompt se der nil).
-- Códigos: "unknown", "owned", "no_product", "off_season".
function CosmeticShop.robuxDeny(
	data: any,
	config: any,
	itemId: any,
	now: number,
	forced: { [string]: boolean }?
): string?
	if type(itemId) ~= "string" then
		return "unknown"
	end
	local item = config.cosmeticsById[itemId]
	if item == nil then
		return "unknown"
	end
	if CosmeticRules.owns(data, itemId) then
		return "owned"
	end
	local product = if type(item.productKey) == "string" and item.productKey ~= ""
		then config.devProductsById[item.productKey]
		else nil
	if product == nil then
		return "no_product"
	end
	if not CosmeticShop.inSeason(config, item, now, forced) then
		return "off_season"
	end
	return nil
end

-- Pacotes -------------------------------------------------------------------------

-- Quanto falta e quanto custa (só os itens que a pessoa ainda não tem).
function CosmeticShop.bundleQuote(data: any, config: any, bundle: any): any
	local missing: { string } = {}
	local value = 0
	for _, id in bundle.itemIds do
		if not CosmeticRules.owns(data, id) then
			table.insert(missing, id)
			local item = config.cosmeticsById[id]
			value += if item ~= nil and type(item.coins) == "number" then item.coins else 0
		end
	end
	local discount = catalogOf(config).shop.bundleDiscount or 0
	local coins = 0
	if value > 0 then
		coins = math.max(50, math.floor(value * (1 - discount) / 50 + 0.5) * 50)
	end
	return {
		missing = missing,
		value = value,
		coins = coins,
		total = #bundle.itemIds,
		discount = discount,
	}
end

-- Códigos: "unknown", "off_season", "owned_all", "not_enough_coins".
function CosmeticShop.bundleDeny(
	data: any,
	config: any,
	bundleId: any,
	now: number,
	forced: { [string]: boolean }?
): string?
	local bundle = CosmeticShop.bundle(config, bundleId)
	if bundle == nil then
		return "unknown"
	end
	if
		bundle.eventId ~= nil and not CosmeticShop.eventActive(config, bundle.eventId, now, forced)
	then
		return "off_season"
	end
	local quote = CosmeticShop.bundleQuote(data, config, bundle)
	if #quote.missing == 0 then
		return "owned_all"
	end
	if type(data.coins) ~= "number" or data.coins < quote.coins then
		return "not_enough_coins"
	end
	return nil
end

-- Compra já conferida. Devolve (preço, quantos itens entraram).
function CosmeticShop.buyBundle(data: any, config: any, bundleId: string): (number, number)
	local bundle = CosmeticShop.bundle(config, bundleId) :: any
	local quote = CosmeticShop.bundleQuote(data, config, bundle)
	data.coins -= quote.coins
	return quote.coins, CosmeticRules.grant(data, quote.missing)
end

-- Códigos: "unknown", "off_season", "owned_all", "partly_owned", "no_product".
function CosmeticShop.bundleRobuxDeny(
	data: any,
	config: any,
	bundleId: any,
	now: number,
	forced: { [string]: boolean }?
): string?
	local bundle = CosmeticShop.bundle(config, bundleId)
	if bundle == nil then
		return "unknown"
	end
	if
		bundle.eventId ~= nil and not CosmeticShop.eventActive(config, bundle.eventId, now, forced)
	then
		return "off_season"
	end
	local quote = CosmeticShop.bundleQuote(data, config, bundle)
	if #quote.missing == 0 then
		return "owned_all"
	end
	-- Rodada 11: o preço em Robux é o do pacote inteiro; com parte já sua, só moedas.
	if #quote.missing < #bundle.itemIds then
		return "partly_owned"
	end
	if config.devProductsById[bundle.productKey] == nil then
		return "no_product"
	end
	return nil
end

-- Traje do personagem ------------------------------------------------------------------

function CosmeticShop.outfitOf(data: any): { [string]: string }
	local result: { [string]: string } = {}
	if type(data.outfit) == "table" then
		for slot, id in data.outfit do
			if type(slot) == "string" and type(id) == "string" then
				result[slot] = id
			end
		end
	end
	return result
end

-- `itemId` "" tira o item do slot.
-- Códigos: "bad_slot", "unknown", "not_owned", "wrong_slot".
function CosmeticShop.outfitDeny(data: any, config: any, slot: any, itemId: any): string?
	if type(slot) ~= "string" or table.find(CosmeticShop.OUTFIT_SLOTS, slot) == nil then
		return "bad_slot"
	end
	if itemId == "" then
		return nil
	end
	if type(itemId) ~= "string" then
		return "unknown"
	end
	local item = config.cosmeticsById[itemId]
	if item == nil or CosmeticShop.kindOf(item) ~= "traje" then
		return "unknown"
	end
	if not CosmeticRules.owns(data, itemId) then
		return "not_owned"
	end
	if item.slot ~= slot then
		return "wrong_slot"
	end
	return nil
end

function CosmeticShop.equipOutfit(data: any, slot: string, itemId: string)
	if type(data.outfit) ~= "table" then
		data.outfit = {}
	end
	if itemId == "" then
		data.outfit[slot] = nil
	else
		data.outfit[slot] = itemId
	end
end

function CosmeticShop.setHidden(data: any, hidden: boolean)
	data.outfitHidden = if hidden then true else nil
end

-- O que vai no atributo "Traje" do jogador (todos os clientes desenham).
-- Ordem fixa dos slots; a pistola não entra (a skin vai direto na Tool).
function CosmeticShop.outfitAttribute(data: any): string
	if data.outfitHidden == true then
		return ""
	end
	local outfit = CosmeticShop.outfitOf(data)
	local ids: { string } = {}
	for _, slot in CosmeticShop.OUTFIT_SLOTS do
		if slot ~= "pistola" and outfit[slot] ~= nil then
			table.insert(ids, outfit[slot])
		end
	end
	return table.concat(ids, ",")
end

-- Lê o atributo "Traje" (ids desconhecidos somem).
function CosmeticShop.parseOutfit(config: any, encoded: any): { string }
	local ids: { string } = {}
	if type(encoded) ~= "string" or encoded == "" or #encoded > 600 then
		return ids
	end
	for id in string.gmatch(encoded, "[^,]+") do
		local item = config.cosmeticsById[id]
		if item ~= nil and CosmeticShop.kindOf(item) == "traje" and #ids < 8 then
			table.insert(ids, id)
		end
	end
	return ids
end

-- Skin da pistola equipada (definição) ou nil.
function CosmeticShop.gunSkin(data: any, config: any): any?
	local id = CosmeticShop.outfitOf(data).pistola
	local item = if id ~= nil then config.cosmeticsById[id] else nil
	if item ~= nil and type(item.skin) == "table" then
		return item.skin
	end
	return nil
end

-- Provar: a lista atual com o item provado no lugar do que ocupa o mesmo slot.
function CosmeticShop.tryOn(config: any, current: { string }, itemId: string): { string }
	local item = config.cosmeticsById[itemId]
	local result: { string } = {}
	for _, id in current do
		local other = config.cosmeticsById[id]
		if
			item == nil
			or other == nil
			or other.slot ~= item.slot
			or CosmeticShop.kindOf(other) ~= CosmeticShop.kindOf(item)
		then
			table.insert(result, id)
		end
	end
	if item ~= nil then
		table.insert(result, itemId)
	end
	return result
end

-- Guarda-roupa -------------------------------------------------------------------------

export type Filter = {
	kind: string?, -- "slime" | "traje" | nil (todos)
	theme: string?,
	slot: string?,
	ownedOnly: boolean?,
}

-- Itens que passam no filtro, em ordem: tema (ordem da config), slot, raridade, nome.
function CosmeticShop.wardrobe(data: any, config: any, filter: Filter): { any }
	local catalog = catalogOf(config)
	local themeOrder: { [string]: number } = {}
	for position, theme in catalog.themes do
		themeOrder[theme.id] = position
	end
	local slotOrder: { [string]: number } = {}
	for position, slot in CosmeticShop.SLIME_SLOTS do
		slotOrder[slot] = position
	end
	for position, slot in CosmeticShop.OUTFIT_SLOTS do
		slotOrder[slot] = 10 + position
	end
	local list: { any } = {}
	local sources = { config.Cosmetics or {}, config.Outfits or {} }
	for _, source in sources do
		for _, item in source do
			local keep = (filter.kind == nil or CosmeticShop.kindOf(item) == filter.kind)
				and (filter.theme == nil or CosmeticShop.themeOf(item) == filter.theme)
				and (filter.slot == nil or item.slot == filter.slot)
				and (filter.ownedOnly ~= true or CosmeticRules.owns(data, item.id))
			if keep then
				table.insert(list, item)
			end
		end
	end
	local function rarityOrder(item: any): number
		local rarity = if item.rarityId ~= nil then config.raritiesById[item.rarityId] else nil
		return if rarity ~= nil then rarity.order else 0
	end
	table.sort(list, function(a, b)
		local ta = themeOrder[CosmeticShop.themeOf(a)] or 99
		local tb = themeOrder[CosmeticShop.themeOf(b)] or 99
		if ta ~= tb then
			return ta < tb
		end
		local sa, sb = slotOrder[a.slot] or 50, slotOrder[b.slot] or 50
		if sa ~= sb then
			return sa < sb
		end
		local ra, rb = rarityOrder(a), rarityOrder(b)
		if ra ~= rb then
			return ra < rb
		end
		return a.id < b.id
	end)
	return list
end

-- Conjuntos favoritos ----------------------------------------------------------------

local function maxSets(config: any): number
	return catalogOf(config).shop.maxSets or 6
end

function CosmeticShop.sets(data: any): { any }
	return if type(data.cosmeticSets) == "table" then data.cosmeticSets else {}
end

-- Salva o traje atual + o visual do slime `uid` (opcional) no espaço `slot` (1..max).
-- Códigos: "bad_index", "empty".
function CosmeticShop.saveSetDeny(_data: any, config: any, slot: any): string?
	if type(slot) ~= "number" or slot ~= math.floor(slot) or slot < 1 or slot > maxSets(config) then
		return "bad_index"
	end
	return nil
end

function CosmeticShop.saveSet(data: any, config: any, slot: number, uid: string?)
	if type(data.cosmeticSets) ~= "table" then
		data.cosmeticSets = {}
	end
	local slime = if uid ~= nil then CosmeticRules.equippedFor(data, uid) else {}
	local entry = { outfit = CosmeticShop.outfitOf(data), slime = slime }
	-- Lista densa: espaço novo vai para o fim.
	local sets = data.cosmeticSets
	if slot > #sets then
		table.insert(sets, entry)
	else
		sets[slot] = entry
	end
	while #sets > maxSets(config) do
		table.remove(sets)
	end
end

-- Veste o conjunto: só o que a pessoa ainda tem. Devolve quantos itens entraram.
-- Códigos de negação: "bad_index", "missing_slime".
function CosmeticShop.applySetDeny(data: any, slot: any, uid: any): string?
	local sets = CosmeticShop.sets(data)
	if type(slot) ~= "number" or sets[slot] == nil then
		return "bad_index"
	end
	if uid ~= nil and uid ~= "" then
		local found = false
		for _, slime in data.inventory or {} do
			if slime.uid == uid then
				found = true
			end
		end
		if not found then
			return "missing_slime"
		end
	end
	return nil
end

function CosmeticShop.applySet(data: any, config: any, slot: number, uid: string?): number
	local entry = CosmeticShop.sets(data)[slot]
	local applied = 0
	data.outfit = {}
	for outfitSlot, id in entry.outfit or {} do
		if CosmeticShop.outfitDeny(data, config, outfitSlot, id) == nil then
			CosmeticShop.equipOutfit(data, outfitSlot, id)
			applied += 1
		end
	end
	if uid ~= nil and uid ~= "" then
		for _, slimeSlot in CosmeticRules.SLOTS do
			CosmeticRules.equip(data, uid, slimeSlot, "")
		end
		for slimeSlot, id in entry.slime or {} do
			if CosmeticRules.equipDeny(data, config, uid, slimeSlot, id) == nil then
				CosmeticRules.equip(data, uid, slimeSlot, id)
				applied += 1
			end
		end
	end
	return applied
end

function CosmeticShop.deleteSet(data: any, slot: number)
	local sets = CosmeticShop.sets(data)
	if sets[slot] ~= nil then
		table.remove(sets, slot)
	end
end

-- Limpeza (chamada por CosmeticRules.prune): traje com item que não tem ou slot
-- errado sai; conjuntos ficam (podem ter item que voltou a ter), só a forma é conferida.
function CosmeticShop.prune(data: any, config: any)
	if data.outfit ~= nil then
		local clean: { [string]: string } = {}
		for slot, id in CosmeticShop.outfitOf(data) do
			if CosmeticShop.outfitDeny(data, config, slot, id) == nil then
				clean[slot] = id
			end
		end
		data.outfit = if next(clean) ~= nil then clean else nil
	end
	if data.outfitHidden ~= nil and data.outfitHidden ~= true then
		data.outfitHidden = nil
	end
	if data.cosmeticSets ~= nil then
		local kept: { any } = {}
		if type(data.cosmeticSets) == "table" then
			for _, entry in data.cosmeticSets do
				if type(entry) == "table" and #kept < maxSets(config) then
					local outfit, slime = {}, {}
					for slot, id in if type(entry.outfit) == "table" then entry.outfit else {} do
						if type(slot) == "string" and type(id) == "string" then
							outfit[slot] = id
						end
					end
					for slot, id in if type(entry.slime) == "table" then entry.slime else {} do
						if type(slot) == "string" and type(id) == "string" then
							slime[slot] = id
						end
					end
					table.insert(kept, { outfit = outfit, slime = slime })
				end
			end
		end
		data.cosmeticSets = if #kept > 0 then kept else nil
	end
end

-- Estado leve para o cliente (o catálogo em si o cliente lê da Config).
function CosmeticShop.view(data: any, config: any, now: number, forced: { [string]: boolean }?): any
	local owned: { string } = {}
	for _, id in if type(data.cosmetics) == "table" then data.cosmetics else {} do
		if type(id) == "string" then
			table.insert(owned, id)
		end
	end
	local bundles = {}
	for _, bundle in catalogOf(config).bundles do
		if
			bundle.eventId == nil or CosmeticShop.eventActive(config, bundle.eventId, now, forced)
		then
			local quote = CosmeticShop.bundleQuote(data, config, bundle)
			table.insert(bundles, {
				id = bundle.id,
				coins = quote.coins,
				missing = #quote.missing,
				total = quote.total,
			})
		end
	end
	return {
		owned = owned,
		coins = if type(data.coins) == "number" then data.coins else 0,
		outfit = CosmeticShop.outfitOf(data),
		hidden = data.outfitHidden == true,
		sets = CosmeticShop.sets(data),
		daily = CosmeticShop.dailyShop(config, CosmeticShop.dayKey(now)),
		dailyResetIn = CosmeticShop.secondsToReset(now),
		featured = CosmeticShop.featured(config, now, forced),
		activeEvents = CosmeticShop.activeEvents(config, now, forced),
		bundles = bundles,
		now = now,
	}
end

return CosmeticShop
