--!strict

-- Liga os golpes da luta (payload.view.hits) aos efeitos visuais (SkillFx):
-- do acompanhante (time do jogador) até o selvagem/chefe e vice-versa.
-- Roda uma vez por rodada (dedupe pelo número da rodada).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SkillFx = require(script.Parent:WaitForChild("SkillFx")) :: any
local Followers = require(script.Parent:WaitForChild("Followers")) :: any

local BattleFx = {}

local lastKey = ""
local config: any = nil

local function getConfig(): any
	if config == nil then
		config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
	end
	return config
end

-- Posição do lutador no mundo. "p1".."p3" = acompanhantes do jogador local.
local function positionOf(key: string, payload: any): Vector3?
	local index = tonumber(string.match(key, "^p(%d+)$"))
	if index ~= nil then
		local position = Followers.positionOf(Players.LocalPlayer, index)
		if position ~= nil then
			return position
		end
		local character = Players.LocalPlayer.Character
		local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
		if root ~= nil and root:IsA("BasePart") then
			return root.Position
		end
		return nil
	end
	local enemy = payload.enemyPosition
	if typeof(enemy) == "Vector3" then
		return enemy
	end
	return nil
end

local function elementOfSkill(skillId: string, fallback: string?): string?
	local skill = getConfig().skillsById[skillId]
	if skill ~= nil then
		return skill.elementId
	end
	return fallback
end

-- `onHit(hit)` é chamado quando o golpe chega (para o pop-up de eficácia).
function BattleFx.play(payload: any, onHit: ((any) -> ())?)
	local view = payload.view
	if type(view) ~= "table" or type(view.hits) ~= "table" then
		return
	end
	local key = `{tostring(payload.id)}:{tostring(view.rounds)}`
	if key == lastKey then
		return
	end
	lastKey = key
	local bossScale = if payload.kind == "boss" then 2.5 else 1
	for order, hit in view.hits do
		task.delay((order - 1) * 0.22, function()
			if hit.kind == "skip" then
				return
			end
			local from = positionOf(tostring(hit.from), payload)
			local to = positionOf(tostring(hit.to), payload)
			if from == nil or to == nil then
				return
			end
			if hit.kind == "status" then
				SkillFx.impact(to, 0.5, { scale = 0.6 })
				return
			end
			local skillId = tostring(hit.skillId or "")
			local fromEnemy = string.match(tostring(hit.from), "^p%d+$") == nil
			local scale = if fromEnemy then bossScale else 1
			local ok, err = pcall(function()
				SkillFx.play(skillId, from, to, {
					elementId = elementOfSkill(skillId, nil),
					scale = scale,
				})
			end)
			if not ok then
				warn(`[Slime Mutation Lab] Efeito do golpe falhou: {err}`)
			end
			task.delay(0.45, function()
				if hit.to ~= hit.from then
					SkillFx.impact(to, tonumber(hit.multiplier) or 1, {
						elementId = elementOfSkill(skillId, nil),
						scale = if fromEnemy then 1 else bossScale,
					})
				end
				if onHit ~= nil then
					onHit(hit)
				end
			end)
		end)
	end
end

return BattleFx
