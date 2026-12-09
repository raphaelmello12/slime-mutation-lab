--!strict

-- Rodada 12: Lendário e Mítico selvagens no modelo "shiny". Puro (Lune).
-- Rodada 14: o sorteio agora acontece no RENASCIMENTO de cada slime derrotado
-- (WorldService.onWildDefeated) e o raro nasce para quem derrotou, sem dividir
-- pela lotação (crowdExponent = 0). O anti-azar fica em shared/RareHunt.
-- Não existe mais vaga fixa nem garantida de Lendário/Mítico. A cada slime
-- normal que nasce num bioma, há uma chance baixa de ele ser TROCADO por um
-- Lendário ou Mítico DAQUELE bioma (elemento principal ou secundário entre os
-- elementos do bioma), no mesmo ponto. Números em Config/Hunting.wildRare.
--
-- chance = base × sorte × lugar × evento ÷ lotação, com a sorte limitada ao teto
-- combinado da rodada 10 (LabUpgrades.luckCap) e a chance final limitada a
-- maxChance.
--   lotação = (jogadores no bioma)^crowdExponent. O aviso vai para todo mundo
--            no bioma; sem isto, 30 jogadores na Clareira veriam um Lendário a
--            cada ~40 min (tools/simulate_legendary). Com 0,7 cada jogador vê
--            mais ou menos o mesmo que sozinho, um pouco mais em bioma cheio.
--   sorte  = do jogador perto de quem o slime nasce (poções, passes, tônico,
--            Sorte do Servidor); sem jogador perto, só a Sorte do Servidor;
--   lugar  = canto escondido ×hiddenMult;
--   evento = multiplicador de super raro do evento global (meteoros etc.).
-- Os raros continuam marcados como "super raro" (captura, XP, animação e pity
-- próprios da rodada 11).

local WildRare = {}

local function rules(config: any): any
	return config.Hunting.wildRare or {}
end

WildRare.RARITIES = { "Mitico", "Lendario" }

-- Lendários/Míticos que podem nascer no bioma, por raridade.
function WildRare.pool(config: any, biome: any, rarityId: string): { string }
	local excluded: { [string]: boolean } = {}
	for _, slimeId in rules(config).excludeSlimeIds or {} do
		excluded[slimeId] = true
	end
	local elements: { [string]: boolean } = {}
	for _, elementId in biome.elementIds or {} do
		elements[elementId] = true
	end
	local list = {}
	for _, source in { config.Slimes, config.ApexSlimes or {} } do
		for _, slime in source do
			if
				slime.rarityId == rarityId
				and not excluded[slime.id]
				and (elements[slime.elementId] or elements[slime.secondaryElementId or ""])
			then
				table.insert(list, slime.id)
			end
		end
	end
	table.sort(list)
	return list
end

export type Options = {
	luck: number?,
	hidden: boolean?,
	eventMult: number?,
	-- Jogadores no bioma (1 se ninguém ou não informado).
	players: number?,
}

-- Chance por nascimento de cada raridade (já com os tetos).
function WildRare.chances(config: any, options: Options?): { [string]: number }
	local r = rules(config)
	local opts: any = options or {}
	local luckCap = (config.LabUpgrades or {}).luckCap or math.huge
	local luck = math.clamp(tonumber(opts.luck) or 1, 1, luckCap)
	local place = if opts.hidden == true then (r.hiddenMult or 1) else 1
	local event = math.max(0, tonumber(opts.eventMult) or 1)
	local players = math.max(1, math.floor(tonumber(opts.players) or 1))
	local crowd = players ^ (r.crowdExponent or 0)
	local result: { [string]: number } = {}
	for _, rarityId in WildRare.RARITIES do
		local base = (r.chance or {})[rarityId] or 0
		local cap = (r.maxChance or {})[rarityId] or 1
		result[rarityId] = math.clamp(base * luck * place * event / crowd, 0, cap)
	end
	return result
end

-- Sorteia a troca. Devolve (slimeId, rarityId) ou nil (fica o slime normal).
-- Raridade sem nenhum slime do bioma não sorteia.
function WildRare.roll(
	config: any,
	biome: any,
	rng: () -> number,
	options: Options?
): (string?, string?)
	local chances = WildRare.chances(config, options)
	local roll = rng()
	local acc = 0
	for _, rarityId in WildRare.RARITIES do
		acc += chances[rarityId]
		if roll < acc then
			local pool = WildRare.pool(config, biome, rarityId)
			if #pool == 0 then
				return nil, nil
			end
			local index = math.clamp(math.floor(rng() * #pool) + 1, 1, #pool)
			return pool[index], rarityId
		end
	end
	return nil, nil
end

-- Esperado de raros vistos por hora, para o simulador: `spawnsPerHour` no bioma.
function WildRare.expectedPerHour(
	config: any,
	spawnsPerHour: number,
	options: Options?
): { [string]: number }
	local chances = WildRare.chances(config, options)
	return {
		Lendario = spawnsPerHour * chances.Lendario,
		Mitico = spawnsPerHour * chances.Mitico,
	}
end

return WildRare
