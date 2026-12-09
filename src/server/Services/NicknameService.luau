--!strict

-- Apelido de slime (rodada 5). Regra da Roblox: todo texto digitado que outros
-- jogadores veem passa pelo TextService no servidor. Só a versão filtrada
-- (GetNonChatStringForBroadcastAsync) é salva e mostrada (acompanhante, bolsa,
-- troca, barraca). Texto vazio volta ao nome da espécie.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local TextFilter = require(script.Parent.TextFilter)
local TradeService = require(script.Parent.TradeService)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Nickname = require(Shared:WaitForChild("Nickname")) :: any
local Inventory = require(Shared:WaitForChild("Inventory")) :: any

local NicknameService = {}

local lastChange: { [Player]: number } = {}
local busy: { [Player]: boolean } = {}
-- Rodada 9 (auditoria S5): spam do remote some em silêncio (sem montar snapshot).
local limiter = RateLimiter.new(4, 5)

local function findSlime(player: Player, uid: string): (any?, any?)
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil, nil
	end
	local data = profile.Data
	local index = Inventory.indexOf(data.inventory, uid)
	return data, if index ~= nil then data.inventory[index] else nil
end

local function speciesName(slime: any): string
	local definition = Config.slimesById[slime.slimeId]
	return if definition ~= nil then definition.displayName else "Slime"
end

local function setNickname(player: Player, uid: any, text: any)
	if not limiter:allow(player, os.clock()) then
		return
	end
	if type(uid) ~= "string" or #uid > 80 or busy[player] then
		return
	end
	local rules = Config.Nicknames
	local now = os.clock()
	local last = lastChange[player]
	if last ~= nil and now - last < rules.cooldownSeconds then
		local wait = math.ceil(rules.cooldownSeconds - (now - last))
		Remotes.push(player, `Espere {wait}s para renomear de novo.`)
		return
	end
	local cleaned, denial = Nickname.validate(text, rules.maxLength)
	if denial == "too_long" then
		Remotes.push(player, `Apelido muito longo (máximo {rules.maxLength} letras).`)
		return
	elseif denial ~= nil then
		Remotes.push(player, "Apelido inválido.")
		return
	end
	local _, slime = findSlime(player, uid)
	if slime == nil then
		Remotes.push(player, "Esse slime não está no laboratório.")
		return
	end
	lastChange[player] = now
	if cleaned == "" then
		slime.nickname = nil
		Remotes.push(player, `Apelido removido: voltou a se chamar {speciesName(slime)}.`)
		TradeService.touch(player, uid)
		return
	end
	busy[player] = true
	-- Cede a thread (chamada de rede). Depois dela, busca o slime de novo:
	-- ele pode ter sido trocado ou liberado no meio-tempo.
	local filtered = TextFilter.forBroadcast(cleaned, player.UserId)
	busy[player] = nil
	if player.Parent == nil then
		return
	end
	if filtered == nil then
		Remotes.push(player, "Não deu para verificar o apelido agora. Tente de novo em instantes.")
		return
	end
	if Nickname.fullyFiltered(filtered) then
		Remotes.push(player, "Esse apelido não é permitido. Tente outro.")
		return
	end
	local _, again = findSlime(player, uid)
	if again == nil then
		return
	end
	again.nickname = filtered
	Remotes.push(player, `{speciesName(again)} agora se chama "{filtered}".`)
	TradeService.touch(player, uid)
end

function NicknameService.start()
	DataService.onPlayerReleasing(function(player)
		lastChange[player] = nil
		busy[player] = nil
		limiter:forget(player)
	end)
	Remotes.event("SetNickname").OnServerEvent:Connect(setNickname)
end

return NicknameService
