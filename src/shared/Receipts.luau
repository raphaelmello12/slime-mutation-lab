--!strict

-- Recibos de Developer Product, sem Roblox. Idempotente pelo PurchaseId:
-- o mesmo recibo entregue duas vezes só credita uma.
-- O servidor chama `apply` com o perfil ativo e só confirma a compra depois de salvar.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Boosts = loadSibling("Boosts")
local CosmeticRules = loadSibling("CosmeticRules")

export type Options = {
	historyLimit: number,
	boostCapSeconds: number,
}

local Receipts = {}

function Receipts.findProduct(products: { any }, productId: any): any?
	if type(productId) ~= "number" then
		return nil
	end
	for _, product in products do
		if product.productId == productId then
			return product
		end
	end
	return nil
end

function Receipts.hasPurchase(data: any, purchaseId: string): boolean
	local history = data.purchaseHistory
	return type(history) == "table" and table.find(history, purchaseId) ~= nil
end

-- Credita o produto no perfil. Não olha recibo; use `apply`.
function Receipts.grant(data: any, product: any, now: number, boostCapSeconds: number)
	if type(data.charges) ~= "table" then
		data.charges = {}
	end
	for _, grant in product.grants do
		local owned = data.charges[grant.chargeId]
		if type(owned) ~= "number" then
			owned = 0
		end
		data.charges[grant.chargeId] = owned + grant.amount
	end
	local bonus = product.luckBonus
	local duration = product.durationSeconds
	if type(bonus) == "number" and bonus > 0 and type(duration) == "number" and duration > 0 then
		data.luckBoostUntil = Boosts.extend(data.luckBoostUntil, now, duration, boostCapSeconds)
		data.luckBoostBonus = bonus
	end
	if type(product.cosmeticIds) == "table" then
		CosmeticRules.grant(data, product.cosmeticIds)
	end
	-- Crédito de fusão (pagar com Robux): só troca o custo em moedas de UMA fusão.
	-- Os dois slimes continuam obrigatórios. FusionService usa o crédito depois.
	local credit = product.fusionCredit
	if type(credit) == "string" and credit ~= "" then
		if type(data.fusionCredits) ~= "table" then
			data.fusionCredits = {}
		end
		local owned = data.fusionCredits[credit]
		data.fusionCredits[credit] = (if type(owned) == "number" then owned else 0) + 1
	end
	-- Pular a incubadora (rodada 5): ovo em andamento fica pronto agora; sem ovo
	-- (ou já pronto), guarda 1 pulo para a próxima incubação.
	if product.incubatorSkip == true then
		local incubator = data.incubator
		if
			type(incubator) == "table"
			and type(incubator.readyAt) == "number"
			and incubator.readyAt > now
		then
			incubator.readyAt = now
		else
			local skips = if type(data.incubatorSkips) == "number" then data.incubatorSkips else 0
			data.incubatorSkips = skips + 1
		end
	end
end

-- Devolve "granted", "duplicate", "unknown_product" ou "bad_receipt".
function Receipts.apply(
	data: any,
	purchaseId: any,
	productId: any,
	products: { any },
	now: number,
	options: Options
): string
	if type(purchaseId) ~= "string" or purchaseId == "" then
		return "bad_receipt"
	end
	if Receipts.hasPurchase(data, purchaseId) then
		return "duplicate"
	end
	local product = Receipts.findProduct(products, productId)
	if product == nil then
		return "unknown_product"
	end
	Receipts.grant(data, product, now, options.boostCapSeconds)
	if type(data.purchaseHistory) ~= "table" then
		data.purchaseHistory = {}
	end
	table.insert(data.purchaseHistory, 1, purchaseId)
	while #data.purchaseHistory > options.historyLimit do
		table.remove(data.purchaseHistory)
	end
	return "granted"
end

-- Texto curto do que o produto entrega, para a loja.
function Receipts.describe(
	product: any,
	chargesById: { [string]: any },
	cosmeticsById: { [string]: any }?
): string
	local parts: { string } = {}
	for _, grant in product.grants do
		local charge = chargesById[grant.chargeId]
		local name = if charge ~= nil then charge.displayName else grant.chargeId
		table.insert(parts, `{grant.amount}x {name}`)
	end
	local bonus = product.luckBonus
	local duration = product.durationSeconds
	if type(bonus) == "number" and bonus > 0 and type(duration) == "number" then
		table.insert(parts, `Sorte x{1 + bonus} por {math.floor(duration / 60)} min`)
	end
	if type(product.fusionCredit) == "string" and product.fusionCredit ~= "" then
		table.insert(parts, "1 crédito de fusão (paga as moedas de uma fusão)")
	end
	if product.incubatorSkip == true then
		table.insert(parts, "deixa o ovo da incubadora pronto na hora")
	end
	if type(product.cosmeticIds) == "table" then
		for _, id in product.cosmeticIds do
			local item = if cosmeticsById ~= nil then cosmeticsById[id] else nil
			table.insert(parts, `Cosmético {if item ~= nil then item.displayName else id}`)
		end
	end
	return table.concat(parts, " + ")
end

return Receipts
