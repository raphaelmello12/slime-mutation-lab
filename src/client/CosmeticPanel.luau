--!strict

-- Painel Ateliê 2.0 (rodada 8): cosméticos de slime e trajes do personagem.
-- Abas: Loja do Dia (troca à meia-noite UTC), Destaques (tema da semana e
-- eventos), Pacotes (desconto por tema), Guarda-roupa (filtros por tema/lugar) e
-- Conjuntos (favoritos salvos). Provar mostra o item no slime ou no personagem
-- antes de comprar. Só visual: nenhum item muda Poder, renda, captura ou luta.
--
-- O catálogo vem da Config (o cliente já tem); o servidor manda só o estado leve
-- (itens seus, traje, conjuntos, loja do dia...) pelo remote CosmeticShopState.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local SlimeVisual = require(script.Parent:WaitForChild("SlimeVisual")) :: any
local OutfitVisual = require(script.Parent:WaitForChild("OutfitVisual")) :: any

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CosmeticShop = require(Shared:WaitForChild("CosmeticShop")) :: any
local RarityStyle = require(Shared:WaitForChild("RarityStyle")) :: any
local Locale = require(Shared:WaitForChild("Locale")) :: any

local CosmeticPanel = {}

local PAGE_SIZE = 8
local MARKER = "AtelieMarcador"
local TABS = { "daily", "featured", "bundles", "wardrobe", "sets" }
local TAB_KEYS = {
	daily = "atelier.tab.daily",
	featured = "atelier.tab.featured",
	bundles = "atelier.tab.bundles",
	wardrobe = "atelier.tab.wardrobe",
	sets = "atelier.tab.sets",
}

local tab = "daily"
local selectedUid: string? = nil
local tryIds: { string } = {}
local previewMode = "slime"
local filter = { kind = "slime", theme = nil :: string?, slot = nil :: string?, ownedOnly = false }
local page = 1

local shopState: any = nil
local receivedAt = 0
local requestedAt = -math.huge
local lastBody: Instance? = nil
local lastActions: any = nil
local actionRemote: RemoteEvent? = nil
local started = false

local config: any = nil
local function getConfig(): any
	if config == nil then
		config = require(Shared:WaitForChild("Config")) :: any
	end
	return config
end

local function t(key: string, args: any?): string
	return Locale.t(key, args)
end

local function send(payload: any)
	local remote = actionRemote
	if remote ~= nil then
		remote:FireServer(payload)
	end
end

local function requestState()
	requestedAt = os.clock()
	send({ action = "state" })
end

local function isOpen(): boolean
	local body = lastBody
	if body == nil or body.Parent == nil or body:FindFirstChild(MARKER) == nil then
		return false
	end
	local panel = body.Parent
	return panel ~= nil and panel:IsA("GuiObject") and panel.Visible
end

local function start()
	if started then
		return
	end
	started = true
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	task.spawn(function()
		local action = folder:WaitForChild("CosmeticShop", 30)
		local state = folder:WaitForChild("CosmeticShopState", 30)
		if action ~= nil and action:IsA("RemoteEvent") then
			actionRemote = action
			requestState()
		end
		if state ~= nil and state:IsA("RemoteEvent") then
			state.OnClientEvent:Connect(function(view: any)
				if type(view) ~= "table" then
					return
				end
				shopState = view
				receivedAt = os.clock()
				if isOpen() and lastActions ~= nil then
					lastActions.refreshPanel()
				end
			end)
		end
	end)
end

-- Hud: "Visual" na Bolsa abre o Ateliê já no slime.
function CosmeticPanel.select(uid: string?)
	selectedUid = uid
	tryIds = {}
	previewMode = "slime"
	if uid ~= nil then
		tab = "wardrobe"
		filter.kind = "slime"
		page = 1
	end
end

-- Textos ---------------------------------------------------------------------------

local function itemName(item: any): string
	local key = `cosm.{item.id}`
	if Locale.keys()[key] ~= nil then
		return t(key)
	end
	return tostring(item.displayName)
end

local function themeName(themeId: string): string
	return t(`cosm.theme.{themeId}`)
end

local function slotName(slot: string): string
	return t(`atelier.slot.{slot}`)
end

local function rarityName(rarityId: string?): string
	if rarityId == nil then
		return ""
	end
	return t(`rarity.{rarityId}`)
end

-- Estado ----------------------------------------------------------------------------

local function ownedSet(state: any): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, id in if shopState ~= nil then shopState.owned else {} do
		set[id] = true
	end
	-- Antes do estado do Ateliê chegar, os itens antigos vêm no snapshot.
	for _, item in state.cosmetics or {} do
		if item.owned == true then
			set[item.id] = true
		end
	end
	return set
end

local function findSlime(state: any, uid: string?): any?
	for _, slime in state.inventory or {} do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end

local function currentOutfit(): { [string]: string }
	return if shopState ~= nil and type(shopState.outfit) == "table" then shopState.outfit else {}
end

local function outfitIds(): { string }
	local ids: { string } = {}
	local outfit = currentOutfit()
	for _, slot in CosmeticShop.OUTFIT_SLOTS do
		if outfit[slot] ~= nil and slot ~= "pistola" then
			table.insert(ids, outfit[slot])
		end
	end
	return ids
end

local function forcedEvents(): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, id in if shopState ~= nil then shopState.activeEvents else {} do
		set[id] = true
	end
	return set
end

-- No servidor a temporada é conferida de novo; aqui só para mostrar.
local function inSeason(item: any): boolean
	local eventId = CosmeticShop.eventOf(getConfig(), item)
	return eventId == nil or forcedEvents()[eventId] == true
end

local function isDaily(itemId: string): boolean
	return shopState ~= nil and table.find(shopState.daily, itemId) ~= nil
end

local function coinPrice(item: any): number
	local coins = tonumber(item.coins) or 0
	if coins > 0 and item.catalog == true and isDaily(item.id) then
		local discount = getConfig().CosmeticCatalog.shop.dailyDiscount or 0
		return math.max(1, math.floor(coins * (1 - discount) + 0.5))
	end
	return coins
end

-- Peças de UI ------------------------------------------------------------------------

local function header(body: Instance, text: string, order: number, color: Color3?): TextLabel
	local label = Ui.label(body, text, 15, color or Ui.COLORS.accent)
	label.Font = Enum.Font.GothamBold
	label.LayoutOrder = order
	return label
end

local function toggleTry(itemId: string)
	local index = table.find(tryIds, itemId)
	if index ~= nil then
		table.remove(tryIds, index)
	else
		local item = getConfig().cosmeticsById[itemId]
		previewMode = if item ~= nil and CosmeticShop.kindOf(item) == "traje"
			then "char"
			else "slime"
		tryIds = { itemId }
	end
end

local function itemCard(
	body: Instance,
	item: any,
	order: number,
	state: any,
	owned: { [string]: boolean }
)
	local cfg = getConfig()
	local card = Ui.card(body, tostring(item.id), order)
	local isOutfit = CosmeticShop.kindOf(item) == "traje"
	local slime = findSlime(state, selectedUid)
	local mine = owned[item.id] == true
	local equipped = false
	if isOutfit then
		equipped = currentOutfit()[item.slot] == item.id
	elseif slime ~= nil and type(slime.equipped) == "table" then
		equipped = slime.equipped[item.slot] == item.id
	end
	local titleText = itemName(item)
	if mine then
		titleText ..= `  [{if equipped then t("atelier.equipped") else t("atelier.owned")}]`
	end
	local title = Ui.label(card, titleText, 15)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	if item.rarityId ~= nil then
		title.TextColor3 = Ui.colorFrom(RarityStyle.get(cfg, item.rarityId).color)
	end

	local details: { string } = {}
	if item.rarityId ~= nil then
		table.insert(details, rarityName(item.rarityId))
	end
	table.insert(details, themeName(CosmeticShop.themeOf(item)))
	table.insert(details, slotName(item.slot))
	local seasonal = CosmeticShop.eventOf(cfg, item)
	if seasonal ~= nil then
		table.insert(
			details,
			if inSeason(item) then t(`cosm.event.{seasonal}`) else t("atelier.offSeason")
		)
	end
	if isDaily(item.id) and not mine then
		local discount = cfg.CosmeticCatalog.shop.dailyDiscount or 0
		table.insert(
			details,
			t("atelier.dailyDiscount", { pct = math.floor(discount * 100 + 0.5) })
		)
	end
	Ui.paragraph(card, table.concat(details, " · "), 12, Ui.COLORS.muted).LayoutOrder = 2
	local coins = tonumber(item.coins) or 0
	if
		not mine
		and coins <= 0
		and type(item.description) == "string"
		and item.description ~= ""
	then
		Ui.paragraph(card, t("atelier.howToGet", { text = item.description }), 12, Ui.COLORS.muted).LayoutOrder =
			3
	end

	local row = Ui.row(card, 4, 30)
	local itemId = tostring(item.id)
	local trying = table.find(tryIds, itemId) ~= nil
	local width = UDim2.new(0.25, -5, 1, 0)
	Ui.button(
		row,
		if trying then t("atelier.trying") else t("atelier.tryOn"),
		if trying then "primary" else "normal",
		width,
		function()
			toggleTry(itemId)
			lastActions.refreshPanel()
		end
	).TextSize =
		12
	if mine then
		local wide = UDim2.new(0.5, -5, 1, 0)
		if isOutfit then
			Ui.button(
				row,
				if equipped then t("atelier.unequip") else t("atelier.equip"),
				if equipped then "normal" else "primary",
				wide,
				function()
					tryIds = {}
					send({
						action = "outfit",
						slot = item.slot,
						id = if equipped then "" else itemId,
					})
				end
			)
		elseif slime == nil then
			Ui.button(row, t("atelier.noSlime"), "disabled", wide, function() end).TextSize = 11
		else
			Ui.button(
				row,
				if equipped then t("atelier.unequip") else t("atelier.equip"),
				if equipped then "normal" else "primary",
				wide,
				function()
					tryIds = {}
					lastActions.equipCosmetic(slime.uid, item.slot, if equipped then "" else itemId)
				end
			)
		end
		return
	end
	local open = inSeason(item)
	if coins > 0 then
		local price = coinPrice(item)
		local affordable = open and (tonumber(state.coins) or 0) >= price
		Ui.button(
			row,
			t("atelier.buyCoins", { price = Ui.formatCoins(price) }),
			if affordable then "primary" else "disabled",
			UDim2.new(0.37, -5, 1, 0),
			function()
				if not open then
					lastActions.toast(t("atelier.offSeason"))
				elseif affordable then
					send({ action = "buy", id = itemId, price = price })
				else
					lastActions.toast("Moedas insuficientes.")
				end
			end
		).TextSize =
			12
	end
	local productKey = tostring(item.productKey or "")
	if productKey ~= "" and cfg.devProductsById[productKey] ~= nil then
		Ui.button(
			row,
			t("atelier.buyRobux", { robux = tostring(item.robuxLabel) }),
			if open then "premium" else "disabled",
			UDim2.new(0.18, -5, 1, 0),
			function()
				if open then
					send({ action = "buyRobux", id = itemId })
				else
					lastActions.toast(t("atelier.offSeason"))
				end
			end
		).TextSize =
			12
		if state.isStudio == true then
			Ui.button(row, "Sim", "normal", UDim2.new(0.12, -5, 1, 0), function()
				lastActions.simulate(productKey)
				task.delay(1, requestState)
			end).TextSize =
				11
		end
	end
end

-- Prévia: slime (com o item provado) ou personagem / pistola.
local function previewCard(body: Instance, state: any, order: number)
	local cfg = getConfig()
	local card = Ui.card(body, "Previa", order)
	local modes = Ui.row(card, 1, 26)
	local half = UDim2.new(0.5, -3, 1, 0)
	Ui.button(
		modes,
		t("atelier.previewSlime"),
		if previewMode == "slime" then "primary" else "normal",
		half,
		function()
			previewMode = "slime"
			lastActions.refreshPanel()
		end
	).TextSize =
		12
	Ui.button(
		modes,
		t("atelier.previewChar"),
		if previewMode == "char" then "primary" else "normal",
		half,
		function()
			previewMode = "char"
			lastActions.refreshPanel()
		end
	).TextSize =
		12

	local holder = Ui.frame(card, "Retrato")
	holder.LayoutOrder = 3
	holder.Size = UDim2.new(1, 0, 0, 160)
	local inventory = state.inventory or {}
	if previewMode == "slime" then
		-- Escolha do slime: ◀ nome ▶.
		local index = 1
		for position, entry in inventory do
			if entry.uid == selectedUid then
				index = position
			end
		end
		local picker = Ui.row(card, 2, 26)
		local slime = findSlime(state, selectedUid)
		local function step(delta: number)
			if #inventory == 0 then
				return
			end
			local nextIndex = (index - 1 + delta) % #inventory + 1
			selectedUid = inventory[nextIndex].uid
			lastActions.refreshPanel()
		end
		Ui.button(picker, "◀", "normal", UDim2.new(0, 40, 1, 0), function()
			step(-1)
		end)
		local name = Ui.label(
			picker,
			if slime ~= nil then tostring(slime.displayName) else t("atelier.noSlime"),
			13
		)
		name.Size = UDim2.new(1, -92, 1, 0)
		name.TextXAlignment = Enum.TextXAlignment.Center
		Ui.button(picker, "▶", "normal", UDim2.new(0, 40, 1, 0), function()
			step(1)
		end)
		if slime ~= nil then
			local extras: { string } = {}
			for _, id in tryIds do
				local item = cfg.cosmeticsById[id]
				if item ~= nil and CosmeticShop.kindOf(item) == "slime" then
					table.insert(extras, id)
				end
			end
			local viewport = SlimeVisual.portrait(
				holder,
				slime.visual,
				cfg,
				UDim2.fromOffset(160, 160),
				if #extras > 0 then extras else nil
			)
			viewport.Position = UDim2.fromScale(0.5, 0)
			viewport.AnchorPoint = Vector2.new(0.5, 0)
		end
	else
		local gunTry: string? = nil
		local ids = outfitIds()
		for _, id in tryIds do
			local item = cfg.cosmeticsById[id]
			if item ~= nil and CosmeticShop.kindOf(item) == "traje" then
				if item.slot == "pistola" then
					gunTry = id
				else
					ids = CosmeticShop.tryOn(cfg, ids, id)
				end
			end
		end
		local frame = if gunTry ~= nil
			then OutfitVisual.gunPortrait(holder, gunTry, UDim2.fromOffset(160, 160))
			else OutfitVisual.portrait(holder, ids, UDim2.fromOffset(160, 160))
		frame.Position = UDim2.fromScale(0.5, 0)
		frame.AnchorPoint = Vector2.new(0.5, 0)
		local hidden = shopState ~= nil and shopState.hidden == true
		local hide = Ui.row(card, 5, 26)
		Ui.button(
			hide,
			if hidden then t("atelier.showOutfit") else t("atelier.hideOutfit"),
			"normal",
			UDim2.fromScale(1, 1),
			function()
				send({ action = "hide", hidden = not hidden })
			end
		).TextSize =
			12
	end
	if #tryIds > 0 then
		local names: { string } = {}
		for _, id in tryIds do
			local item = cfg.cosmeticsById[id]
			table.insert(names, if item ~= nil then itemName(item) else id)
		end
		local row = Ui.row(card, 4, 26)
		local label =
			Ui.label(row, `{t("atelier.trying")}: {table.concat(names, ", ")}`, 12, Ui.COLORS.warn)
		label.Size = UDim2.new(0.7, -3, 1, 0)
		Ui.button(row, t("atelier.clearTry"), "normal", UDim2.new(0.3, -3, 1, 0), function()
			tryIds = {}
			lastActions.refreshPanel()
		end).TextSize =
			11
	end
end

-- Abas -------------------------------------------------------------------------------

local function renderDaily(body: Instance, state: any, owned: { [string]: boolean }, order: number)
	local cfg = getConfig()
	local left = if shopState ~= nil then shopState.dailyResetIn - (os.clock() - receivedAt) else 0
	header(
		body,
		`{t("atelier.tab.daily")} · {t("atelier.resetIn", { time = Ui.formatDuration(left) })}`,
		order
	)
	for index, id in if shopState ~= nil then shopState.daily else {} do
		local item = cfg.cosmeticsById[id]
		if item ~= nil then
			itemCard(body, item, order + index, state, owned)
		end
	end
	Ui.paragraph(body, t("atelier.alsoCoins"), 12, Ui.COLORS.muted).LayoutOrder = order + 50
end

local function themeItems(themeId: string): { any }
	local cfg = getConfig()
	return CosmeticShop.wardrobe({}, cfg, { theme = themeId })
end

local function renderFeatured(
	body: Instance,
	state: any,
	owned: { [string]: boolean },
	order: number
)
	local cfg = getConfig()
	local featured = if shopState ~= nil then shopState.featured else nil
	if featured == nil then
		return
	end
	local position = order
	if #featured.eventThemes == 0 then
		Ui.paragraph(body, t("atelier.noEvent"), 12, Ui.COLORS.muted).LayoutOrder = position
	end
	for _, themeId in featured.eventThemes do
		position += 1
		local theme = CosmeticShop.theme(cfg, themeId)
		header(
			body,
			t("atelier.eventOn", { name = themeName(themeId) }),
			position,
			Ui.colorFrom(theme and theme.color)
		)
		for _, item in themeItems(themeId) do
			position += 1
			itemCard(body, item, position, state, owned)
		end
	end
	if #featured.itemIds > 0 then
		position += 1
		header(body, t("atelier.tab.featured"), position)
		for _, id in featured.itemIds do
			local item = cfg.cosmeticsById[id]
			if item ~= nil then
				position += 1
				itemCard(body, item, position, state, owned)
			end
		end
	end
	if featured.weekTheme ~= nil then
		position += 1
		local left = featured.secondsToWeek - (os.clock() - receivedAt)
		header(
			body,
			`{t("atelier.weekTheme", { theme = themeName(featured.weekTheme) })} · {t(
				"atelier.weekIn",
				{ time = Ui.formatDuration(left) }
			)}`,
			position
		)
		for _, item in themeItems(featured.weekTheme) do
			position += 1
			itemCard(body, item, position, state, owned)
		end
	end
end

local function renderBundles(body: Instance, state: any, order: number)
	local cfg = getConfig()
	local position = order
	for _, entry in if shopState ~= nil then shopState.bundles else {} do
		local bundle = CosmeticShop.bundle(cfg, entry.id)
		if bundle ~= nil then
			position += 1
			local card = Ui.card(body, entry.id, position)
			local title = Ui.label(card, t(`cosm.bundle.{bundle.id}`), 15)
			title.Font = Enum.Font.GothamBold
			title.LayoutOrder = 1
			local theme = CosmeticShop.theme(cfg, bundle.theme)
			if theme ~= nil then
				title.TextColor3 = Ui.colorFrom(theme.color)
			end
			local pct = math.floor((cfg.CosmeticCatalog.shop.bundleDiscount or 0) * 100 + 0.5)
			Ui.paragraph(
				card,
				`{entry.total} itens · {t("atelier.bundleSave", { pct = pct })} · {t(
					"atelier.bundleOwned",
					{
						owned = entry.total - entry.missing,
						total = entry.total,
					}
				)}`,
				12,
				Ui.COLORS.muted
			).LayoutOrder =
				2
			local row = Ui.row(card, 3, 30)
			local bundleId = bundle.id
			Ui.button(row, t("atelier.tryOn"), "normal", UDim2.new(0.22, -5, 1, 0), function()
				tryIds = table.clone(bundle.itemIds)
				previewMode = "slime"
				lastActions.refreshPanel()
			end).TextSize =
				12
			if entry.missing > 0 then
				local affordable = (tonumber(state.coins) or 0) >= entry.coins
				Ui.button(
					row,
					t("atelier.buyCoins", { price = Ui.formatCoins(entry.coins) }),
					if affordable then "primary" else "disabled",
					UDim2.new(0.4, -5, 1, 0),
					function()
						if affordable then
							send({ action = "bundle", id = bundleId })
						else
							lastActions.toast("Moedas insuficientes.")
						end
					end
				).TextSize =
					12
				-- Rodada 11: Robux só com o pacote inteiro faltando (o preço é o cheio);
				-- quem já tem parte completa com moedas, que cobram só o que falta.
				local whole = entry.missing >= entry.total
				Ui.button(
					row,
					t("atelier.buyRobux", { robux = tostring(bundle.robuxLabel) }),
					if whole then "premium" else "disabled",
					UDim2.new(0.22, -5, 1, 0),
					function()
						if whole then
							send({ action = "bundleRobux", id = bundleId })
						else
							lastActions.toast(
								"Você já tem parte do pacote: complete com moedas (só paga o que falta)."
							)
						end
					end
				).TextSize =
					12
				if state.isStudio == true then
					local key = bundle.productKey
					Ui.button(row, "Sim", "normal", UDim2.new(0.12, -5, 1, 0), function()
						lastActions.simulate(key)
						task.delay(1, requestState)
					end).TextSize =
						11
				end
			end
		end
	end
	-- Pacotes antigos (rodada 3), direto pelo snapshot.
	for _, product in state.products or {} do
		if
			product.kind == "cosmetico"
			and string.find(tostring(product.id), "pacote", 1, true) ~= nil
		then
			position += 1
			local card = Ui.card(body, tostring(product.id), position)
			Ui.label(card, tostring(product.displayName), 15).LayoutOrder = 1
			Ui.paragraph(card, tostring(product.description), 12, Ui.COLORS.muted).LayoutOrder = 2
			local row = Ui.row(card, 3, 30)
			-- Rodada 11: passa pelo servidor (recusa se já tem tudo; antes cobrava de novo).
			local productKey = tostring(product.id)
			if product.owned == true then
				Ui.button(
					row,
					t("shop.owned"),
					"disabled",
					UDim2.new(0.5, -3, 1, 0),
					function() end
				)
			else
				Ui.button(row, "Robux", "premium", UDim2.new(0.5, -3, 1, 0), function()
					lastActions.requestPurchase(productKey, nil)
				end)
			end
			if state.isStudio == true then
				local key = tostring(product.id)
				Ui.button(
					row,
					t("atelier.studioSim"),
					"normal",
					UDim2.new(0.5, -3, 1, 0),
					function()
						lastActions.simulate(key)
						task.delay(1, requestState)
					end
				)
			end
		end
	end
	Ui.paragraph(body, t("atelier.alsoCoins"), 12, Ui.COLORS.muted).LayoutOrder = position + 1
end

-- Lista que gira: próximo valor depois de `current` (nil = "todos").
local function cycle(list: { string }, current: string?): string?
	if current == nil then
		return list[1]
	end
	local index = table.find(list, current)
	if index == nil or index >= #list then
		return nil
	end
	return list[index + 1]
end

local function renderWardrobe(
	body: Instance,
	state: any,
	owned: { [string]: boolean },
	order: number
)
	local cfg = getConfig()
	local filters = Ui.card(body, "Filtros", order)
	local kinds = Ui.row(filters, 1, 26)
	local half = UDim2.new(0.5, -3, 1, 0)
	for _, kind in { "slime", "traje" } do
		Ui.button(
			kinds,
			if kind == "slime" then t("atelier.kindSlime") else t("atelier.kindOutfit"),
			if filter.kind == kind then "primary" else "normal",
			half,
			function()
				filter.kind = kind
				filter.slot = nil
				page = 1
				lastActions.refreshPanel()
			end
		).TextSize =
			12
	end
	local themeIds: { string } = {}
	for _, theme in cfg.CosmeticCatalog.themes do
		table.insert(themeIds, theme.id)
	end
	local slots = if filter.kind == "traje"
		then CosmeticShop.OUTFIT_SLOTS
		else CosmeticShop.SLIME_SLOTS
	local row = Ui.row(filters, 2, 26)
	local third = UDim2.new(0.333, -4, 1, 0)
	Ui.button(
		row,
		t("atelier.filterTheme", {
			name = if filter.theme ~= nil then themeName(filter.theme) else t("atelier.filterAll"),
		}),
		"normal",
		third,
		function()
			filter.theme = cycle(themeIds, filter.theme)
			page = 1
			lastActions.refreshPanel()
		end
	).TextSize =
		11
	Ui.button(
		row,
		t("atelier.filterSlot", {
			name = if filter.slot ~= nil then slotName(filter.slot) else t("atelier.filterAll"),
		}),
		"normal",
		third,
		function()
			filter.slot = cycle(slots, filter.slot)
			page = 1
			lastActions.refreshPanel()
		end
	).TextSize =
		11
	Ui.button(
		row,
		t("atelier.filterOwned"),
		if filter.ownedOnly then "primary" else "normal",
		third,
		function()
			filter.ownedOnly = not filter.ownedOnly
			page = 1
			lastActions.refreshPanel()
		end
	).TextSize =
		11

	-- O filtro "só os meus" usa o estado do Ateliê (inclui os itens novos).
	local probe = { cosmetics = {} }
	for id in owned do
		table.insert(probe.cosmetics, id)
	end
	local list = CosmeticShop.wardrobe(probe, cfg, {
		kind = filter.kind,
		theme = filter.theme,
		slot = filter.slot,
		ownedOnly = filter.ownedOnly,
	})
	local pages = math.max(1, math.ceil(#list / PAGE_SIZE))
	page = math.clamp(page, 1, pages)
	local nav = Ui.row(filters, 3, 26)
	Ui.button(nav, "◀", "normal", UDim2.new(0, 50, 1, 0), function()
		page = math.max(1, page - 1)
		lastActions.refreshPanel()
	end)
	local label =
		Ui.label(nav, `{t("atelier.page", { page = page, pages = pages })} · {#list}`, 12)
	label.Size = UDim2.new(1, -112, 1, 0)
	label.TextXAlignment = Enum.TextXAlignment.Center
	Ui.button(nav, "▶", "normal", UDim2.new(0, 50, 1, 0), function()
		page = math.min(pages, page + 1)
		lastActions.refreshPanel()
	end)
	if filter.kind == "traje" and filter.slot == "pistola" then
		Ui.paragraph(filters, t("atelier.gunHint"), 12, Ui.COLORS.muted).LayoutOrder = 4
	end
	for index = (page - 1) * PAGE_SIZE + 1, math.min(#list, page * PAGE_SIZE) do
		itemCard(body, list[index], order + index, state, owned)
	end
end

local function renderSets(body: Instance, order: number)
	local cfg = getConfig()
	Ui.paragraph(body, t("atelier.setsHint"), 12, Ui.COLORS.muted).LayoutOrder = order
	local sets = if shopState ~= nil then shopState.sets else {}
	local maxSets = cfg.CosmeticCatalog.shop.maxSets or 6
	for index = 1, math.min(maxSets, #sets + 1) do
		local entry = sets[index]
		local card = Ui.card(body, `Conjunto{index}`, order + index)
		local title = Ui.label(card, t("atelier.set", { n = index }), 15)
		title.Font = Enum.Font.GothamBold
		title.LayoutOrder = 1
		local names: { string } = {}
		if entry ~= nil then
			for _, group in { entry.outfit or {}, entry.slime or {} } do
				for _, id in group do
					local item = cfg.cosmeticsById[id]
					table.insert(names, if item ~= nil then itemName(item) else tostring(id))
				end
			end
		end
		Ui.paragraph(
			card,
			if #names > 0 then table.concat(names, ", ") else t("atelier.setEmpty"),
			12,
			Ui.COLORS.muted
		).LayoutOrder =
			2
		local row = Ui.row(card, 3, 28)
		local third = UDim2.new(0.333, -4, 1, 0)
		local slotIndex = index
		Ui.button(row, t("atelier.setSave"), "normal", third, function()
			send({ action = "saveSet", index = slotIndex, uid = selectedUid })
		end).TextSize =
			12
		if entry ~= nil then
			Ui.button(row, t("atelier.setApply"), "primary", third, function()
				send({ action = "applySet", index = slotIndex, uid = selectedUid })
			end).TextSize =
				12
			Ui.button(row, t("atelier.setDelete"), "danger", third, function()
				send({ action = "deleteSet", index = slotIndex })
			end).TextSize =
				12
		end
	end
end

function CosmeticPanel.render(body: Instance, state: any, actions: any)
	start()
	lastBody = body
	lastActions = actions
	local marker = Instance.new("Frame")
	marker.Name = MARKER
	marker.Size = UDim2.fromOffset(0, 0)
	marker.BackgroundTransparency = 1
	marker.LayoutOrder = -1
	marker.Parent = body
	if shopState == nil and os.clock() - requestedAt > 3 then
		requestState()
	end

	local inventory = state.inventory or {}
	if selectedUid == nil or findSlime(state, selectedUid) == nil then
		local first = inventory[1]
		for _, slime in inventory do
			if slime.fighting == true then
				first = slime
				break
			end
		end
		selectedUid = if first ~= nil then first.uid else nil
	end

	local intro = Ui.card(body, "Intro", 0)
	Ui.paragraph(intro, t("atelier.intro"), 12, Ui.COLORS.muted).LayoutOrder = 1

	local tabs = Ui.row(body, 1, 30)
	local width = UDim2.new(1 / #TABS, -5, 1, 0)
	for _, key in TABS do
		Ui.button(
			tabs,
			t(TAB_KEYS[key]),
			if tab == key then "primary" else "normal",
			width,
			function()
				tab = key
				lastActions.refreshPanel()
			end
		).TextSize =
			11
	end

	previewCard(body, state, 2)

	local owned = ownedSet(state)
	if tab == "daily" then
		renderDaily(body, state, owned, 10)
	elseif tab == "featured" then
		renderFeatured(body, state, owned, 10)
	elseif tab == "bundles" then
		renderBundles(body, state, 10)
	elseif tab == "wardrobe" then
		renderWardrobe(body, state, owned, 10)
	else
		renderSets(body, 10)
	end
end

return CosmeticPanel
