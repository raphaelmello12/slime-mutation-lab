--!strict

-- Rodada 6: entrada e saída de moedas no servidor.
-- `earn` aplica os gamepasses (Moedas x2, VIP +10%) quando `boostable`, credita,
-- avisa o Progress (missão "ganhe moedas") e registra no Analytics.
-- `spent` só registra (as regras puras já descontaram as moedas).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Analytics)
local Progress = require(script.Parent.Progress)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any

local Economy = {}

-- Fontes de renda contínua (agrupadas no Analytics).
local GROUPED: { [string]: boolean } = { renda_frascos = true }

-- Credita moedas. Devolve o valor final creditado.
-- `kind` do Analytics: Gameplay, TimedReward, Onboarding, IAP, Shop.
function Economy.earn(
	player: Player,
	data: any,
	amount: number,
	source: string,
	boostable: boolean,
	kind: string?
): number
	if type(amount) ~= "number" or amount ~= amount or amount <= 0 then
		return 0
	end
	local final = amount
	if boostable then
		final = math.floor(amount * Passes.coinMultiplier(data, Config) + 0.5)
	end
	data.coins = (data.coins or 0) + final
	Economy.earned(player, data, final, source, kind)
	return final
end

-- Moedas que a regra pura já creditou (recompensa, recibo, troca...).
function Economy.earned(player: Player, data: any, amount: number, source: string, kind: string?)
	if amount <= 0 then
		return
	end
	if GROUPED[source] then
		Analytics.addIncome(player, source, amount, data.coins or 0)
	else
		Analytics.coinsSource(player, amount, data.coins or 0, kind or "Gameplay", source)
	end
	Progress.record(player, "coins_earned", { amount = amount, source = source })
end

-- Registra um gasto já descontado. `kind`: Shop, Gameplay, ContextualPurchase.
function Economy.spent(player: Player, data: any, amount: number, sink: string, kind: string?)
	if type(amount) ~= "number" or amount <= 0 then
		return
	end
	Analytics.coinsSink(player, amount, data.coins or 0, kind or "Shop", sink)
	Progress.record(player, "coins_spent", { amount = amount, sink = sink })
end

return Economy
