--!strict

-- Rankings. O servidor publica o top em atributos de ReplicatedStorage
-- ("Ranking_<id>" = JSON { { u, n, v, p, s, k } }) e a próxima virada da
-- semana em "RankingResetAt" (Services/LeaderboardService).
-- Rodada 16: abas Semanal (padrão, com contagem regressiva e prêmio) e Global.
-- O valor do próprio jogador vem do snapshot (state.ranking.mine).

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Locale = require(Shared:WaitForChild("Locale")) :: any
local Rankings = require(Shared:WaitForChild("Rankings")) :: any

local RankingPanel = {}

local config: any = nil
local tab = "weekly"
local lastActions: any = nil
local lastBody: Instance? = nil
local refreshQueued = false
local MARKER = "RankingAberto"

function RankingPanel.setConfig(shared: any)
	config = shared
end

local function rowsOf(boardId: string): { any }
	local raw = ReplicatedStorage:GetAttribute(`Ranking_{boardId}`)
	if type(raw) ~= "string" then
		return {}
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(raw)
	end)
	return if ok and type(decoded) == "table" then decoded else {}
end

local function placeColor(place: number?): Color3?
	local colors = ((config.Leaderboards or {}).weeklyPrize or {}).colors or {}
	local channels = if place ~= nil then colors[place] else nil
	return if channels ~= nil then Color3.fromRGB(channels[1], channels[2], channels[3]) else nil
end

local function secondsToReset(): number
	local resetAt = ReplicatedStorage:GetAttribute("RankingResetAt")
	if type(resetAt) == "number" then
		return resetAt - workspace:GetServerTimeNow()
	end
	return Rankings.secondsToReset(os.time())
end

local function countdownText(): string
	return `⏳ {Locale.t("ranking.resetIn", { time = Rankings.formatCountdown(secondsToReset()) })}`
end

-- Atualiza o texto a cada segundo enquanto o label existir.
local function liveCountdown(label: TextLabel)
	task.spawn(function()
		while label.Parent ~= nil do
			label.Text = countdownText()
			task.wait(1)
		end
	end)
end

local function boardCard(body: Instance, board: any, order: number, state: any)
	local card = Ui.card(body, board.id, order)
	local title =
		Ui.label(card, `🏆 {Locale.t(`ranking.board.{board.id}`)}`, 15, Ui.COLORS.accent)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 0
	local unit = Locale.t(`ranking.unit.{board.id}`)
	local mine = ((state.ranking or {}).mine or {})[board.id]
	if type(mine) == "number" then
		local you = Ui.label(
			card,
			Locale.t("ranking.you", { value = `{Ui.formatCoins(mine)} {unit}` }),
			12,
			Ui.COLORS.warn
		)
		you.LayoutOrder = 1
	end
	local rows = rowsOf(board.id)
	if #rows == 0 then
		Ui.paragraph(card, Locale.t("ranking.empty"), 12, Ui.COLORS.muted).LayoutOrder = 2
		return
	end
	local positions = Rankings.positions(rows)
	local me = Players.LocalPlayer
	for index, row in rows do
		if index > 25 then
			break
		end
		local position = positions[index]
		local isMe = tonumber(row.u) == me.UserId or (row.u == nil and row.n == me.DisplayName)
		local medal = if position == 1
			then "🥇"
			elseif position == 2 then "🥈"
			elseif position == 3 then "🥉"
			else `{position}.`
		local text = `{medal} {tostring(row.n)} — {Ui.formatCoins(tonumber(row.v) or 0)} {unit}`
		-- Slime mais poderoso: espécie e apelido (o servidor só manda o apelido
		-- já filtrado pelo TextService).
		if board.id == "poder" and type(row.s) == "string" then
			text ..= if type(row.k) == "string" then `\n   {row.s} "{row.k}"` else `\n   {row.s}`
		end
		local prizeColor = placeColor(tonumber(row.p))
		if prizeColor ~= nil then
			text = `✨ {text}`
		end
		local line = Ui.paragraph(
			card,
			text,
			13,
			if isMe then Ui.COLORS.warn else prizeColor or Ui.COLORS.ink
		)
		line.LayoutOrder = 2 + index
		if isMe then
			line.Font = Enum.Font.GothamBold
		end
		-- Borda/aura de placar de quem foi pódio na semana passada.
		if prizeColor ~= nil then
			local stroke = Instance.new("UIStroke")
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
			stroke.Color = prizeColor
			stroke.Thickness = 1
			stroke.Transparency = 0.35
			stroke.Parent = line
		end
	end
end

local function tabs(body: Instance, actions: any)
	local bar = Ui.row(body, 0, 36)
	local half = UDim2.new(0.5, -3, 1, 0)
	for _, entry in
		{
			{ id = "weekly", key = "ranking.tab.weekly" },
			{ id = "global", key = "ranking.tab.global" },
		}
	do
		Ui.button(
			bar,
			Locale.t(entry.key),
			if tab == entry.id then "primary" else "normal",
			half,
			function()
				tab = entry.id
				actions.refreshPanel()
			end
		)
	end
end

local function prizeCard(body: Instance, state: any)
	local info = state.ranking or {}
	local prize = info.prize or {}
	if #prize == 0 and (info.podiums or 0) == 0 then
		return
	end
	local card = Ui.card(body, "Premio", 3)
	for index, award in prize do
		local title = Locale.t(`ranking.prize.{award.b}`)
		local line = Ui.paragraph(
			card,
			Locale.t("ranking.prizeActive", { title = `{title} ({award.p}º)` }),
			13,
			placeColor(award.p) or Ui.COLORS.warn
		)
		line.Font = Enum.Font.GothamBold
		line.LayoutOrder = index
	end
	if (info.podiums or 0) > 0 then
		Ui.label(card, Locale.t("ranking.podiums", { n = info.podiums }), 12, Ui.COLORS.muted).LayoutOrder =
			10
	end
end

function RankingPanel.render(body: Instance, state: any, actions: any)
	if config == nil then
		return
	end
	lastActions = actions
	lastBody = body
	local marker = Ui.frame(body, MARKER)
	marker.Size = UDim2.fromOffset(0, 0)
	marker.LayoutOrder = -1
	tabs(body, actions)
	local rules = config.Leaderboards
	if tab == "weekly" then
		Ui.paragraph(body, Locale.t("ranking.weeklyHint"), 12, Ui.COLORS.muted).LayoutOrder = 1
		local countdown = Ui.label(body, countdownText(), 15, Ui.COLORS.accent)
		countdown.Font = Enum.Font.GothamBold
		countdown.LayoutOrder = 2
		liveCountdown(countdown)
		prizeCard(body, state)
		for index, board in rules.weekly or {} do
			boardCard(body, board, 10 + index, state)
		end
	else
		Ui.paragraph(body, Locale.t("ranking.hint"), 12, Ui.COLORS.muted).LayoutOrder = 1
		for index, board in rules.boards or {} do
			boardCard(body, board, 10 + index, state)
		end
	end
end

-- O painel de Rankings está na tela? (o marcador some quando outro painel é
-- desenhado; um ancestral invisível = painel fechado).
local function isOpen(body: Instance?): boolean
	if body == nil or body.Parent == nil or body:FindFirstChild(MARKER) == nil then
		return false
	end
	local node: Instance? = body
	while node ~= nil do
		if node:IsA("GuiObject") and not node.Visible then
			return false
		end
		if node:IsA("ScreenGui") then
			return node.Enabled
		end
		node = node.Parent
	end
	return false
end

-- O top muda sem snapshot novo: redesenha o painel aberto (no máximo 1x a cada 2 s).
ReplicatedStorage.AttributeChanged:Connect(function(name: string)
	if string.sub(name, 1, 8) ~= "Ranking_" or refreshQueued then
		return
	end
	refreshQueued = true
	task.delay(2, function()
		refreshQueued = false
		if isOpen(lastBody) and lastActions ~= nil then
			lastActions.refreshPanel()
		end
	end)
end)

return RankingPanel
