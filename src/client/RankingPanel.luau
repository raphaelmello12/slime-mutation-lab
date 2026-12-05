--!strict

-- Rodada 6: Rankings globais. O servidor publica o top em atributos de
-- ReplicatedStorage ("Ranking_<id>" = JSON) a cada poucos minutos.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")) :: any

local RankingPanel = {}

local config: any = nil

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

function RankingPanel.render(body: Instance, _state: any, _actions: any)
	if config == nil then
		return
	end
	local me = Players.LocalPlayer.DisplayName
	Ui.paragraph(body, Locale.t("ranking.hint"), 12, Ui.COLORS.muted).LayoutOrder = 0
	for index, board in config.Leaderboards.boards do
		local card = Ui.card(body, board.id, index)
		local title = Ui.label(card, `🏆 {board.displayName}`, 15, Ui.COLORS.accent)
		title.Font = Enum.Font.GothamBold
		title.LayoutOrder = 0
		local rows = rowsOf(board.id)
		if #rows == 0 then
			Ui.paragraph(card, Locale.t("ranking.empty"), 12, Ui.COLORS.muted).LayoutOrder = 1
		end
		for position, row in rows do
			if position > 25 then
				break
			end
			local mine = row.n == me
			local medal = if position == 1
				then "🥇"
				elseif position == 2 then "🥈"
				elseif position == 3 then "🥉"
				else `{position}.`
			local line = Ui.label(
				card,
				`{medal} {tostring(row.n)} — {Ui.formatCoins(tonumber(row.v) or 0)} {board.unit}`,
				13,
				if mine then Ui.COLORS.warn else Ui.COLORS.ink
			)
			line.LayoutOrder = position
			if mine then
				line.Font = Enum.Font.GothamBold
			end
		end
	end
end

return RankingPanel
