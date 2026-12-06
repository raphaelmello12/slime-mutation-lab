--!strict

-- Rodada 10 (parte 1): regras PURAS da loja (abas, selos, valor de pacote).
-- Roda no cliente (ShopPanel) e no Lune (testes). Valores em Config/Shop.

local ShopLayout = {}

local function shop(config: any): any
	return config.Shop or { tabs = {}, featured = {}, tabByCategory = {}, tabById = {} }
end

local function price(product: any): number
	return tonumber(product and product.robuxLabel) or 0
end

local function productById(config: any, id: string): any?
	return (config.devProductsById or {})[id]
end

-- Aba de um produto (linha do snapshot ou definição de Config/DevProducts).
function ShopLayout.tabOf(config: any, product: any): string
	local rules = shop(config)
	local id = tostring(product.id)
	local byId = (rules.tabById or {})[id]
	if byId ~= nil then
		return byId
	end
	local byCategory = (rules.tabByCategory or {})[tostring(product.category or "")]
	if byCategory ~= nil then
		return byCategory
	end
	if
		product.kind == "cosmetico"
		or (
			type(product.cosmeticIds) == "table"
			and #product.cosmeticIds > 0
			and product.onceOnly ~= true
		)
	then
		return "cosmeticos"
	end
	return "aceleradores"
end

-- Robux por 1 carga, pelo pacote avulso mais barato daquela carga.
function ShopLayout.chargeUnitPrice(config: any, chargeId: string): number?
	local best: number? = nil
	for _, product in config.DevProducts or {} do
		local grants = product.grants or {}
		if #grants == 1 and grants[1].chargeId == chargeId and product.onceOnly ~= true then
			local unit = price(product) / math.max(1, grants[1].amount)
			if best == nil or unit < best then
				best = unit
			end
		end
	end
	return best
end

local function fusionPrice(config: any, bracket: string): number
	for _, product in config.DevProducts or {} do
		if product.fusionCredit == bracket and product.onceOnly ~= true then
			return price(product)
		end
	end
	return 0
end

-- Quanto o conteúdo do pacote custaria comprando cada coisa avulsa (Robux).
function ShopLayout.bundleValue(config: any, product: any): number
	local value = 0
	for _, grant in product.grants or {} do
		local unit = ShopLayout.chargeUnitPrice(config, grant.chargeId) or 0
		value += unit * grant.amount
	end
	if product.trainingCredit == true then
		value += price(productById(config, "treino_turbo"))
	end
	if type(product.fusionCredit) == "string" then
		value += fusionPrice(config, product.fusionCredit)
	end
	for _, cosmeticId in product.cosmeticIds or {} do
		local item = (config.cosmeticsById or {})[cosmeticId]
		value += tonumber(item and item.robuxLabel) or 0
	end
	if type(product.slots) == "number" then
		value += product.slots * (tonumber(shop(config).slotRobuxValue) or 0)
	end
	if type(product.premiumEggs) == "number" then
		value += product.premiumEggs * price(productById(config, "ovo_premium_1"))
	end
	return math.floor(value + 0.5)
end

-- Desconto do pacote frente aos avulsos (0 a 1). Só pacotes com 2+ coisas.
function ShopLayout.discount(config: any, product: any): number
	local parts = #(product.grants or {}) + #(product.cosmeticIds or {})
	for _, flag in
		{
			product.trainingCredit == true,
			type(product.fusionCredit) == "string",
			type(product.slots) == "number",
		}
	do
		if flag then
			parts += 1
		end
	end
	if parts < 2 then
		return 0
	end
	local value = ShopLayout.bundleValue(config, product)
	local cost = price(product)
	if value <= 0 or cost >= value then
		return 0
	end
	return 1 - cost / value
end

-- Ids com o selo "Melhor valor" (menor Robux por unidade em cada grupo).
function ShopLayout.bestValueIds(
	config: any,
	offered: { [string]: boolean }?
): { [string]: boolean }
	local result: { [string]: boolean } = {}
	for _, group in shop(config).valueGroups or {} do
		local bestId, bestUnit = nil, math.huge
		for _, item in group.items or {} do
			local product = productById(config, item.id)
			local allowed = offered == nil or offered[item.id] ~= false
			if product ~= nil and allowed and price(product) > 0 then
				local unit = price(product) / math.max(1, item.units)
				if unit < bestUnit then
					bestId, bestUnit = item.id, unit
				end
			end
		end
		if bestId ~= nil then
			result[bestId] = true
		end
	end
	return result
end

-- Robux por unidade (ex.: por ovo) se o produto estiver num valueGroup.
function ShopLayout.unitPrice(config: any, productId: string): (number?, string?)
	for _, group in shop(config).valueGroups or {} do
		for _, item in group.items or {} do
			if item.id == productId then
				local product = productById(config, productId)
				if product == nil then
					return nil, nil
				end
				return math.floor(price(product) / math.max(1, item.units) * 10 + 0.5) / 10,
					group.unit
			end
		end
	end
	return nil, nil
end

-- Selos de um produto: lista de { id, text }.
function ShopLayout.badges(config: any, product: any, context: any?): { any }
	local list = {}
	local ctx = context or {}
	local definition = productById(config, tostring(product.id)) or product
	if (ctx.bestValue or {})[tostring(product.id)] then
		table.insert(list, { id = "valor", text = "Melhor valor" })
	end
	local cut = ShopLayout.discount(config, definition)
	if cut >= (tonumber(shop(config).minDiscountToShow) or 0.2) then
		table.insert(list, { id = "desconto", text = `-{math.floor(cut * 100 + 0.5)}%` })
	end
	if ctx.entryId == product.id then
		table.insert(list, { id = "entrada", text = "Entrada" })
	end
	if definition.onceOnly == true then
		table.insert(list, { id = "unico", text = "1x por conta" })
	end
	return list
end

-- Monta as abas a partir do snapshot.
-- state = { products = linhas do snapshot, passes = linhas, policy = { offers } }
-- Devolve { [tabId] = { { kind = "product"|"pass", row = linha } } }, entryId.
function ShopLayout.build(config: any, state: any): ({ [string]: { any } }, string?)
	local rules = shop(config)
	local offers = (state.policy or {}).offers or {}
	local tabs: { [string]: { any } } = {}
	for _, tab in rules.tabs or {} do
		tabs[tab.id] = {}
	end
	local byId: { [string]: any } = {}
	for _, row in state.products or {} do
		-- Rodada 11: o reroll garantido precisa escolher o slime (fica na Estação de
		-- Reroll; na loja o botão sempre falhava). A compra direta continua visível
		-- para quem tem crédito guardado, em qualquer região.
		local definition = if type(row) == "table"
			then (config.devProductsById or {})[row.id]
			else nil
		local hidden = definition ~= nil and definition.rerollCredit == true
		local visible = type(row) == "table"
			and (
				offers[row.id] ~= false
				or (row.category == "direto" and (tonumber(state.directSlimeCredits) or 0) > 0)
			)
		if visible and not hidden then
			byId[row.id] = { kind = "product", row = row }
			local tab = ShopLayout.tabOf(config, row)
			if tab ~= "destaques" then
				table.insert(tabs[tab] or tabs.aceleradores, byId[row.id])
			end
		end
	end
	for _, row in state.passes or {} do
		byId[row.id] = { kind = "pass", row = row }
		table.insert(tabs.passes, byId[row.id])
	end
	local entryId: string? = nil
	local entryPrice = math.huge
	for _, id in rules.featured or {} do
		local entry = byId[id]
		local owned = entry ~= nil and (entry.row.onceOwned == true or entry.row.owned == true)
		if entry ~= nil and not owned then
			table.insert(tabs.destaques, entry)
			local robux = price(entry.row)
			if
				robux >= (rules.entryMin or 0)
				and robux <= (rules.entryMax or 0)
				and robux < entryPrice
			then
				entryId, entryPrice = id, robux
			end
		end
	end
	for _, list in tabs do
		if list ~= tabs.destaques then
			table.sort(list, function(a, b)
				if a.kind ~= b.kind then
					return a.kind == "pass"
				end
				return price(a.row) < price(b.row)
			end)
		end
	end
	return tabs, entryId
end

return ShopLayout
