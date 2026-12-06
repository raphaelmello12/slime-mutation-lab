--!strict

-- Rodada 10 (5c): painel "Melhorias" — melhorias do laboratório (permanentes,
-- custo crescente) e Tônico de Sorte (consumível de moedas).

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local UpgradePanel = {}

function UpgradePanel.render(body: Instance, state: any, actions: any)
	local view = state.labUpgrades
	if type(view) ~= "table" then
		Ui.paragraph(body, "Melhorias indisponíveis.", 14, Ui.COLORS.muted)
		return
	end
	local coins = tonumber(state.coins) or 0
	local level = tonumber((state.level or {}).level) or 1

	local tonic = view.tonic
	if type(tonic) == "table" then
		local card = Ui.card(body, "Tonico", 0)
		Ui.label(card, `🍀 {tonic.displayName}`, 16, Ui.COLORS.accent).Font = Enum.Font.GothamBold
		Ui.paragraph(card, tostring(tonic.description), 13, Ui.COLORS.muted)
		if (tonumber(tonic.seconds) or 0) > 0 then
			Ui.label(
				card,
				`Ativo: {Ui.formatDuration(tonumber(tonic.seconds) or 0)}`,
				13,
				Ui.COLORS.warn
			)
		end
		local cost = tonumber(tonic.cost) or 0
		local locked = level < (tonumber(tonic.minLevel) or 0)
		local row = Ui.row(card, 10, 38)
		Ui.button(
			row,
			if locked
				then `Libera no nível {tostring(tonic.minLevel)}`
				else `Comprar por {Ui.formatCoins(cost)}`,
			if locked or coins < cost then "disabled" else "primary",
			UDim2.fromScale(1, 1),
			function()
				if not locked then
					actions.labUpgrade("tonic")
				end
			end
		)
	end

	for index, row in view.upgrades or {} do
		local card = Ui.card(body, tostring(row.id), index)
		Ui.label(
			card,
			`🔧 {row.displayName}  ·  nível {tostring(row.level)}/{tostring(row.maxLevel)}`,
			15,
			Ui.COLORS.accent
		).Font =
			Enum.Font.GothamBold
		Ui.paragraph(card, tostring(row.description), 13, Ui.COLORS.muted)
		Ui.label(card, `Agora: {tostring(row.effectText)}`, 13)
		local buttonRow = Ui.row(card, 10, 38)
		local cost = tonumber(row.cost)
		if cost == nil then
			Ui.button(
				buttonRow,
				"Nível máximo",
				"disabled",
				UDim2.fromScale(1, 1),
				function() end
			)
		elseif level < (tonumber(row.requiredLevel) or 0) then
			Ui.button(
				buttonRow,
				`Próximo nível no nível de jogador {tostring(row.requiredLevel)}`,
				"disabled",
				UDim2.fromScale(1, 1),
				function() end
			)
		else
			Ui.button(
				buttonRow,
				`Melhorar por {Ui.formatCoins(cost)}`,
				if coins >= cost then "primary" else "disabled",
				UDim2.fromScale(1, 1),
				function()
					if coins >= cost then
						actions.labUpgrade("upgrade", row.id)
					end
				end
			)
		end
	end
end

return UpgradePanel
