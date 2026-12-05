--!strict

-- Feixe da Pistola de Vácuo até o alvo da luta (atributo "AlvoLuta").
-- Só visual: o servidor decide a captura.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local WildFx = {}

-- Feixe curto da ponta da pistola até o slime fraco (ou para frente).
function WildFx.beam(tool: Tool)
	local handle = tool:FindFirstChild("Bico") or tool:FindFirstChild("Handle")
	if handle == nil or not handle:IsA("BasePart") then
		return
	end
	local from = handle.Position
	local target: Vector3
	local fightTarget = Players.LocalPlayer:GetAttribute("AlvoLuta")
	if typeof(fightTarget) == "Vector3" then
		target = fightTarget + Vector3.new(0, 1.3, 0)
	else
		local character = Players.LocalPlayer.Character
		local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
		local forward = if root ~= nil and root:IsA("BasePart")
			then root.CFrame.LookVector
			else handle.CFrame.LookVector
		target = from + forward * 14
	end
	local offset = target - from
	if offset.Magnitude < 0.1 then
		return
	end
	local ray = Instance.new("Part")
	ray.Name = "FeixeVacuo"
	ray.Anchored = true
	ray.CanCollide = false
	ray.CanQuery = false
	ray.Material = Enum.Material.Neon
	ray.Color = Ui.COLORS.accent
	ray.Transparency = 0.3
	ray.Size = Vector3.new(0.25, 0.25, offset.Magnitude)
	ray.CFrame = CFrame.lookAt(from + offset / 2, target)
	ray.Parent = Workspace
	local tween = TweenService:Create(ray, TweenInfo.new(0.35), {
		Transparency = 1,
		Size = Vector3.new(0.05, 0.05, offset.Magnitude),
	})
	tween:Play()
	task.delay(0.4, function()
		ray:Destroy()
	end)
end

return WildFx
