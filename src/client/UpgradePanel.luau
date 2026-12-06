--!strict

-- Rodada 10 (5c): painel "Melhorias" — melhorias do laboratório (permanentes,
-- custo crescente) e Tônico de Sorte (consumível de moedas).
-- Rodada 12: cartão "Espaço para slimes" no topo (destino do botão "Aumentar
-- espaço") e as melhorias da pistola (Alcance e Aspiração rápida), com moedas.

local Ui = require(script.Parent:WaitForChild("Ui")) :: any

local GUN_EFFECT: { [string]: (any) -> string } = {
	range = function(gun: any): string
		return `Alcance atual: {math.floor((tonumber(gun.range) or 0) + 0.5)} studs`
	end,
	aspire = function(gun: any): string
		return `Tempo para aspirar: {string.format("%.1f", tonumber(gun.aspireSeconds) or 0)} s`
	end,
}

local function storageCard(body: Instance, state: any)
	local info = state.storage
	if type(info) ~= "table" then
		return
	end
	local card = Ui.card(body, "Espaco", -2)
	Ui.label(
		card,
		`🧪 Espaço para slimes: {info.used or 0}/{info.max or 0}`,
		16,
		Ui.COLORS.accent
	).Font =
		Enum.Font.GothamBold
	local nextText = if info.nextLevelSlot ~= nil
		then ` Próxima vaga grátis no nível {tostring(info.nextLevelSlot)}.`
		else ""
	Ui.paragraph(
		card,
		`Subir de nível dá vagas grátis (+{tostring(info.levelSlots or 0)} até agora).{nextText} `
			.. `A melhoria "Armazém Ampliado" abaixo dá mais vagas com moedas. `
			.. `Com o laboratório cheio, a captura vai para o Depósito ({info.depotUsed or 0}/{info.depotMax or 0}).`,
		13,
		Ui.COLORS.muted
	)
end

local function gunCards(body: Instance, state: any, actions: any, coins: number)
	local gun = state.gun
	if type(gun) ~= "table" then
		return
	end
	for index, row in gun.tracks or {} do
		local card = Ui.card(body, `Pistola_{row.id}`, 100 + index)
		Ui.label(
			card,
			`🔫 Pistola: {row.displayName}  ·  nível {tostring(row.level)}/{tostring(
				row.maxLevel
			)}`,
			15,
			Ui.COLORS.accent
		).Font =
			Enum.Font.GothamBold
		local effect = GUN_EFFECT[row.id]
		if effect ~= nil then
			Ui.label(card, effect(gun), 13)
		end
		local buttonRow = Ui.row(card, 10, 38)
		local cost = tonumber(row.cost) or 0
		local text, kind = `Melhorar por {Ui.formatCoins(cost)}`, "primary"
		if row.deny == "max" or cost <= 0 then
			text, kind = "Nível máximo", "disabled"
		elseif row.deny == "level" then
			text, kind =
				`Próximo nível no nível de jogador {tostring(row.levelNeeded)}`, "disabled"
		elseif coins < cost then
			kind = "disabled"
		end
		Ui.button(buttonRow, text, kind, UDim2.fromScale(1, 1), function()
			if kind ~= "disabled" then
				actions.upgradeGun(row.id)
			end
		end)
	end
end

local UpgradePanel = {}

function UpgradePanel.render(body: Instance, state: any, actions: any)
	local view = state.labUpgrades
	if type(view) ~= "table" then
		Ui.paragraph(body, "Melhorias indisponíveis.", 14, Ui.COLORS.muted)
		return
	end
	local coins = tonumber(state.coins) or 0
	local level = tonumber((state.level or {}).level) or 1
	storageCard(body, state)
	gunCards(body, state, actions, coins)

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
