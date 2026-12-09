--!strict

-- Rodada 8: textos do Ateliê 2.0 (pt-BR + en). O Locale junta estas chaves às
-- dele. Nomes dos itens/temas/eventos saem da config do catálogo:
--   cosm.<id>          nome do item (pt = displayName, en = nameEn)
--   cosm.theme.<id>    tema
--   cosm.event.<id>    evento sazonal
--   cosm.bundle.<id>   pacote

local function loadConfig(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require((script.Parent :: any).Config[name])
	end
	return (require :: any)("./Config/" .. name)
end

local STRINGS: { [string]: { pt: string, en: string } } = {
	["atelier.intro"] = {
		pt = "Só visual: zero efeito em Poder, renda, captura ou luta. Todos veem o que você usa.",
		en = "Cosmetic only: no effect on Power, income, capture or battles. Everyone sees what you wear.",
	},
	["atelier.tab.daily"] = { pt = "Loja do Dia", en = "Daily Shop" },
	["atelier.tab.featured"] = { pt = "Destaques", en = "Featured" },
	["atelier.tab.bundles"] = { pt = "Pacotes", en = "Bundles" },
	["atelier.tab.wardrobe"] = { pt = "Guarda-roupa", en = "Wardrobe" },
	["atelier.tab.sets"] = { pt = "Conjuntos", en = "Outfits" },
	["atelier.resetIn"] = {
		pt = "Troca em {time} (meia-noite UTC)",
		en = "Refreshes in {time} (UTC midnight)",
	},
	["atelier.dailyDiscount"] = { pt = "-{pct}% só hoje", en = "-{pct}% today only" },
	["atelier.weekTheme"] = { pt = "Tema da semana: {theme}", en = "Theme of the week: {theme}" },
	["atelier.weekIn"] = { pt = "Troca em {time}", en = "Changes in {time}" },
	["atelier.eventOn"] = { pt = "Evento: {name}", en = "Event: {name}" },
	["atelier.noEvent"] = {
		pt = "Nenhum evento agora. Itens sazonais voltam todo ano na sua época.",
		en = "No event right now. Seasonal items come back every year.",
	},
	["atelier.preview"] = { pt = "Prévia", en = "Preview" },
	["atelier.previewSlime"] = { pt = "No slime", en = "On slime" },
	["atelier.previewChar"] = { pt = "No personagem", en = "On character" },
	["atelier.tryOn"] = { pt = "Provar", en = "Try on" },
	["atelier.trying"] = { pt = "Provando", en = "Trying" },
	["atelier.clearTry"] = { pt = "Tirar prova", en = "Clear try-on" },
	["atelier.buyCoins"] = { pt = "{price} moedas", en = "{price} coins" },
	["atelier.buyRobux"] = { pt = "{robux} Robux", en = "{robux} Robux" },
	["atelier.equip"] = { pt = "Equipar", en = "Equip" },
	["atelier.unequip"] = { pt = "Tirar", en = "Remove" },
	["atelier.owned"] = { pt = "SEU", en = "OWNED" },
	["atelier.equipped"] = { pt = "EQUIPADO", en = "EQUIPPED" },
	["atelier.offSeason"] = { pt = "Fora de temporada", en = "Out of season" },
	["atelier.howToGet"] = { pt = "Como ganhar: {text}", en = "How to get: {text}" },
	["atelier.filterAll"] = { pt = "Todos", en = "All" },
	["atelier.filterTheme"] = { pt = "Tema: {name}", en = "Theme: {name}" },
	["atelier.filterSlot"] = { pt = "Lugar: {name}", en = "Slot: {name}" },
	["atelier.filterOwned"] = { pt = "Só os meus", en = "Owned only" },
	["atelier.kindSlime"] = { pt = "Slime", en = "Slime" },
	["atelier.kindOutfit"] = { pt = "Personagem", en = "Character" },
	["atelier.page"] = { pt = "Página {page}/{pages}", en = "Page {page}/{pages}" },
	["atelier.hideOutfit"] = { pt = "Esconder meu traje", en = "Hide my outfit" },
	["atelier.showOutfit"] = { pt = "Mostrar meu traje", en = "Show my outfit" },
	["atelier.set"] = { pt = "Conjunto {n}", en = "Outfit {n}" },
	["atelier.setEmpty"] = { pt = "(vazio)", en = "(empty)" },
	["atelier.setSave"] = { pt = "Salvar o atual", en = "Save current" },
	["atelier.setApply"] = { pt = "Vestir", en = "Wear" },
	["atelier.setDelete"] = { pt = "Apagar", en = "Delete" },
	["atelier.setsHint"] = {
		pt = "Guarda o traje do personagem e o visual do slime escolhido. Vestir usa só o que você ainda tem.",
		en = "Saves your character outfit and the chosen slime's look. Wearing uses only items you still own.",
	},
	["atelier.bundleSave"] = { pt = "Economize {pct}%", en = "Save {pct}%" },
	["atelier.bundleOwned"] = {
		pt = "Você já tem {owned} de {total}",
		en = "You own {owned} of {total}",
	},
	["atelier.bundleCoins"] = {
		pt = "Comprar o que falta: {price} moedas",
		en = "Buy the rest: {price} coins",
	},
	["atelier.alsoCoins"] = {
		pt = "Todo item de Robux também sai com moedas.",
		en = "Every Robux item can also be bought with coins.",
	},
	["atelier.studioSim"] = { pt = "Simular (Studio)", en = "Simulate (Studio)" },
	["atelier.chooseSlime"] = { pt = "Slime:", en = "Slime:" },
	["atelier.noSlime"] = { pt = "Você ainda não tem slimes.", en = "You have no slimes yet." },
	["atelier.gunHint"] = {
		pt = "Skin da Pistola de Vácuo: aparece na sua pistola para todos.",
		en = "Vacuum Gun skin: shows on your gun for everyone.",
	},
	["atelier.slot.cabeca"] = { pt = "Cabeça", en = "Head" },
	["atelier.slot.rosto"] = { pt = "Rosto", en = "Face" },
	["atelier.slot.costas"] = { pt = "Costas", en = "Back" },
	["atelier.slot.corpo"] = { pt = "Corpo", en = "Body" },
	["atelier.slot.rastro"] = { pt = "Rastro", en = "Trail" },
	["atelier.slot.efeito"] = { pt = "Efeito", en = "Effect" },
	["atelier.slot.chapeu"] = { pt = "Chapéu", en = "Hat" },
	["atelier.slot.oculos"] = { pt = "Óculos", en = "Glasses" },
	["atelier.slot.roupa"] = { pt = "Roupa", en = "Clothes" },
	["atelier.slot.mochila"] = { pt = "Mochila", en = "Backpack" },
	["atelier.slot.luvas"] = { pt = "Luvas", en = "Gloves" },
	["atelier.slot.pistola"] = { pt = "Pistola", en = "Gun" },
	["rarity.Comum"] = { pt = "Comum", en = "Common" },
	["rarity.Incomum"] = { pt = "Incomum", en = "Uncommon" },
	["rarity.Raro"] = { pt = "Raro", en = "Rare" },
	["rarity.Epico"] = { pt = "Épico", en = "Epic" },
	["rarity.Lendario"] = { pt = "Lendário", en = "Legendary" },
	["rarity.Mitico"] = { pt = "Mítico", en = "Mythic" },
}

local catalog = loadConfig("CosmeticCatalog")
for _, list in { catalog.slimeItems, catalog.outfits } do
	for _, item in list do
		STRINGS[`cosm.{item.id}`] = { pt = item.displayName, en = item.nameEn or item.displayName }
	end
end
for _, theme in catalog.themes do
	STRINGS[`cosm.theme.{theme.id}`] =
		{ pt = theme.displayName, en = theme.nameEn or theme.displayName }
end
for _, event in catalog.events do
	STRINGS[`cosm.event.{event.id}`] =
		{ pt = event.displayName, en = event.nameEn or event.displayName }
end
for _, bundle in catalog.bundles do
	STRINGS[`cosm.bundle.{bundle.id}`] =
		{ pt = bundle.displayName, en = bundle.nameEn or bundle.displayName }
end

-- Itens antigos (rodadas 3–7) com nome em inglês.
local LEGACY_EN: { [string]: string } = {
	cartola = "Top Hat",
	laco_rosa = "Pink Bow",
	aureola = "Halo",
	coroa_dourada = "Golden Crown",
	chapeu_mago = "Wizard Hat",
	folhinha = "Little Leaf",
	oculos_redondos = "Round Glasses",
	bigode = "Fancy Mustache",
	oculos_estrela = "Star Glasses",
	capa_heroi = "Hero Cape",
	asas_morcego = "Bat Wings",
	asas_anjo = "Angel Wings",
	rastro_brilho = "Sparkle Trail",
	rastro_arcoiris = "Rainbow Trail",
	coroa_magma = "Magma Crown",
	chifres_magma = "Magma Horns",
	chapeu_vitoria_regia = "Water Lily Hat",
	elmo_cristal = "Crystal Helmet",
	armadura_pedra = "Stone Armor",
	coroa_slimedex = "Slimedex Crown",
	capa_constancia = "Streak Cape",
	faixa_vip = "VIP Band",
	gorro_natal = "Santa Hat",
	cachecol_natal = "Striped Scarf",
	chifre_rena = "Reindeer Antlers",
	sueter_natal = "Holiday Sweater",
	laco_natal = "Gift Bow",
	pisca_pisca = "String Lights",
	estrela_natal = "Tree Star",
	coroa_natalina = "Christmas Crown",
	manto_noel = "Christmas Cloak",
	rastro_neve = "Snow Trail",
}

for _, item in loadConfig("Cosmetics") do
	local english = LEGACY_EN[item.id]
	if english ~= nil then
		STRINGS[`cosm.{item.id}`] = { pt = item.displayName, en = english }
	end
end

return STRINGS
