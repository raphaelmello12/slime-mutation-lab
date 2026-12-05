--!strict

-- Efeitos só no cliente: o slime selvagem "fraco" que ficou depois da vitória
-- e o feixe da Pistola de Vácuo. Nada aqui decide captura; o servidor decide.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local WildFx = {}

local weakBlob: BasePart? = nil
local weakKey = ""
local bobConnection: RBXScriptConnection? = nil

local function shrinkAway(blob: BasePart)
	local tween = TweenService:Create(blob, TweenInfo.new(0.35), {
		Size = Vector3.new(0.2, 0.2, 0.2),
		Transparency = 1,
	})
	tween:Play()
	task.delay(0.4, function()
		blob:Destroy()
	end)
end

local function clearWeak()
	if bobConnection ~= nil then
		bobConnection:Disconnect()
		bobConnection = nil
	end
	local blob = weakBlob
	weakBlob = nil
	weakKey = ""
	if blob ~= nil then
		shrinkAway(blob)
	end
end

-- Mostra (ou tira) o slime fraco conforme o pendingCapture do snapshot.
function WildFx.render(pending: any)
	if type(pending) ~= "table" or type(pending.position) ~= "table" then
		clearWeak()
		return
	end
	local position = pending.position
	local key = `{tostring(pending.slimeId)}@{tostring(position[1])},{tostring(position[3])}`
	if key == weakKey and weakBlob ~= nil then
		return
	end
	clearWeak()
	weakKey = key

	-- A posição é o centro do slime selvagem (2,6 studs); `base` é o chão embaixo dele.
	local base = Vector3.new(
		tonumber(position[1]) or 0,
		(tonumber(position[2]) or 1.3) - 1.3,
		tonumber(position[3]) or 0
	)
	local blob = Instance.new("Part")
	blob.Name = "SlimeFraco"
	blob.Shape = Enum.PartType.Ball
	blob.Size = Vector3.new(2, 2, 2)
	blob.Anchored = true
	blob.CanCollide = false
	blob.CanQuery = false
	blob.Material = Enum.Material.SmoothPlastic
	blob.Transparency = 0.25
	blob.Color = Ui.colorFrom(pending.elementColor, Ui.colorFrom(pending.rarityColor))
	blob.CFrame = CFrame.new(base)

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(200, 44)
	billboard.StudsOffset = Vector3.new(0, 2.4, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 120
	billboard.Parent = blob
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextStrokeTransparency = 0.3
	label.TextColor3 = Ui.COLORS.warn
	label.Text = `{tostring(pending.displayName)} está fraco! Aspire.`
	label.AutoLocalize = false
	label.Parent = billboard

	blob.Parent = Workspace
	weakBlob = blob
	local started = os.clock()
	bobConnection = RunService.Heartbeat:Connect(function()
		local t = os.clock() - started
		local squash = 1 + math.sin(t * 6) * 0.08
		blob.Size = Vector3.new(2 * squash, 2 / squash, 2 * squash)
		blob.CFrame = CFrame.new(base + Vector3.new(0, 1 / squash, 0))
	end)
end

-- Feixe curto da ponta da pistola até o slime fraco (ou para frente).
function WildFx.beam(tool: Tool)
	local handle = tool:FindFirstChild("Bico") or tool:FindFirstChild("Handle")
	if handle == nil or not handle:IsA("BasePart") then
		return
	end
	local from = handle.Position
	local target: Vector3
	local blob = weakBlob
	if blob ~= nil then
		target = blob.Position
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
