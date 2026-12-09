--!strict

-- Trocas entre jogadores (rodada 5). Regras puras em shared/Trade; números em
-- Config/Trading. Este serviço cuida de pedidos, janela, contagem, execução
-- atômica, save, log e das barracas da Praça de Trocas.
--
-- Segurança:
-- - O cliente só manda intenção (pedido, oferta, aceitar). Tudo é revalidado aqui.
-- - Só moedas, slimes e materiais de chefe. Nunca Robux nem item comprado com Robux.
-- - A execução (Trade.execute) roda sem ceder a thread entre validar e mover:
--   ou tudo acontece, ou nada. Um uid nunca fica nos dois perfis.
-- - Os dois perfis são salvos logo depois, e a troca entra no log do perfil e
--   num DataStore separado (Config.Trading.logStoreName).
-- - Conta Roblox com menos de minAccountAgeDays não troca (no Studio a regra é
--   ignorada, porque os jogadores de teste têm conta "nova").

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local TextFilter = require(script.Parent.TextFilter)
local WorldService = require(script.Parent.WorldService)
local Remotes = require(script.Parent.Parent.Remotes)
local Progress = require(script.Parent.Progress)
local PolicyGate = require(script.Parent.PolicyGate)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Trade = require(Shared:WaitForChild("Trade")) :: any
local PlayerLevel = require(Shared:WaitForChild("PlayerLevel")) :: any
local Nickname = require(Shared:WaitForChild("Nickname")) :: any
local CosmeticRules = require(Shared:WaitForChild("CosmeticRules")) :: any
local Potential = require(Shared:WaitForChild("Potential")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any
local Compliance = require(Shared:WaitForChild("Compliance")) :: any

local TradeService = {}

local RULES = Config.Trading

type Session = {
	data: any,
	players: { Player },
	closed: boolean,
}

type Stall = {
	index: number,
	owner: Player?,
	text: string,
	uids: { string },
	prompt: ProximityPrompt,
	sign: TextLabel,
	roof: BasePart,
	position: Vector3,
	farSince: number?,
}

local actionLimiter = RateLimiter.new(8, 2)
local sessionsByPlayer: { [Player]: Session } = {}
-- requests[alvo][quem pediu] = os.clock() do pedido
local requests: { [Player]: { [Player]: number } } = {}
local lastRequest: { [Player]: number } = {}
local stalls: { Stall } = {}
local logStore: DataStore? = nil

local DENIAL: { [string]: string } = {
	coins = "não tem essas moedas",
	materials = "não tem esses materiais",
	missing = "um slime da oferta não está mais no laboratório",
	locked = "um slime ainda está com trava de troca (recém-capturado/fundido)",
	incubating = "um slime está na incubadora de mutação",
	last_slime = "precisa ficar com pelo menos um slime",
	full = "o laboratório ficaria cheio",
	empty = "a troca está vazia",
	dup_uid = "erro de segurança (slime repetido)",
	changed = "um slime mudou depois do aceite",
	paid_trade_blocked = "slime de Ovo Premium não pode ser trocado na região de um dos jogadores",
}

-- Rodada 10 (erros amigáveis): código sem texto nunca aparece cru para o jogador.
local function denialMessage(code: string): string
	return DENIAL[code] or "algo mudou na troca"
end

-- Rodada 8 (0.6): slime de compra aleatória paga não troca se a política de
-- qualquer um dos dois proibir (IsPaidItemTradingAllowed = false).
local function policyDeny(session: Session, data: any, uids: any): string?
	if type(uids) ~= "table" then
		return nil
	end
	local policyA = PolicyGate.get(session.players[1])
	local policyB = PolicyGate.get(session.players[2])
	for _, uid in uids do
		for _, slime in data.inventory do
			if slime.uid == uid then
				local denial = Compliance.tradeSlimeDeny(slime, policyA, policyB)
				if denial ~= nil then
					return denial
				end
			end
		end
	end
	return nil
end

-- Utilidades --------------------------------------------------------------------

local function profileData(player: Player): any?
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function eligible(player: Player): string?
	if RULES.enabled ~= true then
		return "As trocas estão desligadas."
	end
	if profileData(player) == nil then
		return "Dados ainda carregando."
	end
	if not RunService:IsStudio() and player.AccountAge < RULES.minAccountAgeDays then
		return `Trocas liberadas para contas com {RULES.minAccountAgeDays}+ dias.`
	end
	local data = profileData(player)
	if data ~= nil and data.tutorialDone ~= true then
		return "Termine o tutorial antes de trocar."
	end
	return nil
end

local function speciesName(slimeId: string): string
	local definition = Config.slimesById[slimeId]
	return if definition ~= nil then definition.displayName else slimeId
end

local function slimeRow(_data: any, slime: any, now: number): any
	local definition = Config.slimesById[slime.slimeId]
	local rarity = if definition ~= nil then Config.raritiesById[definition.rarityId] else nil
	local aura = Config.aurasById[slime.auraId or ""]
	local name = speciesName(slime.slimeId)
	return {
		uid = slime.uid,
		speciesName = name,
		-- Apelido sempre junto do nome da espécie (para ninguém ser enganado).
		label = Nickname.display(slime, name),
		stars = slime.stars or 0,
		-- Rodada 7: nível do jogador para pôr esse slime no time de batalha.
		teamLevel = PlayerLevel.slimeTeamLevel(Config, slime),
		elementId = if definition ~= nil then definition.elementId else "",
		secondaryElementId = if definition ~= nil then definition.secondaryElementId or "" else "",
		rarityName = if rarity ~= nil then rarity.displayName else "",
		rarityColor = if rarity ~= nil then rarity.color else { 255, 255, 255 },
		auraName = if aura ~= nil then aura.displayName else "",
		mutant = definition ~= nil and definition.mutant == true,
		lockLeft = Trade.lockLeft(slime, now),
		-- Rodada 9 (auditoria B11): sem os cosméticos do dono (eles não vão junto).
		visual = CosmeticRules.visual(slime, { equipped = {} }, Config),
		-- Rodada 6: IVs reais (lidos do perfil no servidor, nunca do cliente).
		ivs = Potential.of(slime),
		grade = Potential.grade(Config, Potential.of(slime)),
		gradeColor = Config.Potential.gradeColors[Potential.grade(Config, Potential.of(slime))]
			or { 255, 255, 255 },
	}
end

local function offerRows(data: any?, offer: any, now: number): any
	local slimes = {}
	if data ~= nil then
		for _, uid in offer.uids do
			for _, slime in data.inventory do
				if slime.uid == uid then
					table.insert(slimes, slimeRow(data, slime, now))
				end
			end
		end
	end
	local materials = {}
	for materialId, amount in offer.materials do
		table.insert(materials, { id = materialId, amount = amount })
	end
	return { coins = offer.coins, slimes = slimes, materials = materials }
end

local function incomingList(player: Player): { any }
	local list = {}
	local pending = requests[player]
	if pending ~= nil then
		local now = os.clock()
		for from, at in pending do
			if now - at <= RULES.requestSeconds and from.Parent ~= nil then
				table.insert(list, { userId = from.UserId, name = from.DisplayName })
			end
		end
	end
	return list
end

local function stallOf(player: Player): Stall?
	for _, stall in stalls do
		if stall.owner == player then
			return stall
		end
	end
	return nil
end

-- Estado que só este jogador vê.
local function pushState(player: Player, message: string?, openPanel: boolean?)
	local payload: any = {
		active = false,
		incoming = incomingList(player),
		message = message or "",
		openPanel = openPanel == true,
		feeRate = RULES.feeRate,
		maxSlimes = RULES.maxSlimesPerSide,
		players = {},
	}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			table.insert(payload.players, {
				userId = other.UserId,
				name = other.DisplayName,
				busy = sessionsByPlayer[other] ~= nil,
			})
		end
	end
	local stall = stallOf(player)
	payload.stall = if stall ~= nil
		then { index = stall.index, text = stall.text, uids = stall.uids }
		else nil
	local session = sessionsByPlayer[player]
	if session ~= nil and not session.closed then
		local trade = session.data
		local side = Trade.sideOf(trade, player.UserId) :: number
		local other = if side == 1 then 2 else 1
		local partner = session.players[other]
		local now = os.time()
		local mine = trade.offers[side]
		local theirs = trade.offers[other]
		payload.active = true
		payload.partner = { userId = partner.UserId, name = partner.DisplayName }
		payload.mine = offerRows(profileData(player), mine, now)
		payload.theirs = offerRows(profileData(partner), theirs, now)
		payload.myAccepted = trade.accepted[side]
		payload.offerVersion = trade.offerVersion or 0
		payload.theirAccepted = trade.accepted[other]
		payload.countdown = if type(trade.countdownEndsAt) == "number"
			then math.max(0, trade.countdownEndsAt - now)
			else -1
		payload.myFee = Trade.fee(mine.coins, RULES.feeRate)
		payload.theirFee = Trade.fee(theirs.coins, RULES.feeRate)
		payload.receive = theirs.coins - payload.theirFee
	end
	Remotes.pushTrade(player, payload)
end

local function pushBoth(session: Session, message: string?)
	for _, player in session.players do
		if player.Parent ~= nil then
			pushState(player, message)
		end
	end
end

local function closeSession(session: Session, message: string?)
	if session.closed then
		return
	end
	session.closed = true
	for _, player in session.players do
		if sessionsByPlayer[player] == session then
			sessionsByPlayer[player] = nil
		end
	end
	pushBoth(session, message)
end

-- Execução ------------------------------------------------------------------------

local function saveGlobalLog(record: any)
	if logStore == nil or DataService.isUsingMock() then
		return
	end
	task.spawn(function()
		local ok, err = pcall(function()
			(logStore :: DataStore):SetAsync(record.id, record)
		end)
		if not ok then
			warn(`[Slime Mutation Lab] Log global da troca {record.id} falhou: {err}`)
		end
	end)
end

local function denialText(code: string, session: Session): string
	local sideIndex = if string.sub(code, 1, 2) == "a_"
		then 1
		elseif string.sub(code, 1, 2) == "b_" then 2
		else 0
	local reason = if sideIndex > 0 then string.sub(code, 3) else code
	local who = if sideIndex > 0 then session.players[sideIndex].DisplayName .. ": " else ""
	return `Troca cancelada ({who}{denialMessage(reason)}). Ajustem e aceitem de novo.`
end

local function tryExecute(session: Session, version: number)
	if session.closed or session.data.version ~= version then
		return
	end
	local trade = session.data
	if not Trade.ready(trade, os.time()) then
		return
	end
	local playerA, playerB = session.players[1], session.players[2]
	local profileA = DataService.getProfile(playerA)
	local profileB = DataService.getProfile(playerB)
	if profileA == nil or profileB == nil or not profileA:IsActive() or not profileB:IsActive() then
		closeSession(session, "Troca cancelada: um dos jogadores saiu.")
		return
	end
	-- Atômico: Trade.execute não cede a thread.
	local denial, record = Trade.execute(profileA.Data, profileB.Data, trade, os.time(), RULES)
	if denial ~= nil then
		Trade.invalidate(trade)
		pushBoth(session, denialText(denial, session))
		return
	end
	Trade.appendLog(profileA.Data, record, 1, RULES.profileLogLimit)
	Trade.appendLog(profileB.Data, record, 2, RULES.profileLogLimit)
	CosmeticRules.prune(profileA.Data, Config)
	CosmeticRules.prune(profileB.Data, Config)
	for _, profile in { profileA, profileB } do
		pcall(function()
			profile:Save()
		end)
	end
	saveGlobalLog(record)
	for _, who in { playerA, playerB } do
		Progress.record(who, "trade", {})
	end
	closeSession(session, "Troca concluída!")
	Remotes.push(playerA, `Troca com {playerB.DisplayName} concluída!`)
	Remotes.push(playerB, `Troca com {playerA.DisplayName} concluída!`)
end

-- Ações ---------------------------------------------------------------------------

local function findPlayer(userId: any): Player?
	if type(userId) ~= "number" then
		return nil
	end
	return Players:GetPlayerByUserId(userId)
end

local function request(player: Player, target: Player?)
	if target == nil or target == player then
		pushState(player, "Jogador não encontrado.")
		return
	end
	local blocked = eligible(player)
	if blocked ~= nil then
		pushState(player, blocked)
		return
	end
	local targetBlocked = eligible(target)
	if targetBlocked ~= nil then
		pushState(player, `{target.DisplayName} não pode trocar agora.`)
		return
	end
	if sessionsByPlayer[player] ~= nil or sessionsByPlayer[target] ~= nil then
		pushState(player, "Alguém já está numa troca.")
		return
	end
	local now = os.clock()
	local last = lastRequest[player]
	if last ~= nil and now - last < RULES.requestCooldownSeconds then
		pushState(player, "Espere um pouco antes de pedir outra troca.")
		return
	end
	lastRequest[player] = now
	-- Se o outro já tinha pedido, abre direto.
	local mine = requests[player]
	if mine ~= nil and mine[target] ~= nil and now - mine[target] <= RULES.requestSeconds then
		mine[target] = nil
		local session: Session = {
			data = Trade.newSession(HttpService:GenerateGUID(false), target.UserId, player.UserId),
			players = { target, player },
			closed = false,
		}
		sessionsByPlayer[target] = session
		sessionsByPlayer[player] = session
		for _, who in session.players do
			pushState(who, "Troca aberta!", true)
		end
		return
	end
	requests[target] = requests[target] or {}
	-- Rodada 11: o mesmo pedido de novo não gera outro aviso, e cada alvo recebe no
	-- máximo 3 pedidos pendentes (antes 29 jogadores podiam lotar a tela de alguém).
	local previous = requests[target][player]
	if previous ~= nil and now - previous <= RULES.requestSeconds then
		pushState(player, `Pedido já enviado para {target.DisplayName}. Aguarde a resposta.`)
		return
	end
	local pending = 0
	for _, at in requests[target] do
		if now - at <= RULES.requestSeconds then
			pending += 1
		end
	end
	if pending >= 3 then
		pushState(
			player,
			`{target.DisplayName} já tem pedidos de troca esperando. Tente daqui a pouco.`
		)
		return
	end
	requests[target][player] = now
	pushState(player, `Pedido enviado para {target.DisplayName}.`)
	pushState(target, `{player.DisplayName} quer trocar com você! Abra o painel Trocas.`, false)
	Remotes.push(target, `{player.DisplayName} quer trocar com você! Abra o painel Trocas.`)
end

local function respond(player: Player, from: Player?, accept: any)
	local pending = requests[player]
	if from == nil or pending == nil or pending[from] == nil then
		pushState(player, "Esse pedido expirou.")
		return
	end
	local at = pending[from]
	pending[from] = nil
	if accept ~= true then
		pushState(player, "Pedido recusado.")
		pushState(from, `{player.DisplayName} recusou a troca.`)
		return
	end
	if os.clock() - at > RULES.requestSeconds then
		pushState(player, "Esse pedido expirou.")
		return
	end
	for _, who in { player, from } do
		local blocked = eligible(who)
		if blocked ~= nil then
			pushState(player, blocked)
			return
		end
		if sessionsByPlayer[who] ~= nil then
			pushState(player, "Alguém já está numa troca.")
			return
		end
	end
	local session: Session = {
		data = Trade.newSession(HttpService:GenerateGUID(false), from.UserId, player.UserId),
		players = { from, player },
		closed = false,
	}
	sessionsByPlayer[from] = session
	sessionsByPlayer[player] = session
	for _, who in session.players do
		pushState(who, "Troca aberta!", true)
	end
end

local function setOffer(player: Player, raw: any)
	local session = sessionsByPlayer[player]
	if session == nil or session.closed then
		return
	end
	local offer = Trade.sanitizeOffer(raw, RULES)
	if offer == nil then
		pushState(player, "Oferta inválida.")
		return
	end
	local data = profileData(player)
	if data == nil then
		return
	end
	local denial = Trade.offerDeny(data, offer, os.time()) or policyDeny(session, data, offer.uids)
	if denial ~= nil then
		pushState(player, `Não dá para oferecer isso: {denialMessage(denial)}.`)
		return
	end
	local side = Trade.sideOf(session.data, player.UserId) :: number
	Trade.setOffer(session.data, side, offer)
	pushBoth(session)
end

local function accept(player: Player, value: boolean, seenVersion: any)
	local session = sessionsByPlayer[player]
	if session == nil or session.closed then
		return
	end
	local trade = session.data
	local side = Trade.sideOf(trade, player.UserId) :: number
	if not value then
		Trade.unaccept(trade, side)
		pushBoth(session)
		return
	end
	if not Trade.acceptMatches(trade, seenVersion) then
		Remotes.push(player, "A oferta mudou agora há pouco. Confira de novo antes de confirmar.")
		pushState(player)
		return
	end
	-- Rodada 9 (auditoria): guarda o que este jogador viu ao aceitar.
	local dataA = profileData(session.players[1])
	local dataB = profileData(session.players[2])
	if dataA == nil or dataB == nil then
		return
	end
	Trade.accept(
		trade,
		side,
		os.time(),
		RULES.countdownSeconds,
		Trade.fingerprint(dataA, dataB, trade)
	)
	pushBoth(session)
	if type(trade.countdownEndsAt) == "number" then
		local version = trade.version
		task.delay(RULES.countdownSeconds + 0.1, tryExecute, session, version)
	end
end

local function cancel(player: Player)
	local session = sessionsByPlayer[player]
	if session ~= nil then
		closeSession(session, `{player.DisplayName} cancelou a troca.`)
	end
end

-- Barracas ------------------------------------------------------------------------

local function refreshStall(stall: Stall)
	local owner = stall.owner
	if owner == nil then
		stall.sign.Text = `Barraca {stall.index}\nLivre: chegue perto e ocupe`
		stall.prompt.ActionText = "Ocupar barraca"
		stall.prompt.ObjectText = `Barraca {stall.index}`
		stall.roof.Color = Color3.fromRGB(150, 160, 180)
		return
	end
	local data = profileData(owner)
	local names = {}
	if data ~= nil then
		for _, uid in stall.uids do
			for _, slime in data.inventory do
				if slime.uid == uid then
					local stars = if (slime.stars or 0) > 0
						then " " .. string.rep("★", slime.stars)
						else ""
					table.insert(
						names,
						Nickname.display(slime, speciesName(slime.slimeId)) .. stars
					)
				end
			end
		end
	end
	local offers = if #names > 0
		then "Oferece: " .. table.concat(names, ", ")
		else "Aberto a propostas"
	local text = if stall.text ~= "" then `"{stall.text}"\n` else ""
	stall.sign.Text = `Barraca de {owner.DisplayName}\n{text}{offers}`
	stall.prompt.ActionText = "Propor troca"
	stall.prompt.ObjectText = `Barraca de {owner.DisplayName}`
	stall.roof.Color = Color3.fromRGB(255, 190, 90)
end

local function leaveStall(player: Player, silent: boolean?)
	local stall = stallOf(player)
	if stall == nil then
		return
	end
	stall.owner = nil
	stall.text = ""
	stall.uids = {}
	stall.farSince = nil
	refreshStall(stall)
	if silent ~= true and player.Parent ~= nil then
		pushState(player, "Você saiu da barraca.")
	end
end

local function onStallPrompt(stall: Stall, player: Player)
	if stall.owner == nil then
		local blocked = eligible(player)
		if blocked ~= nil then
			Remotes.push(player, blocked)
			return
		end
		leaveStall(player, true)
		stall.owner = player
		stall.text = ""
		stall.uids = {}
		refreshStall(stall)
		pushState(
			player,
			`Você ocupou a barraca {stall.index}! Escolha até {RULES.stallShowcaseMax} slimes e uma frase no painel Trocas.`,
			true
		)
		return
	end
	if stall.owner == player then
		pushState(player, nil, true)
		return
	end
	request(player, stall.owner)
end

local function setStall(player: Player, text: any, uids: any)
	local stall = stallOf(player)
	if stall == nil then
		pushState(player, "Ocupe uma barraca na Praça de Trocas primeiro.")
		return
	end
	if type(text) ~= "string" or type(uids) ~= "table" then
		return
	end
	local cleaned, denial = Nickname.validate(text, RULES.stallTextMax)
	if denial ~= nil then
		pushState(player, `Frase muito longa (máximo {RULES.stallTextMax} letras).`)
		return
	end
	local data = profileData(player)
	if data == nil then
		return
	end
	local chosen = {}
	for _, uid in uids do
		if #chosen >= RULES.stallShowcaseMax then
			break
		end
		if type(uid) == "string" and table.find(chosen, uid) == nil then
			if Trade.slimeDeny(data, uid, os.time()) == nil then
				table.insert(chosen, uid)
			end
		end
	end
	-- Texto digitado aparece para todos: filtro obrigatório (cede a thread).
	local filtered = TextFilter.forBroadcast(cleaned, player.UserId)
	if filtered == nil then
		pushState(player, "Não deu para verificar a frase agora. Tente de novo.")
		return
	end
	if stall.owner ~= player then
		return
	end
	stall.text = if cleaned ~= "" and Nickname.fullyFiltered(filtered) then "" else filtered
	stall.uids = chosen
	refreshStall(stall)
	pushState(player, "Barraca atualizada!")
end

local function buildPlaza()
	local folder = WorldService.folder()
	if folder == nil then
		return
	end
	local layout = WorldLayout.tradePlaza
	local center = Vector3.new(layout.center[1], WorldLayout.groundTop, layout.center[3])
	local model = Instance.new("Model")
	model.Name = "PracaDeTrocas"
	model.Parent = folder
	local floor = Build.cylinder(
		model,
		"Piso",
		layout.radius * 2,
		0.3,
		center,
		Color3.fromRGB(214, 196, 160),
		Enum.Material.Cobblestone
	)
	floor.CanCollide = true
	Build.billboard(
		model,
		"Placa",
		center + Vector3.new(0, 9, 0),
		UDim2.fromOffset(360, 60),
		Color3.fromRGB(255, 210, 120),
		140
	).Text =
		"Praça de Trocas"
	local count = RULES.stallCount
	for index = 1, count do
		-- Barracas num arco virado para o centro.
		local angle = math.rad(-150 + (index - 1) * (300 / math.max(count - 1, 1)))
		local offset = Vector3.new(math.sin(angle), 0, math.cos(angle)) * layout.stallRadius
		local at = center + offset
		local facing = CFrame.lookAt(at, Vector3.new(center.X, at.Y, center.Z))
		local counter = Build.block(
			model,
			`Balcao{index}`,
			Vector3.new(5, 2.6, 1.6),
			facing * CFrame.new(0, 1.3, 0),
			Color3.fromRGB(150, 100, 60),
			Enum.Material.WoodPlanks
		)
		for _, side in { -1, 1 } do
			Build.block(
				model,
				"Poste",
				Vector3.new(0.4, 6, 0.4),
				facing * CFrame.new(side * 2.3, 3, 1),
				Color3.fromRGB(110, 76, 48),
				Enum.Material.Wood
			)
		end
		local roof = Build.block(
			model,
			`Toldo{index}`,
			Vector3.new(5.6, 0.4, 3),
			facing * CFrame.new(0, 6.1, 0.4) * CFrame.Angles(math.rad(-12), 0, 0),
			Color3.fromRGB(150, 160, 180),
			Enum.Material.Fabric
		)
		local sign = Build.billboard(
			model,
			`Placa{index}`,
			(facing * CFrame.new(0, 8.4, 0)).Position,
			UDim2.fromOffset(260, 80),
			Color3.fromRGB(255, 255, 255),
			70
		)
		local prompt = Build.prompt(counter, "Ocupar barraca", `Barraca {index}`)
		local stall: Stall = {
			index = index,
			owner = nil,
			text = "",
			uids = {},
			prompt = prompt,
			sign = sign,
			roof = roof,
			position = at,
			farSince = nil,
		}
		prompt.Triggered:Connect(function(player: Player)
			onStallPrompt(stall, player)
		end)
		table.insert(stalls, stall)
		refreshStall(stall)
	end
end

-- Quem se afasta da barraca por mais de 20 s perde a vaga.
local function watchStalls()
	while true do
		task.wait(5)
		for _, stall in stalls do
			local owner = stall.owner
			if owner ~= nil then
				local character = owner.Character
				local root = if character ~= nil
					then character:FindFirstChild("HumanoidRootPart")
					else nil
				local far = root == nil
					or not root:IsA("BasePart")
					or (root.Position - stall.position).Magnitude > 40
				if far then
					stall.farSince = stall.farSince or os.clock()
					if os.clock() - (stall.farSince :: number) > 20 then
						leaveStall(owner)
					end
				else
					stall.farSince = nil
				end
			end
		end
	end
end

-- Entrada -------------------------------------------------------------------------

local function onAction(player: Player, action: any, a: any, b: any)
	if type(action) ~= "string" or not actionLimiter:allow(player, os.clock()) then
		return
	end
	if action == "state" then
		pushState(player)
	elseif action == "request" then
		request(player, findPlayer(a))
	elseif action == "respond" then
		respond(player, findPlayer(a), b)
	elseif action == "offer" then
		setOffer(player, a)
	elseif action == "accept" then
		accept(player, true, a)
	elseif action == "unaccept" then
		accept(player, false)
	elseif action == "cancel" then
		cancel(player)
	elseif action == "stallSet" then
		setStall(player, a, b)
	elseif action == "stallLeave" then
		leaveStall(player)
	end
end

local function forget(player: Player)
	cancel(player)
	leaveStall(player, true)
	requests[player] = nil
	for _, pending in requests do
		pending[player] = nil
	end
	lastRequest[player] = nil
	actionLimiter:forget(player)
end

-- Rodada 11: o slime está numa oferta de troca aberta deste jogador? (a mutação
-- recusa; antes consumia o slime e a troca do outro jogador quebrava no fim).
function TradeService.isOffered(player: Player, uid: string): boolean
	local session = sessionsByPlayer[player]
	if session == nil or session.closed then
		return false
	end
	local side = table.find(session.players, player)
	local offer = if side ~= nil then session.data.offers[side] else nil
	return offer ~= nil and table.find(offer.uids, uid) ~= nil
end

-- Rodada 17 (P5): um slime oferecido mudou (apelido, IV do treino). Redesenha
-- a janela dos dois lados para o outro jogador ver o slime como ele está agora.
function TradeService.touch(player: Player, uid: string)
	if not TradeService.isOffered(player, uid) then
		return
	end
	local session = sessionsByPlayer[player]
	if session ~= nil and not session.closed then
		pushBoth(session)
	end
end

function TradeService.start()
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(RULES.logStoreName)
	end)
	if ok then
		logStore = store
	end
	buildPlaza()
	task.spawn(watchStalls)
	Remotes.event("TradeAction").OnServerEvent:Connect(onAction)
	Players.PlayerRemoving:Connect(forget)
	DataService.onPlayerReleasing(forget)
end

return TradeService
