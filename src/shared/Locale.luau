--!strict

-- Textos da rodada 5 por chave (pt-BR é o idioma do jogo; en é a base para a
-- tradução). `Locale.t(chave, {nome = valor})` troca {nome} no texto.
-- Para traduzir de vez, exporte estas chaves para a Localization Table do
-- Creator Hub (ou troque `Locale.language`).

local Locale = {}

Locale.language = "pt"

local STRINGS: { [string]: { pt: string, en: string } } = {
	["menu.mutation"] = { pt = "Mutação", en = "Mutation" },
	["menu.trade"] = { pt = "Trocas", en = "Trades" },
	["menu.dex"] = { pt = "Slimedex", en = "Slimedex" },
	["panel.mutation"] = { pt = "Laboratório de Mutação", en = "Mutation Lab" },
	["panel.trade"] = { pt = "Trocas", en = "Trades" },
	["panel.dex"] = { pt = "Slimedex", en = "Slimedex" },
	["rename.button"] = { pt = "Nome", en = "Name" },
	["rename.title"] = { pt = "Apelido de {species}", en = "Nickname for {species}" },
	["rename.hint"] = {
		pt = "Até {max} letras. Os outros jogadores veem a versão filtrada. Deixe vazio para voltar ao nome da espécie.",
		en = "Up to {max} letters. Other players see the filtered version. Leave empty to use the species name.",
	},
	["rename.save"] = { pt = "Salvar", en = "Save" },
	["common.cancel"] = { pt = "Cancelar", en = "Cancel" },
	["flasks.collect"] = { pt = "Coletar {coins} moedas", en = "Collect {coins} coins" },
	["flasks.offline"] = {
		pt = "Seus frascos renderam {coins} moedas enquanto você estava fora!",
		en = "Your flasks made {coins} coins while you were away!",
	},
	["mutation.start"] = { pt = "Incubar ({cost} moedas)", en = "Incubate ({cost} coins)" },
	["mutation.collect"] = { pt = "Coletar ovo", en = "Collect egg" },
	["mutation.skip"] = { pt = "Pular com Robux", en = "Skip with Robux" },
	["mutation.useSkip"] = { pt = "Usar pulo guardado ({n})", en = "Use saved skip ({n})" },
	["trade.request"] = { pt = "Pedir troca", en = "Request trade" },
	["trade.accept"] = { pt = "Aceitar", en = "Accept" },
	["trade.decline"] = { pt = "Recusar", en = "Decline" },
	["trade.confirm"] = { pt = "Aceitar troca", en = "Accept trade" },
	["trade.unconfirm"] = { pt = "Desfazer aceite", en = "Undo accept" },
	["trade.cancel"] = { pt = "Cancelar troca", en = "Cancel trade" },
	["trade.rules"] = {
		pt = "Só moedas, slimes e materiais de chefe. Nunca Robux. Taxa de {fee}% das moedas some da economia. Slimes novos ficam {hours}h travados.",
		en = "Coins, slimes and boss materials only. Never Robux. A {fee}% coin fee is burned. New slimes are locked for {hours}h.",
	},
	["event.now"] = { pt = "EVENTO: {name} · {time}", en = "EVENT: {name} · {time}" },
	["event.next"] = {
		pt = "Próximo evento: {name} em {time}",
		en = "Next event: {name} in {time}",
	},
}

function Locale.t(key: string, args: { [string]: any }?): string
	local entry = STRINGS[key]
	local text = if entry == nil then key else (entry :: any)[Locale.language] or entry.pt
	if args ~= nil then
		text = string.gsub(text, "{(%w+)}", function(name: string): string
			local value = args[name]
			return if value ~= nil then tostring(value) else "{" .. name .. "}"
		end)
	end
	return text
end

-- Todas as chaves (o teste confere que toda chave tem pt e en).
function Locale.keys(): { [string]: { pt: string, en: string } }
	return STRINGS
end

return Locale
