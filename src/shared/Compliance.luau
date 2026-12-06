--!strict

-- Rodada 8 (parte 0.6): conformidade (itens aleatórios pagos, PolicyService,
-- troca de itens pagos). Puro (Lune). Números/listas em Config/Policy.
--
-- policy = { paidRandomRestricted: boolean, paidTradingAllowed: boolean }
-- (o servidor monta com PolicyService:GetPolicyInfoForPlayerAsync).

local Compliance = {}

function Compliance.isPaidRandom(config: any, productKey: string): boolean
	return table.find(config.Policy.paidRandomProducts, productKey) ~= nil
end

function Compliance.isDirectAlternative(config: any, productKey: string): boolean
	return table.find(config.Policy.directAlternatives, productKey) ~= nil
end

-- Política a partir da resposta do PolicyService (ou nil se falhou).
function Compliance.fromPolicyInfo(config: any, info: any?): any
	if type(info) ~= "table" then
		local restricted = config.Policy.assumeRestrictedOnError == true
		return { paidRandomRestricted = restricted, paidTradingAllowed = not restricted }
	end
	return {
		paidRandomRestricted = info.ArePaidRandomItemsRestricted == true,
		paidTradingAllowed = info.IsPaidItemTradingAllowed ~= false,
	}
end

-- O produto pode ser oferecido/comprado por esta política?
-- Aleatório pago some onde é restrito; a alternativa direta só aparece lá.
function Compliance.canOffer(config: any, policy: any, productKey: string): boolean
	local restricted = type(policy) == "table" and policy.paidRandomRestricted == true
	if Compliance.isPaidRandom(config, productKey) then
		return not restricted
	end
	if Compliance.isDirectAlternative(config, productKey) then
		return restricted
	end
	return true
end

-- Troca: slime de compra paga (aleatória `paidRandom` ou direta `paid`, rodada 9)
-- não entra se a política de QUALQUER um dos dois proibir troca de item pago.
function Compliance.tradeSlimeDeny(slime: any, policyA: any, policyB: any): string?
	if slime == nil or (slime.paidRandom ~= true and slime.paid ~= true) then
		return nil
	end
	for _, policy in { policyA, policyB } do
		if type(policy) == "table" and policy.paidTradingAllowed == false then
			return "paid_trade_blocked"
		end
	end
	return nil
end

-- Produtos que dão moedas por Robux (proibido: tornaria aleatório pago tudo
-- que se compra com moedas).
function Compliance.coinProducts(config: any): { string }
	local list = {}
	for _, product in config.DevProducts do
		if type(product.coins) == "number" and product.coins > 0 then
			table.insert(list, product.id)
		end
		if type(product.onceFallbackCoins) == "number" and product.onceFallbackCoins > 0 then
			table.insert(list, product.id)
		end
	end
	return list
end

-- Espécies que a compra direta oferece (garantida, IV fixo): as da raridade
-- configurada que existem de graça no Ovo de Chefe.
function Compliance.directSlimeChoices(config: any, eggPool: { any }): { string }
	local list = {}
	for _, entry in eggPool do
		local def = config.slimesById[entry.slimeId]
		if def ~= nil and def.rarityId == config.Policy.directSlime.rarityId then
			table.insert(list, def.id)
		end
	end
	table.sort(list)
	return list
end

return Compliance
