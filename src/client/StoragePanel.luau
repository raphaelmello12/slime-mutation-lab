--!strict

-- Rodada 8 (0.4): Armazém de slimes em grade. Cartões quadrados com fundo pela
-- raridade (gradiente diagonal), modelo 3D do slime, estrelas e ícones de
-- favorito/cadeado. Busca, filtros (raridade, elemento), ordenação (raridade,
-- estrelas, IV, elemento), "Equipar Melhores" e "Modo Excluir" (seleção
-- múltipla com confirmação; nunca exclui favoritos, cadeados nem acompanhantes).
-- Embaixo: acompanhantes x/N e armazém x/N.
-- Rodada 12: abas Laboratório / Depósito, contador colorido (amarelo perto do
-- limite, vermelho cheio) e seleção múltipla para Guardar no Depósito, Trazer,
-- Vender ou Soltar (nunca favoritos, cadeados nem o time).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local RarityCard = require(script.Parent:WaitForChild("RarityCard")) :: any
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local RarityStyle = require(Shared:WaitForChild("RarityStyle")) :: any
local Locale = require(Shared:WaitForChild("Locale")) :: any

local StoragePanel = {}

local PAGE = 24
local SORTS = { "raridade", "estrelas", "iv", "elemento" }
local SORT_NAMES =
	{ raridade = "Raridade", estrelas = "Estrelas", iv = "IV", elemento = "Elemento" }

local search = ""
local sortKey = "raridade"
local rarityFilter: string? = nil
local elementFilter: string? = nil
local page = 1
-- Rodada 12: "excluir" (soltar) | "guardar" | "trazer" | "vender" | nil.
local selectMode: string? = nil
local deleteMode = false
local tab = "lab"
local selected: { [string]: boolean } = {}
local focus: string? = nil

local function cycle(list: { string }, current: string?): string?
	if current == nil then
		return list[1]
	end
	local index = table.find(list, current)
	if index == nil or index >= #list then
		return nil
	end
	return list[index + 1]
end

local function elementIds(): { string }
	local ids = {}
	for _, element in Config.Elements do
		table.insert(ids, element.id)
	end
	return ids
end

local function matches(slime: any): boolean
	if rarityFilter ~= nil and slime.rarityId ~= rarityFilter then
		return false
	end
	if
		elementFilter ~= nil
		and slime.elementId ~= elementFilter
		and slime.secondaryElementId ~= elementFilter
	then
		return false
	end
	if search ~= "" then
		-- Rodada 15: sem acento e sem maiúscula dos dois lados (Locale.searchKey).
		local text = Locale.searchKey(
			`{slime.label} {slime.displayName} {slime.elementName} {slime.rarityName}`
		)
		return string.find(text, Locale.searchKey(search), 1, true) ~= nil
	end
	return true
end

local function sortRows(rows: { any })
	table.sort(rows, function(a, b)
		if sortKey == "estrelas" and (a.stars or 0) ~= (b.stars or 0) then
			return (a.stars or 0) > (b.stars or 0)
		elseif sortKey == "iv" and (a.ivAverage or 0) ~= (b.ivAverage or 0) then
			return (a.ivAverage or 0) > (b.ivAverage or 0)
		elseif sortKey == "elemento" and a.elementId ~= b.elementId then
			return tostring(a.elementId) < tostring(b.elementId)
		end
		if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
			return (a.rarityOrder or 0) > (b.rarityOrder or 0)
		end
		if (a.stars or 0) ~= (b.stars or 0) then
			return (a.stars or 0) > (b.stars or 0)
		end
		return tostring(a.uid) < tostring(b.uid)
	end)
end

local MODE_TEXT: { [string]: { verb: string, kind: string } } = {
	excluir = { verb = "Soltar", kind = "danger" },
	guardar = { verb = "Guardar", kind = "primary" },
	trazer = { verb = "Trazer", kind = "primary" },
	vender = { verb = "Vender", kind = "premium" },
}

local function protectedReason(slime: any): string?
	if selectMode == "trazer" then
		return nil
	end
	if selectMode == "vender" and slime.sellDeny ~= nil and slime.sellDeny ~= "" then
		if slime.sellDeny == "trade_lock" then
			return "Slime comprado com Robux só pode ser vendido 24 h depois da compra."
		end
		return "Esse slime não pode ser vendido (favorito, cadeado ou time)."
	end
	if selectMode == "guardar" then
		if slime.fighting == true or slime.inTeam == true then
			return "Tire do time antes de guardar no Depósito."
		end
		return nil
	end
	if slime.favorite == true then
		return "Favoritos nunca são soltos nem vendidos."
	end
	if slime.locked == true then
		return "Slimes com cadeado nunca são soltos nem vendidos."
	end
	if slime.fighting == true or slime.inTeam == true then
		return "Acompanhantes equipados não podem ser soltos nem vendidos."
	end
	return nil
end

-- Abre o Armazém já num modo (atalhos do aviso de laboratório cheio).
function StoragePanel.setMode(mode: string?)
	selectMode = if mode ~= nil and MODE_TEXT[mode] ~= nil then mode else nil
	deleteMode = selectMode ~= nil
	if selectMode == "guardar" then
		tab = "lab"
	elseif selectMode == "trazer" then
		tab = "deposito"
	end
	focus = nil
	table.clear(selected)
end

local function fillColor(fill: any): Color3
	if fill == "full" then
		return Color3.fromRGB(255, 90, 90)
	elseif fill == "near" then
		return Color3.fromRGB(255, 216, 77)
	end
	return Ui.COLORS.accent
end

local function runSelection(actions: any, uids: { string }, rows: { any })
	local count = #uids
	local mode = selectMode
	local function done()
		StoragePanel.setMode(nil)
	end
	if mode == "excluir" then
		actions.confirm(
			`Soltar {count} slime(s)?`,
			"Eles serão liberados para sempre (sem moedas). Para receber moedas, venda no Comprador do laboratório.",
			"Soltar",
			function()
				actions.bagAction("release", uids)
				done()
			end
		)
	elseif mode == "guardar" then
		actions.bagAction("deposit", uids)
		done()
	elseif mode == "trazer" then
		actions.bagAction("withdraw", uids)
		done()
	elseif mode == "vender" then
		local total = 0
		local warn = false
		for _, slime in rows do
			total += slime.sellPrice or 0
			warn = warn or slime.sellWarn == true
		end
		actions.confirm(
			`Vender {count} slime(s) por {Ui.formatCoins(total)} moedas?`,
			if warn
				then "Há slimes valiosos (Épico ou melhor, com aura ou IV alto). A venda não pode ser desfeita."
				else "A venda não pode ser desfeita.",
			"Vender",
			function()
				actions.sell(uids, { confirmLast = true, confirmWarn = true })
				done()
			end
		)
	end
end

local function toolbar(body: Instance, state: any, actions: any, listed: { any })
	local bar = Ui.card(body, "Barra", 1)
	local info = state.storage or {}
	local tabs = Ui.row(bar, 0, 34)
	local half0 = UDim2.new(0.5, -3, 1, 0)
	local full = if info.state == "full" then " CHEIO" else ""
	local labTab = Ui.button(
		tabs,
		`🧪 Laboratório {info.used or state.usedSlots or 0}/{info.max or state.maxSlots or 0}{full}`,
		if tab == "lab" then "primary" else "normal",
		half0,
		function()
			tab = "lab"
			StoragePanel.setMode(nil)
			actions.refreshPanel()
		end
	)
	labTab.TextColor3 = fillColor(info.state)
	Ui.button(
		tabs,
		`📦 Depósito {info.depotUsed or 0}/{info.depotMax or 0}`,
		if tab == "deposito" then "primary" else "normal",
		half0,
		function()
			tab = "deposito"
			StoragePanel.setMode(nil)
			actions.refreshPanel()
		end
	)
	local searchRow = Ui.row(bar, 1, 32)
	local box = Instance.new("TextBox")
	box.Size = UDim2.fromScale(1, 1)
	box.BackgroundColor3 = Ui.COLORS.panel
	box.TextColor3 = Ui.COLORS.ink
	box.PlaceholderText = "🔎 Buscar por nome, elemento ou raridade"
	box.PlaceholderColor3 = Ui.COLORS.muted
	box.Font = Enum.Font.GothamMedium
	box.TextSize = 14
	box.ClearTextOnFocus = false
	box.Text = search
	box.Parent = searchRow
	Ui.corner(box, 8)
	box.FocusLost:Connect(function()
		search = box.Text
		page = 1
		actions.refreshPanel()
	end)

	local filters = Ui.row(bar, 2, 30)
	local third = UDim2.new(1 / 3, -4, 1, 0)
	local rarityText = if rarityFilter ~= nil
		then RarityStyle.get(Config, rarityFilter).displayName
		else "Todas"
	Ui.button(filters, `Raridade: {rarityText}`, "normal", third, function()
		rarityFilter = cycle(RarityStyle.ids(Config), rarityFilter)
		page = 1
		actions.refreshPanel()
	end).TextSize =
		12
	local element = if elementFilter ~= nil then Config.elementsById[elementFilter] else nil
	Ui.button(
		filters,
		`Elemento: {if element ~= nil then element.displayName else "Todos"}`,
		"normal",
		third,
		function()
			elementFilter = cycle(elementIds(), elementFilter)
			page = 1
			actions.refreshPanel()
		end
	).TextSize =
		12
	Ui.button(filters, `Ordem: {SORT_NAMES[sortKey]}`, "normal", third, function()
		sortKey = cycle(SORTS, sortKey) or SORTS[1]
		actions.refreshPanel()
	end).TextSize =
		12

	local main = Ui.row(bar, 3, 34)
	local quarter = UDim2.new(0.25, -5, 1, 0)
	local function modeButton(mode: string, text: string)
		local active = selectMode == mode
		local button = Ui.button(
			main,
			if active then "Cancelar" else text,
			if active then "danger" else "normal",
			quarter,
			function()
				StoragePanel.setMode(if active then nil else mode)
				actions.refreshPanel()
			end
		)
		button.TextSize = 12
	end
	if tab == "lab" then
		local equip = Ui.button(main, "Equipar Melhores", "primary", quarter, function()
			actions.bagAction("equipBest")
		end)
		equip.TextSize = 12
		equip.BackgroundColor3 = Color3.fromRGB(46, 160, 80)
		modeButton("guardar", "📦 Guardar")
	else
		modeButton("trazer", "🧪 Trazer")
		local more = Ui.button(main, "➕ Espaço", "premium", quarter, function()
			actions.openPanel("melhorias")
		end)
		more.TextSize = 12
	end
	modeButton("vender", "💰 Vender")
	modeButton("excluir", "🗑 Soltar")

	local mode = selectMode
	if mode ~= nil then
		local count = 0
		local uids = {}
		local rows = {}
		for _, slime in listed do
			if selected[slime.uid] then
				count += 1
				table.insert(uids, slime.uid)
				table.insert(rows, slime)
			end
		end
		local text = MODE_TEXT[mode]
		local confirmRow = Ui.row(bar, 4, 32)
		Ui.label(
			confirmRow,
			`{count} selecionado(s). Toque nos cartões. Favoritos, cadeados e o time ficam de fora.`,
			12,
			Ui.COLORS.warn
		).Size =
			UDim2.fromScale(0.62, 1)
		Ui.button(
			confirmRow,
			`{text.verb} {count}`,
			if count > 0 then text.kind else "disabled",
			UDim2.fromScale(0.38, 1),
			function()
				if count > 0 then
					runSelection(actions, uids, rows)
					actions.refreshPanel()
				end
			end
		)
		if mode == "vender" or mode == "excluir" then
			-- Atalhos: todos os Comuns / abaixo de X estrelas (só o que pode).
			local quick = Ui.row(bar, 5, 30)
			local thirdQuick = UDim2.new(1 / 3, -4, 1, 0)
			local function pick(test: (any) -> boolean)
				table.clear(selected)
				for _, slime in listed do
					if protectedReason(slime) == nil and test(slime) then
						selected[slime.uid] = true
					end
				end
				actions.refreshPanel()
			end
			Ui.button(quick, "Todos os Comuns", "normal", thirdQuick, function()
				pick(function(slime)
					return slime.rarityId == "Comum"
				end)
			end).TextSize =
				12
			Ui.button(quick, "Abaixo de 1★", "normal", thirdQuick, function()
				pick(function(slime)
					return (slime.stars or 0) < 1
				end)
			end).TextSize =
				12
			Ui.button(quick, "Abaixo de 2★", "normal", thirdQuick, function()
				pick(function(slime)
					return (slime.stars or 0) < 2
				end)
			end).TextSize =
				12
		end
	end
end

local function detail(body: Instance, slime: any, state: any, actions: any)
	local card = Ui.card(body, "Detalhe", 3)
	local name =
		Ui.label(card, `{slime.label} {slime.starsText or ""}`, 15, Ui.colorFrom(slime.rarityColor))
	name.Font = Enum.Font.GothamBold
	name.LayoutOrder = 1
	local aura = if slime.auraName ~= "" then ` · aura {slime.auraName}` else ""
	Ui.label(
		card,
		`{slime.elementName} · {slime.rarityName} · IV {math.floor((slime.ivAverage or 0) + 0.5)}% · Poder {slime.power}{aura}`,
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		2
	local row = Ui.row(card, 3, 30)
	local quarter = UDim2.new(0.25, -4, 1, 0)
	local uid = tostring(slime.uid)
	Ui.button(
		row,
		if slime.favorite then "★ Favorito" else "☆ Favoritar",
		if slime.favorite then "premium" else "normal",
		quarter,
		function()
			actions.bagAction("flag", uid, "favorite")
		end
	).TextSize =
		12
	Ui.button(
		row,
		if slime.locked then "🔒 Travado" else "🔓 Cadeado",
		if slime.locked then "premium" else "normal",
		quarter,
		function()
			actions.bagAction("flag", uid, "locked")
		end
	).TextSize =
		12
	Ui.button(
		row,
		if slime.inTeam then "Guardar" else "Acompanhar",
		if slime.inTeam then "primary" else "normal",
		quarter,
		function()
			actions.setTeam(uid)
		end
	).TextSize =
		12
	Ui.button(row, "Visual", "normal", quarter, function()
		actions.openCosmetics(uid)
	end).TextSize =
		12
	local _ = state
end

function StoragePanel.render(body: Instance, state: any, actions: any)
	local source = if tab == "deposito" then state.depot or {} else state.inventory or {}
	local rows = {}
	local byUid: { [string]: any } = {}
	for _, slime in source do
		byUid[slime.uid] = slime
		if matches(slime) then
			table.insert(rows, slime)
		end
	end
	sortRows(rows)
	toolbar(body, state, actions, rows)
	-- Limpa seleção de slimes que não existem mais.
	for uid in selected do
		if byUid[uid] == nil then
			selected[uid] = nil
		end
	end
	if focus ~= nil and byUid[focus] ~= nil and not deleteMode and tab == "lab" then
		detail(body, byUid[focus], state, actions)
	end
	local pages = math.max(1, math.ceil(#rows / PAGE))
	page = math.clamp(page, 1, pages)
	local grid = RarityCard.grid(body, "Grade", 4, 98)
	for index = (page - 1) * PAGE + 1, math.min(#rows, page * PAGE) do
		local slime = rows[index]
		local uid = tostring(slime.uid)
		local marks = ""
		if slime.favorite then
			marks ..= "★"
		end
		if slime.locked then
			marks ..= "🔒"
		end
		if slime.inTeam then
			marks ..= "⚔"
		end
		local card = RarityCard.create(grid, Config, {
			rarityId = tostring(slime.rarityId),
			size = 98,
			title = tostring(slime.label),
			subtitle = if selectMode == "vender" and slime.sellDeny == ""
				then `{Ui.formatCoins(slime.sellPrice or 0)} {marks}`
				else `{slime.starsText or ""} {marks}`,
			visual = slime.visual,
			order = index,
			onClick = function()
				if deleteMode then
					local reason = protectedReason(slime)
					if reason ~= nil then
						actions.toast(reason)
						return
					end
					selected[uid] = if selected[uid] then nil else true
				elseif tab == "lab" then
					focus = if focus == uid then nil else uid
				else
					actions.toast("No Depósito: use Trazer, Vender ou Soltar.")
				end
				actions.refreshPanel()
			end,
		})
		if (deleteMode and selected[uid]) or (not deleteMode and focus == uid) then
			local stroke = card:FindFirstChildOfClass("UIStroke")
			if stroke ~= nil then
				stroke.Color = if deleteMode
					then Color3.fromRGB(255, 70, 70)
					else Color3.new(1, 1, 1)
				stroke.Thickness = 4
			end
		end
	end
	if pages > 1 then
		local nav = Ui.row(body, 5, 30)
		local third = UDim2.new(1 / 3, -4, 1, 0)
		Ui.button(nav, "◀", if page > 1 then "normal" else "disabled", third, function()
			page -= 1
			actions.refreshPanel()
		end)
		Ui.label(nav, `Página {page}/{pages}`, 13).Size = third
		Ui.button(nav, "▶", if page < pages then "normal" else "disabled", third, function()
			page += 1
			actions.refreshPanel()
		end)
	end
	local inTeam = 0
	for _, slime in state.inventory or {} do
		if slime.inTeam then
			inTeam += 1
		end
	end
	local info = state.storage or {}
	local nextSlot = if info.nextLevelSlot ~= nil
		then `   ·   +1 vaga no nível {info.nextLevelSlot}`
		else ""
	local footer = Ui.label(
		body,
		`Acompanhantes {inTeam}/{state.teamSize or 3}   ·   Slimes {info.used or state.usedSlots or 0}/{info.max or state.maxSlots or 0}   ·   {#rows} na busca{nextSlot}`,
		14,
		fillColor(info.state)
	)
	footer.Font = Enum.Font.GothamBold
	footer.TextXAlignment = Enum.TextXAlignment.Center
	footer.LayoutOrder = 6
end

return StoragePanel
