--!strict

-- Painel Trocas (rodada 5). Pedidos, janela de troca com confirmação dupla e
-- contagem, barraca da Praça de Trocas e histórico. O servidor valida tudo; aqui
-- só se escolhe a oferta. O nome da espécie aparece sempre junto do apelido.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local PotentialView = require(script.Parent:WaitForChild("PotentialView")) :: any
local ElementIcon = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ElementIcon")
) :: any
local SharedConfig = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config")
) :: any

local Locale = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Locale")) :: any

local TradePanel = {}

local stallChoice: { string }? = nil
local stallText: string? = nil

local function currentOffer(trade: any): any
	local uids = {}
	for _, slime in (trade.mine and trade.mine.slimes) or {} do
		table.insert(uids, slime.uid)
	end
	local materials = {}
	for _, material in (trade.mine and trade.mine.materials) or {} do
		materials[material.id] = material.amount
	end
	return {
		coins = (trade.mine and trade.mine.coins) or 0,
		uids = uids,
		materials = materials,
	}
end

local function slimeLine(parent: Instance, slime: any, order: number)
	local stars = if (slime.stars or 0) > 0 then " " .. string.rep("★", slime.stars) else ""
	local parts = { `{slime.label}{stars}`, slime.rarityName }
	if slime.auraName ~= "" then
		table.insert(parts, `aura {slime.auraName}`)
	end
	if slime.mutant then
		table.insert(parts, "MUTANTE")
	end
	-- Rodada 7: nível do jogador necessário para pôr no time de batalha.
	if slime.teamLevel ~= nil then
		table.insert(parts, Locale.t("level.need", { level = slime.teamLevel }))
	end
	local line =
		Ui.paragraph(parent, table.concat(parts, " · "), 13, Ui.colorFrom(slime.rarityColor))
	line.LayoutOrder = order
	ElementIcon.attach(line, tostring(slime.elementId), slime.secondaryElementId, 14, SharedConfig)
	-- Rodada 6: IVs reais vindos do servidor (nota + os 6 atributos).
	if type(slime.ivs) == "table" then
		local ivLine = Ui.paragraph(
			parent,
			"   " .. PotentialView.short(slime.ivs, slime.grade),
			11,
			Ui.colorFrom(slime.gradeColor, Ui.COLORS.muted)
		)
		ivLine.LayoutOrder = order
	end
end

local function offerCard(
	body: Instance,
	title: string,
	offer: any,
	order: number,
	materialsById: { [string]: string }
)
	local card = Ui.card(body, title, order)
	local header = Ui.label(card, title, 15, Ui.COLORS.accent)
	header.Font = Enum.Font.GothamBold
	header.LayoutOrder = 0
	Ui.label(card, `Moedas: {Ui.formatCoins(offer.coins or 0)}`, 14, Ui.COLORS.warn).LayoutOrder = 1
	for index, slime in offer.slimes or {} do
		slimeLine(card, slime, 1 + index)
	end
	for index, material in offer.materials or {} do
		Ui.label(card, `• {materialsById[material.id] or material.id} x{material.amount}`, 13).LayoutOrder = 50
			+ index
	end
	if #(offer.slimes or {}) == 0 and #(offer.materials or {}) == 0 and (offer.coins or 0) == 0 then
		Ui.label(card, "(nada ainda)", 12, Ui.COLORS.muted).LayoutOrder = 99
	end
	return card
end

local function renderActive(body: Instance, state: any, trade: any, actions: any)
	local materialsById: { [string]: string } = {}
	for _, material in state.materials or {} do
		materialsById[material.id] = material.displayName
	end
	local head = Ui.card(body, "Troca", 1)
	local title = Ui.label(head, `Trocando com {trade.partner.name}`, 17, Ui.COLORS.accent)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	local status = if trade.countdown ~= nil and trade.countdown >= 0
		then `Os dois aceitaram! Trocando em {trade.countdown}s... (qualquer mudança cancela)`
		elseif trade.myAccepted then "Você aceitou. Esperando o outro jogador."
		elseif trade.theirAccepted then `{trade.partner.name} aceitou. Confira e aceite também.`
		else "Montem as ofertas e os dois aceitam."
	local statusLabel = Ui.paragraph(head, status, 13, Ui.COLORS.warn)
	statusLabel.LayoutOrder = 2
	if trade.countdown ~= nil and trade.countdown >= 0 then
		local endsAt = os.clock() + trade.countdown
		task.spawn(function()
			while statusLabel.Parent ~= nil and os.clock() < endsAt do
				statusLabel.Text =
					`Os dois aceitaram! Trocando em {math.ceil(endsAt - os.clock())}s... (qualquer mudança cancela)`
				task.wait(0.2)
			end
		end)
	end

	offerCard(body, `{trade.partner.name} oferece`, trade.theirs, 2, materialsById)
	local receive = Ui.card(body, "Recebe", 3)
	Ui.paragraph(
		receive,
		`Você recebe {Ui.formatCoins(trade.receive or 0)} moedas (taxa de {Ui.formatCoins(
			trade.theirFee or 0
		)} some). `
			.. `Você paga taxa de {Ui.formatCoins(trade.myFee or 0)} sobre as suas moedas.`,
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		1

	offerCard(body, "Você oferece", trade.mine, 4, materialsById)

	local edit = Ui.card(body, "Editar", 5)
	Ui.label(edit, "Moedas (Enter para confirmar):", 13, Ui.COLORS.muted).LayoutOrder = 1
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, 0, 0, 30)
	box.BackgroundColor3 = Ui.COLORS.panel
	box.TextColor3 = Ui.COLORS.ink
	box.Font = Enum.Font.GothamMedium
	box.TextSize = 14
	box.ClearTextOnFocus = false
	box.Text = tostring((trade.mine and trade.mine.coins) or 0)
	box.LayoutOrder = 2
	box.Parent = edit
	Ui.corner(box, 6)
	box.FocusLost:Connect(function()
		local value = tonumber((string.gsub(box.Text, "%D", "")))
		local offer = currentOffer(trade)
		offer.coins = math.max(0, math.floor(value or 0))
		actions.trade("offer", offer)
	end)

	Ui.label(edit, `Seus slimes (até {trade.maxSlimes or 6}):`, 13, Ui.COLORS.muted).LayoutOrder =
		3
	local offered: { [string]: boolean } = {}
	for _, slime in (trade.mine and trade.mine.slimes) or {} do
		offered[slime.uid] = true
	end
	for index, slime in state.inventory or {} do
		local locked = (tonumber(slime.tradeLockLeft) or 0) > 0
		local reason = if locked
			then ` · travado {math.ceil(slime.tradeLockLeft / 3600)}h`
			elseif slime.incubating then " · na incubadora"
			else ""
		local blocked = locked or slime.incubating == true
		local text =
			`{if offered[slime.uid] then "[x] " else ""}[{slime.grade or "?"}] {slime.label} {slime.starsText or ""} · {slime.rarityName} · {Locale.t(
				"level.need",
				{ level = slime.teamLevel or 1 }
			)}{reason}`
		local kind = if offered[slime.uid]
			then "primary"
			elseif blocked then "disabled"
			else "normal"
		local button
		button = Ui.button(edit, text, kind, UDim2.new(1, 0, 0, 28), function()
			if blocked and not offered[slime.uid] then
				actions.toast(
					if locked
						then "Slime recém-capturado, chocado ou fundido fica travado para troca por um tempo."
						else "Esse slime está na incubadora de mutação."
				)
				return
			end
			local offer = currentOffer(trade)
			local at = table.find(offer.uids, slime.uid)
			if at ~= nil then
				table.remove(offer.uids, at)
			else
				table.insert(offer.uids, slime.uid)
			end
			actions.trade("offer", offer)
		end)
		ElementIcon.attach(
			button,
			tostring(slime.elementId),
			slime.secondaryElementId,
			14,
			SharedConfig
		)
		button.TextSize = 12
		button.TextXAlignment = Enum.TextXAlignment.Left
		button.LayoutOrder = 10 + index
	end
	for index, material in state.materials or {} do
		local offer = currentOffer(trade)
		local current = offer.materials[material.id] or 0
		local button = Ui.button(
			edit,
			`{material.displayName}: oferecendo {current}/{material.amount} (+1)`,
			"normal",
			UDim2.new(1, 0, 0, 28),
			function()
				local next = currentOffer(trade)
				local amount = (next.materials[material.id] or 0) + 1
				if amount > material.amount then
					amount = 0
				end
				next.materials[material.id] = amount
				actions.trade("offer", next)
			end
		)
		button.TextSize = 12
		button.LayoutOrder = 500 + index
	end

	local row = Ui.row(body, 6, 38)
	row.LayoutOrder = 6
	if trade.myAccepted then
		Ui.button(row, Locale.t("trade.unconfirm"), "normal", UDim2.new(0.5, -3, 1, 0), function()
			actions.trade("unaccept")
		end)
	else
		Ui.button(row, Locale.t("trade.confirm"), "primary", UDim2.new(0.5, -3, 1, 0), function()
			actions.trade("accept", trade.offerVersion)
		end)
	end
	Ui.button(row, Locale.t("trade.cancel"), "danger", UDim2.new(0.5, -3, 1, 0), function()
		actions.trade("cancel")
	end)
end

local function renderStall(body: Instance, state: any, trade: any, actions: any)
	local card = Ui.card(body, "Barraca", 3)
	local header = Ui.label(card, "Minha barraca", 15, Ui.COLORS.accent)
	header.Font = Enum.Font.GothamBold
	header.LayoutOrder = 0
	local stall = trade.stall
	if stall == nil then
		stallChoice = nil
		stallText = nil
		Ui.paragraph(
			card,
			"Vá até a Praça de Trocas (a oeste da praça central) e aperte E numa barraca livre para anunciar.",
			12,
			Ui.COLORS.muted
		).LayoutOrder =
			1
		return
	end
	if stallChoice == nil then
		stallChoice = table.clone(stall.uids or {})
		stallText = stall.text or ""
	end
	local choice = stallChoice :: { string }
	Ui.label(card, `Barraca {stall.index}. Frase (até 40 letras, filtrada):`, 12, Ui.COLORS.muted).LayoutOrder =
		1
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(1, 0, 0, 30)
	box.BackgroundColor3 = Ui.COLORS.panel
	box.TextColor3 = Ui.COLORS.ink
	box.Font = Enum.Font.GothamMedium
	box.TextSize = 14
	box.ClearTextOnFocus = false
	box.PlaceholderText = "Ex.: troco Vaporelo por moedas"
	box.Text = stallText or ""
	box.LayoutOrder = 2
	box.Parent = card
	Ui.corner(box, 6)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		stallText = box.Text
	end)
	Ui.label(card, "Slimes em destaque (até 3):", 12, Ui.COLORS.muted).LayoutOrder = 3
	for index, slime in state.inventory or {} do
		local chosen = table.find(choice, slime.uid) ~= nil
		local button = Ui.button(
			card,
			`{if chosen then "[x] " else ""}{slime.label} {slime.starsText or ""}`,
			if chosen then "primary" else "normal",
			UDim2.new(1, 0, 0, 26),
			function()
				local at = table.find(choice, slime.uid)
				if at ~= nil then
					table.remove(choice, at)
				elseif #choice < 3 then
					table.insert(choice, slime.uid)
				end
				actions.refreshPanel()
			end
		)
		button.TextSize = 12
		button.TextXAlignment = Enum.TextXAlignment.Left
		button.LayoutOrder = 10 + index
	end
	local row = Ui.row(card, 900, 32)
	Ui.button(row, "Salvar anúncio", "primary", UDim2.new(0.5, -3, 1, 0), function()
		actions.trade("stallSet", stallText or "", choice)
	end)
	Ui.button(row, "Sair da barraca", "danger", UDim2.new(0.5, -3, 1, 0), function()
		actions.trade("stallLeave")
	end)
end

function TradePanel.render(body: Instance, state: any, actions: any)
	local trade = state.trade or {}
	local rules = state.trading or {}
	local intro = Ui.card(body, "Regras", 0)
	Ui.paragraph(
		intro,
		Locale.t("trade.rules", {
			fee = math.floor((rules.feeRate or 0.05) * 100 + 0.5),
			hours = rules.lockHours or 24,
		}),
		12,
		Ui.COLORS.muted
	).LayoutOrder =
		1
	if trade.active == true then
		renderActive(body, state, trade, actions)
		return
	end

	local incoming = trade.incoming or {}
	if #incoming > 0 then
		local card = Ui.card(body, "Pedidos", 1)
		Ui.label(card, "Pedidos de troca", 15, Ui.COLORS.warn).LayoutOrder = 0
		for index, entry in incoming do
			local row = Ui.row(card, index, 30)
			Ui.label(row, entry.name, 14).Size = UDim2.fromScale(0.4, 1)
			Ui.button(row, Locale.t("trade.accept"), "primary", UDim2.new(0.3, -4, 1, 0), function()
				actions.trade("respond", entry.userId, true)
			end)
			Ui.button(row, Locale.t("trade.decline"), "danger", UDim2.new(0.3, -4, 1, 0), function()
				actions.trade("respond", entry.userId, false)
			end)
		end
	end

	local players = Ui.card(body, "Jogadores", 2)
	Ui.label(players, "Jogadores no servidor", 15, Ui.COLORS.accent).LayoutOrder = 0
	if #(trade.players or {}) == 0 then
		Ui.label(players, "Ninguém mais por aqui agora.", 12, Ui.COLORS.muted).LayoutOrder = 1
	end
	for index, entry in trade.players or {} do
		local row = Ui.row(players, index, 30)
		Ui.label(row, entry.name .. (if entry.busy then " (trocando)" else ""), 14).Size =
			UDim2.fromScale(0.6, 1)
		Ui.button(
			row,
			Locale.t("trade.request"),
			if entry.busy then "disabled" else "normal",
			UDim2.new(0.4, -6, 1, 0),
			function()
				actions.trade("request", entry.userId)
			end
		)
	end

	renderStall(body, state, trade, actions)

	local log = rules.log or {}
	if #log > 0 then
		local card = Ui.card(body, "Historico", 4)
		Ui.label(card, "Últimas trocas", 15, Ui.COLORS.accent).LayoutOrder = 0
		for index, entry in log do
			Ui.paragraph(
				card,
				`Deu: {entry.gave} · Recebeu: {entry.got} · taxa {entry.fee}`,
				12,
				Ui.COLORS.muted
			).LayoutOrder =
				index
		end
	end
end

return TradePanel
