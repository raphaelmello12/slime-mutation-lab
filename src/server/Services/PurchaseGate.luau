--!strict

-- Rodada 8 (parte 0.6): toda compra de dev product passa por aqui.
-- Remote "RequestPurchase"(productKey, extra?):
--   - confere a política do jogador (aleatório pago some onde é restrito; a
--     compra direta só aparece lá) e o id real do produto;
--   - "reroll_escolher": extra = { uid, elementId } (pedido pendente);
--   - "slime_escolhido_epico": extra = { slimeId } (pedido pendente);
--   - abre o PromptProductPurchase no servidor.
-- Depois do recibo salvo, `onDirectSlimeCredit` entrega o slime pedido.

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local PolicyGate = require(script.Parent.PolicyGate)
local RerollService = require(script.Parent.RerollService)
local Remotes = require(script.Parent.Parent.Remotes)
local Analytics = require(script.Parent.Analytics)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Reroll = require(Shared:WaitForChild("Reroll")) :: any
local EggRules = require(Shared:WaitForChild("EggRules")) :: any
local Compliance = require(Shared:WaitForChild("Compliance")) :: any
local Receipts = require(Shared:WaitForChild("Receipts")) :: any

local PurchaseGate = {}

local limiter = RateLimiter.new(3, 3)
local PENDING_SECONDS = 10 * 60

local function directChoices(): { string }
	return Compliance.directSlimeChoices(Config, EggRules.pool(Config, "chefe", nil))
end

local function request(player: Player, productKey: any, extra: any)
	if not limiter:allow(player, os.clock()) or type(productKey) ~= "string" then
		return
	end
	local product = Config.devProductsById[productKey]
	local profile = DataService.getProfile(player)
	if product == nil or profile == nil or not profile:IsActive() then
		return
	end
	-- Rodada 11: crédito de compra direta já pago vale em qualquer região (antes
	-- ficava preso para quem voltava a jogar numa região sem restrição).
	local hasDirectCredit = product.directSlimeCredit == true
		and type(profile.Data.directSlimeCredits) == "number"
		and profile.Data.directSlimeCredits > 0
	if not hasDirectCredit and not PolicyGate.canOffer(player, productKey) then
		Remotes.push(player, "Esse item não está disponível na sua região.")
		return
	end
	local data = profile.Data
	local now = os.time()
	-- Rodada 9 (auditoria S7): oferta única não é vendida de novo.
	if
		product.onceOnly == true
		and type(data.onceProducts) == "table"
		and data.onceProducts[product.id] == true
	then
		Remotes.push(player, "Oferta única: você já comprou este pacote.")
		return
	end
	-- Rodada 11: produto só de cosméticos que o jogador já tem inteiro.
	if Receipts.ownsAllCosmetics(data, product) then
		Remotes.push(player, "Você já tem tudo deste item.")
		return
	end
	if product.rerollCredit == true then
		local uid = if type(extra) == "table" then extra.uid else nil
		local elementId = if type(extra) == "table" then extra.elementId else nil
		local denial = Reroll.chooseDeny(data, Config, uid, elementId)
		if denial ~= nil then
			Remotes.push(player, RerollService.DENIAL[denial] or "Pedido inválido.")
			return
		end
		Reroll.setPending(data, uid, elementId, now)
		-- Já tem crédito guardado (pedido anterior falhou): usa sem cobrar de novo.
		if (data.rerollCredits or 0) > 0 then
			RerollService.onCreditGranted(player)
			return
		end
	elseif product.directSlimeCredit == true then
		local slimeId = if type(extra) == "table" then extra.slimeId else nil
		if type(slimeId) ~= "string" or table.find(directChoices(), slimeId) == nil then
			Remotes.push(player, "Escolha um dos slimes da lista.")
			return
		end
		data.pendingDirectSlime = { slimeId = slimeId, at = now }
		if (data.directSlimeCredits or 0) > 0 then
			PurchaseGate.onDirectSlimeCredit(player)
			return
		end
	end
	if (product.productId or 0) <= 0 then
		Remotes.push(
			player,
			"Produto ainda não criado no Creator Hub (id 0). No Studio, use Simular."
		)
		return
	end
	Analytics.shopStep(player, 2)
	local ok, err = pcall(function()
		MarketplaceService:PromptProductPurchase(player, product.productId)
	end)
	if not ok then
		warn(`[Slime Mutation Lab] PromptProductPurchase falhou: {err}`)
	end
end

-- Recibo salvo com crédito de slime direto: entrega o pedido pendente.
function PurchaseGate.onDirectSlimeCredit(player: Player)
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	local data = profile.Data
	local credits = data.directSlimeCredits or 0
	local pending = data.pendingDirectSlime
	if credits <= 0 then
		return
	end
	if
		type(pending) ~= "table"
		or os.time() - (pending.at or 0) > PENDING_SECONDS
		or table.find(directChoices(), pending.slimeId) == nil
	then
		data.pendingDirectSlime = nil
		Remotes.push(player, "Crédito de slime guardado: escolha o slime de novo na loja.")
		return
	end
	if #data.inventory >= (data.maxSlots or math.huge) then
		Remotes.push(
			player,
			"Laboratório cheio: libere espaço e escolha o slime de novo (o crédito ficou guardado)."
		)
		return
	end
	local iv = Config.Policy.directSlime.iv
	local lock = Config.Trading.lockSeconds or 0
	table.insert(data.inventory, {
		uid = HttpService:GenerateGUID(false),
		slimeId = pending.slimeId,
		mutations = {},
		obtainedAt = os.time(),
		auraId = "",
		inFlask = true,
		stars = 0,
		ivs = { hp = iv, atk = iv, def = iv, spAtk = iv, spDef = iv, spd = iv },
		tradeLockedUntil = os.time() + lock,
		-- Rodada 9 (auditoria S4): comprado com Robux. Não entra em troca onde
		-- IsPaidItemTradingAllowed = false.
		paid = true,
	})
	data.directSlimeCredits = credits - 1
	data.pendingDirectSlime = nil
	local def = Config.slimesById[pending.slimeId]
	Remotes.push(player, `Compra direta: {def.displayName} chegou ao laboratório!`)
end

function PurchaseGate.start()
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
	Remotes.event("RequestPurchase").OnServerEvent:Connect(request)
end

return PurchaseGate
