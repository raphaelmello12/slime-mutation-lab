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
	-- Rodada 9 (auditoria): política do jogador. Com `restricted`, produto da lista
	-- `paidRandomIds` não entrega o item aleatório: o valor em Robux vira crédito
	-- de compra direta (`directPrice` Robux = 1 Slime Épico à Escolha).
	restricted: boolean?,
	paidRandomIds: { string }?,
	directPrice: number?,
}

local Receipts = {}

-- Rodada 6: id 0 é placeholder e nunca casa com um recibo real.
function Receipts.findProduct(products: { any }, productId: any): any?
	if type(productId) ~= "number" or productId <= 0 then
		return nil
	end
	for _, product in products do
		if product.productId == productId then
			return product
		end
	end
	return nil
end

-- Rodada 11: produto que só entrega cosméticos e o jogador já tem todos. Comprar
-- de novo cobraria Robux sem entregar nada; a loja mostra "Já tem" e o servidor
-- recusa abrir a compra.
local OTHER_GRANTS = {
	"coins",
	"slots",
	"premiumEggs",
	"luckBonus",
	"fusionCredit",
}
local OTHER_FLAGS = {
	"serverLuck",
	"trainingCredit",
	"rerollCredit",
	"directSlimeCredit",
	"incubatorSkip",
}

function Receipts.ownsAllCosmetics(data: any, product: any): boolean
	local ids = product.cosmeticIds
	if type(ids) ~= "table" or #ids == 0 then
		return false
	end
	if type(product.grants) == "table" and #product.grants > 0 then
		return false
	end
	for _, key in OTHER_GRANTS do
		local value = product[key]
		if (type(value) == "number" and value > 0) or (type(value) == "string" and value ~= "") then
			return false
		end
	end
	for _, key in OTHER_FLAGS do
		if product[key] == true then
			return false
		end
	end
	for _, id in ids do
		if not CosmeticRules.owns(data, id) then
			return false
		end
	end
	return true
end

function Receipts.hasPurchase(data: any, purchaseId: string): boolean
	local history = data.purchaseHistory
	return type(history) == "table" and table.find(history, purchaseId) ~= nil
end

-- Credita o produto no perfil. Não olha recibo; use `apply`.
function Receipts.grant(data: any, product: any, now: number, boostCapSeconds: number)
	-- Rodada 6: moedas, oferta única e Treino Turbo. A Sorte do Servidor não mexe no
	-- perfil (o ReceiptService liga depois do recibo confirmado).
	local coins = if type(product.coins) == "number" then product.coins else 0
	if product.onceOnly == true then
		if type(data.onceProducts) ~= "table" then
			data.onceProducts = {}
		end
		-- Rodada 8: recibo atrasado depois da 1ª compra entrega o conteúdo de novo
		-- (a pessoa pagou); só a vitrine some depois da primeira.
		data.onceProducts[product.id] = true
	end
	if coins > 0 then
		data.coins = (data.coins or 0) + coins
	end
	-- Rodada 9 (auditoria): a Sorte do Servidor vira crédito salvo (liga quando o
	-- recibo confirma, mesmo se o Roblox reenviar o recibo).
	if product.serverLuck == true then
		data.serverLuckCredits = (
			if type(data.serverLuckCredits) == "number" then data.serverLuckCredits else 0
		) + 1
	end
	if type(product.slots) == "number" and product.slots > 0 then
		data.maxSlots = (if type(data.maxSlots) == "number" then data.maxSlots else 0)
			+ math.floor(product.slots)
	end
	if product.trainingCredit == true then
		data.trainingCredits = (
			if type(data.trainingCredits) == "number" then data.trainingCredits else 0
		) + 1
	end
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
	-- Rodada 8: Ovos Premium (não ocupam espaço do inventário de ovos), reroll
	-- garantido e slime direto (créditos usados pelo pedido pendente).
	if type(product.premiumEggs) == "number" and product.premiumEggs > 0 then
		if type(data.eggBag) ~= "table" then
			data.eggBag = {}
		end
		local owned = data.eggBag.premium
		data.eggBag.premium = (if type(owned) == "number" then owned else 0) + product.premiumEggs
	end
	if product.rerollCredit == true then
		data.rerollCredits = (
			if type(data.rerollCredits) == "number" then data.rerollCredits else 0
		) + 1
	end
	if product.directSlimeCredit == true then
		data.directSlimeCredits = (
			if type(data.directSlimeCredits) == "number" then data.directSlimeCredits else 0
		) + 1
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

local function deepClone(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, inner in value do
		copy[key] = deepClone(inner)
	end
	return copy
end

local function deepEqual(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for key, value in a do
		if not deepEqual(value, b[key]) then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

-- Deixa `target` igual a `source` mantendo a identidade das tabelas aninhadas.
local function syncInto(target: any, source: any)
	for key in table.clone(target) do
		if source[key] == nil then
			target[key] = nil
		end
	end
	for key, value in source do
		local current = target[key]
		if type(value) == "table" and type(current) == "table" then
			if not deepEqual(current, value) then
				syncInto(current, value)
			end
		elseif current ~= value then
			target[key] = value
		end
	end
end

-- Rodada 9 (auditoria): item aleatório pago comprado por fora da loja numa região
-- restrita. Não entrega nada aleatório: guarda o valor em Robux e, a cada
-- `directPrice`, dá 1 crédito de slime direto. Devolve true se converteu.
function Receipts.convertRestricted(data: any, product: any, options: Options): boolean
	if options.restricted ~= true or type(options.paidRandomIds) ~= "table" then
		return false
	end
	if table.find(options.paidRandomIds, product.id) == nil then
		return false
	end
	local price = options.directPrice or 249
	local value = (if type(data.policyRobuxCredit) == "number" then data.policyRobuxCredit else 0)
		+ (if type(product.robuxLabel) == "number" then product.robuxLabel else 0)
	local credits = math.floor(value / price)
	data.policyRobuxCredit = value - credits * price
	if credits > 0 then
		data.directSlimeCredits = (
			if type(data.directSlimeCredits) == "number" then data.directSlimeCredits else 0
		) + credits
	end
	if type(data.policyLog) ~= "table" then
		data.policyLog = {}
	end
	table.insert(data.policyLog, 1, { productId = product.id, credits = credits })
	while #data.policyLog > 20 do
		table.remove(data.policyLog)
	end
	return true
end

-- Credita um produto já identificado (Studio: botão Simular, sem productId real).
-- Rodada 9 (auditoria): a entrega roda numa cópia; se der erro no meio, nada muda
-- e o id não entra no histórico (o Roblox reenvia e entrega tudo de uma vez).
function Receipts.applyProduct(
	data: any,
	purchaseId: any,
	product: any,
	now: number,
	options: Options
): string
	if type(purchaseId) ~= "string" or purchaseId == "" then
		return "bad_receipt"
	end
	if Receipts.hasPurchase(data, purchaseId) then
		return "duplicate"
	end
	local stage = deepClone(data)
	local ok = pcall(function()
		if not Receipts.convertRestricted(stage, product, options) then
			Receipts.grant(stage, product, now, options.boostCapSeconds)
		end
	end)
	if not ok then
		return "grant_failed"
	end
	-- Rodada 11: copia a entrega para DENTRO das tabelas existentes (antes trocava
	-- `data.charges`, `data.cosmetics`... por cópias; um serviço que guardasse a
	-- tabela velha numa variável escreveria numa tabela que não é mais salva).
	syncInto(data, stage)
	if type(data.purchaseHistory) ~= "table" then
		data.purchaseHistory = {}
	end
	table.insert(data.purchaseHistory, 1, purchaseId)
	while #data.purchaseHistory > options.historyLimit do
		table.remove(data.purchaseHistory)
	end
	return "granted"
end

-- Devolve "granted", "duplicate", "unknown_product", "bad_receipt" ou "grant_failed".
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
	return Receipts.applyProduct(data, purchaseId, product, now, options)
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
	if type(product.coins) == "number" and product.coins > 0 then
		table.insert(parts, 1, `{product.coins} moedas`)
	end
	if product.serverLuck == true then
		table.insert(parts, "Sorte x2 para TODOS no servidor por 15 min")
	end
	if product.trainingCredit == true then
		table.insert(parts, "1 Treino Turbo (+10% num atributo, sem espera, até 90%)")
	end
	if type(product.premiumEggs) == "number" and product.premiumEggs > 0 then
		table.insert(parts, `{product.premiumEggs}x Ovo Premium (veja as Chances)`)
	end
	if product.rerollCredit == true then
		table.insert(
			parts,
			"troca o elemento de 1 Lendário/Mítico pelo elemento que você escolher"
		)
	end
	if product.directSlimeCredit == true then
		table.insert(parts, "1 slime Épico à sua escolha (garantido, IV 50)")
	end
	if type(product.slots) == "number" and product.slots > 0 then
		table.insert(parts, `+{math.floor(product.slots)} espaços no laboratório`)
	end
	if product.onceOnly == true then
		table.insert(parts, "só 1 vez por conta")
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
