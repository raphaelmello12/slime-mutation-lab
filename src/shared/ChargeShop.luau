--!strict

-- Rodada 13: mercado de cargas com MOEDAS. Puro (Lune).
-- Números em Config/Economy.chargeShop e Config/Charges.softCost.
-- O servidor (BattleService) valida tudo com estas funções; o cliente só mostra.

local ChargeShop = {}

local function rules(config: any): any
	return (config.Economy or {}).chargeShop or {}
end

local function roundTo5(value: number): number
	return math.max(5, math.floor(value / 5 + 0.5) * 5)
end

-- Quantidades à venda (1, 10, 50).
function ChargeShop.amounts(config: any): { number }
	local list = {}
	for _, bundle in rules(config).bundles or {} do
		table.insert(list, bundle.amount)
	end
	return list
end

local function bundleOf(config: any, amount: any): any?
	for _, bundle in rules(config).bundles or {} do
		if bundle.amount == amount then
			return bundle
		end
	end
	return nil
end

-- Preço de `amount` cargas (nil = não vende por moedas ou quantidade inválida).
function ChargeShop.price(config: any, chargeId: string, amount: any): number?
	local charge = config.chargesById[chargeId]
	local bundle = bundleOf(config, amount)
	if charge == nil or bundle == nil or type(charge.softCost) ~= "number" then
		return nil
	end
	if charge.softCost <= 0 then
		return nil
	end
	if amount == 1 then
		return charge.softCost
	end
	return roundTo5(charge.softCost * amount * (1 - (bundle.discount or 0)))
end

-- Preço por carga do pacote (para mostrar "12 cada").
function ChargeShop.unitPrice(config: any, chargeId: string, amount: number): number?
	local price = ChargeShop.price(config, chargeId, amount)
	return if price ~= nil then price / amount else nil
end

-- Menor preço por carga (pacote maior). Base da regra anti-arbitragem da venda.
function ChargeShop.cheapestUnit(config: any, chargeId: string): number?
	local best = nil
	for _, amount in ChargeShop.amounts(config) do
		local unit = ChargeShop.unitPrice(config, chargeId, amount)
		if unit ~= nil and (best == nil or unit < best) then
			best = unit
		end
	end
	return best
end

-- Códigos: "bad_charge", "not_coins" (premium sem preço em moedas),
-- "bad_amount", "level", "coins".
function ChargeShop.buyDeny(
	data: any,
	config: any,
	chargeId: any,
	amount: any,
	playerLevel: number,
	chargeLevel: number
): string?
	if type(chargeId) ~= "string" or config.chargesById[chargeId] == nil then
		return "bad_charge"
	end
	local charge = config.chargesById[chargeId]
	if type(charge.softCost) ~= "number" or charge.softCost <= 0 then
		return "not_coins"
	end
	local price = ChargeShop.price(config, chargeId, amount)
	if price == nil then
		return "bad_amount"
	end
	if playerLevel < chargeLevel then
		return "level"
	end
	if (tonumber(data.coins) or 0) < price then
		return "coins"
	end
	return nil
end

-- Compra (chame depois de buyDeny == nil). Devolve o preço pago.
function ChargeShop.buy(data: any, config: any, chargeId: string, amount: number): number
	local price = ChargeShop.price(config, chargeId, amount) :: number
	data.coins -= price
	if type(data.charges) ~= "table" then
		data.charges = {}
	end
	data.charges[chargeId] = (tonumber(data.charges[chargeId]) or 0) + amount
	return price
end

-- Total de cargas de qualquer tipo.
function ChargeShop.totalCharges(data: any): number
	local total = 0
	if type(data.charges) == "table" then
		for _, amount in data.charges do
			if type(amount) == "number" and amount > 0 then
				total += amount
			end
		end
	end
	return total
end

-- Cargas grátis de emergência. Códigos: "has_charges", "has_coins", "cooldown".
-- Segundo retorno: segundos que faltam no "cooldown".
function ChargeShop.rescueDeny(data: any, config: any, now: number): (string?, number)
	local rescue = rules(config).rescue
	if type(rescue) ~= "table" then
		return "has_charges", 0
	end
	if ChargeShop.totalCharges(data) > 0 then
		return "has_charges", 0
	end
	local cheapest = ChargeShop.price(config, rescue.chargeId, 1) or 0
	if (tonumber(data.coins) or 0) >= cheapest then
		return "has_coins", 0
	end
	local last = tonumber(data.rescueChargesAt) or 0
	-- Rodada 15: marca no futuro (save estragado, relógio de outro servidor
	-- adiantado) travava as cargas grátis para sempre: sem carga e sem moeda, o
	-- jogador não caçava mais. Marca inválida ou no futuro vale como "nunca".
	if last ~= last or last > now then
		last = 0
	end
	local left = last + (rescue.cooldownSeconds or 0) - now
	if last > 0 and left > 0 then
		return "cooldown", math.ceil(left)
	end
	return nil, 0
end

-- Entrega as cargas grátis (chame depois de rescueDeny == nil). Devolve a quantidade.
function ChargeShop.rescue(data: any, config: any, now: number): number
	local rescue = rules(config).rescue
	if type(data.charges) ~= "table" then
		data.charges = {}
	end
	data.charges[rescue.chargeId] = (tonumber(data.charges[rescue.chargeId]) or 0) + rescue.amount
	data.rescueChargesAt = now
	return rescue.amount
end

-- Pouca carga: a selecionada está abaixo de `lowAt`.
function ChargeShop.isLow(config: any, owned: number): boolean
	return owned < (rules(config).lowAt or 0)
end

return ChargeShop
