--!strict

-- Rodada 8 (parte 0.3): anúncio no servidor. Ao chocar, capturar ou mutar um
-- slime Raro ou melhor: mensagem no chat de todos ("Fulano chocou um Mítico
-- Xxx com aura Prisma!"). Lendário e Mítico também ganham banner grande e som.
-- Limiares em Config/RarityStyle.announce. O cliente monta o texto do chat
-- (TextChatService) e o banner a partir do pacote do remote "Anuncio".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(script.Parent.Parent.Remotes)
local Progress = require(script.Parent.Progress)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local RarityStyle = require(Shared:WaitForChild("RarityStyle")) :: any

local AnnounceService = {}

local VERBS = { chocou = true, capturou = true, mutou = true }

function AnnounceService.text(
	playerName: string,
	verb: string,
	slimeId: string,
	auraId: string?
): string
	local def = Config.slimesById[slimeId]
	local rarity = if def ~= nil then Config.raritiesById[def.rarityId] else nil
	local name = if def ~= nil then def.displayName else slimeId
	local rarityName = if rarity ~= nil then rarity.displayName else ""
	local aura = if type(auraId) == "string" then Config.aurasById[auraId] else nil
	local auraText = if aura ~= nil then ` com aura {aura.displayName}` else ""
	local action = if verb == "mutou" then "conseguiu na mutação" else verb
	return `{playerName} {action} um {rarityName} {name}{auraText}!`
end

-- slime = { slimeId, auraId, superRare?, hidden? }. verb = "chocou" | "capturou" | "mutou".
-- Rodada 10 (5d): super raro e canto escondido vão para o banner de todos.
function AnnounceService.announce(player: Player, slime: any, verb: string)
	if not VERBS[verb] or type(slime) ~= "table" then
		return
	end
	local def = Config.slimesById[slime.slimeId]
	if def == nil then
		return
	end
	local special = slime.superRare == true or slime.hidden == true
	local level = RarityStyle.announceLevel(Config, def.rarityId, special)
	-- Rodada 14: Lendário selvagem ficou comum (~1 por hora por jogador): a
	-- captura vai só para o chat; banner para todos fica com o Mítico.
	if level == "banner" and slime.superRare == true and def.rarityId ~= "Mitico" then
		level = "chat"
	end
	if level == nil then
		return
	end
	local event = Remotes.event("Anuncio")
	local payload = {
		text = (if slime.superRare == true then "SUPER RARO! " else "")
			.. AnnounceService.text(player.DisplayName, verb, slime.slimeId, slime.auraId),
		level = level,
		rarityId = def.rarityId,
		slimeId = slime.slimeId,
		auraId = slime.auraId or "",
		userId = player.UserId,
		seconds = Config.RarityStyle.announce.bannerSeconds,
	}
	for _, other in Players:GetPlayers() do
		event:FireClient(other, payload)
	end
end

function AnnounceService.start()
	Progress.listen(function(player, kind, info)
		if kind == "capture" and type(info.slimeId) == "string" then
			AnnounceService.announce(player, {
				slimeId = info.slimeId,
				auraId = info.auraId,
				superRare = info.superRare,
				hidden = info.hidden,
			}, "capturou")
		end
	end)
end

return AnnounceService
