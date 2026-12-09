--!strict

-- Rodada 6: missões diárias/semanais, bônus de login, recompensas da Slimedex,
-- códigos promocionais, bônus do grupo, títulos e configurações do jogador.
-- Também escuta o Progress para contar missões, dar insígnias e alimentar o
-- funil do tutorial no Analytics.
--
-- Remote "Rewards"(ação, a, b):
--   "claimMission" (grupo, id) · "reroll" (grupo, id) · "claimDex" (chave)
--   "redeemCode" (texto) · "claimGroup" · "setTitle" (título ou "")
--   "settings" ({ som, musica, graficosBaixos })

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Analytics = require(script.Parent.Analytics)
local BadgeAwards = require(script.Parent.BadgeAwards)
local DataService = require(script.Parent.DataService)
local Economy = require(script.Parent.Economy)
local LevelService = require(script.Parent.LevelService)
local Progress = require(script.Parent.Progress)
local RateLimiter = require(script.Parent.RateLimiter)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local Quests = require(Shared:WaitForChild("Quests")) :: any
local Dex = require(Shared:WaitForChild("Dex")) :: any
local Codes = require(Shared:WaitForChild("Codes")) :: any
local Rewards = require(Shared:WaitForChild("Rewards")) :: any
local Potential = require(Shared:WaitForChild("Potential")) :: any

local RewardService = {}

local limiter = RateLimiter.new(Constants.LAB_RATE_LIMIT, Constants.LAB_RATE_WINDOW_SECONDS)
-- Códigos: poucas tentativas por minuto (contra força bruta).
local codeLimiter = RateLimiter.new(5, 60)
local random = Random.new()

local function rng(): number
	return random:NextNumber()
end

local DENIAL: { [string]: string } = {
	bad_group = "Missão inválida.",
	missing = "Missão não encontrada (o dia pode ter virado).",
	not_done = "Essa missão ainda não foi concluída.",
	claimed = "Você já resgatou essa recompensa.",
	done = "Missão concluída não pode ser trocada.",
	coins = "Moedas insuficientes para trocar a missão.",
	no_options = "Não há outra missão para trocar agora.",
	unknown = "Recompensa desconhecida.",
	incomplete = "Complete o elemento na Slimedex antes de resgatar.",
	invalid = "Digite um código válido (só letras e números).",
	expired = "Esse código expirou.",
	used = "Você já usou esse código.",
}

local CODE_DENIAL: { [string]: string } = {
	unknown = "Código não encontrado.",
}

local function profileData(player: Player): any?
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

-- Nome/título/VIP sobre a cabeça: atributos lidos pelo cliente (Nameplates).
function RewardService.refreshNameplate(player: Player)
	local data = profileData(player)
	if data == nil then
		return
	end
	local title = if type(data.activeTitle) == "string" then data.activeTitle else ""
	if player:GetAttribute("Titulo") ~= title then
		player:SetAttribute("Titulo", title)
	end
end

-- Missões -----------------------------------------------------------------------

local function notifyDone(player: Player, done: { any })
	for _, mission in done do
		Remotes.push(player, `Missão concluída: {mission.text}! Resgate no painel Missões.`)
	end
end

local function track(player: Player, data: any, key: string, amount: number?)
	local done = Quests.track(data, Config, key, amount)
	if #done > 0 then
		notifyDone(player, done)
	end
end

local function hasStat100(ivs: any): boolean
	local clean = Potential.clean(ivs)
	if clean == nil then
		return false
	end
	for _, stat in Potential.STATS do
		if clean[stat] >= 100 then
			return true
		end
	end
	return false
end

local function award(player: Player, data: any, key: string)
	if BadgeAwards.award(player, data, key) then
		Remotes.push(player, `Insígnia conquistada: {BadgeAwards.displayName(key)}!`)
	end
end

local function lifetime(data: any): any
	if type(data.lifetime) ~= "table" then
		data.lifetime = {}
	end
	return data.lifetime
end

local function onProgress(player: Player, kind: string, info: any)
	local data = profileData(player)
	if data == nil then
		return
	end
	Quests.ensure(data, Config, os.time(), rng)
	if kind == "capture" then
		track(player, data, "capture", 1)
		local definition = Config.slimesById[info.slimeId or ""]
		local rarity = if definition ~= nil then Config.raritiesById[definition.rarityId] else nil
		if rarity ~= nil and rarity.order >= 3 then
			track(player, data, "capture_rare", 1)
		end
		local stats = lifetime(data)
		stats.captures = (stats.captures or 0) + 1
		award(player, data, "primeira_captura")
		if type(info.auraId) == "string" and info.auraId ~= "" then
			stats.auraCaptures = (stats.auraCaptures or 0) + 1
			track(player, data, "capture_aura", 1)
			award(player, data, "primeira_aura")
		end
		if hasStat100(info.ivs) then
			award(player, data, "iv_perfeito")
		end
		Analytics.tutorialStep(player, "Primeira captura")
		Analytics.count(player, "Captura")
	elseif kind == "hatch" then
		track(player, data, "hatch", 1)
		award(player, data, "primeira_choca")
		if hasStat100(info.ivs) then
			award(player, data, "iv_perfeito")
		end
		Analytics.tutorialStep(player, "Primeiro ovo chocado")
		Analytics.count(player, "Choca")
	elseif kind == "fusion" then
		track(player, data, "fusion", 1)
		award(player, data, "primeira_fusao")
		if (info.stars or 0) >= (Config.Fusion.maxStars or 5) then
			award(player, data, "primeiro_5_estrelas")
		end
		Analytics.tutorialStep(player, "Primeira fusão")
		Analytics.count(player, "Fusao")
	elseif kind == "mutation" then
		track(player, data, "mutation", 1)
		award(player, data, "primeira_mutacao")
		if info.mutant == true then
			award(player, data, "primeiro_mutante")
		end
		if hasStat100(info.ivs) then
			award(player, data, "iv_perfeito")
		end
		Analytics.count(player, "OvoMutacao")
	elseif kind == "battle_start" then
		Analytics.tutorialStep(player, "Primeira luta")
	elseif kind == "battle_win" then
		if info.kind == "boss" then
			track(player, data, "boss_win", 1)
			track(player, data, "battle_win", 1)
		elseif info.kind == "wild" then
			track(player, data, "battle_win", 1)
		end
		Analytics.tutorialStep(player, "Primeira vitória")
		Analytics.count(player, "LutaVencida")
	elseif kind == "trainer_win" then
		track(player, data, "trainer_win", 1)
		Analytics.count(player, "TreinadorVencido")
	elseif kind == "trade" then
		track(player, data, "trade", 1)
		award(player, data, "primeira_troca")
		Analytics.count(player, "TrocaFeita")
	elseif kind == "train" then
		track(player, data, "train", 1)
		award(player, data, "primeiro_treino")
		Analytics.count(player, "Treino")
	elseif kind == "coins_earned" then
		track(player, data, "coins_earned", info.amount or 0)
	elseif kind == "tutorial" then
		if type(info.step) == "string" then
			Analytics.tutorialStep(player, info.step)
		end
	end
end

-- Login do dia (e virada do dia com o jogador online).
local function checkDay(player: Player)
	local data = profileData(player)
	if data == nil or data.tutorialDone ~= true then
		return
	end
	local now = os.time()
	local changed = Quests.ensure(data, Config, now, rng)
	local streak, _, text, coins = Quests.login(data, Config, now)
	if streak ~= nil then
		if coins > 0 then
			Economy.earned(player, data, coins, "login", "TimedReward")
		end
		if streak >= 7 then
			award(player, data, "login_7")
		end
		Remotes.push(player, `Bônus de login · dia {streak}/7: {text}`)
	elseif changed then
		Remotes.push(player, "Missões novas! Abra o painel Missões.")
	end
end

-- Ações -------------------------------------------------------------------------

local function claimMission(player: Player, data: any, group: any, id: any)
	local denial, text, coins = Quests.claim(data, Config, group, id)
	if denial ~= nil then
		Remotes.push(player, DENIAL[denial] or "Não foi possível resgatar.")
		return
	end
	if coins > 0 then
		Economy.earned(player, data, coins, `missao_{group}`, "Gameplay")
	end
	Analytics.tutorialStep(player, "Primeira missão resgatada")
	-- Rodada 7: XP do jogador (diária 150, semanal 600).
	local gained = LevelService.onMission(player, group)
	Remotes.push(player, `Recompensa da missão: {text}.{LevelService.note(gained)}`)
end

local function reroll(player: Player, data: any, group: any, id: any)
	local denial, cost = Quests.reroll(data, Config, group, id, rng)
	if denial ~= nil then
		Remotes.push(player, DENIAL[denial] or "Não foi possível trocar.")
		return
	end
	if cost > 0 then
		Economy.spent(player, data, cost, `reroll_{group}`, "Gameplay")
	end
	Remotes.push(
		player,
		if cost > 0 then `Missão trocada (-{cost} moedas).` else "Missão trocada."
	)
end

local function claimDex(player: Player, data: any, key: any)
	local denial, text, coins = Dex.claim(data, Config, key)
	if denial ~= nil then
		Remotes.push(player, DENIAL[denial] or "Não foi possível resgatar.")
		return
	end
	if coins > 0 then
		Economy.earned(player, data, coins, "slimedex", "Gameplay")
	end
	award(player, data, if key == "complete" then "slimedex_completa" else "slimedex_elemento")
	Remotes.push(player, `Slimedex: {text}!`)
end

local function redeemCode(player: Player, data: any, text: any)
	if not codeLimiter:allow(player, os.clock()) then
		Remotes.push(player, "Muitas tentativas. Espere um minuto.")
		return
	end
	local denial, rewardText, coins = Codes.redeem(data, Config, text, os.time())
	if denial ~= nil then
		Remotes.push(player, CODE_DENIAL[denial] or DENIAL[denial] or "Código inválido.")
		return
	end
	if coins > 0 then
		Economy.earned(player, data, coins, "codigo", "Gameplay")
	end
	Analytics.event(player, "CodigoResgatado", 1, `Codigo - {Codes.normalize(text) or "?"}`)
	Remotes.push(player, `Código resgatado: {rewardText}!`)
end

local function isInGroup(player: Player, groupId: number): boolean
	if groupId <= 0 then
		return false
	end
	local ok, member = pcall(function()
		return player:IsInGroup(groupId)
	end)
	return ok and member == true
end

local function claimGroup(player: Player, data: any)
	local group = Config.Monetization.group
	if group == nil or (group.groupId or 0) <= 0 then
		Remotes.push(player, "O bônus de grupo ainda não está ativo.")
		return
	end
	if data.groupRewardClaimed == true then
		Remotes.push(player, "Você já resgatou o bônus do grupo.")
		return
	end
	if not isInGroup(player, group.groupId) then
		Remotes.push(player, "Entre no grupo do jogo e tente de novo.")
		return
	end
	-- IsInGroup pode ceder: confere de novo (dois pedidos simultâneos).
	if data.groupRewardClaimed == true then
		return
	end
	data.groupMember = true
	data.groupRewardClaimed = true
	local text, coins = Rewards.grant(data, Config, group.reward, 0)
	if coins > 0 then
		Economy.earned(player, data, coins, "grupo", "Gameplay")
	end
	Remotes.push(player, `Obrigado por entrar no grupo! {text}.`)
end

local function setTitle(player: Player, data: any, title: any)
	if title == "" then
		data.activeTitle = nil
	elseif
		type(title) == "string"
		and type(data.titles) == "table"
		and table.find(data.titles, title)
	then
		data.activeTitle = title
	else
		Remotes.push(player, "Título não desbloqueado.")
		return
	end
	RewardService.refreshNameplate(player)
	Remotes.push(player, if title == "" then "Título removido." else `Título: {title}.`)
end

local function saveSettings(_player: Player, data: any, settings: any)
	if type(settings) ~= "table" then
		return
	end
	local clean = {
		sound = settings.sound ~= false,
		music = settings.music ~= false,
		lowGraphics = settings.lowGraphics == true,
		-- Rodada 8: "sempre pular" a animação de chocagem.
		skipHatch = settings.skipHatch == true,
		-- Rodada 10: avisos fora do jogo (padrão ligado) e efeitos reduzidos.
		notifications = settings.notifications ~= false,
		reduceFx = settings.reduceFx == true,
	}
	data.settings = clean
	-- Sem mensagem: o cliente aplica na hora; aqui só persiste.
end

local function onAction(player: Player, action: any, a: any, b: any)
	if type(action) ~= "string" or not limiter:allow(player, os.clock()) then
		return
	end
	local data = profileData(player)
	if data == nil then
		return
	end
	if action == "settings" then
		saveSettings(player, data, a)
		return
	end
	Quests.ensure(data, Config, os.time(), rng)
	if action == "claimMission" then
		claimMission(player, data, a, b)
	elseif action == "reroll" then
		reroll(player, data, a, b)
	elseif action == "claimDex" then
		claimDex(player, data, a)
	elseif action == "redeemCode" then
		redeemCode(player, data, a)
	elseif action == "claimGroup" then
		claimGroup(player, data)
	elseif action == "setTitle" then
		setTitle(player, data, a)
	else
		return
	end
	Remotes.push(player, nil)
end

function RewardService.start()
	Progress.listen(onProgress)
	Remotes.event("Rewards").OnServerEvent:Connect(onAction)

	DataService.onPlayerReady(function(player)
		local data = profileData(player)
		if data == nil then
			return
		end
		if data.tutorialDone ~= true then
			Analytics.tutorialStep(player, "Entrou no jogo")
		end
		local group = Config.Monetization.group
		if group ~= nil and (group.groupId or 0) > 0 then
			task.spawn(function()
				local member = isInGroup(player, group.groupId)
				local current = profileData(player)
				if current ~= nil then
					current.groupMember = member
				end
			end)
		end
		BadgeAwards.sync(player, data)
		RewardService.refreshNameplate(player)
		-- Depois da mensagem de boas-vindas.
		task.delay(3, checkDay, player)
	end)
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
		codeLimiter:forget(player)
	end)

	-- Virada do dia (UTC) para quem está online.
	task.spawn(function()
		while true do
			task.wait(if RunService:IsStudio() then 30 else 60)
			for _, player in Players:GetPlayers() do
				task.spawn(checkDay, player)
			end
		end
	end)
end

return RewardService
