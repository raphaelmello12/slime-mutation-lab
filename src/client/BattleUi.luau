--!strict

-- Painel da luta (embaixo, no centro). Montado uma vez por luta e só atualizado
-- a cada rodada. Mostra HP do time e do inimigo e, nos chefes, as chances de drop.
-- Rodada 12: os botões grandes de captura saíram. A captura é com a pistola
-- (client/PistolClient): seletor de carga na HUD da pistola (1-4) e segurar o
-- clique no slime atordoado.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local BattleFx = require(script.Parent:WaitForChild("BattleFx")) :: any
local SettingsPanel = require(script.Parent:WaitForChild("SettingsPanel")) :: any

local BattleUi = {}

local CHARGE_PREFIX = "Carga de Contenção "

type Bar = { fill: Frame, text: TextLabel }

local root: Frame? = nil
local currentId = -1
local lastStatus: string? = nil
local title: TextLabel? = nil
local status: TextLabel? = nil
local note: TextLabel? = nil
local enemyBar: Bar? = nil
local teamBars: { [string]: Bar } = {}
local dropsLabel: TextLabel? = nil
local helpLabel: TextLabel? = nil
local actionsRef: any = nil
local movesLabel: TextLabel? = nil
local popupHolder: Frame? = nil
-- Rodada 13: "Comprar mais (moedas)" quando a carga está acabando.
local buyRow: Frame? = nil
local buyButton: TextButton? = nil
local ChargeShop =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ChargeShop")) :: any
local config: any = nil
local ElementIcon =
	require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("ElementIcon")) :: any

local function getConfig(): any
	if config == nil then
		config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")) :: any
	end
	return config
end

local POPUP_COLORS = {
	super = Color3.fromRGB(255, 214, 80),
	weak = Color3.fromRGB(170, 176, 196),
	immune = Color3.fromRGB(150, 150, 160),
}

-- Pop-up grande de eficácia ("Super eficaz!", "Pouco eficaz", "Sem efeito") acima
-- do painel da luta, com o nome do golpe. Sobe e some.
local function popup(text: string, skillName: string, color: Color3)
	local holder = popupHolder
	if holder == nil then
		return
	end
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, math.random(-120, 120), 1, 0)
	label.Size = UDim2.fromOffset(360, 44)
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 30
	label.TextColor3 = color
	label.TextStrokeTransparency = 0.2
	label.Text = if skillName ~= "" then `{text}  ({skillName})` else text
	label.AutoLocalize = false
	label.Parent = holder
	local tween = TweenService:Create(label, TweenInfo.new(1.3, Enum.EasingStyle.Quad), {
		Position = label.Position - UDim2.fromOffset(0, 70),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	})
	tween:Play()
	tween.Completed:Connect(function()
		label:Destroy()
	end)
end

local function onHit(hit: any)
	local multiplier = tonumber(hit.multiplier) or 1
	if hit.kind == "utility" and multiplier == 1 then
		return
	end
	local labels = getConfig().TypeChart.labels or {}
	local name = tostring(hit.skillName or "")
	if multiplier <= 0 then
		popup(labels.immune or "Sem efeito", name, POPUP_COLORS.immune)
	elseif multiplier > 1 then
		popup(labels.super or "Super eficaz!", name, POPUP_COLORS.super)
	elseif multiplier < 1 then
		popup(labels.weak or "Pouco eficaz", name, POPUP_COLORS.weak)
	end
end

local function shortCharge(name: string): string
	if string.sub(name, 1, #CHARGE_PREFIX) == CHARGE_PREFIX then
		return string.sub(name, #CHARGE_PREFIX + 1)
	end
	return name
end

local function bar(parent: Instance, order: number, color: Color3, height: number): Bar
	local holder = Ui.frame(parent, "Barra", Color3.fromRGB(20, 22, 30))
	holder.LayoutOrder = order
	holder.Size = UDim2.new(1, 0, 0, height)
	Ui.corner(holder, 6)
	local fill = Ui.frame(holder, "Preenchido", color)
	fill.Size = UDim2.fromScale(1, 1)
	Ui.corner(fill, 6)
	local text = Ui.label(holder, "", 13)
	text.Size = UDim2.fromScale(1, 1)
	text.TextXAlignment = Enum.TextXAlignment.Center
	text.Font = Enum.Font.GothamBold
	text.ZIndex = 3
	return { fill = fill, text = text }
end

local function setBar(target: Bar, fraction: number, text: string)
	target.fill.Size = UDim2.fromScale(math.clamp(fraction, 0, 1), 1)
	target.text.Text = text
end

function BattleUi.mount(gui: ScreenGui, actions: any)
	actionsRef = actions
	local frame = Ui.frame(gui, "Luta", Ui.COLORS.panel)
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -16)
	frame.Size = UDim2.fromOffset(700, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.BackgroundTransparency = 0.08
	frame.Visible = false
	Ui.corner(frame, 12)
	Ui.padding(frame, 10)
	Ui.list(frame, 6)
	root = frame
	-- Área dos pop-ups, logo acima do painel.
	local holder = Ui.frame(gui, "PopupsLuta")
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 1, -260)
	holder.Size = UDim2.fromOffset(700, 120)
	holder.ZIndex = 20
	popupHolder = holder
end

local STATUS_SHORT: { [string]: string } = {
	queimadura = "QUEIMADO",
	veneno = "ENVENENADO",
	paralisia = "PARALISADO",
	congelado = "CONGELADO",
	sono = "DORMINDO",
}

local function unitTag(unit: any): string
	local parts: { string } = {}
	local stars = tonumber(unit.stars) or 0
	if stars > 0 then
		table.insert(parts, string.rep("★", stars))
	end
	if (tonumber(unit.shield) or 0) > 0 then
		table.insert(parts, `escudo {unit.shield}`)
	end
	local statusName = STATUS_SHORT[tostring(unit.status or "")]
	if statusName ~= nil then
		table.insert(parts, statusName)
	end
	return if #parts > 0 then " " .. table.concat(parts, " ") else ""
end

-- Linha "quem usou qual golpe" da última rodada.
local function movesText(view: any): string
	local names: { [string]: string } = {}
	for _, unit in view.players or {} do
		names[unit.key] = unit.name
	end
	for _, unit in view.enemies or {} do
		names[unit.key] = unit.name
	end
	local labels = getConfig().TypeChart.labels or {}
	local parts: { string } = {}
	for _, hit in view.hits or {} do
		local who = names[tostring(hit.from)] or "?"
		if hit.kind == "skip" then
			table.insert(parts, `{who} perdeu a vez`)
		elseif hit.kind == "status" then
			table.insert(parts, `{who} sofreu {hit.amount} ({hit.skillName})`)
		else
			local text = `{who}: {hit.skillName}`
			local multiplier = tonumber(hit.multiplier) or 1
			if (tonumber(hit.amount) or 0) > 0 then
				text ..= ` −{hit.amount}`
			end
			if multiplier <= 0 then
				text ..= ` ({labels.immune or "Sem efeito"})`
			elseif multiplier > 1 then
				text ..= ` ({labels.super or "Super eficaz!"})`
			elseif multiplier < 1 then
				text ..= ` ({labels.weak or "Pouco eficaz"})`
			end
			if type(hit.effectText) == "string" and hit.effectText ~= "" then
				text ..= ` · {hit.effectText}`
			end
			table.insert(parts, text)
		end
	end
	return table.concat(parts, "   |   ")
end

local function build(payload: any)
	local frame = root :: Frame
	Ui.clear(frame)
	teamBars = {}
	currentId = payload.id

	local head = Ui.label(frame, "", 17)
	head.Font = Enum.Font.GothamBold
	head.LayoutOrder = 1
	title = head
	local line = Ui.label(frame, "", 13, Ui.COLORS.warn)
	line.LayoutOrder = 2
	status = line
	enemyBar = bar(frame, 3, Color3.fromRGB(220, 80, 80), 20)
	local moves = Ui.paragraph(frame, "", 12, Ui.COLORS.ink)
	moves.LayoutOrder = 4
	movesLabel = moves

	local teamRow = Ui.row(frame, 4, 18)
	teamRow.LayoutOrder = 5
	local players = if type(payload.view) == "table" then payload.view.players else {}
	local width = UDim2.new(1 / math.max(#players, 1), -6, 1, 0)
	for _, unit in players do
		local holder = Ui.frame(teamRow, "Membro")
		holder.Size = width
		Ui.list(holder, 0)
		teamBars[unit.key] = bar(holder, 1, Color3.fromRGB(90, 200, 120), 18)
		-- Rodada 7: ícone do elemento de cada slime do time.
		ElementIcon.attach(teamBars[unit.key].text, tostring(unit.elementId), nil, 14, getConfig())
	end

	if payload.kind == "wild" then
		local help = Ui.paragraph(frame, "", 12, Ui.COLORS.muted)
		help.LayoutOrder = 6
		helpLabel = help
	else
		local drops = Ui.paragraph(frame, "", 12, Ui.COLORS.muted)
		drops.LayoutOrder = 6
		dropsLabel = drops
	end

	local feedback = Ui.paragraph(frame, "", 13, Ui.COLORS.accent)
	feedback.LayoutOrder = 8
	note = feedback

	-- Rodada 13: compra direta de cargas de MOEDAS (aparece com pouca carga).
	buyRow = nil
	buyButton = nil
	if payload.kind == "wild" then
		local shopRow = Ui.row(frame, 7, 34)
		shopRow.Visible = false
		buyButton = Ui.button(shopRow, "", "primary", UDim2.new(0.62, -4, 1, 0), function()
			local chargeId = BattleUi.coinChargeFor(actionsRef.getSelectedCharge())
			actionsRef.buyCharge(chargeId, 10)
		end)
		Ui.button(shopRow, "💰 Mercado de Cargas", "normal", UDim2.new(0.38, -4, 1, 0), function()
			actionsRef.openPanel("cargas")
		end)
		buyRow = shopRow
	end

	local bottom = Ui.row(frame, 9, 30)
	Ui.button(bottom, "Fugir da luta", "danger", UDim2.fromOffset(140, 30), function()
		actionsRef.flee()
	end)
end

-- Carga de moedas para o "Comprar mais": a selecionada se for de moedas (Básica,
-- Boa); se a selecionada for premium, a Básica.
function BattleUi.coinChargeFor(selected: string): string
	local charge = getConfig().chargesById[selected]
	if charge ~= nil and charge.premium ~= true and (charge.softCost or 0) > 0 then
		return selected
	end
	return "carga_basica"
end

-- Mostra o "Comprar mais" com a carga selecionada abaixo de Economy.chargeShop.lowAt.
local function updateBuy(payload: any, selected: string)
	local row = buyRow
	local button = buyButton
	if row == nil or button == nil then
		return
	end
	local owned = 0
	for _, chance in payload.captureRows or {} do
		if tostring(chance.chargeId) == selected then
			owned = tonumber(chance.owned) or 0
		end
	end
	local cfg = getConfig()
	row.Visible = ChargeShop.isLow(cfg, owned)
	local chargeId = BattleUi.coinChargeFor(selected)
	local price = ChargeShop.price(cfg, chargeId, 10) or 0
	local name = if chargeId == "carga_boa" then "Boas" else "Básicas"
	button.Text = if owned <= 0
		then `💰 Sem carga! Comprar mais (moedas): 10 {name} por {Ui.formatCoins(price)}`
		else `💰 Comprar mais (moedas): 10 {name} por {Ui.formatCoins(price)}`
end

local function update(payload: any)
	local enemy = payload.enemy or {}
	local superText = if enemy.superRare == true then "★ SUPER RARO ★ " else ""
	local about = table.concat({
		tostring(enemy.rarityName or ""),
		tostring(enemy.elementName or ""),
	}, " · ")
	local kindText = if payload.kind == "boss" then "Chefe" else "Luta"
	-- Rodada 13: nível do selvagem (mais alto = mais moedas).
	local levelText = if (tonumber(enemy.level) or 0) > 0 then ` Nv {enemy.level}` else ""
	(title :: TextLabel).Text = `{superText}{kindText}: {tostring(enemy.name)}{levelText} ({about})`
	(title :: TextLabel).TextColor3 = Ui.colorFrom(enemy.rarityColor)
	-- Rodada 7: ícone(s) do elemento do inimigo à esquerda do nome.
	local iconKey = `{tostring(enemy.elementId)}|{tostring(enemy.secondaryElementId)}`
	if (title :: TextLabel):GetAttribute("Icones") ~= iconKey then
		(title :: TextLabel):SetAttribute("Icones", iconKey)
		ElementIcon.attach(
			title :: TextLabel,
			tostring(enemy.elementId),
			enemy.secondaryElementId,
			18,
			getConfig()
		)
	end

	local view = payload.view or {}
	-- Rodada 10 (parte 2): som de vitória quando o selvagem cai (fica atordoado).
	if payload.status == "stunned" and lastStatus ~= "stunned" then
		SettingsPanel.play("victory")
	end
	lastStatus = payload.status
	if payload.status == "stunned" then
		local left = math.ceil(tonumber(payload.stunnedLeft) or 0)
		-- Rodada 14: super raro não foge; acorda e volta a andar (a garantia fica salva).
		local wakeVerb = if payload.rareNoFlee == true then "volta a andar" else "foge"
		(status :: TextLabel).Text = if payload.aspiring == true
			then `ASPIRANDO... não solte! Ele acorda e {wakeVerb} em {left} s.`
			else `ATORDOADO! Segure o clique nele para aspirar. Ele acorda e {wakeVerb} em {left} s.`
	else
		local poder =
			`Poder {tostring(view.poderPlayer or 0)} contra {tostring(view.poderEnemy or 0)}`
		(status :: TextLabel).Text = `Rodada {tostring(view.rounds or 0)} · {poder}`
	end

	local enemyUnit = if type(view.enemies) == "table" then view.enemies[1] else nil
	if enemyUnit ~= nil and enemyBar ~= nil then
		local fraction = (tonumber(enemyUnit.hp) or 0) / math.max(1, tonumber(enemyUnit.maxHp) or 1)
		setBar(
			enemyBar,
			fraction,
			`{enemyUnit.name}{unitTag(enemyUnit)}: {enemyUnit.hp}/{enemyUnit.maxHp} HP`
		)
	end
	if type(view.players) == "table" then
		for _, unit in view.players do
			local target = teamBars[unit.key]
			if target ~= nil then
				local fraction = (tonumber(unit.hp) or 0) / math.max(1, tonumber(unit.maxHp) or 1)
				setBar(target, fraction, `{unit.name}{unitTag(unit)} {unit.hp}/{unit.maxHp}`)
			end
		end
	end
	if movesLabel ~= nil and type(view.hits) == "table" and #view.hits > 0 then
		movesLabel.Text = movesText(view)
	end

	if payload.kind == "wild" then
		local selected = actionsRef.getSelectedCharge()
		local selectedText = ""
		for _, chance in payload.captureRows or {} do
			if tostring(chance.chargeId) == selected then
				selectedText = `{shortCharge(tostring(chance.displayName))}: {Ui.formatPercent(
					tonumber(chance.chance) or 0
				)} (você tem {tonumber(chance.owned) or 0}). `
			end
		end
		updateBuy(payload, selected)
		local pity = tonumber(payload.pityLeft) or 0
		local throwsLeft = tonumber(payload.throwsLeft) or 0
		local help = if payload.status == "stunned"
			then "Segure o clique (ou o toque) no slime com a pistola para aspirar. Soltar cancela sem gastar a carga. "
			else "Vença a luta: quando ele cair atordoado, segure o clique nele com a pistola para aspirar. "
		help ..= selectedText .. "Troque a carga na HUD da pistola (teclas 1-4). "
		if payload.rareNoFlee == true then
			-- Rodada 14: super raro não foge; o tempo atordoado renova a cada tentativa.
			help ..= "Super raro NÃO foge ao falhar: tente quantas vezes quiser (o tempo renova a cada tentativa e ao comprar cargas)."
		else
			help ..= `Arremessos nesta luta: {throwsLeft}/{tonumber(payload.throwsPerFight) or 1} ` .. "(se falhar, ele rompe o feixe e foge; a carga é gasta)."
		end
		if pity > 0 and enemy.superRare == true then
			help ..= ` 🛡 Garantido em {pity} (suas tentativas ficam salvas).`
		elseif pity > 0 then
			help ..= ` Captura garantida em até {pity} tentativas.`
		end
		(helpLabel :: TextLabel).Text = help
	elseif dropsLabel ~= nil then
		local parts: { string } = {}
		for _, drop in payload.drops or {} do
			table.insert(
				parts,
				`{tostring(drop.displayName)} {Ui.formatPercent(tonumber(drop.probability) or 0)}`
			)
		end
		dropsLabel.Text = "Chefe não pode ser capturado. Drop ao vencer (um por vitória): "
			.. table.concat(parts, ", ")
			.. "."
	end
	if type(payload.note) == "string" and payload.note ~= "" and note ~= nil then
		note.Text = payload.note
	end
end

function BattleUi.render(payload: any)
	local frame = root
	if frame == nil or type(payload) ~= "table" then
		return
	end
	if payload.active ~= true then
		if payload.id == nil or payload.id == currentId then
			frame.Visible = false
			currentId = -1
		end
		return
	end
	if payload.id ~= currentId then
		build(payload)
	end
	frame.Visible = true
	update(payload)
	BattleFx.play(payload, onHit)
end

function BattleUi.isOpen(): boolean
	return root ~= nil and (root :: Frame).Visible
end

return BattleUi
