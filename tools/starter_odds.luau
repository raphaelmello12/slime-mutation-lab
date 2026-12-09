-- Rodada 15 (A2): taxa de vitória de um inicial SOZINHO contra a Clareira,
-- ponderada pela tabela de spawn real. Usado por tools/simulate_starters e
-- pelos testes da rodada 15.

local Battle = require("../src/shared/Battle")
local Spawning = require("../src/shared/Spawning")
local Capture = require("../src/shared/Capture")
local Potential = require("../src/shared/Potential")

local Starters = {}

-- Devolve a taxa de vitória ponderada (0..1) de `starterId` sozinho contra a
-- Clareira, com a ajuda de quem tem `captures` capturas (nil = sem ajuda).
function Starters.winRate(cfg: any, starterId: string, captures: number?, fights: number?): number
	local encounter = cfg.encountersById.selvagem_clareira
	math.randomseed(12345)
	local total, weight = 0, 0
	for _, row in Spawning.odds(encounter, cfg) do
		if not row.superRare then
			local rarityId = cfg.slimesById[row.slimeId].rarityId
			local assist = if captures ~= nil
				then Capture.beginnerAssist(cfg, rarityId, captures)
				else nil
			local wins = 0
			local n = fights or 200
			for seed = 1, n do
				local starter = {
					uid = "s",
					slimeId = starterId,
					mutations = {},
					stars = 0,
					ivs = Potential.roll(cfg, function()
						return math.random()
					end),
				}
				local team = Battle.teamFromInventory({ starter }, cfg, 1)
				local enemy = Battle.wildFighter(
					row.slimeId,
					Spawning.difficulty(encounter, false, cfg),
					cfg,
					Potential.roll(cfg, function()
						return math.random()
					end)
				)
				if assist ~= nil then
					enemy.hpScale = assist.hpScale
					enemy.damageScale = assist.damageScale
				end
				if Battle.resolve(team, { enemy }, seed * 7919 + 13, cfg).winner == "player" then
					wins += 1
				end
			end
			total += row.probability * wins / n
			weight += row.probability
		end
	end
	return total / weight
end

return Starters
