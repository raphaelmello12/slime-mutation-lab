--!strict

-- MarketplaceService.ProcessReceipt dos Developer Products de Config/DevProducts.
-- productId 0 = placeholder (ainda não criado no Creator Hub; ver NOTES-RODADA-6.md).
--
-- Fluxo idempotente:
-- 1. Espera o perfil do jogador (sessão do ProfileStore) neste servidor.
-- 2. Receipts.apply credita só se o PurchaseId não está em purchaseHistory.
-- 3. Só devolve PurchaseGranted depois que um save contendo o PurchaseId foi feito.
--    Se o servidor cair antes, o Roblox reenvia o recibo e o histórico impede crédito duplo.
--
-- No Studio existe o remote SimulatePurchase, que passa pelo mesmo Receipts.apply.

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local Luck = require(script.Parent.Luck)
local PolicyGate = require(script.Parent.PolicyGate)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Receipts = require(Shared:WaitForChild("Receipts")) :: any

local ReceiptService = {}

local OPTIONS = {
	historyLimit = Constants.RECEIPT_HISTORY_LIMIT,
	boostCapSeconds = Constants.LUCK_BOOST_CAP_SECONDS,
}

local simulateLimiter = RateLimiter.new(2, 2)

-- Chamado DEPOIS do recibo confirmado (salvo) quando o produto dá crédito de
-- fusão: o FusionService roda a fusão pendente. Ligado no init do servidor.
local fusionHandler: ((Player) -> ())? = nil
local trainingHandler: ((Player) -> ())? = nil

function ReceiptService.setFusionHandler(handler: (Player) -> ())
	fusionHandler = handler
end

-- Rodada 8: reroll garantido e slime de compra direta rodam depois do recibo salvo.
local rerollHandler: ((Player) -> ())? = nil
local directSlimeHandler: ((Player) -> ())? = nil

function ReceiptService.setRerollHandler(handler: (Player) -> ())
	rerollHandler = handler
end

function ReceiptService.setDirectSlimeHandler(handler: (Player) -> ())
	directSlimeHandler = handler
end

-- Rodada 6: Treino Turbo pendente roda depois do recibo salvo.
function ReceiptService.setTrainingHandler(handler: (Player) -> ())
	trainingHandler = handler
end

-- Opções do recibo com a política do jogador (rodada 9, auditoria S3).
local function optionsFor(player: Player): any
	local options = table.clone(OPTIONS)
	local policy = PolicyGate.get(player)
	options.restricted = policy ~= nil and policy.paidRandomRestricted == true
	options.paidRandomIds = Config.Policy.paidRandomProducts
	local direct = Config.devProductsById.slime_escolhido_epico
	options.directPrice = if direct ~= nil then direct.robuxLabel else nil
	return options
end

-- Sorte do Servidor: liga para todos e anuncia o nome de quem comprou.
-- Rodada 9: consome o crédito salvo no perfil (o recibo só guarda o crédito).
local function startServerLuck(player: Player)
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	local credits = profile.Data.serverLuckCredits
	if type(credits) ~= "number" or credits <= 0 then
		return
	end
	profile.Data.serverLuckCredits = credits - 1
	local seconds = Luck.startServerBoost(player.DisplayName)
	local minutes = math.ceil(seconds / 60)
	for _, other in Players:GetPlayers() do
		Remotes.push(
			other,
			`🍀 {player.DisplayName} ativou a Sorte do Servidor! Sorte x{Config.Monetization.serverLuck.multiplier} para todos por {minutes} min.`
		)
	end
end

-- Rodada 9 (auditoria B1): ações que usam créditos salvos. Todas conferem o
-- crédito antes, então rodar de novo (recibo repetido, volta ao jogo) é seguro.
local function positive(value: any): boolean
	return type(value) == "number" and value > 0
end

local function runPending(player: Player)
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	local data = profile.Data
	-- Só chama quem tem crédito E pedido pendente (senão o handler avisaria à toa).
	local fusion = fusionHandler
	if fusion ~= nil and type(data.pendingFusion) == "table" then
		local any = false
		for _, count in data.fusionCredits or {} do
			any = any or positive(count)
		end
		if any then
			task.defer(fusion, player)
		end
	end
	local training = trainingHandler
	if
		training ~= nil
		and positive(data.trainingCredits)
		and type(data.pendingTraining) == "table"
	then
		task.defer(training, player)
	end
	local reroll = rerollHandler
	if reroll ~= nil and positive(data.rerollCredits) and data.pendingReroll ~= nil then
		task.defer(reroll, player)
	end
	local direct = directSlimeHandler
	if
		direct ~= nil
		and positive(data.directSlimeCredits)
		and type(data.pendingDirectSlime) == "table"
	then
		task.defer(direct, player)
	end
	if positive(data.serverLuckCredits) then
		task.defer(startServerLuck, player)
	end
end
ReceiptService.runPending = runPending

local function afterConfirmed(player: Player, product: any?)
	if product == nil then
		return
	end
	local fusion = fusionHandler
	if fusion ~= nil and type(product.fusionCredit) == "string" then
		task.defer(fusion, player)
	end
	local training = trainingHandler
	if training ~= nil and product.trainingCredit == true then
		task.defer(training, player)
	end
	local reroll = rerollHandler
	if reroll ~= nil and product.rerollCredit == true then
		task.defer(reroll, player)
	end
	local direct = directSlimeHandler
	if direct ~= nil and product.directSlimeCredit == true then
		task.defer(direct, player)
	end
	if product.serverLuck == true then
		task.defer(startServerLuck, player)
	end
	-- Analytics: compra (IAP) e moedas que entraram por ela.
	local profile = DataService.getProfile(player)
	if profile ~= nil then
		Analytics.event(player, "compra_robux", product.robuxLabel or 0, product.id)
		Analytics.purchase(player, profile.Data, product.id, product.robuxLabel or 0)
		if type(product.coins) == "number" and product.coins > 0 then
			Analytics.coinsSource(player, product.coins, profile.Data.coins, "IAP", product.id)
		end
	end
end

local function waitForProfile(player: Player): any?
	local deadline = os.clock() + Constants.RECEIPT_PROFILE_WAIT_SECONDS
	while player.Parent == Players and os.clock() < deadline do
		local profile = DataService.getProfile(player)
		if profile ~= nil then
			return profile
		end
		task.wait(0.25)
	end
	return DataService.getProfile(player)
end

local function savedContains(saved: any, purchaseId: string): boolean
	return type(saved) == "table"
		and type(saved.purchaseHistory) == "table"
		and table.find(saved.purchaseHistory, purchaseId) ~= nil
end

-- true quando um save com o PurchaseId terminou.
local function waitForSave(profile: any, purchaseId: string): boolean
	if savedContains(profile.LastSavedData, purchaseId) then
		return true
	end
	local saved = false
	local connection = profile.OnAfterSave:Connect(function(lastSaved: any)
		if savedContains(lastSaved, purchaseId) then
			saved = true
		end
	end)
	profile:Save()
	local deadline = os.clock() + Constants.RECEIPT_SAVE_WAIT_SECONDS
	while not saved and profile:IsActive() and os.clock() < deadline do
		task.wait(0.2)
	end
	connection:Disconnect()
	return saved
end

local function grantedMessage(product: any): string
	local contents = Receipts.describe(product, Config.chargesById, Config.cosmeticsById)
	return `Compra recebida: {product.displayName} ({contents}).`
end

local function processReceipt(receiptInfo: any): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if player == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local profile = waitForProfile(player)
	if profile == nil or not profile:IsActive() then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	-- Rodada 11: item aleatório pago só é entregue (ou convertido em crédito)
	-- quando a política do jogador é conhecida. Sem ela, o Roblox reenvia depois.
	local early = Receipts.findProduct(Config.DevProducts, receiptInfo.ProductId)
	if
		early ~= nil
		and table.find(Config.Policy.paidRandomProducts, early.id) ~= nil
		and not PolicyGate.waitKnown(player, 10)
	then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	-- Rodada 15: a espera acima pode durar até 10 s. Se o jogador saiu (ou o
	-- perfil mudou) nesse meio tempo, não credita num perfil encerrado (o Roblox
	-- reenvia o recibo na próxima entrada).
	if not profile:IsActive() or DataService.getProfile(player) ~= profile then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local purchaseId = tostring(receiptInfo.PurchaseId)
	local outcome = Receipts.apply(
		profile.Data,
		purchaseId,
		receiptInfo.ProductId,
		Config.DevProducts,
		os.time(),
		optionsFor(player)
	)
	if outcome == "unknown_product" or outcome == "bad_receipt" or outcome == "grant_failed" then
		local productId = tostring(receiptInfo.ProductId)
		warn(`[Slime Mutation Lab] Recibo não reconhecido ({outcome}): produto {productId}`)
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local converted = outcome == "granted"
		and optionsFor(player).restricted
		and table.find(
				Config.Policy.paidRandomProducts,
				(Receipts.findProduct(Config.DevProducts, receiptInfo.ProductId) or {}).id
			)
			~= nil
	-- Rodada 11: convertido em crédito não diz "Compra recebida: Ovo Premium".
	if outcome == "granted" and not converted then
		local product = Receipts.findProduct(Config.DevProducts, receiptInfo.ProductId)
		Remotes.push(player, grantedMessage(product))
	end
	if converted then
		warn(
			`[Slime Mutation Lab] Compra aleatória paga em região restrita convertida em crédito direto (jogador {player.UserId}).`
		)
		Remotes.push(
			player,
			"Esse item não está disponível na sua região: o valor virou crédito de compra direta (Slime Épico à Escolha)."
		)
	end

	local product = Receipts.findProduct(Config.DevProducts, receiptInfo.ProductId)
	if DataService.isUsingMock() then
		if outcome == "granted" then
			afterConfirmed(player, product)
		elseif outcome == "duplicate" then
			runPending(player)
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local ok, saved = pcall(waitForSave, profile, purchaseId)
	if ok and saved then
		-- Só agora (crédito salvo) a fusão pendente pode rodar.
		if outcome == "granted" then
			afterConfirmed(player, product)
		elseif outcome == "duplicate" then
			-- Rodada 9 (auditoria B1): o 1º save demorou e o Roblox reenviou. O crédito
			-- já estava salvo; roda agora o que ficou pendente (sorte, fusão...).
			runPending(player)
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function simulatePurchase(player: Player, productKey: any)
	if not RunService:IsStudio() then
		return
	end
	if not simulateLimiter:allow(player, os.clock()) then
		return
	end
	if type(productKey) ~= "string" then
		return
	end
	local product = Config.devProductsById[productKey]
	local profile = DataService.getProfile(player)
	if product == nil or profile == nil or not profile:IsActive() then
		return
	end
	local purchaseId = `studio-{HttpService:GenerateGUID(false)}`
	-- applyProduct: funciona mesmo com productId 0 (placeholder antes do Creator Hub).
	if
		product.onceOnly == true
		and type(profile.Data.onceProducts) == "table"
		and profile.Data.onceProducts[product.id] == true
	then
		Remotes.push(player, "[Studio] Oferta única já comprada nesta conta.")
		return
	end
	local outcome =
		Receipts.applyProduct(profile.Data, purchaseId, product, os.time(), optionsFor(player))
	if outcome == "granted" then
		local options = optionsFor(player)
		if
			options.restricted
			and table.find(Config.Policy.paidRandomProducts, product.id) ~= nil
		then
			Remotes.push(
				player,
				"[Studio] Região restrita: o valor virou crédito de compra direta (Slime Épico à Escolha)."
			)
		else
			Remotes.push(player, `[Studio] {grantedMessage(product)}`)
		end
		afterConfirmed(player, product)
	end
end

function ReceiptService.start()
	MarketplaceService.ProcessReceipt = processReceipt

	DataService.onPlayerReleasing(function(player)
		simulateLimiter:forget(player)
	end)
	-- Rodada 9 (auditoria B1): crédito salvo que não rodou (servidor caiu, recibo
	-- repetido) roda quando o jogador volta.
	DataService.onPlayerReady(function(player)
		task.delay(3, runPending, player)
	end)

	if RunService:IsStudio() then
		Remotes.event("SimulatePurchase").OnServerEvent:Connect(simulatePurchase)
	end
end

return ReceiptService
