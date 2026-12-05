--!strict

-- Rodada 6: rankings globais (Config/Leaderboards) em OrderedDataStore.
-- - Escreve o valor de cada jogador no máximo a cada `writeSeconds` e ao sair.
-- - Lê o top N a cada `refreshSeconds` e publica em ReplicatedStorage
--   (atributo "Ranking_<id>" = JSON { { n = nome, v = valor } }) para a UI,
--   além de desenhar os placares físicos perto da porta do laboratório.
-- - Sem DataStore (Studio com Mock): ranking local só com quem está no servidor.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(script.Parent.Build)
local DataService = require(script.Parent.DataService)
local WorldService = require(script.Parent.WorldService)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Dex = require(Shared:WaitForChild("Dex")) :: any
local WorldLayout = require(Shared:WaitForChild("WorldLayout")) :: any

local LeaderboardService = {}

local RULES = Config.Leaderboards
local stores: { [string]: OrderedDataStore } = {}
local lastWrite: { [Player]: number } = {}
local names: { [number]: string } = {}
local boardLabels: { [string]: { TextLabel } } = {}

-- Valor de cada ranking a partir do perfil. Puro o bastante para reuso.
function LeaderboardService.valueOf(boardId: string, data: any): number
	if boardId == "colecao" then
		return Dex.count(data)
	elseif boardId == "estrelas" then
		local total = 0
		for _, slime in data.inventory or {} do
			total += if type(slime.stars) == "number" then slime.stars else 0
		end
		return total
	elseif boardId == "auras" then
		local stats = data.lifetime
		return if type(stats) == "table" then stats.auraCaptures or 0 else 0
	end
	return 0
end

local function useStores(): boolean
	return not DataService.isUsingMock()
end

local function storeFor(board: any): OrderedDataStore?
	if not useStores() then
		return nil
	end
	local existing = stores[board.id]
	if existing ~= nil then
		return existing
	end
	local ok, store = pcall(function()
		return DataStoreService:GetOrderedDataStore(board.store)
	end)
	if ok then
		stores[board.id] = store
		return store
	end
	return nil
end

local function write(player: Player)
	local profile = DataService.getProfile(player)
	if profile == nil then
		return
	end
	lastWrite[player] = os.clock()
	for _, board in RULES.boards do
		local store = storeFor(board)
		if store ~= nil then
			local value = math.floor(LeaderboardService.valueOf(board.id, profile.Data))
			local ok, err = pcall(function()
				(store :: OrderedDataStore):SetAsync(tostring(player.UserId), value)
			end)
			if not ok then
				warn(`[Slime Mutation Lab] Ranking {board.id}: {tostring(err)}`)
			end
		end
	end
end

local function nameOf(userId: number): string
	local cached = names[userId]
	if cached ~= nil then
		return cached
	end
	local online = Players:GetPlayerByUserId(userId)
	if online ~= nil then
		names[userId] = online.DisplayName
		return online.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = if ok and type(name) == "string" then name else `#{userId}`
	names[userId] = result
	return result
end

local function localTop(board: any): { any }
	local rows = {}
	for _, entry in DataService.activeProfiles() do
		table.insert(rows, {
			n = entry.player.DisplayName,
			v = math.floor(LeaderboardService.valueOf(board.id, entry.profile.Data)),
		})
	end
	table.sort(rows, function(a, b)
		return a.v > b.v
	end)
	while #rows > RULES.topCount do
		table.remove(rows)
	end
	return rows
end

local function globalTop(board: any): { any }?
	local store = storeFor(board)
	if store == nil then
		return nil
	end
	local ok, page = pcall(function()
		return (store :: OrderedDataStore):GetSortedAsync(false, RULES.topCount):GetCurrentPage()
	end)
	if not ok or type(page) ~= "table" then
		return nil
	end
	local rows = {}
	for _, item in page do
		local userId = tonumber(item.key)
		if userId ~= nil then
			table.insert(rows, { n = nameOf(userId), v = item.value })
		end
	end
	return rows
end

local function render(board: any, rows: { any })
	ReplicatedStorage:SetAttribute(`Ranking_{board.id}`, HttpService:JSONEncode(rows))
	local labels = boardLabels[board.id]
	if labels == nil then
		return
	end
	for index, label in labels do
		local row = rows[index]
		label.Text = if row ~= nil
			then `{index}. {row.n} — {row.v} {board.unit}`
			else `{index}. —`
	end
end

local function refresh()
	for _, board in RULES.boards do
		local rows = globalTop(board) or localTop(board)
		render(board, rows)
	end
end

-- Placares físicos: painel com SurfaceGui e as 10 primeiras posições.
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
	for index, board in RULES.boards do
		local x = center.X + (index - (#RULES.boards + 1) / 2) * layout.spacing
		local at = Vector3.new(x, center.Y, center.Z)
		-- De frente para a porta do laboratório (-Z).
		local panel = Build.block(
			folder,
			`Placar_{board.id}`,
			Vector3.new(10, 12, 0.6),
			CFrame.new(at + Vector3.new(0, 7, 0)),
			Color3.fromRGB(24, 28, 44),
			Enum.Material.SmoothPlastic
		)
		for _, side in { -1, 1 } do
			Build.block(
				folder,
				"Poste",
				Vector3.new(0.6, 13, 0.6),
				CFrame.new(at + Vector3.new(side * 5.3, 6.5, 0)),
				Color3.fromRGB(80, 90, 120),
				Enum.Material.Metal
			)
		end
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(500, 600)
		gui.LightInfluence = 0
		gui.Parent = panel
		local title = Instance.new("TextLabel")
		title.BackgroundTransparency = 1
		title.Size = UDim2.new(1, 0, 0, 70)
		title.Font = Enum.Font.GothamBlack
		title.TextScaled = true
		title.TextColor3 = Color3.fromRGB(255, 220, 120)
		title.Text = `🏆 {board.displayName}`
		title.Parent = gui
		local labels = {}
		for row = 1, 10 do
			local label = Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Position = UDim2.fromOffset(20, 70 + (row - 1) * 52)
			label.Size = UDim2.new(1, -40, 0, 48)
			label.Font = Enum.Font.GothamMedium
			label.TextScaled = true
			label.TextXAlignment = Enum.TextXAlignment.Left
			label.TextColor3 = Color3.fromRGB(236, 240, 248)
			-- Nomes de jogador: o Roblox não deve "traduzir".
			label.AutoLocalize = false
			label.Text = `{row}. —`
			label.Parent = gui
			table.insert(labels, label)
		end
		boardLabels[board.id] = labels
	end
end

function LeaderboardService.start()
	task.spawn(function()
		local deadline = os.clock() + 30
		while WorldService.folder() == nil and os.clock() < deadline do
			task.wait(0.5)
		end
		buildBoards()
		while true do
			-- Escreve quem passou do intervalo e relê o top.
			for _, player in Players:GetPlayers() do
				if os.clock() - (lastWrite[player] or 0) >= RULES.writeSeconds then
					task.spawn(write, player)
				end
			end
			refresh()
			task.wait(if useStores() then RULES.refreshSeconds else 15)
		end
	end)
	DataService.onPlayerReady(function(player)
		-- Primeira escrita depois de 20 s (o perfil pode mudar logo no começo).
		lastWrite[player] = os.clock() - RULES.writeSeconds + 20
	end)
	DataService.onPlayerReleasing(function(player)
		if lastWrite[player] ~= nil then
			task.spawn(write, player)
		end
		lastWrite[player] = nil
	end)
end

return LeaderboardService
