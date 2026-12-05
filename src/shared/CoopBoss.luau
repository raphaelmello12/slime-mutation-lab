--!strict

-- Interface do chefe cooperativo. Vários times de jogadores ainda não sincronizam.
-- Um time só cai no resolver normal, para o solo usar o mesmo caminho.

local function loadBattle(): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent.Battle)
	end
	return (require :: any)("./Battle")
end

local BattleModule = loadBattle()

local CoopBoss = {}

function CoopBoss.partyLimit(encounter: any): number
	local limit = encounter.coopPlayers
	if type(limit) ~= "number" or limit < 1 then
		return 1
	end
	return limit
end

function CoopBoss.resolve(parties: { any }, enemyTeam: { any }, seed: number, config: any): any
	if #parties ~= 1 then
		return {
			status = "not_implemented",
			message = "Chefões cooperativos ainda não sincronizam vários jogadores.",
			coopPlayers = if #parties > 0 then #parties else 0,
		}
	end
	local result = BattleModule.resolve(parties[1], enemyTeam, seed, config)
	result.status = "ok"
	return result
end

return CoopBoss
