--!strict

-- Rodada 7: corrida (mapa 5x maior). Shift segurado no teclado, R2/L3 no
-- controle e um botão "Correr" (liga/desliga) no toque. Só muda a WalkSpeed
-- do próprio personagem; velocidades em Config.Hunting.walkSpeed/sprintSpeed.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")) :: any

local Sprint = {}

local sprinting = false
local walkSpeed = 16
local sprintSpeed = 26

local function humanoid(): Humanoid?
	local character = Players.LocalPlayer.Character
	return if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
end

local function apply()
	local h = humanoid()
	if h ~= nil then
		h.WalkSpeed = if sprinting then sprintSpeed else walkSpeed
	end
end

local function set(on: boolean)
	sprinting = on
	apply()
end

function Sprint.mount(config: any)
	walkSpeed = config.Hunting.walkSpeed or 16
	sprintSpeed = config.Hunting.sprintSpeed or 26
	ContextActionService:BindAction("SlimeLabCorrer", function(_, inputState: Enum.UserInputState)
		if inputState == Enum.UserInputState.Begin then
			if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
				set(not sprinting)
			else
				set(true)
			end
		elseif inputState == Enum.UserInputState.End then
			if not (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then
				set(false)
			end
		end
		return Enum.ContextActionResult.Pass
	end, true, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift, Enum.KeyCode.ButtonL3)
	ContextActionService:SetTitle("SlimeLabCorrer", Locale.t("sprint.button"))
	ContextActionService:SetPosition("SlimeLabCorrer", UDim2.new(1, -170, 1, -150))
	Players.LocalPlayer.CharacterAdded:Connect(function(character: Model)
		character:WaitForChild("Humanoid", 10)
		apply()
	end)
	apply()
end

-- Esconde o botão "Correr" do toque enquanto um painel está aberto (o painel
-- ocupa o lado direito da tela, onde o botão fica).
function Sprint.setHidden(hidden: boolean)
	local button = ContextActionService:GetButton("SlimeLabCorrer")
	if button ~= nil then
		button.Visible = not hidden
	end
end

return Sprint
