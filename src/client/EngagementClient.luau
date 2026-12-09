--!strict

-- Rodada 10 (parte 0): convite, pedido de favorito, opt-in de notificações e
-- inatividade. O servidor decide QUANDO pedir; aqui só abre os prompts do Roblox.
--   • Convite: SocialService:PromptGameInvite (nada é dado por convidar; o bônus
--     de +10% por amigo só vale com o amigo jogando no mesmo servidor).
--   • Favorito: AvatarEditorService:PromptSetFavorite uma vez, sem recompensa.
--   • Notificações: ExperienceNotificationService (o Roblox decide se pode pedir).
--   • Inatividade (Player.Idled): com a farm ligada, pede reconexão antes do kick
--     de 20 min; fora da farm, avisa que o kick está chegando.

local AvatarEditorService = game:GetService("AvatarEditorService")
local ExperienceNotificationService = game:GetService("ExperienceNotificationService")
local Players = game:GetService("Players")
local SocialService = game:GetService("SocialService")

local EngagementClient = {}

local remote: RemoteEvent? = nil
local farmRemote: RemoteEvent? = nil
local toast: (string) -> () = function(_text: string) end
local rejoinRequested = false
local warned = false

local function fire(action: string, value: any?)
	if remote ~= nil then
		remote:FireServer(action, value)
	end
end

function EngagementClient.invite()
	local player = Players.LocalPlayer
	local options = Instance.new("ExperienceInviteOptions")
	options.PromptMessage = "Vem caçar slimes comigo no Slime Mutation Lab!"
	local okCan, can = pcall(function()
		return SocialService:CanSendGameInviteAsync(player)
	end)
	if not okCan or can ~= true then
		toast("Convites não estão disponíveis na sua conta agora.")
		return
	end
	fire("convite")
	local ok, err = pcall(function()
		SocialService:PromptGameInvite(player, options)
	end)
	if not ok then
		warn(`[Slime Mutation Lab] convite: {tostring(err)}`)
		toast("Não foi possível abrir o convite agora. Tente de novo em instantes.")
	end
end

local function promptFavorite(placeId: number)
	if placeId <= 0 then
		return
	end
	pcall(function()
		AvatarEditorService:PromptSetFavorite(placeId, Enum.AvatarItemType.Asset, true)
	end)
end

local function promptNotifications()
	local ok, can = pcall(function()
		return ExperienceNotificationService:CanPromptOptInAsync()
	end)
	if ok and can == true then
		pcall(function()
			ExperienceNotificationService:PromptOptIn()
		end)
	end
end

function EngagementClient.mount(
	engagementRemote: RemoteEvent?,
	farm: RemoteEvent?,
	showToast: (string) -> ()
)
	remote = engagementRemote
	farmRemote = farm
	toast = showToast
	local player = Players.LocalPlayer
	if engagementRemote ~= nil then
		engagementRemote.OnClientEvent:Connect(function(payload: any)
			if type(payload) ~= "table" then
				return
			end
			if payload.kind == "favorito" then
				promptFavorite(tonumber(payload.placeId) or game.PlaceId)
			elseif payload.kind == "notificacoes" then
				promptNotifications()
			end
		end)
	end
	pcall(function()
		SocialService.GameInvitePromptClosed:Connect(function(who: Player, recipients: { number })
			if who == player and type(recipients) == "table" and #recipients > 0 then
				fire("convite_enviado")
			end
		end)
	end)
	-- Idled: dispara ~2 min depois de parado e a cada 30 s (time = segundos parado).
	player.Idled:Connect(function(idleSeconds: number)
		local farmOn = player:GetAttribute("FarmAtiva") == true
		local rejoinAt = tonumber(player:GetAttribute("FarmReconectar")) or 17 * 60
		local warnAt = tonumber(player:GetAttribute("AvisoInatividade")) or 15 * 60
		if farmOn then
			if idleSeconds >= rejoinAt and not rejoinRequested and farmRemote ~= nil then
				rejoinRequested = true
				toast("Modo Laboratório: reconectando para não cair por inatividade...")
				farmRemote:FireServer("rejoin")
				task.delay(60, function()
					rejoinRequested = false
				end)
			end
		elseif idleSeconds >= warnAt and not warned then
			warned = true
			toast(
				"Você está parado há muito tempo e vai ser desconectado em breve. Para render parado, ligue a Estação de Farm no laboratório."
			)
			task.delay(120, function()
				warned = false
			end)
		end
	end)
end

function EngagementClient.setNotifications(enabled: boolean)
	fire("notificacoes", enabled)
end

return EngagementClient
