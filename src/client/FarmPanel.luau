--!strict

-- Rodada 10 (parte 0, itens 5/5b): painel da Estação de Farm (Modo Laboratório).
-- Ligar/desligar, taxa atual, degraus por tempo contínuo e moedas da sessão.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local FarmPanel = {}

-- 1,25 → "1,25"; 2 → "2".
local function mult(value: number): string
	local text = string.format("%.2f", value):gsub("0+$", ""):gsub("%.$", "")
	return (text:gsub("%.", ","))
end

function FarmPanel.render(body: Instance, state: any, actions: any)
	local farm = state.farm
	if type(farm) ~= "table" then
		Ui.paragraph(body, "Estação de Farm indisponível.", 14, Ui.COLORS.muted)
		return
	end
	local intro = Ui.card(body, "Intro", 1)
	Ui.paragraph(
		intro,
		"Modo Laboratório: ligue e fique perto da estação. Você ganha moedas por minuto (além dos frascos) e não cai por inatividade. A taxa sobe quanto mais tempo seguido você fica; sair da estação ou do jogo zera.",
		14,
		Ui.COLORS.ink
	)
	Ui.paragraph(
		intro,
		`Rende bem menos que caçar: com a farm ligada os frascos rendem {math.floor(
			(tonumber(farm.flaskFactor) or 1) * 100 + 0.5
		)}% (parado), mais as moedas da estação. É para quando você precisa sair do teclado.`,
		13,
		Ui.COLORS.muted
	)

	local status = Ui.card(body, "Status", 2)
	local active = farm.active == true
	local header = Ui.label(
		status,
		if active then "🟢 Farm ligada" else "⚪ Farm desligada",
		18,
		if active then Ui.COLORS.accent else Ui.COLORS.muted
	)
	header.Font = Enum.Font.GothamBold
	Ui.label(
		status,
		`Agora: {Ui.formatRate(tonumber(farm.perMinute) or 0)} moedas/min (com seus bônus)`,
		14
	)
	Ui.label(
		status,
		`Nesta sessão: {Ui.formatCoins(tonumber(farm.session) or 0)} moedas`,
		15,
		Ui.COLORS.warn
	)
	if active then
		local nextIn = tonumber(farm.nextTierIn)
		Ui.label(
			status,
			`Tempo seguido: {Ui.formatDuration((tonumber(farm.minutes) or 0) * 60)}`
				.. (
					if nextIn ~= nil
						then `  ·  próximo degrau em {Ui.formatDuration(nextIn * 60)}`
						else "  ·  degrau máximo"
				),
			13,
			Ui.COLORS.muted
		)
	end
	local left = tonumber(farm.secondsLeftToday) or 0
	Ui.label(
		status,
		`Hoje ainda rende {Ui.formatDuration(left)} (teto de {tostring(farm.maxHoursPerDay or 8)} h por dia)`,
		13,
		Ui.COLORS.muted
	)
	local row = Ui.row(status, 10, 40)
	if active then
		Ui.button(row, "Desligar", "danger", UDim2.fromScale(1, 1), function()
			actions.farm("stop")
		end)
	else
		Ui.button(
			row,
			if left > 0 then "Ligar farm" else "Volta amanhã",
			if left > 0 then "primary" else "disabled",
			UDim2.fromScale(1, 1),
			function()
				if left > 0 then
					actions.farm("start")
				end
			end
		)
	end

	local tiers = Ui.card(body, "Degraus", 3)
	Ui.label(tiers, "Degraus por tempo seguido", 15, Ui.COLORS.accent).Font = Enum.Font.GothamBold
	for index, tier in farm.tiers or {} do
		local current = active and index == farm.tier
		Ui.label(
			tiers,
			`{if current then "▶ " else "   "}{tostring(tier.minutes)} min: x{mult(
				tonumber(tier.mult) or 1
			)} ({Ui.formatRate((tonumber(farm.basePerMinute) or 0) * (tonumber(tier.mult) or 1))}/min base)`,
			13,
			if current then Ui.COLORS.warn else Ui.COLORS.muted
		)
	end
	Ui.paragraph(
		tiers,
		`Fique a até {tostring(farm.radius or 14)} studs da estação. Se ficar parado perto de 17 min, o jogo reconecta você sozinho (regra de inatividade do Roblox) e a farm continua.`,
		12,
		Ui.COLORS.muted
	)
end

return FarmPanel
