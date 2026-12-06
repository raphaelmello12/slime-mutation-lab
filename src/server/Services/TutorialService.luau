--!strict

-- Tutorial do primeiro acesso. Enquanto `tutorialDone` for false:
-- - o cliente desenha uma barreira na porta do laboratório;
-- - o servidor confere a posição e puxa de volta quem sair (autoridade aqui);
-- - lutas e chocas normais são recusadas.
-- O jogador escolhe o elemento no painel; o slime é Comum daquele elemento,
-- sem mutação, aura ou sorte. Depois disso a porta abre e a dica aponta a Clareira.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)
local Progress = require(script.Parent.Progress)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Onboarding = require(Shared:WaitForChild("Onboarding")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local TutorialService = {}

local limiter = RateLimiter.new(3, 2)

local DENIAL: { [string]: string } = {
	done = "Você já chocou seu primeiro slime.",
	unknown_element = "Escolha um dos elementos do painel.",
	inventory_full = "O laboratório está cheio.",
}

local function hatchFirst(player: Player, elementId: any)
	if not limiter:allow(player, os.clock()) then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		Remotes.push(player, "Dados ainda carregando.")
		return
	end
	local data = profile.Data
	local denial = Onboarding.deny(data, Config, elementId)
	if denial ~= nil then
		Remotes.push(player, DENIAL[denial] or "Não foi possível chocar.")
		return
	end
	local slime =
		Onboarding.complete(data, Config, elementId, HttpService:GenerateGUID(false), os.time())
	local definition = Config.slimesById[slime.slimeId]
	Progress.record(player, "tutorial", { step = "Escolheu o elemento" })
	local zone = Config.biomesById[Config.Tutorial.firstZoneId]
	Remotes.push(
		player,
		`Nasceu {definition.displayName} (Comum)! Ele vai te acompanhar. `
			.. `A porta abriu: siga a seta até a {zone.displayName} e lute com um slime selvagem. `
			.. "Cargas acabando? O Vendedor de Cargas 💰 fica aqui perto da porta e em todo ponto de viagem ✈."
	)
end

-- Quem ainda está no tutorial e saiu do laboratório volta para dentro.
local function leash()
	local bounds = WorldLayout.labBounds()
	local margin = Config.Tutorial.leashMargin
	local spawnAt = WorldLayout.lab.spawn
	for _, entry in DataService.activeProfiles() do
		local player = entry.player
		local data = entry.profile.Data
		if data.tutorialDone ~= true and player.Character ~= nil then
			local root = player.Character:FindFirstChild("HumanoidRootPart")
			if root ~= nil and root:IsA("BasePart") then
				local p = root.Position
				if not WorldLayout.contains(bounds, { p.X, p.Y, p.Z }, margin) then
					root.CFrame = CFrame.new(spawnAt[1], WorldLayout.groundTop + 4, spawnAt[3])
					Remotes.push(player, "Choque seu primeiro ovo na incubadora antes de sair.")
				end
			end
		end
	end
end

function TutorialService.start()
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
	end)
	Remotes.event("TutorialHatch").OnServerEvent:Connect(hatchFirst)
	task.spawn(function()
		while true do
			task.wait(0.5)
			local ok, err = pcall(leash)
			if not ok then
				warn(`[Slime Mutation Lab] Tutorial falhou: {err}`)
			end
		end
	end)
end

return TutorialService
