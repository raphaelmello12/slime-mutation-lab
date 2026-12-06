--!strict

-- Fusão de estrelas no laboratório. Regras puras em Shared/Fusion; aqui só
-- validação do pedido, cobrança e o fluxo do Robux.
--
-- Remote "Fuse"(uidA, uidB, método):
--   "coins": paga baseCost × estrela de destino em moedas e funde na hora.
--   "robux": se já existe crédito de fusão que cubra o custo, usa e funde.
--            Senão guarda a fusão como PENDENTE no perfil e abre a compra do
--            Developer Product da faixa. A fusão só roda depois que o recibo é
--            confirmado (ReceiptService chama FusionService.onCreditGranted).
--            No Studio o botão "Simular Robux" usa o SimulatePurchase.
-- Remote "CancelFusion": desiste da pendente (o crédito, se vier, fica guardado).

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)
local Progress = require(script.Parent.Progress)
local Economy = require(script.Parent.Economy)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local CosmeticRules = require(Shared:WaitForChild("CosmeticRules")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Fusion = require(Shared:WaitForChild("Fusion")) :: any

local FusionService = {}

local limiter = RateLimiter.new(Constants.LAB_RATE_LIMIT, Constants.LAB_RATE_WINDOW_SECONDS)

local DENY_TEXT: { [string]: string } = {
	missing = "Escolha dois slimes que ainda estão no laboratório.",
	same = "Escolha dois slimes diferentes.",
	species = "Só funde slimes da MESMA espécie.",
	incubating = "Esse slime está na incubadora de mutação. Colete o ovo antes.",
	stars = "Os dois precisam ter as MESMAS estrelas.",
	max = "Esse slime já tem o máximo de estrelas.",
	protected = "O segundo slime é favorito ou tem cadeado (seria consumido). Tire a marca antes.",
	not_enough_coins = "Moedas insuficientes para a fusão.",
	no_credit = "Sem crédito de fusão para essa faixa.",
	bad_method = "Forma de pagamento inválida.",
}

local function activeData(player: Player): any?
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function stars(count: number): string
	return string.rep("★", count)
end

local function nameOf(slime: any): string
	local definition = Config.slimesById[slime.slimeId]
	return if definition ~= nil then definition.displayName else slime.slimeId
end

local function finish(player: Player, data: any, uidA: string, uidB: string, method: string)
	local coinsBefore = data.coins
	local result = Fusion.apply(data, Config, uidA, uidB, method, os.time())
	data.pendingFusion = nil
	Economy.spent(player, data, coinsBefore - data.coins, "fusao", "Gameplay")
	-- Rodada 11: tira do save os cosméticos equipados em slimes que saíram.
	CosmeticRules.prune(data, Config)
	Progress.record(
		player,
		"fusion",
		{ slimeId = result.slimeId, stars = result.stars, ivs = result.ivs }
	)
	local paid = if method == "coins" then "com moedas" else "com crédito Robux"
	Remotes.push(
		player,
		`Fusão concluída ({paid})! {nameOf(result)} agora é {stars(result.stars)} ({result.stars} estrela(s)).`
	)
end

local function fuse(player: Player, uidA: any, uidB: any, method: any)
	if not limiter:allow(player, os.clock()) then
		Remotes.push(player, "Calma! Espere um instante.")
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	if type(uidA) ~= "string" or type(uidB) ~= "string" or #uidA > 80 or #uidB > 80 then
		return
	end
	local denied = Fusion.deny(data, Config, uidA, uidB)
	if denied ~= nil then
		Remotes.push(player, DENY_TEXT[denied] or "Fusão recusada.")
		return
	end
	if method == "coins" then
		local payDenied = Fusion.payDeny(data, Config, uidA, "coins")
		if payDenied ~= nil then
			Remotes.push(player, DENY_TEXT[payDenied] or "Fusão recusada.")
			return
		end
		finish(player, data, uidA, uidB, "coins")
		return
	end
	if method ~= "robux" then
		return
	end
	-- Já tem crédito (compra anterior confirmada)? Usa direto.
	if Fusion.payDeny(data, Config, uidA, "credit") == nil then
		finish(player, data, uidA, uidB, "credit")
		return
	end
	local coins, bracket = Fusion.quote(data, Config, uidA)
	if bracket == nil then
		Remotes.push(player, "Essa fusão não tem opção em Robux.")
		return
	end
	local product = Config.devProductsById[bracket.productKey]
	data.pendingFusion = {
		a = uidA,
		b = uidB,
		bracketId = bracket.id,
		coins = coins,
		at = os.time(),
	}
	Remotes.push(
		player,
		`Fusão reservada: confirme a compra "{product.displayName}". Ela roda assim que o Robux for confirmado.`
	)
	local ok, err = pcall(function()
		MarketplaceService:PromptProductPurchase(player, product.productId)
	end)
	if not ok then
		warn(`[Slime Mutation Lab] PromptProductPurchase falhou: {err}`)
	end
end

-- Recibo confirmado (ReceiptService) com crédito de fusão: roda a pendente.
function FusionService.onCreditGranted(player: Player)
	local data = activeData(player)
	if data == nil then
		return
	end
	local pending = data.pendingFusion
	if type(pending) ~= "table" then
		Remotes.push(player, "Crédito de fusão guardado. Use em 'Pagar com Robux' na fusão.")
		return
	end
	local expired = os.time() - (tonumber(pending.at) or 0) > Config.Fusion.pendingSeconds
	local denied = Fusion.deny(data, Config, pending.a, pending.b)
	if expired or denied ~= nil or Fusion.payDeny(data, Config, pending.a, "credit") ~= nil then
		data.pendingFusion = nil
		Remotes.push(
			player,
			"Crédito de fusão guardado (a fusão reservada não vale mais). Use na próxima fusão."
		)
		return
	end
	finish(player, data, pending.a, pending.b, "credit")
end

local function cancel(player: Player)
	local data = activeData(player)
	if data ~= nil and data.pendingFusion ~= nil then
		data.pendingFusion = nil
		Remotes.push(player, "Fusão reservada cancelada.")
	end
end

function FusionService.start()
	Remotes.event("Fuse").OnServerEvent:Connect(fuse)
	Remotes.event("CancelFusion").OnServerEvent:Connect(cancel)
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
end

return FusionService
