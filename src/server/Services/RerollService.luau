--!strict

-- Rodada 8 (parte 0.11): Estação de Reroll de Elemento. Regras em shared/Reroll.
-- Remote "RerollAction"("random", uid) → reroll aleatório com moedas.
-- O garantido (escolher elemento) passa pelo PurchaseGate ("reroll_escolher"):
-- o pedido fica pendente e roda aqui depois do recibo salvo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Economy = require(script.Parent.Economy)
local LabProps = require(script.Parent.LabProps)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Reroll = require(Shared:WaitForChild("Reroll")) :: any

local RerollService = {}

local limiter = RateLimiter.new(3, 2)
local random = Random.new()

RerollService.DENIAL = {
	missing = "Escolha um slime seu.",
	rarity = "Só Lendários e Míticos trocam de elemento.",
	exclusive = "Slime exclusivo de chefe não troca de elemento.",
	no_targets = "Não há outro elemento para essa raridade.",
	same = "Escolha um elemento diferente do atual.",
	bad_element = "Elemento inválido.",
	not_enough_coins = "Moedas insuficientes para o reroll.",
	no_pending = "Nenhum pedido de reroll pendente.",
	expired = "O pedido de reroll expirou. Faça de novo.",
	no_credit = "Compra ainda não confirmada.",
} :: { [string]: string }

local function describe(entry: any): string
	local from = Config.slimesById[entry.from]
	local to = Config.slimesById[entry.to]
	local element = Config.elementsById[to.elementId]
	return `{from.displayName} virou {to.displayName} ({element.displayName})! Estrelas, IV, aura e apelido mantidos.`
end

local function rollRandom(player: Player, uid: any)
	if not limiter:allow(player, os.clock()) then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() or type(uid) ~= "string" then
		return
	end
	local data = profile.Data
	local now = os.time()
	local denial = Reroll.randomDeny(data, Config, uid, now)
	if denial ~= nil then
		Remotes.push(
			player,
			RerollService.DENIAL[denial] or "Não foi possível trocar o elemento."
		)
		return
	end
	local entry = Reroll.random(data, Config, uid, now, function()
		return random:NextNumber()
	end)
	Economy.spent(player, data, entry.cost, "reroll_elemento", "Gameplay")
	Remotes.push(player, `🎲 {describe(entry)} (-{entry.cost} moedas)`)
end

-- Recibo salvo com crédito de reroll: aplica o pedido pendente.
function RerollService.onCreditGranted(player: Player)
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	local entry, denial = Reroll.applyPaid(profile.Data, Config, os.time())
	if entry ~= nil then
		Remotes.push(player, `✨ {describe(entry)}`)
	elseif denial ~= nil and denial ~= "no_credit" then
		Remotes.push(
			player,
			`{RerollService.DENIAL[denial] or "Reroll não aplicado."} O crédito ficou guardado para o próximo pedido.`
		)
	end
end

function RerollService.start()
	LabProps.buildRerollStation()
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
	Remotes.event("RerollAction").OnServerEvent
		:Connect(function(player: Player, action: any, uid: any)
			if action == "random" then
				rollRandom(player, uid)
			end
		end)
end

return RerollService
