--!strict

-- Rodada 6: insígnias. O marco sempre fica no perfil (data.badges[chave] = os.time())
-- e aparece no painel Perfil. Se a config tiver um badgeId > 0, também concede a
-- Badge do Roblox (BadgeService:AwardBadgeAsync, fora da thread do jogo).

local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Analytics)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any

local BadgeAwards = {}

local function awardRoblox(player: Player, badgeId: number)
	if badgeId <= 0 then
		return
	end
	task.spawn(function()
		for attempt = 1, 3 do
			local ok, result = pcall(function()
				if BadgeService:UserHasBadgeAsync(player.UserId, badgeId) then
					return true
				end
				return BadgeService:AwardBadgeAsync(player.UserId, badgeId)
			end)
			if ok then
				return
			end
			if attempt == 3 then
				warn(`[Slime Mutation Lab] Badge {badgeId} falhou: {tostring(result)}`)
			end
			task.wait(2 * attempt)
		end
	end)
end

-- Concede a insígnia `key` (id de Config/Badges ou de um treinador).
-- Devolve true quando é nova neste perfil.
function BadgeAwards.award(player: Player, data: any, key: string): boolean
	if type(data.badges) ~= "table" then
		data.badges = {}
	end
	local badgeId = 0
	local badge = Config.badgesById[key]
	if badge ~= nil then
		badgeId = badge.badgeId
	else
		local trainer = Config.trainersById[key]
		if trainer == nil then
			return false
		end
		badgeId = trainer.badgeId
	end
	-- Já tem no perfil: ainda assim tenta a do Roblox (id pode ter sido criado depois).
	if data.badges[key] ~= nil then
		awardRoblox(player, badgeId)
		return false
	end
	data.badges[key] = os.time()
	awardRoblox(player, badgeId)
	Analytics.event(player, "Insignia", 1, `Insignia - {key}`)
	return true
end

-- Reaplica as Badges do Roblox que o perfil já tem (ids criados depois do marco).
function BadgeAwards.sync(player: Player, data: any)
	if type(data.badges) ~= "table" then
		return
	end
	for key in data.badges do
		local badge = Config.badgesById[key] or Config.trainersById[key]
		if badge ~= nil and (badge.badgeId or 0) > 0 then
			awardRoblox(player, badge.badgeId)
		end
	end
end

function BadgeAwards.displayName(key: string): string
	local badge = Config.badgesById[key]
	if badge ~= nil then
		return badge.displayName
	end
	local trainer = Config.trainersById[key]
	return if trainer ~= nil then trainer.badgeName else key
end

return BadgeAwards
