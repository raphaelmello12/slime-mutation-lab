--!strict

-- Rodada 10 (parte 0, itens 1–4, aprovados pelo Raphael):
--   1. Convite: o botão chama SocialService:PromptGameInvite no cliente; aqui o
--      servidor conta os amigos do Roblox no mesmo servidor (+10% cada, até 3).
--   2. Favorito: depois da 1ª captura Rara+ o servidor manda o cliente pedir
--      favorito UMA vez (sem recompensa nenhuma).
--   3. Premium: +10% de moedas (MembershipType), recontado quando muda.
--   4. Notificações (ExperienceNotificationService + Open Cloud): pede opt-in ao
--      começar a 1ª mutação; ao sair, agenda "mutação pronta" e "ovo de chefe
--      voltou" numa fila do MemoryStore. Qualquer servidor ligado envia quando
--      vence. Strings vazias em Config/Engagement = nada é enviado.

local MemoryStoreService = game:GetService("MemoryStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Analytics = require(script.Parent.Analytics)
local BonusContext = require(script.Parent.BonusContext)
local DataService = require(script.Parent.DataService)
local Progress = require(script.Parent.Progress)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local NotifySchedule = require(Shared:WaitForChild("NotifySchedule")) :: any

local EngagementService = {}

local rules = Config.Engagement
local limiter = RateLimiter.new(6, 10)
-- Cache de amizade por par (IsFriendsWith cede a thread e tem limite).
local friendCache: { [string]: boolean } = {}

local function pairKey(a: number, b: number): string
	return if a < b then `{a}:{b}` else `{b}:{a}`
end

local function isFriend(a: Player, b: Player): boolean
	local key = pairKey(a.UserId, b.UserId)
	local cached = friendCache[key]
	if cached ~= nil then
		return cached
	end
	local ok, result = pcall(function()
		return a:IsFriendsWith(b.UserId)
	end)
	-- Falha na consulta: não guarda (tenta de novo na próxima recontagem).
	if ok then
		friendCache[key] = result == true
		return result == true
	end
	return false
end

local function recount(player: Player)
	if player.Parent == nil then
		return
	end
	local friends = 0
	for _, other in Players:GetPlayers() do
		if other ~= player and other.UserId > 0 and isFriend(player, other) then
			friends += 1
		end
	end
	local premium = player.MembershipType == Enum.MembershipType.Premium
	local before = BonusContext.get(player)
	BonusContext.set(player, friends, premium)
	player:SetAttribute("AmigosNoServidor", friends)
	if before.friends ~= friends or before.premium ~= premium then
		Remotes.push(player, nil)
	end
end

local function recountAll()
	for _, player in Players:GetPlayers() do
		task.spawn(recount, player)
	end
end

local function engagementEvent(): RemoteEvent
	return Remotes.event("Engajamento")
end

-- 2. Favorito: 1ª captura Rara+ (ordem da raridade ≥ afterRarityOrder).
local function onCapture(player: Player, info: any)
	local profile = DataService.getProfile(player)
	if profile == nil then
		return
	end
	local data = profile.Data
	if data.favoritePrompted == true then
		return
	end
	local rarity = Config.raritiesById[info.rarityId]
	if rarity == nil or (rarity.order or 0) < rules.favorite.afterRarityOrder then
		return
	end
	data.favoritePrompted = true
	task.delay(rules.favorite.delaySeconds, function()
		if player.Parent ~= nil then
			engagementEvent():FireClient(player, { kind = "favorito", placeId = game.PlaceId })
			Analytics.count(player, "pedido_favorito")
		end
	end)
end

-- 4a. Pedido de opt-in: na 1ª mutação (momento que justifica um aviso futuro).
local function onMutationStart(player: Player)
	local profile = DataService.getProfile(player)
	if profile == nil or rules.notifications.promptOnFirstMutation ~= true then
		return
	end
	-- Rodada 11 (achado do playtest): sem o id de nenhuma string, nada é enviado;
	-- pedir a permissão agora gastava o pedido (o Roblox limita a 1x/30 dias) e
	-- marcava `notifyPrompted`, então o jogador nunca seria perguntado de novo.
	local messages = rules.notifications
	if
		(messages.mutationReadyMessageId or "") == ""
		and (messages.bossEggMessageId or "") == ""
	then
		return
	end
	local data = profile.Data
	if data.notifyPrompted == true or not NotifySchedule.enabled(data) then
		return
	end
	data.notifyPrompted = true
	engagementEvent():FireClient(player, { kind = "notificacoes" })
end

-- 4b. Fila global de avisos (MemoryStore SortedMap: chave "userId:tipo", nota = hora).
local queue: any = nil
local function getQueue(): any
	if queue == nil then
		local ok, map = pcall(function()
			return MemoryStoreService:GetSortedMap("NotificacoesV1")
		end)
		if ok then
			queue = map
		end
	end
	return queue
end

local function schedule(player: Player, data: any)
	local plan = NotifySchedule.plan(data, Config, os.time())
	if #plan == 0 then
		return
	end
	local map = getQueue()
	if map == nil then
		return
	end
	for _, item in plan do
		local key = `{player.UserId}:{item.kind}`
		local ok, err = pcall(function()
			map:SetAsync(
				key,
				{ userId = player.UserId, kind = item.kind, messageId = item.messageId },
				rules.notifications.ttlSeconds,
				item.at
			)
		end)
		if not ok then
			warn(`[Slime Mutation Lab] agendar aviso {key}: {tostring(err)}`)
		end
	end
end

-- Voltou ao jogo: cancela os avisos (não faz sentido avisar quem está jogando).
local function cancel(player: Player)
	local map = getQueue()
	if map == nil then
		return
	end
	for _, kind in { "mutacao", "ovo_chefe" } do
		pcall(function()
			map:RemoveAsync(`{player.UserId}:{kind}`)
		end)
	end
end

local sender: any = nil
local function getSender(): any
	if sender ~= nil then
		return sender
	end
	-- Pacote "Open Cloud" da Creator Store em ServerScriptService (passo manual).
	local folder = ServerScriptService:FindFirstChild("OpenCloud")
	local v2 = if folder ~= nil then folder:FindFirstChild("V2") else nil
	local module = if v2 ~= nil then v2:FindFirstChild("UserNotification") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, loaded = pcall(require, module)
	if ok then
		sender = loaded
	end
	return sender
end

local function send(item: any)
	local api = getSender()
	if api == nil then
		return
	end
	local ok, result = pcall(function()
		return api.createUserNotification(item.userId, {
			payload = {
				messageId = item.messageId,
				type = "MOMENT",
				joinExperience = { launchData = item.kind },
				analyticsData = { category = item.kind },
			},
		})
	end)
	if not ok then
		warn(`[Slime Mutation Lab] aviso {item.kind}: {tostring(result)}`)
	elseif type(result) == "table" and result.statusCode ~= 200 then
		warn(`[Slime Mutation Lab] aviso {item.kind}: HTTP {tostring(result.statusCode)}`)
	end
end

local function poll()
	local map = getQueue()
	if map == nil or getSender() == nil then
		return
	end
	local now = os.time()
	local ok, items = pcall(function()
		return map:GetRangeAsync(
			Enum.SortDirection.Ascending,
			rules.notifications.maxPerPoll,
			nil,
			{ sortKey = now }
		)
	end)
	if not ok or type(items) ~= "table" then
		return
	end
	for _, entry in items do
		-- Reivindica (remove) antes de enviar: dois servidores não mandam o mesmo.
		local claimed = false
		pcall(function()
			map:UpdateAsync(entry.key, function(value)
				if value == nil then
					return nil
				end
				claimed = true
				return nil
			end, 1)
		end)
		if claimed and type(entry.value) == "table" then
			-- Quem está jogando agora não recebe.
			if Players:GetPlayerByUserId(entry.value.userId) == nil then
				send(entry.value)
			end
			pcall(function()
				map:RemoveAsync(entry.key)
			end)
		end
	end
end

local function onAction(player: Player, action: any, value: any)
	if not limiter:allow(player, os.clock()) or type(action) ~= "string" then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil then
		return
	end
	if action == "convite" then
		-- Só métrica: o convite em si é do Roblox, no cliente. Nada é dado.
		Analytics.count(player, "convite_aberto")
	elseif action == "convite_enviado" then
		Analytics.count(player, "convite_enviado")
	elseif action == "notificacoes" and type(value) == "boolean" then
		if type(profile.Data.settings) ~= "table" then
			profile.Data.settings = {}
		end
		profile.Data.settings.notifications = value
		Remotes.push(
			player,
			if value
				then "Avisos fora do jogo ligados (mutação pronta e Ovo de Chefe)."
				else "Avisos fora do jogo desligados."
		)
	end
end

function EngagementService.start()
	Players.PlayerAdded:Connect(function()
		task.delay(3, recountAll)
	end)
	Players.PlayerRemoving:Connect(function(player)
		BonusContext.forget(player)
		limiter:forget(player)
		for key in friendCache do
			local a, b = string.match(key, "^(%d+):(%d+)$")
			if tonumber(a) == player.UserId or tonumber(b) == player.UserId then
				friendCache[key] = nil
			end
		end
		task.delay(1, recountAll)
	end)
	Players.PlayerMembershipChanged:Connect(function(player)
		task.spawn(recount, player)
	end)
	DataService.onPlayerReady(function(player)
		task.spawn(recount, player)
		task.spawn(cancel, player)
	end)
	DataService.onPlayerReleasing(function(player)
		local profile = DataService.getProfile(player)
		if profile ~= nil then
			task.spawn(schedule, player, profile.Data)
		end
	end)
	Progress.listen(function(player, kind, info)
		if kind == "capture" then
			onCapture(player, info)
		elseif kind == "mutation_start" then
			onMutationStart(player)
		end
	end)
	engagementEvent().OnServerEvent:Connect(onAction)
	task.spawn(function()
		while true do
			task.wait(rules.coinBonus.friendRecheckSeconds)
			recountAll()
		end
	end)
	if not RunService:IsStudio() then
		task.spawn(function()
			while true do
				task.wait(rules.notifications.pollSeconds)
				local ok, err = pcall(poll)
				if not ok then
					warn(`[Slime Mutation Lab] fila de avisos: {tostring(err)}`)
				end
			end
		end)
	end
end

return EngagementService
