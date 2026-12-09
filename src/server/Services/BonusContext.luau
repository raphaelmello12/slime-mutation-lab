--!strict

-- Rodada 10: contexto dos bônus de moedas por jogador (amigos no servidor e
-- Premium). O EngagementService escreve; Economy, IncomeService, Snapshot e a
-- farm leem. Fica num módulo sem dependências para não criar ciclo.

local BonusContext = {}

local contexts: { [Player]: { friends: number, premium: boolean } } = {}

function BonusContext.get(player: Player): any
	local ctx = contexts[player]
	if ctx == nil then
		return {
			friends = 0,
			premium = player.MembershipType == Enum.MembershipType.Premium,
		}
	end
	return { friends = ctx.friends, premium = ctx.premium }
end

function BonusContext.set(player: Player, friends: number, premium: boolean)
	contexts[player] = { friends = friends, premium = premium }
end

function BonusContext.forget(player: Player)
	contexts[player] = nil
end

return BonusContext
