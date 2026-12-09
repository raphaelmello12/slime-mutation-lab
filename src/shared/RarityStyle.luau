--!strict

-- Rodada 8: raridade genérica (slimes, ovos, cosméticos, itens). Puro, roda no
-- Lune. Junta Config/Rarities (id, nome, peso, ordem, cor) com
-- Config/RarityStyle (gradiente, animação, anúncio).

local RarityStyle = {}

local FALLBACK = {
	gradient = { { 200, 200, 200 }, { 120, 120, 120 } },
	text = { 255, 255, 255 },
	stroke = { 40, 40, 40 },
	hatch = {
		seconds = 2,
		shakes = 3,
		cracks = 2,
		particles = 10,
		rays = 0,
		flash = { 255, 255, 255 },
		rainbow = false,
		stars = false,
		soundKey = "choca",
		music = false,
	},
}

-- Tudo de uma raridade num só lugar. Id desconhecido = estilo neutro (nunca erro).
function RarityStyle.get(config: any, rarityId: string): any
	local rarity = config.raritiesById[rarityId]
	local styles = if type(config.RarityStyle) == "table" then config.RarityStyle.byRarity else nil
	local style = if type(styles) == "table" then styles[rarityId] else nil
	style = style or FALLBACK
	return {
		id = rarityId,
		displayName = if rarity ~= nil then rarity.displayName else rarityId,
		order = if rarity ~= nil then rarity.order else 0,
		weight = if rarity ~= nil then rarity.weight else 0,
		color = if rarity ~= nil then rarity.color else { 255, 255, 255 },
		gradient = style.gradient,
		text = style.text,
		stroke = style.stroke,
		hatch = style.hatch,
	}
end

function RarityStyle.order(config: any, rarityId: string?): number
	local rarity = if rarityId ~= nil then config.raritiesById[rarityId] else nil
	return if rarity ~= nil then rarity.order else 0
end

-- true se `rarityId` é `minId` ou melhor.
function RarityStyle.atLeast(config: any, rarityId: string?, minId: string): boolean
	return RarityStyle.order(config, rarityId) >= RarityStyle.order(config, minId)
end

-- Raridades em ordem crescente (ids).
function RarityStyle.ids(config: any): { string }
	local list = {}
	for _, rarity in config.Rarities do
		table.insert(list, rarity)
	end
	table.sort(list, function(a, b)
		return a.order < b.order
	end)
	local ids = {}
	for _, rarity in list do
		table.insert(ids, rarity.id)
	end
	return ids
end

-- Id da raridade com a ordem pedida (1 = Comum ... 6 = Mítico), com teto/piso.
function RarityStyle.byOrder(config: any, order: number): string
	local ids = RarityStyle.ids(config)
	return ids[math.clamp(math.floor(order), 1, #ids)]
end

-- Nível do anúncio: "banner", "chat" ou nil.
-- special = super raro ou canto escondido (banner com `bannerSpecial`).
function RarityStyle.announceLevel(config: any, rarityId: string, special: boolean?): string?
	local rules = if type(config.RarityStyle) == "table" then config.RarityStyle.announce else nil
	if type(rules) ~= "table" then
		return nil
	end
	if special == true and rules.bannerSpecial == true then
		return "banner"
	end
	if RarityStyle.atLeast(config, rarityId, rules.bannerMin) then
		return "banner"
	end
	if RarityStyle.atLeast(config, rarityId, rules.chatMin) then
		return "chat"
	end
	return nil
end

return RarityStyle
