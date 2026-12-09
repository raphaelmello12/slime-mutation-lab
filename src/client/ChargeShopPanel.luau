--!strict

-- Rodada 13: Mercado de Cargas (MOEDAS). Abre no NPC "Vendedor de Cargas" (perto
-- do spawn e de cada ponto de viagem), no menu e no botão "Comprar mais" da luta.
-- Básica e Boa são as cargas comuns de moedas (base do jogo). Super e Mestra são
-- premium (Robux, chefes, missões) e também saem por moedas a partir do nível
-- delas. Preços e pacotes vêm do servidor (shared/ChargeShop); ele valida tudo.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local ChargeShopPanel = {}

local SHORT: { [string]: string } = {
	carga_basica = "Básica",
	carga_boa = "Boa",
	carga_super = "Super",
	carga_mestra = "Mestra",
}

local function percentOff(charge: any, bundle: any): number
	local single = (tonumber(charge.softCost) or 0) * (tonumber(bundle.amount) or 1)
	if single <= 0 then
		return 0
	end
	return math.floor((1 - (tonumber(bundle.price) or 0) / single) * 100 + 0.5)
end

local function bundleRow(card: Instance, charge: any, coins: number, actions: any, order: number)
	local bundles = charge.bundles or {}
	if #bundles == 0 then
		return
	end
	local row = Ui.row(card, order, 44)
	local width = UDim2.new(1 / #bundles, -5, 1, 0)
	for _, bundle in bundles do
		local amount = tonumber(bundle.amount) or 1
		local price = tonumber(bundle.price) or 0
		local off = percentOff(charge, bundle)
		local unit = price / math.max(amount, 1)
		local text = `x{amount} · 💰 {Ui.formatCoins(price)}`
		if off > 0 then
			text ..= `\n{Ui.formatRate(unit)} cada (−{off}%)`
		end
		local kind = if coins >= price
			then (if amount >= 50 then "primary" else "normal")
			else "disabled"
		Ui.button(row, text, kind, width, function()
			actions.buyCharge(tostring(charge.id), amount)
		end).TextSize =
			13
	end
end

local function chargeCard(
	body: Instance,
	charge: any,
	order: number,
	coins: number,
	playerLevel: number,
	actions: any
)
	local card = Ui.card(body, tostring(charge.id), order)
	local chargeId = tostring(charge.id)
	local owned = tonumber(charge.owned) or 0
	local tag = if charge.coinBase == true then "💰 MOEDAS" else "💎 PREMIUM"
	local title = Ui.label(
		card,
		`{tag} · {tostring(charge.displayName)} · você tem {owned}`,
		15,
		if charge.coinBase == true then Ui.COLORS.warn else Ui.COLORS.premium
	)
	title.Font = Enum.Font.GothamBold
	title.LayoutOrder = 1
	local lines = { `Chance de captura x{Ui.formatRate(tonumber(charge.multiplier) or 1)}.` }
	if type(charge.auraName) == "string" and charge.auraName ~= "" then
		table.insert(lines, `Grava a aura {charge.auraName} no slime capturado (só visual).`)
	end
	if charge.isPremium == true then
		table.insert(
			lines,
			"Premium: vem de pacotes Robux (Loja), chefes, missões e treinadores. As que você tem funcionam em qualquer nível."
		)
	end
	Ui.paragraph(card, table.concat(lines, " "), 13, Ui.COLORS.muted).LayoutOrder = 2

	local needed = tonumber(charge.requiredLevel) or 1
	if (tonumber(charge.softCost) or 0) > 0 then
		if playerLevel < needed then
			Ui.label(
				card,
				`🔒 Compra com moedas a partir do nível {needed} (você é nível {playerLevel}).`,
				13,
				Ui.COLORS.muted
			).LayoutOrder =
				3
		else
			bundleRow(card, charge, coins, actions, 3)
		end
	end
	local row = Ui.row(card, 4, 32)
	local selected = actions.getSelectedCharge() == chargeId
	Ui.button(
		row,
		if selected then `✔ {SHORT[chargeId] or chargeId} na pistola` else "Usar na pistola",
		if selected then "primary" elseif owned > 0 then "normal" else "disabled",
		UDim2.new(0.5, -3, 1, 0),
		function()
			if owned > 0 then
				actions.selectCharge(chargeId)
			end
		end
	)
	if charge.isPremium == true then
		Ui.button(row, "💎 Pacotes Robux (Loja)", "premium", UDim2.new(0.5, -3, 1, 0), function()
			actions.openPanel("loja")
		end)
	end
end

-- Texto do total (usado pelo Hud nas atualizações só de moedas).
function ChargeShopPanel.coinsText(coins: number): string
	return `Você tem 💰 {Ui.formatCoins(coins)} moedas`
end

function ChargeShopPanel.render(body: Instance, state: any, actions: any)
	local coins = tonumber(state.coins) or 0
	local playerLevel = tonumber(state.level and state.level.level) or 1
	local shop = state.chargeShop or {}

	local intro = Ui.card(body, "Intro", 1)
	local head = Ui.label(intro, ChargeShopPanel.coinsText(coins), 17, Ui.COLORS.warn)
	head.Font = Enum.Font.GothamBold
	-- Rodada 17 (P8): o Hud atualiza este total a cada moeda (sem redesenhar).
	head.Name = "MoedasMercado"
	Ui.paragraph(
		intro,
		"Cada aspiração gasta 1 carga (soltar antes não gasta). As cargas 💰 de MOEDAS são a base da caça: pacotes maiores saem mais baratos. As 💎 PREMIUM gravam aura e têm mais chance.",
		13,
		Ui.COLORS.muted
	)
	Ui.paragraph(
		intro,
		'Este vendedor fica no laboratório e em todo ponto de viagem ✈. Na luta, o botão "Comprar mais" aparece quando a carga acaba.',
		12,
		Ui.COLORS.muted
	)

	-- Nunca travado: sem cargas e sem moedas.
	if shop.rescueReady == true then
		local rescue = Ui.card(body, "Gratis", 2)
		Ui.paragraph(
			rescue,
			"Sem cargas e sem moedas? Pegue Cargas Básicas grátis para continuar caçando.",
			14,
			Ui.COLORS.accent
		)
		Ui.button(
			rescue,
			`🎁 Pegar {tonumber(shop.rescueAmount) or 0} Cargas Básicas grátis`,
			"primary",
			UDim2.new(1, 0, 0, 38),
			function()
				actions.buyCharge("gratis")
			end
		)
	elseif (tonumber(shop.rescueCooldown) or 0) > 0 then
		local rescue = Ui.card(body, "Gratis", 2)
		local endsAt = os.clock() + (tonumber(shop.rescueCooldown) or 0)
		local function text(): string
			return `Cargas grátis de novo em {math.max(0, math.ceil(endsAt - os.clock()))} s. Enquanto isso: venda um slime no Comprador ou resgate uma missão.`
		end
		local note = Ui.paragraph(rescue, text(), 13, Ui.COLORS.muted)
		-- Rodada 15: o contador ficava parado no valor da hora em que o painel
		-- abriu. Agora anda e, no fim, vira o botão (o servidor confere a regra).
		task.spawn(function()
			while note.Parent ~= nil and os.clock() < endsAt do
				note.Text = text()
				task.wait(1)
			end
			if note.Parent ~= nil then
				note:Destroy()
				Ui.button(
					rescue,
					"🎁 Pegar Cargas Básicas grátis",
					"primary",
					UDim2.new(1, 0, 0, 38),
					function()
						actions.buyCharge("gratis")
					end
				)
			end
		end)
	end

	local coinTitle = Ui.label(body, "💰 Cargas com moedas (base do jogo)", 15, Ui.COLORS.warn)
	coinTitle.Font = Enum.Font.GothamBold
	coinTitle.LayoutOrder = 3
	local order = 4
	for _, charge in state.charges or {} do
		if charge.coinBase == true then
			chargeCard(body, charge, order, coins, playerLevel, actions)
			order += 1
		end
	end
	local premiumTitle =
		Ui.label(body, "💎 Cargas premium (aura + mais chance)", 15, Ui.COLORS.premium)
	premiumTitle.Font = Enum.Font.GothamBold
	premiumTitle.LayoutOrder = 20
	order = 21
	for _, charge in state.charges or {} do
		if charge.coinBase ~= true then
			chargeCard(body, charge, order, coins, playerLevel, actions)
			order += 1
		end
	end
end

return ChargeShopPanel
