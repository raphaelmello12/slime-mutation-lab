-- Gera docs/catalogo-cosmeticos.md a partir da Config (rodada 8).
-- `lune run tools/gen_cosmetic_catalog`
-- Rode de novo sempre que mudar Config/CosmeticCatalog, CatalogSlime ou CatalogOutfits.

local fs = require("@lune/fs")

local config = require("./load_config")
local catalog = config.CosmeticCatalog

local function md(text: any): string
	return (string.gsub(tostring(text or ""), "|", "\\|"))
end

local function fmt(value: number): string
	local text = tostring(math.floor(value))
	local out = ""
	while #text > 3 do
		out = "." .. string.sub(text, -3) .. out
		text = string.sub(text, 1, -4)
	end
	return text .. out
end

local function two(n: number): string
	return string.format("%02d", n)
end

local themeById: { [string]: any } = {}
for _, theme in catalog.themes do
	themeById[theme.id] = theme
end
local eventById: { [string]: any } = {}
for _, event in catalog.events do
	eventById[event.id] = event
end

local function eventText(event: any): string
	local when
	if event.window ~= nil then
		local s, f = event.window.start, event.window.finish
		when = `{two(s[2])}/{two(s[1])} a {two(f[2])}/{two(f[1])}`
	else
		when =
			`Páscoa {event.easter[1]} a Páscoa {event.easter[2] >= 0 and "+" or ""}{event.easter[2]} dias`
	end
	return `{event.displayName} ({when})`
end

local function seasonOf(item: any): string
	local theme = themeById[item.theme]
	if theme == nil or theme.eventId == nil then
		return "o ano todo"
	end
	local event = eventById[theme.eventId]
	return if event ~= nil then event.displayName else theme.eventId
end

local lines: { string } = {}
local function add(text: string?)
	table.insert(lines, text or "")
end

local slimeCount, outfitCount = #catalog.slimeItems, #catalog.outfits
add("# Catálogo de cosméticos (Ateliê 2.0)")
add()
add("> Arquivo gerado por `lune run tools/gen_cosmetic_catalog`. Não edite à mão:")
add(
	"> mude `src/shared/Config/CosmeticCatalog.luau`, `CatalogSlime.luau` ou `CatalogOutfits.luau` e gere de novo."
)
add()
add(`- {slimeCount} acessórios de slime (cabeça, rosto, costas, corpo, rastro, efeito)`)
add(`- {outfitCount} itens de traje do personagem e skins da Pistola de Vácuo`)
add(
	`- {#catalog.themes} temas, {#catalog.bundles} pacotes por tema, {#catalog.products} produtos Robux`
)
add("- Só visual: nenhum item muda Poder, renda, captura, sorte ou luta.")
add("- Regra de ouro: todo item tem preço em moedas. Robux é só um atalho.")
add()

add("## Eventos sazonais")
add()
add("As janelas voltam todo ano (UTC). Itens de evento só ficam à venda durante o evento.")
add()
add("| Evento | Quando | Ligado |")
add("|---|---|---|")
for _, event in catalog.events do
	add(
		`| {md(event.id)} | {md(eventText(event))} | {if event.enabled
			then "sim"
			else "não (preparado)"} |`
	)
end
add()
add(
	"Para testar no Studio: atributo `ForcarEventoCosmetico` no Workspace (ex.: `halloween,pascoa`)."
)
add()

add("## Preços por raridade")
add()
add("| Raridade | Moedas | Robux |")
add("|---|---|---|")
for _, rarity in config.Rarities do
	local coins = catalog.Pricing.coins[rarity.id]
	if coins ~= nil then
		local robux = catalog.Pricing.robux[rarity.id]
		add(
			`| {md(rarity.displayName or rarity.id)} | {fmt(coins)} | {if robux
				then tostring(robux)
				else "-"} |`
		)
	end
end
add()
add(
	`Loja do dia: {catalog.shop.dailyCount} itens, troca à meia-noite UTC, {math.floor(
		catalog.shop.dailyDiscount * 100 + 0.5
	)}% de desconto em moedas. Pacotes: {math.floor(catalog.shop.bundleDiscount * 100 + 0.5)}% de desconto.`
)
add()

local function itemTable(list: { any })
	add("| id | Nome | Tema | Lugar | Raridade | Moedas | Robux | Temporada |")
	add("|---|---|---|---|---|---|---|---|")
	for _, item in list do
		local theme = themeById[item.theme]
		add(
			`| {md(item.id)} | {md(item.displayName)} | {md(
				theme and theme.displayName or item.theme
			)} | {md(item.slot)} | {md(item.rarityId)} | {fmt(item.coins)} | {if item.robuxLabel
					> 0
				then tostring(item.robuxLabel)
				else "-"} | {md(seasonOf(item))} |`
		)
	end
	add()
end

add("## Acessórios de slime")
add()
itemTable(catalog.slimeItems)

add("## Trajes do personagem e skins da pistola")
add()
itemTable(catalog.outfits)

add("## Pacotes por tema")
add()
add("| Pacote | Tema | Itens | Valor cheio (moedas) | Robux | Produto |")
add("|---|---|---|---|---|---|")
for _, bundle in catalog.bundles do
	add(
		`| {md(bundle.displayName)} | {md(bundle.theme)} | {#bundle.itemIds} | {fmt(
			bundle.fullCoins
		)} | {bundle.robuxLabel} | {md(bundle.productKey)} |`
	)
end
add()

add("## Produtos de desenvolvedor para criar")
add()
add("Crie cada produto no Creator Hub (Monetização > Produtos de desenvolvedor) com o nome e o")
add("preço sugeridos e cole o id em `src/shared/Config/CosmeticProductIds.luau`")
add("(ex.: `cosm_coroa_real = 123456789,`). Enquanto o id for 0 o botão de Robux avisa que o")
add("produto ainda não foi criado. A entrega passa pelo ProcessReceipt (idempotente).")
add()
add("| Chave | Nome sugerido | Robux | Itens |")
add("|---|---|---|---|")
for _, product in catalog.products do
	local ids = product.cosmeticIds or {}
	local shown = if #ids > 4
		then table.concat({ ids[1], ids[2], ids[3] }, ", ") .. `, … (+{#ids - 3})`
		else table.concat(ids, ", ")
	add(`| {md(product.id)} | {md(product.displayName)} | {product.robuxLabel} | {md(shown)} |`)
end
add()

add("## Itens antigos (Config/Cosmetics)")
add()
add("| id | Nome | Lugar | Moedas | Robux | Descrição |")
add("|---|---|---|---|---|---|")
for _, item in config.Cosmetics do
	if item.catalog ~= true then
		local coins = tonumber(item.coins) or 0
		local robux = tonumber(item.robuxLabel) or 0
		add(
			`| {md(item.id)} | {md(item.displayName)} | {md(item.slot)} | {if coins > 0
				then fmt(coins)
				else "-"} | {if robux > 0 then tostring(robux) else "-"} | {md(item.description)} |`
		)
	end
end
add()

if not fs.isDir("docs") then
	fs.writeDir("docs")
end
fs.writeFile("docs/catalogo-cosmeticos.md", table.concat(lines, "\n"))
print(`docs/catalogo-cosmeticos.md: {slimeCount + outfitCount} itens, {#catalog.products} produtos`)
