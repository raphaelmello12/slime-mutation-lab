--!strict

-- Rankings (Config/Leaderboards) em OrderedDataStore. Regras puras em
-- shared/Rankings (valor de cada ranking, semana, empates, prêmio).
--
-- Rodada 6: 3 globais da vida inteira + placar físico + aba Rankings.
-- Rodada 16:
-- - mais 4 globais (nível, capturas, raros, slime mais poderoso) e 3 SEMANAIS
--   (store por semana ISO: nada é apagado; segunda 00:00 UTC começa outro);
-- - leaderstats (Nível e Capturas) na lista de jogadores;
-- - prêmio cosmético do top 3 semanal, entregue ao entrar (ou durante a sessão)
--   lendo o resultado FECHADO da semana passada; idempotente pelo perfil.
--
-- Limites de DataStore:
-- - escreve o jogador no máximo a cada `writeSeconds` (e ao sair), só nos
--   rankings cujo valor mudou, e só com orçamento disponível
--   (GetRequestBudgetForRequestType); tudo em pcall; nunca a cada ação;
-- - lê um ranking por vez, em rodízio: cada um a cada `refreshSeconds`;
-- - o resultado da semana passada é lido UMA vez por servidor (cache).
-- Studio com Mock: MemoryOrderedStore (ranking local, só deste servidor).
--
-- Para a UI: atributos em ReplicatedStorage
--   "Ranking_<id>"   = JSON { { u = userId, n = nome, v = valor, p = pódio da
--                       semana passada (1..3) ou nil, s = espécie, k = apelido } }
--   "RankingResetAt" = os.time (real) da próxima virada (segunda 00:00 UTC).
-- No jogador: "PremioSemanal" = "capturas_semana:1,..." (prêmio valendo agora).

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Analytics)
local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local MemoryOrderedStore = require(script.Parent.MemoryOrderedStore)
local Progress = require(script.Parent.Progress)
local WorldService = require(script.Parent.WorldService)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Locale = require(Shared:WaitForChild("Locale")) :: any
local Rankings = require(Shared:WaitForChild("Rankings")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local LeaderboardService = {}

local RULES = Config.Leaderboards
local PRIZE = RULES.weeklyPrize
local TICK_SECONDS = 2

-- Só o Studio mexe nisto (StudioDebug "rankingClock"): adianta o relógio dos
-- rankings para testar a virada de semana sem esperar a segunda-feira.
local clockOffset = 0

local stores: { [string]: any } = {}
-- Último valor gravado com sucesso nesta sessão: player → storeName → valor.
local written: { [Player]: { [string]: any } } = {}
local lastWrite: { [Player]: number } = {}
local writing: { [Player]: boolean } = {}
-- Semana que fechou com o jogador online: grava o valor final dela.
local closedWeeks: { [Player]: { any } } = {}
local names: { [number]: string } = {}
local rowsByBoard: { [string]: { any } } = {}
-- Espécie/apelido do melhor slime de quem não está online (ranking "poder").
local powerInfo: { [number]: { v: number, s: string?, k: string?, at: number } } = {}
-- Resultado fechado da semana passada (userId → prêmios).
local closed: { week: number?, byUser: { [number]: { any } }, triedAt: number } =
	{ week = nil, byUser = {}, triedAt = -math.huge }

local function now(): number
	return os.time() + clockOffset
end

local function useMock(): boolean
	return DataService.isUsingMock()
end

local function writeSeconds(): number
	return if useMock() then RULES.mockWriteSeconds or 10 else RULES.writeSeconds
end

local function refreshSeconds(): number
	return if useMock() then RULES.mockRefreshSeconds or 15 else RULES.refreshSeconds
end

local function graceSeconds(): number
	-- No Studio a espera é curta para dar para testar a virada.
	return if useMock() then math.min(PRIZE.graceSeconds, 30) else PRIZE.graceSeconds
end

local function allBoards(): { any }
	local list = {}
	for _, board in RULES.weekly do
		table.insert(list, board)
	end
	for _, board in RULES.boards do
		table.insert(list, board)
	end
	return list
end

local BOARDS = allBoards()

-- Stores ----------------------------------------------------------------------

-- O cache leva o modo na chave: o laço pode começar antes de o DataService
-- decidir se usa o Mock, e um store real guardado nessa hora falharia sempre.
local function cacheKey(name: string): string
	return if useMock() then `mock:{name}` else `real:{name}`
end

local function orderedStore(name: string): any?
	local key = cacheKey(name)
	local existing = stores[key]
	if existing ~= nil then
		return existing
	end
	local store: any = nil
	if useMock() then
		store = MemoryOrderedStore.get(name)
	else
		local ok, result = pcall(function()
			return DataStoreService:GetOrderedDataStore(name)
		end)
		store = if ok then result else nil
	end
	stores[key] = store
	return store
end

local function plainStore(name: string): any?
	local key = cacheKey(`plain:{name}`)
	local existing = stores[key]
	if existing ~= nil then
		return existing
	end
	local store: any = nil
	if useMock() then
		store = MemoryOrderedStore.get(key)
	else
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore(name)
		end)
		store = if ok then result else nil
	end
	stores[key] = store
	return store
end

local function hasBudget(kind: Enum.DataStoreRequestType): boolean
	if useMock() then
		return true
	end
	local ok, budget = pcall(function()
		return DataStoreService:GetRequestBudgetForRequestType(kind)
	end)
	return ok and type(budget) == "number" and budget >= 1
end

local function storeNameOf(board: any, week: number): string
	return if board.counter ~= nil then Rankings.weeklyStoreName(board, week) else board.store
end

-- Valores ---------------------------------------------------------------------

local function activeData(player: Player): any?
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

function LeaderboardService.valueOf(boardId: string, data: any): number
	return Rankings.valueOf(boardId, data, Config, now())
end

local function rememberClosed(player: Player, week: any)
	if week ~= nil then
		local list = closedWeeks[player] or {}
		table.insert(list, week)
		closedWeeks[player] = list
		-- Grava logo: a semana fechada só aceita escrita durante a espera.
		lastWrite[player] = -math.huge
	end
end

-- O que gravar agora: { store, key, value, kind }.
local function targets(player: Player, data: any): { any }
	local list = {}
	local current = Rankings.weekIndex(now())
	local key = tostring(player.UserId)
	for _, board in BOARDS do
		local value = Rankings.valueOf(board.id, data, Config, now())
		table.insert(list, {
			store = storeNameOf(board, current),
			value = value,
			-- Semanal com 0 não entra no store (não enche a semana de zeros).
			skipZero = board.counter ~= nil,
		})
		if board.id == "poder" and board.infoStore ~= nil then
			local best = Rankings.bestSlime(data, Config)
			if best ~= nil then
				table.insert(list, {
					store = board.infoStore,
					plain = true,
					-- Apelido: só a versão já filtrada pelo TextService fica no perfil.
					value = { v = value, s = best.slimeId, k = best.nickname },
					compare = `{value}|{best.slimeId}|{best.nickname or ""}`,
				})
			end
		end
	end
	-- Valor final de semanas que fecharam com o jogador online. Fica na lista
	-- (e é regravado se falhar) até acabar a espera; depois a semana é passado.
	local pending = {}
	for _, week in closedWeeks[player] or {} do
		if now() < Rankings.weekStart(week.week + 1) + graceSeconds() then
			table.insert(pending, week)
			for _, board in RULES.weekly do
				table.insert(list, {
					store = Rankings.weeklyStoreName(board, week.week),
					value = Rankings.sane(week[board.counter], board.maxValue),
					skipZero = true,
				})
			end
		end
	end
	closedWeeks[player] = if #pending > 0 then pending else nil
	for _, target in list do
		target.key = key
	end
	return list
end

-- `final` = saída do jogador: não espera a escrita periódica em andamento
-- (gravar o mesmo valor duas vezes não faz mal) e ignora o orçamento.
local function write(player: Player, final: boolean)
	if writing[player] and not final then
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	writing[player] = true
	lastWrite[player] = os.clock()
	rememberClosed(player, Rankings.rollWeek(data, now()))
	lastWrite[player] = os.clock()
	local memory = written[player] or {}
	written[player] = memory
	-- Tudo calculado antes do primeiro SetAsync (que pausa a thread).
	local list = targets(player, data)
	for _, target in list do
		local compare = target.compare or target.value
		local skip = memory[target.store] == compare
			or (target.skipZero and target.value == 0 and memory[target.store] == nil)
		if not skip then
			local kind = if target.plain
				then Enum.DataStoreRequestType.SetIncrementAsync
				else Enum.DataStoreRequestType.SetIncrementSortedAsync
			-- Sem orçamento: tenta no próximo ciclo (no sair tenta mesmo assim).
			if final or hasBudget(kind) then
				local store = if target.plain
					then plainStore(target.store)
					else orderedStore(target.store)
				if store ~= nil then
					local ok, err = pcall(function()
						store:SetAsync(target.key, target.value)
					end)
					if ok then
						memory[target.store] = compare
					else
						warn(`[Slime Mutation Lab] Ranking {target.store}: {tostring(err)}`)
					end
				end
			end
		end
	end
	writing[player] = nil
end

-- Leitura ---------------------------------------------------------------------

local function nameOf(userId: number): string
	local online = Players:GetPlayerByUserId(userId)
	if online ~= nil then
		names[userId] = online.DisplayName
		return online.DisplayName
	end
	local cached = names[userId]
	if cached ~= nil then
		return cached
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = if ok and type(name) == "string" then name else `#{userId}`
	names[userId] = result
	return result
end

local function speciesName(slimeId: any): string?
	local definition = if type(slimeId) == "string" then Config.slimesById[slimeId] else nil
	return if definition ~= nil then definition.displayName else nil
end

-- Espécie e apelido do melhor slime: ao vivo para quem está online; senão o
-- que o dono gravou no infoStore (cache de 30 min ou até o valor mudar).
local function attachPower(board: any, rows: { any })
	local fetched = 0
	for _, row in rows do
		local online = Players:GetPlayerByUserId(row.u)
		local data = if online ~= nil then activeData(online) else nil
		if data ~= nil then
			local best = Rankings.bestSlime(data, Config)
			if best ~= nil then
				row.s = speciesName(best.slimeId)
				row.k = best.nickname
			end
		else
			local cached = powerInfo[row.u]
			local fresh = cached ~= nil and cached.v == row.v and os.clock() - cached.at < 1800
			if not fresh and fetched < 10 and hasBudget(Enum.DataStoreRequestType.GetAsync) then
				fetched += 1
				local store = plainStore(board.infoStore)
				local ok, info = pcall(function()
					return if store ~= nil then store:GetAsync(tostring(row.u)) else nil
				end)
				if ok and type(info) == "table" then
					cached = {
						v = tonumber(info.v) or 0,
						s = if type(info.s) == "string" then info.s else nil,
						-- Só texto que já passou pelo filtro chega aqui; limite de tamanho.
						k = if type(info.k) == "string" and #info.k <= 120 then info.k else nil,
						at = os.clock(),
					}
					powerInfo[row.u] = cached
				end
			end
			if cached ~= nil then
				row.s = speciesName(cached.s)
				row.k = cached.k
			end
		end
	end
end

local function placeOf(userId: number): number?
	if closed.week ~= Rankings.weekIndex(now()) - 1 then
		return nil
	end
	local awards = closed.byUser[userId]
	return if awards ~= nil and awards[1] ~= nil then awards[1].p else nil
end

local function readBoard(board: any): { any }?
	if not hasBudget(Enum.DataStoreRequestType.GetSortedAsync) then
		return nil
	end
	local store = orderedStore(storeNameOf(board, Rankings.weekIndex(now())))
	if store == nil then
		return nil
	end
	local ok, page = pcall(function()
		return store:GetSortedAsync(false, RULES.topCount):GetCurrentPage()
	end)
	if not ok or type(page) ~= "table" then
		return nil
	end
	local rows = {}
	for _, item in page do
		local userId = tonumber(item.key)
		local value = tonumber(item.value)
		-- 0 não é posição (quem nunca capturou não aparece no top).
		if userId ~= nil and value ~= nil and value > 0 then
			table.insert(rows, {
				u = userId,
				n = nameOf(userId),
				v = Rankings.sane(value, board.maxValue),
				p = placeOf(userId),
			})
		end
	end
	if board.id == "poder" and board.infoStore ~= nil then
		attachPower(board, rows)
	end
	return rows
end

-- Resultado fechado da semana passada ------------------------------------------

local function loadClosedWeek()
	local current = Rankings.weekIndex(now())
	local week = current - 1
	if closed.week == week then
		return
	end
	if now() < Rankings.weekStart(current) + graceSeconds() then
		return
	end
	-- Sem ninguém com perfil carregado não há a quem premiar (e no começo do
	-- servidor o DataService ainda nem decidiu se usa o Mock).
	if #DataService.activeProfiles() == 0 then
		return
	end
	if os.clock() - closed.triedAt < 20 then
		return
	end
	closed.triedAt = os.clock()
	local rows: { [string]: { any } } = {}
	for _, board in RULES.weekly do
		if not hasBudget(Enum.DataStoreRequestType.GetSortedAsync) then
			return
		end
		local store = orderedStore(Rankings.weeklyStoreName(board, week))
		if store == nil then
			return
		end
		local ok, page = pcall(function()
			return store:GetSortedAsync(false, PRIZE.readCount):GetCurrentPage()
		end)
		if not ok or type(page) ~= "table" then
			-- Falhou: não marca a semana como lida; tenta de novo em 20 s.
			return
		end
		local list = {}
		for _, item in page do
			table.insert(list, { u = tonumber(item.key), v = tonumber(item.value) or 0 })
		end
		rows[board.id] = list
	end
	closed.week = week
	closed.byUser = Rankings.winners(rows, Config)
	-- A espera de 20 s é só entre tentativas que falharam.
	closed.triedAt = -math.huge
end

local function prizeTitle(boardId: string): string
	return PRIZE.titles[boardId] or boardId
end

local function syncPrize(player: Player, data: any)
	local week = Rankings.weekIndex(now()) - 1
	if closed.week == week then
		local awards = closed.byUser[player.UserId]
		if Rankings.grantPrize(data, Config, week, awards) then
			for _, award in data.weeklyPrize.awards do
				local board = Rankings.boardById(Config, award.b)
				Remotes.push(
					player,
					Locale.t("ranking.prizeGranted", {
						place = `{award.p}º`,
						board = if board ~= nil then board.displayName else award.b,
						title = prizeTitle(award.b),
					})
				)
				Analytics.event(player, `premio_semanal_{award.b}`, award.p)
			end
		end
	end
	local text = Rankings.encodeAwards(Rankings.activePrize(data, Config, now()))
	if player:GetAttribute("PremioSemanal") ~= text then
		player:SetAttribute("PremioSemanal", text)
	end
end

-- Leaderstats -----------------------------------------------------------------

-- Rodada 17: o texto é o Source de "stat.level"/"stat.captures" no Locale (a
-- LocalizationTable "SlimeLabTextos" leva a tradução en). O nome do IntValue
-- não pode mudar por jogador: é o mesmo objeto para todos.
local LEVEL_STAT = Locale.keys()["stat.level"].pt
local CAPTURE_STAT = Locale.keys()["stat.captures"].pt

local function syncLeaderstats(player: Player, data: any)
	local folder = player:FindFirstChild("leaderstats")
	if folder == nil then
		folder = Instance.new("Folder")
		folder.Name = "leaderstats"
		for _, name in { LEVEL_STAT, CAPTURE_STAT } do
			local value = Instance.new("IntValue")
			value.Name = name
			value.Parent = folder
		end
		folder.Parent = player
	end
	local level = (folder :: Instance):FindFirstChild(LEVEL_STAT) :: IntValue?
	local captures = (folder :: Instance):FindFirstChild(CAPTURE_STAT) :: IntValue?
	local levelValue = Rankings.valueOf("nivel", data, Config, now())
	local captureValue = Rankings.valueOf("capturas", data, Config, now())
	if level ~= nil and level.Value ~= levelValue then
		level.Value = levelValue
	end
	if captures ~= nil and captures.Value ~= captureValue then
		captures.Value = captureValue
	end
end

-- Placares físicos --------------------------------------------------------------

-- 3 painéis: semanais (rodízio + contagem regressiva), globais (rodízio) e o
-- slime mais poderoso (fixo, com espécie e apelido).
local PANELS = {
	{ id = "semana", boards = {} :: { string } },
	{ id = "global", boards = {} :: { string } },
	{ id = "poder", boards = { "poder" } },
}
for _, board in RULES.weekly do
	table.insert(PANELS[1].boards, board.id)
end
for _, board in RULES.boards do
	if board.id ~= "poder" then
		table.insert(PANELS[2].boards, board.id)
	end
end

type PanelUi = {
	title: TextLabel,
	dots: TextLabel,
	footer: TextLabel,
	rows: { TextLabel },
	index: number,
}
local panelUis: { [string]: PanelUi } = {}

local function colorOf(place: number?): Color3
	local channels = if place ~= nil then PRIZE.colors[place] else nil
	if channels == nil then
		return Color3.fromRGB(236, 240, 248)
	end
	return Color3.fromRGB(channels[1], channels[2], channels[3])
end

local function rowText(board: any, position: number, row: any): string
	local base = `{position}. {row.n} — {row.v} {board.unit}`
	if row.p ~= nil then
		base = `✨ {base}`
	end
	if board.id == "poder" and row.s ~= nil then
		base ..= if row.k ~= nil then ` · {row.s} "{row.k}"` else ` · {row.s}`
	end
	return base
end

local function drawPanel(panel: any)
	local ui = panelUis[panel.id]
	if ui == nil then
		return
	end
	local board = Rankings.boardById(Config, panel.boards[ui.index])
	if board == nil then
		return
	end
	local rows = rowsByBoard[board.id] or {}
	-- Rodada 17: só o nome (igual ao Source de "ranking.board.<id>"), para o
	-- Roblox traduzir no cliente; o troféu fica num rótulo à parte.
	ui.title.Text = board.displayName
	if #panel.boards > 1 then
		local dots = {}
		for index = 1, #panel.boards do
			table.insert(dots, if index == ui.index then "●" else "○")
		end
		ui.dots.Text = table.concat(dots, " ")
	else
		ui.dots.Text = ""
	end
	local positions = Rankings.positions(rows)
	for index, label in ui.rows do
		local row = rows[index]
		label.Text = if row ~= nil then rowText(board, positions[index], row) else `{index}. —`
		label.TextColor3 = colorOf(if row ~= nil then row.p else nil)
	end
	if panel.id == "semana" then
		-- Sem palavras: o relógio vale para qualquer idioma.
		ui.footer.Text = `⏳ {Rankings.formatCountdown(Rankings.secondsToReset(now()))}`
	elseif panel.id == "global" then
		ui.footer.Text = Locale.keys()["board.footer.global"].pt
	else
		ui.footer.Text = Locale.keys()["board.footer.power"].pt
	end
end

local function label(parent: Instance, y: number, height: number, font: Enum.Font): TextLabel
	local widget = Instance.new("TextLabel")
	widget.BackgroundTransparency = 1
	widget.Position = UDim2.fromOffset(20, y)
	widget.Size = UDim2.new(1, -40, 0, height)
	widget.Font = font
	widget.TextScaled = true
	widget.TextColor3 = Color3.fromRGB(236, 240, 248)
	-- Nomes de jogador e apelidos: o Roblox não deve "traduzir".
	widget.AutoLocalize = false
	widget.Text = ""
	widget.Parent = parent
	return widget
end

local function buildBoards()
	local world = WorldService.folder()
	if world == nil then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "Rankings"
	folder.Parent = world
	local layout = WorldLayout.leaderboards
	local center = Vector3.new(layout.center[1], WorldLayout.groundTop or 0.1, layout.center[3])
	for index, panel in PANELS do
		local x = center.X + (index - (#PANELS + 1) / 2) * layout.spacing
		local at = Vector3.new(x, center.Y, center.Z)
		-- De frente para a porta do laboratório (-Z).
		local part = Build.block(
			folder,
			`Placar_{panel.id}`,
			Vector3.new(10, 13, 0.6),
			CFrame.new(at + Vector3.new(0, 7.5, 0)),
			Color3.fromRGB(24, 28, 44),
			Enum.Material.SmoothPlastic
		)
		for _, side in { -1, 1 } do
			Build.block(
				folder,
				"Poste",
				Vector3.new(0.6, 14, 0.6),
				CFrame.new(at + Vector3.new(side * 5.3, 7, 0)),
				Color3.fromRGB(80, 90, 120),
				Enum.Material.Metal
			)
		end
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(500, 650)
		gui.LightInfluence = 0
		gui.Parent = part
		local trophy = label(gui, 6, 56, Enum.Font.GothamBlack)
		trophy.Size = UDim2.fromOffset(56, 56)
		trophy.Text = "🏆"
		local title = label(gui, 6, 56, Enum.Font.GothamBlack)
		title.Position = UDim2.fromOffset(80, 6)
		title.Size = UDim2.new(1, -100, 0, 56)
		title.TextColor3 = Color3.fromRGB(255, 220, 120)
		-- Título e rodapé são textos fixos do jogo: o Roblox traduz.
		title.AutoLocalize = true
		local dots = label(gui, 60, 20, Enum.Font.GothamBold)
		dots.TextColor3 = Color3.fromRGB(160, 170, 200)
		local rows = {}
		for row = 1, 10 do
			local widget = label(gui, 84 + (row - 1) * 50, 46, Enum.Font.GothamMedium)
			widget.TextXAlignment = Enum.TextXAlignment.Left
			table.insert(rows, widget)
		end
		local footer = label(gui, 590, 48, Enum.Font.GothamBold)
		footer.TextColor3 = Color3.fromRGB(150, 220, 255)
		footer.AutoLocalize = true
		panelUis[panel.id] = { title = title, dots = dots, footer = footer, rows = rows, index = 1 }
		drawPanel(panel)
	end
end

local function rotatePanels()
	for _, panel in PANELS do
		local ui = panelUis[panel.id]
		if ui ~= nil then
			ui.index = (ui.index % #panel.boards) + 1
			drawPanel(panel)
		end
	end
end

local function publish(board: any, rows: { any })
	rowsByBoard[board.id] = rows
	ReplicatedStorage:SetAttribute(`Ranking_{board.id}`, HttpService:JSONEncode(rows))
end

local function publishResetAt()
	local resetAt = Rankings.weekStart(Rankings.weekIndex(now()) + 1) - clockOffset
	if ReplicatedStorage:GetAttribute("RankingResetAt") ~= resetAt then
		ReplicatedStorage:SetAttribute("RankingResetAt", resetAt)
	end
end

-- Laço principal ----------------------------------------------------------------

local function onProgress(player: Player, kind: string, info: any)
	local data = activeData(player)
	if data == nil then
		return
	end
	if kind == "capture" then
		rememberClosed(player, Rankings.onCapture(data, Config, now(), info.rarityId))
		-- Depois dos outros ouvintes (o RewardService soma lifetime.captures).
		task.defer(function()
			local current = activeData(player)
			if current ~= nil then
				syncLeaderstats(player, current)
			end
		end)
	elseif kind == "xp" then
		rememberClosed(player, Rankings.addWeekly(data, now(), "xp", info.amount))
	elseif kind == "level_up" then
		syncLeaderstats(player, data)
	end
end

local function tickPlayers()
	for _, player in Players:GetPlayers() do
		local data = activeData(player)
		if data ~= nil and lastWrite[player] ~= nil then
			-- Virada com o jogador online: zera e guarda a semana fechada.
			rememberClosed(player, Rankings.rollWeek(data, now()))
			syncPrize(player, data)
			if os.clock() - lastWrite[player] >= writeSeconds() then
				task.spawn(write, player, false)
			end
		end
	end
end

function LeaderboardService.start()
	Progress.listen(onProgress)
	-- Placar físico: espera o mundo, sem atrasar escrita, leitura e prêmio.
	task.spawn(function()
		local deadline = os.clock() + 30
		while WorldService.folder() == nil and os.clock() < deadline do
			task.wait(0.5)
		end
		buildBoards()
		while true do
			task.wait(RULES.rotateSeconds)
			rotatePanels()
		end
	end)
	task.spawn(function()
		local nextBoard = 1
		local nextRead = 0
		while true do
			-- Um passo com erro não pode parar o laço dos rankings.
			for _, step in { publishResetAt, loadClosedWeek, tickPlayers } do
				local ok, err = pcall(step)
				if not ok then
					warn(`[Slime Mutation Lab] Rankings: {tostring(err)}`)
				end
			end
			-- Um ranking por vez: cada um é relido a cada refreshSeconds.
			if os.clock() >= nextRead then
				local board = BOARDS[nextBoard]
				nextBoard = (nextBoard % #BOARDS) + 1
				nextRead = os.clock() + refreshSeconds() / #BOARDS
				local ok, rows = pcall(readBoard, board)
				if ok and rows ~= nil then
					publish(board, rows)
				end
			end
			task.wait(TICK_SECONDS)
		end
	end)
	DataService.onPlayerReady(function(player)
		local data = activeData(player)
		if data ~= nil then
			rememberClosed(player, Rankings.rollWeek(data, now()))
			syncLeaderstats(player, data)
			syncPrize(player, data)
		end
		-- Primeira escrita depois de 20 s (o perfil pode mudar logo no começo).
		lastWrite[player] = os.clock() - writeSeconds() + (if useMock() then 3 else 20)
	end)
	-- Última escrita com o perfil ainda ativo (antes do save final).
	DataService.onBeforeRelease(function(player)
		if lastWrite[player] ~= nil then
			task.spawn(write, player, true)
		end
	end)
	DataService.onPlayerReleasing(function(player)
		lastWrite[player] = nil
		written[player] = nil
		writing[player] = nil
		closedWeeks[player] = nil
	end)
end

-- Studio (StudioDebug) ------------------------------------------------------------

function LeaderboardService.setClockOffset(seconds: number)
	clockOffset = if type(seconds) == "number" and seconds == seconds
		then math.floor(seconds)
		else 0
	-- O snapshot (state.ranking) usa o mesmo relógio no teste do Studio.
	ReplicatedStorage:SetAttribute(
		"RankingClockOffset",
		if clockOffset ~= 0 then clockOffset else nil
	)
	for _, player in Players:GetPlayers() do
		if lastWrite[player] ~= nil then
			lastWrite[player] = -math.huge
		end
	end
end

function LeaderboardService.clockOffset(): number
	return clockOffset
end

-- Leva o relógio dos rankings para a próxima segunda 00:00 UTC + `extra` s.
function LeaderboardService.jumpToNextWeek(extra: number?): number
	local target = Rankings.weekStart(Rankings.weekIndex(now()) + 1) + (extra or 1)
	LeaderboardService.setClockOffset(target - os.time())
	return clockOffset
end

function LeaderboardService.debugState(player: Player): any
	local data = activeData(player)
	return {
		week = Rankings.weekIndex(now()),
		weekKey = Rankings.weekKey(Rankings.weekIndex(now())),
		resetIn = Rankings.secondsToReset(now()),
		offset = clockOffset,
		weekly = if data ~= nil then data.weekly else nil,
		weeklyPrize = if data ~= nil then data.weeklyPrize else nil,
		rareCaptures = if data ~= nil and type(data.lifetime) == "table"
			then data.lifetime.rareCaptures
			else nil,
		closedWeek = closed.week,
		attribute = player:GetAttribute("PremioSemanal"),
		written = written[player],
	}
end

return LeaderboardService
