--!strict

-- Painel da luta (embaixo, no centro). Montado uma vez por luta e só atualizado
-- a cada rodada, para os botões de carga não sumirem no meio do clique.
-- Mostra HP do time e do inimigo, a chance de captura de cada carga AGORA
-- (sobe quando o HP cai; atordoado = máxima) e, nos chefes, as chances de drop.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local BattleUi = {}

local CHARGE_PREFIX = "Carga de Contenção "

type Bar = { fill: Frame, text: TextLabel }

local root: Frame? = nil
local currentId = -1
local title: TextLabel? = nil
local status: TextLabel? = nil
local note: TextLabel? = nil
local enemyBar: Bar? = nil
local teamBars: { [string]: Bar } = {}
local chargeButtons: { [string]: TextButton } = {}
local dropsLabel: TextLabel? = nil
local helpLabel: TextLabel? = nil
local actionsRef: any = nil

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
end

local function build(payload: any)
	local frame = root :: Frame
	Ui.clear(frame)
	teamBars = {}
	chargeButtons = {}
	currentId = payload.id

	local head = Ui.label(frame, "", 17)
	head.Font = Enum.Font.GothamBold
	head.LayoutOrder = 1
	title = head
	local line = Ui.label(frame, "", 13, Ui.COLORS.warn)
	line.LayoutOrder = 2
	status = line
	enemyBar = bar(frame, 3, Color3.fromRGB(220, 80, 80), 20)

	local teamRow = Ui.row(frame, 4, 18)
	local players = if type(payload.view) == "table" then payload.view.players else {}
	local width = UDim2.new(1 / math.max(#players, 1), -6, 1, 0)
	for _, unit in players do
		local holder = Ui.frame(teamRow, "Membro")
		holder.Size = width
		Ui.list(holder, 0)
		teamBars[unit.key] = bar(holder, 1, Color3.fromRGB(90, 200, 120), 18)
	end

	if payload.kind == "wild" then
		local help = Ui.paragraph(frame, "", 12, Ui.COLORS.muted)
		help.LayoutOrder = 5
		helpLabel = help
		local row = Ui.row(frame, 6, 44)
		local rows = payload.captureRows or {}
		local buttonWidth = UDim2.new(1 / math.max(#rows, 1), -6, 1, 0)
		for _, chance in rows do
			local chargeId = tostring(chance.chargeId)
			local button = Ui.button(row, "", "normal", buttonWidth, function()
				actionsRef.capture(chargeId)
			end)
			button.TextSize = 13
			chargeButtons[chargeId] = button
		end
	else
		local drops = Ui.paragraph(frame, "", 12, Ui.COLORS.muted)
		drops.LayoutOrder = 5
		dropsLabel = drops
	end

	local feedback = Ui.paragraph(frame, "", 13, Ui.COLORS.accent)
	feedback.LayoutOrder = 7
	note = feedback

	local bottom = Ui.row(frame, 8, 30)
	Ui.button(bottom, "Fugir da luta", "danger", UDim2.fromOffset(140, 30), function()
		actionsRef.flee()
	end)
end

local function update(payload: any)
	local enemy = payload.enemy or {}
	local superText = if enemy.superRare == true then "★ SUPER RARO ★ " else ""
	local about = table.concat({
		tostring(enemy.rarityName or ""),
		tostring(enemy.elementName or ""),
		`nv {tostring(enemy.level or 1)}`,
	}, " · ")
	local kindText = if payload.kind == "boss" then "Chefe" else "Luta"
	(title :: TextLabel).Text = `{superText}{kindText}: {tostring(enemy.name)} ({about})`
	(title :: TextLabel).TextColor3 = Ui.colorFrom(enemy.rarityColor)

	local view = payload.view or {}
	if payload.status == "stunned" then
		local left = math.ceil(tonumber(payload.stunnedLeft) or 0);
		(status :: TextLabel).Text =
			`ATORDOADO! Aspire agora: chance máxima. Ele acorda e foge em {left} s.`
	else
		local poder =
			`Poder {tostring(view.poderPlayer or 0)} contra {tostring(view.poderEnemy or 0)}`
		(status :: TextLabel).Text = `Rodada {tostring(view.rounds or 0)} · {poder}`
	end

	local enemyUnit = if type(view.enemies) == "table" then view.enemies[1] else nil
	if enemyUnit ~= nil and enemyBar ~= nil then
		local fraction = (tonumber(enemyUnit.hp) or 0) / math.max(1, tonumber(enemyUnit.maxHp) or 1)
		setBar(enemyBar, fraction, `{enemyUnit.name}: {enemyUnit.hp}/{enemyUnit.maxHp} HP`)
	end
	if type(view.players) == "table" then
		for _, unit in view.players do
			local target = teamBars[unit.key]
			if target ~= nil then
				local fraction = (tonumber(unit.hp) or 0) / math.max(1, tonumber(unit.maxHp) or 1)
				setBar(target, fraction, `{unit.name} {unit.hp}/{unit.maxHp}`)
			end
		end
	end

	if payload.kind == "wild" then
		local selected = actionsRef.getSelectedCharge()
		for _, chance in payload.captureRows or {} do
			local button = chargeButtons[tostring(chance.chargeId)]
			if button ~= nil then
				local owned = tonumber(chance.owned) or 0
				local text = `{shortCharge(tostring(chance.displayName))} {Ui.formatPercent(
					tonumber(chance.chance) or 0
				)} (x{owned})`
				if type(chance.auraName) == "string" and chance.auraName ~= "" then
					text ..= ` + aura {chance.auraName}`
				end
				button.Text = text
				local color = Ui.COLORS.panelAlt
				if owned <= 0 then
					color = Ui.COLORS.disabled
				elseif tostring(chance.chargeId) == selected then
					color = Ui.COLORS.accentDark
				end
				button.BackgroundColor3 = color
			end
		end
		local pity = tonumber(payload.pityLeft) or 0
		local help = "Chance de captura AGORA (clique com a Pistola de Vácuo ou numa carga). "
			.. "Quanto menos HP, maior a chance; atordoado é a maior. "
			.. "Cargas premium só mudam a aura, não a chance."
		if pity > 0 then
			help ..= ` Captura garantida em até {pity} tentativas.`
		end
		if enemy.superRare == true then
			help ..= " Super raros são bem mais difíceis de capturar."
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
end

function BattleUi.isOpen(): boolean
	return root ~= nil and (root :: Frame).Visible
end

return BattleUi
