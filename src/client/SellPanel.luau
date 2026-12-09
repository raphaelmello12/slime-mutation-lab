--!strict

-- Rodada 8 (0.8): NPC Comprador. Venda em massa por filtro (ex.: todos Comuns 0★
-- com IV < 50%) ou escolhendo cartões. Preço = base da raridade × estrelas × IV
-- médio (+aura, +mutante), calculado no servidor (shared/SellRules) e mostrado
-- aqui. Confirmação sempre; confirmação extra para Épico+, aura, IV alto ou o
-- último exemplar de uma espécie. Nunca vende favoritos, cadeados, acompanhantes
-- nem slimes com a trava de 24 h (recém-chocados, capturados ou trocados).
-- Rodada 12: a trava de 24 h só vale para slime comprado com Robux (era ela que
-- impedia vender com o laboratório cheio); entram também os slimes do Depósito;
-- atalhos "Todos os Comuns" e "Abaixo de 1★/2★".

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local RarityCard = require(script.Parent:WaitForChild("RarityCard")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local RarityStyle = require(Shared:WaitForChild("RarityStyle")) :: any

local SellPanel = {}

local IV_STEPS = { 30, 50, 70, 101 }
local DENY_TEXT: { [string]: string } = {
	favorite = "★",
	locked = "🔒",
	team = "⚔",
	trade_lock = "⏳",
}

local maxRarity = "Comum"
local maxStars = 0
local maxIv = 50
local noAura = true
local manual: { [string]: boolean } = {}
local useManual = false

local function nextOf(list: { any }, value: any): any
	local index = table.find(list, value) or 0
	return list[(index % #list) + 1]
end

-- Laboratório + Depósito.
local function allRows(state: any): { any }
	local list = table.clone(state.inventory or {})
	for _, slime in state.depot or {} do
		table.insert(list, slime)
	end
	return list
end

local function candidates(state: any): { any }
	local rows = {}
	local limit = RarityStyle.order(Config, maxRarity)
	for _, slime in allRows(state) do
		if slime.sellDeny == "" then
			if useManual then
				if manual[slime.uid] then
					table.insert(rows, slime)
				end
			elseif
				(slime.rarityOrder or 0) <= limit
				and (slime.stars or 0) <= maxStars
				and (slime.ivAverage or 0) < maxIv
				and (not noAura or slime.auraId == "")
			then
				table.insert(rows, slime)
			end
		end
	end
	return rows
end

-- Espécies que ficariam sem nenhum exemplar.
local function lastSpecies(state: any, rows: { any }): { string }
	local owned: { [string]: number } = {}
	for _, slime in allRows(state) do
		owned[slime.slimeId] = (owned[slime.slimeId] or 0) + 1
	end
	local selling: { [string]: number } = {}
	local names: { [string]: string } = {}
	for _, slime in rows do
		selling[slime.slimeId] = (selling[slime.slimeId] or 0) + 1
		names[slime.slimeId] = slime.displayName
	end
	local list = {}
	for slimeId, count in selling do
		if count >= (owned[slimeId] or 0) then
			table.insert(list, names[slimeId])
		end
	end
	table.sort(list)
	return list
end

local function doSell(state: any, rows: { any }, actions: any)
	local total = 0
	local uids = {}
	local warn = false
	for _, slime in rows do
		total += slime.sellPrice or 0
		table.insert(uids, slime.uid)
		if slime.sellWarn then
			warn = true
		end
	end
	local last = lastSpecies(state, rows)
	local function send()
		actions.sell(uids, { confirmLast = #last > 0, confirmWarn = warn })
		table.clear(manual)
	end
	actions.confirm(
		`Vender {#rows} slime(s) por {Ui.formatCoins(total)} moedas?`,
		"A venda não pode ser desfeita.",
		"Vender",
		function()
			if not warn and #last == 0 then
				send()
				return
			end
			local parts = {}
			if warn then
				table.insert(parts, "Há slimes valiosos (Épico ou melhor, com aura ou IV alto).")
			end
			if #last > 0 then
				table.insert(parts, `Você vai ficar SEM nenhum: {table.concat(last, ", ")}.`)
			end
			task.defer(function()
				actions.confirm("Tem certeza mesmo?", table.concat(parts, " "), "Sim, vender", send)
			end)
		end
	)
end

function SellPanel.render(body: Instance, state: any, actions: any)
	local info = Ui.card(body, "Regras", 1)
	Ui.paragraph(
		info,
		"Preço = base da raridade × estrelas × IV médio (+aura, +mutante). Vender serve para limpar o armazém: "
			.. "paga menos do que custa conseguir o slime. Favoritos (★), cadeados (🔒), acompanhantes (⚔) e "
			.. "slimes comprados com Robux nas últimas 24 h (⏳) nunca são vendidos. Slimes do Depósito também aparecem aqui.",
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		1
	local mode = Ui.row(info, 2, 30)
	local half = UDim2.new(0.5, -3, 1, 0)
	Ui.button(mode, "Por filtro", if useManual then "normal" else "primary", half, function()
		useManual = false
		actions.refreshPanel()
	end)
	Ui.button(mode, "Escolher cartões", if useManual then "primary" else "normal", half, function()
		useManual = true
		actions.refreshPanel()
	end)
	local presets = Ui.row(info, 3, 30)
	local third = UDim2.new(1 / 3, -4, 1, 0)
	local rarityIds = RarityStyle.ids(Config)
	local function preset(rarity: string, stars: number)
		useManual = false
		table.clear(manual)
		maxRarity = rarity
		maxStars = stars
		maxIv = IV_STEPS[#IV_STEPS]
		noAura = true
		actions.refreshPanel()
	end
	Ui.button(presets, "Todos os Comuns", "normal", third, function()
		preset(rarityIds[1], 5)
	end).TextSize =
		12
	Ui.button(presets, "Abaixo de 1★ (até Raro)", "normal", third, function()
		preset(rarityIds[math.min(3, #rarityIds)], 0)
	end).TextSize =
		12
	Ui.button(presets, "Abaixo de 2★ (até Raro)", "normal", third, function()
		preset(rarityIds[math.min(3, #rarityIds)], 1)
	end).TextSize =
		12
	if not useManual then
		local filters = Ui.row(info, 4, 30)
		local quarter = UDim2.new(0.25, -4, 1, 0)
		Ui.button(
			filters,
			`Até {RarityStyle.get(Config, maxRarity).displayName}`,
			"normal",
			quarter,
			function()
				maxRarity = nextOf(RarityStyle.ids(Config), maxRarity)
				actions.refreshPanel()
			end
		).TextSize =
			12
		Ui.button(filters, `Até {maxStars}★`, "normal", quarter, function()
			maxStars = (maxStars + 1) % 6
			actions.refreshPanel()
		end).TextSize =
			12
		Ui.button(
			filters,
			if maxIv > 100 then "IV qualquer" else `IV < {maxIv}%`,
			"normal",
			quarter,
			function()
				maxIv = nextOf(IV_STEPS, maxIv)
				actions.refreshPanel()
			end
		).TextSize =
			12
		Ui.button(
			filters,
			if noAura then "Sem aura" else "Com aura também",
			"normal",
			quarter,
			function()
				noAura = not noAura
				actions.refreshPanel()
			end
		).TextSize =
			12
	end
	local rows = candidates(state)
	local total = 0
	for _, slime in rows do
		total += slime.sellPrice or 0
	end
	local sellRow = Ui.row(info, 5, 36)
	local limit = (state.selling or {}).maxBulk or 200
	local tooMany = #rows > limit
	Ui.button(
		sellRow,
		if #rows == 0
			then "Nada para vender"
			elseif tooMany then `Máximo {limit} por vez`
			else `Vender {#rows} por {Ui.formatCoins(total)} moedas`,
		if #rows > 0 and not tooMany then "primary" else "disabled",
		UDim2.fromScale(1, 1),
		function()
			if #rows > 0 and not tooMany then
				doSell(state, rows, actions)
			end
		end
	)
	-- Grade: todos os slimes com preço (ou o motivo de não vender).
	local grid = RarityCard.grid(body, "Grade", 2, 90)
	local inSale: { [string]: boolean } = {}
	for _, slime in rows do
		inSale[slime.uid] = true
	end
	local list = allRows(state)
	table.sort(list, function(a, b)
		if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
			return (a.rarityOrder or 0) < (b.rarityOrder or 0)
		end
		return (a.sellPrice or 0) < (b.sellPrice or 0)
	end)
	for index, slime in list do
		if index > 60 then
			break
		end
		local uid = tostring(slime.uid)
		local blocked = slime.sellDeny ~= ""
		local card = RarityCard.create(grid, Config, {
			rarityId = tostring(slime.rarityId),
			size = 90,
			title = if blocked
				then (DENY_TEXT[slime.sellDeny] or "—")
				else `{Ui.formatCoins(slime.sellPrice or 0)}`,
			subtitle = `{slime.starsText or ""}`,
			visual = slime.visual,
			order = index,
			onClick = function()
				if blocked then
					actions.toast("Esse slime não pode ser vendido agora.")
					return
				end
				useManual = true
				manual[uid] = if manual[uid] then nil else true
				actions.refreshPanel()
			end,
		})
		if inSale[uid] then
			local stroke = card:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = Color3.fromRGB(255, 220, 80)
				stroke.Thickness = 4
			end
		end
	end
end

return SellPanel
