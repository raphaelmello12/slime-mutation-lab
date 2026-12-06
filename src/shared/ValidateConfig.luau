--!strict

-- Checagens para a tabela que um designer edita. O servidor recusa subir com erro aqui.

local ValidateConfig = {}

-- Rodada 8: + corpo e efeito (catálogo completo em CosmeticShop.validate).
local SLOTS =
	{ cabeca = true, rosto = true, costas = true, corpo = true, rastro = true, efeito = true }
local SOURCES =
	{ loja = true, robux = true, chefe = true, drop = true, recompensa = true, evento = true }

local function problem(problems: { string }, message: string)
	table.insert(problems, message)
end

local function isPositiveNumber(value: any): boolean
	return type(value) == "number" and value == value and value > 0 and value < math.huge
end

function ValidateConfig.collect(config: any): { string }
	local problems: { string } = {}

	local function requireList(field: string)
		if type(config[field]) ~= "table" then
			problem(problems, `Config.{field} precisa ser uma lista`)
		end
	end

	requireList("Rarities")
	requireList("Mutations")
	requireList("Elements")
	requireList("Zones")
	requireList("Slimes")
	requireList("Eggs")
	if #problems > 0 then
		return problems
	end

	for _, rarity in config.Rarities do
		if not isPositiveNumber(rarity.weight) then
			problem(problems, `Raridade "{tostring(rarity.id)}" precisa de weight > 0`)
		end
		if type(rarity.luckExponent) ~= "number" then
			problem(problems, `Raridade "{tostring(rarity.id)}" precisa de luckExponent numérico`)
		end
		if type(rarity.statMultiplier) ~= "number" or rarity.statMultiplier < 1 then
			problem(problems, `Raridade "{tostring(rarity.id)}" precisa de statMultiplier >= 1`)
		end
		if
			type(rarity.captureBase) ~= "number"
			or rarity.captureBase <= 0
			or rarity.captureBase > 1
		then
			problem(problems, `Raridade "{tostring(rarity.id)}" precisa de captureBase em (0, 1]`)
		end
		if type(rarity.capturePity) ~= "number" or rarity.capturePity < 1 then
			problem(problems, `Raridade "{tostring(rarity.id)}" precisa de capturePity >= 1`)
		end
		if type(rarity.order) ~= "number" then
			problem(problems, `Raridade "{tostring(rarity.id)}" precisa de order`)
		end
		if type(rarity.hatchPity) ~= "number" or rarity.hatchPity < 0 then
			problem(problems, `Raridade "{tostring(rarity.id)}" precisa de hatchPity >= 0`)
		end
		if type(rarity.displayName) ~= "string" or rarity.displayName == "" then
			problem(problems, `Raridade "{tostring(rarity.id)}" sem displayName`)
		end
		local color = rarity.color
		if type(color) ~= "table" or #color ~= 3 then
			problem(problems, `Raridade "{tostring(rarity.id)}" precisa de color com 3 números`)
		else
			for _, channel in color do
				if type(channel) ~= "number" or channel < 0 or channel > 255 then
					problem(problems, `Cor inválida em "{tostring(rarity.id)}"`)
					break
				end
			end
		end
	end

	for _, mutation in config.Mutations do
		local chance = mutation.chance
		if type(chance) ~= "number" or chance <= 0 or chance > 1 then
			problem(problems, `Mutação "{tostring(mutation.id)}" precisa de chance em (0, 1]`)
		end
		if type(mutation.multiplier) ~= "number" or mutation.multiplier < 1 then
			problem(problems, `Mutação "{tostring(mutation.id)}" precisa de multiplier >= 1`)
		end
		if type(mutation.statMultiplier) ~= "number" or mutation.statMultiplier < 1 then
			problem(problems, `Mutação "{tostring(mutation.id)}" precisa de statMultiplier >= 1`)
		end
		if type(mutation.displayName) ~= "string" or mutation.displayName == "" then
			problem(problems, `Mutação "{tostring(mutation.id)}" sem displayName`)
		end
	end

	for _, element in config.Elements do
		if type(element.displayName) ~= "string" or element.displayName == "" then
			problem(problems, `Elemento "{tostring(element.id)}" sem displayName`)
		end
	end

	for _, zone in config.Zones do
		if type(zone.displayName) ~= "string" or zone.displayName == "" then
			problem(problems, `Zona "{tostring(zone.id)}" sem displayName`)
		end
		if type(zone.order) ~= "number" then
			problem(problems, `Zona "{tostring(zone.id)}" sem order numérico`)
		end
		if type(zone.rarityWeights) ~= "table" then
			problem(problems, `Zona "{tostring(zone.id)}" sem rarityWeights`)
		else
			for rarityId, weight in zone.rarityWeights do
				if config.raritiesById[rarityId] == nil then
					problem(
						problems,
						`Zona "{zone.id}" tem raridade desconhecida "{tostring(rarityId)}"`
					)
				end
				if type(weight) ~= "number" or weight < 0 then
					problem(
						problems,
						`Zona "{zone.id}" tem peso inválido em "{tostring(rarityId)}"`
					)
				end
			end
		end
	end

	for _, slime in config.Slimes do
		if config.elementsById[slime.elementId] == nil then
			problem(
				problems,
				`Slime "{slime.id}" usa elemento desconhecido "{tostring(slime.elementId)}"`
			)
		end
		if config.raritiesById[slime.rarityId] == nil then
			problem(
				problems,
				`Slime "{slime.id}" usa raridade desconhecida "{tostring(slime.rarityId)}"`
			)
		end
		if type(slime.baseIncome) ~= "number" or slime.baseIncome < 0 then
			problem(problems, `Slime "{slime.id}" precisa de baseIncome >= 0`)
		end
		local stats = slime.baseStats
		if type(stats) ~= "table" then
			problem(problems, `Slime "{slime.id}" precisa de baseStats`)
		else
			for _, statName in { "hp", "atk", "def", "spAtk", "spDef", "spd" } do
				if not isPositiveNumber(stats[statName]) then
					problem(problems, `Slime "{slime.id}" tem {statName} inválido`)
				end
			end
		end
		if type(slime.displayName) ~= "string" or slime.displayName == "" then
			problem(problems, `Slime "{slime.id}" sem displayName`)
		end
	end

	if #config.Eggs == 0 then
		problem(problems, "Cadastre pelo menos um ovo")
	end

	for _, egg in config.Eggs do
		if type(egg.displayName) ~= "string" or egg.displayName == "" then
			problem(problems, `Ovo "{tostring(egg.id)}" sem displayName`)
		end
		if type(egg.cost) ~= "number" or egg.cost < 0 then
			problem(problems, `Ovo "{tostring(egg.id)}" precisa de cost >= 0`)
		end
		if config.zonesById[egg.zoneId] == nil then
			problem(
				problems,
				`Ovo "{tostring(egg.id)}" usa zona desconhecida "{tostring(egg.zoneId)}"`
			)
		end
		if type(egg.loot) ~= "table" or #egg.loot == 0 then
			problem(problems, `Ovo "{tostring(egg.id)}" precisa de pelo menos um slime`)
		else
			for _, loot in egg.loot do
				if config.slimesById[loot.slimeId] == nil then
					problem(
						problems,
						`Ovo "{egg.id}" lista slime desconhecido "{tostring(loot.slimeId)}"`
					)
				end
				if not isPositiveNumber(loot.weight) then
					problem(
						problems,
						`Ovo "{egg.id}" tem weight inválido em "{tostring(loot.slimeId)}"`
					)
				end
			end
		end
	end

	if type(config.TypeChart) ~= "table" or type(config.TypeChart.chart) ~= "table" then
		problem(problems, "TypeChart ausente")
	else
		for attacker, row in config.TypeChart.chart do
			if config.elementsById[attacker] == nil then
				problem(problems, `TypeChart atacante desconhecido "{tostring(attacker)}"`)
			end
			if type(row) == "table" then
				for defender, multiplier in row do
					if config.elementsById[defender] == nil then
						problem(problems, `TypeChart defensor desconhecido "{tostring(defender)}"`)
					end
					if type(multiplier) ~= "number" or multiplier < 0 then
						problem(problems, `Multiplicador inválido {attacker} → {defender}`)
					end
				end
			end
		end
	end

	if type(config.Charges) ~= "table" then
		problem(problems, "Charges ausente")
	else
		for _, charge in config.Charges do
			if not isPositiveNumber(charge.multiplier) then
				problem(problems, `Carga "{tostring(charge.id)}" precisa de multiplier > 0`)
			end
			if charge.auraId ~= "" and config.aurasById[charge.auraId] == nil then
				problem(problems, `Carga "{tostring(charge.id)}" aponta aura desconhecida`)
			end
			if type(charge.softCost) ~= "number" or charge.softCost < 0 then
				problem(problems, `Carga "{tostring(charge.id)}" tem softCost inválido`)
			end
		end
	end

	if type(config.Gun) ~= "table" or type(config.Gun.bonusPerLevel) ~= "number" then
		problem(problems, "Gun.bonusPerLevel ausente")
	end
	if type(config.Showcase) ~= "table" or config.Showcase.maxSlots < config.Showcase.baseSlots then
		problem(problems, "Showcase.maxSlots precisa ser >= baseSlots")
	end

	if type(config.DevProducts) == "table" then
		local productIds: { [number]: boolean } = {}
		for _, product in config.DevProducts do
			-- Rodada 6: 0 = placeholder (ainda não criado no Creator Hub).
			local id = product.productId
			if type(id) ~= "number" or id < 0 or id ~= math.floor(id) then
				problem(problems, `Produto "{product.id}" precisa de productId inteiro >= 0`)
			elseif id > 0 then
				-- 0 = placeholder: não conta como repetido.
				if productIds[id] then
					problem(problems, `Produto "{product.id}" repete o productId {id}`)
				end
				productIds[id] = true
			end
			if
				type(product.luckBonus) == "number"
				and product.luckBonus > 0
				and not isPositiveNumber(product.durationSeconds)
			then
				problem(problems, `Produto "{product.id}" dá sorte sem durationSeconds`)
			end
			for _, grant in product.grants do
				if config.chargesById[grant.chargeId] == nil then
					problem(problems, `Produto "{product.id}" entrega carga desconhecida`)
				end
			end
		end
	end

	local eggSlimes: { [string]: boolean } = {}
	for _, egg in config.Eggs do
		if type(egg.loot) == "table" then
			for _, loot in egg.loot do
				if type(loot.slimeId) == "string" then
					eggSlimes[loot.slimeId] = true
				end
			end
		end
	end
	if eggSlimes["slime_fada_04"] == true then
		problem(problems, "slime_fada_04 é drop de chefe e não deve entrar em ovo")
	end

	ValidateConfig.round3(config, problems)
	ValidateConfig.round4(config, problems)
	ValidateConfig.round5(config, problems)
	ValidateConfig.round6(config, problems)
	ValidateConfig.round7(config, problems)
	ValidateConfig.round16(config, problems)

	return problems
end

-- Biomas, chefes, tutorial, cosméticos e auras de raridade (rodada 3).
function ValidateConfig.round3(config: any, problems: { string })
	local encounters = config.encountersById or {}
	local cosmetics = config.cosmeticsById or {}

	local capture = if type(config.Combat) == "table" then config.Combat.capture else nil
	if type(capture) ~= "table" then
		problem(problems, "Combat.capture ausente")
	else
		for _, field in { "hpFactorFull", "hpFactorLow", "stunnedFactor", "chanceCap" } do
			if not isPositiveNumber(capture[field]) then
				problem(problems, `Combat.capture.{field} precisa ser > 0`)
			end
		end
		if
			isPositiveNumber(capture.hpFactorFull)
			and isPositiveNumber(capture.hpFactorLow)
			and isPositiveNumber(capture.stunnedFactor)
			and not (
				capture.hpFactorFull <= capture.hpFactorLow
				and capture.hpFactorLow <= capture.stunnedFactor
			)
		then
			problem(problems, "Captura: HP cheio <= HP baixo <= atordoado")
		end
	end

	for _, encounter in config.Encounters or {} do
		local id = tostring(encounter.id)
		if encounter.kind == "wild" then
			if type(encounter.slimePool) ~= "table" or #encounter.slimePool == 0 then
				problem(problems, `Encontro "{id}" sem slimePool`)
			else
				for _, entry in encounter.slimePool do
					if config.slimesById[entry.slimeId] == nil then
						problem(problems, `Encontro "{id}" com slime desconhecido`)
					end
					if not isPositiveNumber(entry.weight) then
						problem(problems, `Encontro "{id}" com peso inválido`)
					end
				end
			end
		elseif encounter.kind == "boss" then
			local boss = encounter.boss
			if type(boss) ~= "table" then
				problem(problems, `Chefe "{id}" sem bloco boss`)
			else
				if not isPositiveNumber(boss.scale) then
					problem(problems, `Chefe "{id}" sem scale`)
				end
				if not isPositiveNumber(boss.respawnSeconds) then
					problem(problems, `Chefe "{id}" sem respawnSeconds`)
				end
				for _, accessory in boss.accessories or {} do
					if cosmetics[accessory] == nil then
						problem(problems, `Chefe "{id}" usa acessório desconhecido "{accessory}"`)
					end
				end
			end
		end
		for _, drop in encounter.drops or {} do
			if drop.kind == "charge" and config.chargesById[drop.chargeId or ""] == nil then
				problem(problems, `Drop "{drop.id}" com carga desconhecida`)
			end
			if drop.kind == "cosmetic" and cosmetics[drop.cosmeticId or ""] == nil then
				problem(problems, `Drop "{drop.id}" com cosmético desconhecido`)
			end
			if drop.kind == "slime" and config.slimesById[drop.slimeId or ""] == nil then
				problem(problems, `Drop "{drop.id}" com slime desconhecido`)
			end
			if drop.kind == "material" and type(drop.materialId) ~= "string" then
				problem(problems, `Drop "{drop.id}" sem materialId`)
			end
		end
	end

	local hunting = config.Hunting
	if type(hunting) == "table" and type(hunting.biomes) == "table" then
		for _, biome in hunting.biomes do
			local wild = encounters[biome.encounterId]
			if wild == nil or wild.kind ~= "wild" or wild.zoneId ~= biome.id then
				problem(problems, `Bioma "{biome.id}" precisa de um encontro wild da mesma zona`)
			end
			if biome.bossEncounterId ~= "" then
				local boss = encounters[biome.bossEncounterId]
				if boss == nil or boss.kind ~= "boss" or boss.zoneId ~= biome.id then
					problem(problems, `Bioma "{biome.id}" aponta chefe inválido`)
				end
			end
			for _, elementId in biome.elementIds do
				if config.elementsById[elementId] == nil then
					problem(problems, `Bioma "{biome.id}" com elemento desconhecido`)
				end
			end
		end
		local superRare = hunting.superRare
		if
			type(superRare) ~= "table"
			or type(superRare.spawnChance) ~= "number"
			or superRare.spawnChance < 0
			or superRare.spawnChance > 0.05
		then
			problem(problems, "Hunting.superRare.spawnChance precisa estar entre 0 e 5%")
		end
	end

	local tutorial = config.Tutorial
	if type(tutorial) == "table" and type(tutorial.choices) == "table" then
		for _, choice in tutorial.choices do
			local slime = config.slimesById[choice.slimeId]
			if slime == nil or slime.rarityId ~= "Comum" or slime.elementId ~= choice.elementId then
				problem(
					problems,
					`Tutorial: "{choice.slimeId}" precisa ser Comum de {choice.elementId}`
				)
			end
		end
		-- Rodada 15: as escalas da ajuda de iniciante só podem enfraquecer o selvagem.
		local first = tutorial.firstCapture
		if type(first) == "table" then
			for _, key in { "assist", "assistLater" } do
				for rarityId, scales in first[key] or {} do
					for _, field in { "hpScale", "damageScale" } do
						local value = scales[field]
						if type(value) ~= "number" or not (value > 0 and value <= 1) then
							problem(
								problems,
								`Tutorial.firstCapture.{key}.{rarityId}.{field} precisa estar em (0, 1]`
							)
						end
					end
				end
			end
		end
	end

	for _, aura in config.RarityAuras or {} do
		if config.raritiesById[aura.rarityId] == nil then
			problem(problems, `Aura de raridade "{aura.id}" com raridade desconhecida`)
		end
	end

	local productCosmetics: { [string]: string } = {}
	for _, product in config.DevProducts or {} do
		for _, cosmeticId in product.cosmeticIds or {} do
			local item = cosmetics[cosmeticId]
			if item == nil then
				problem(problems, `Produto "{product.id}" entrega cosmético desconhecido`)
			elseif item.source == "chefe" or item.source == "drop" then
				problem(problems, `Produto "{product.id}" vende "{cosmeticId}", que é só de jogo`)
			end
			productCosmetics[cosmeticId] = product.id
		end
	end
	for _, item in config.Cosmetics or {} do
		local id = tostring(item.id)
		if not SLOTS[item.slot] then
			problem(problems, `Cosmético "{id}" com slot inválido`)
		end
		if not SOURCES[item.source] then
			problem(problems, `Cosmético "{id}" com source inválido`)
		end
		if item.source == "loja" and not isPositiveNumber(item.coins) then
			problem(problems, `Cosmético "{id}" da loja precisa de coins > 0`)
		end
		if item.source == "robux" then
			local product = config.devProductsById[item.productKey]
			if product == nil or productCosmetics[id] == nil then
				problem(
					problems,
					`Cosmético "{id}" precisa de um Developer Product que o entregue`
				)
			end
		end
		if item.slot == "rastro" and type(item.trail) ~= "table" then
			problem(problems, `Cosmético "{id}" de rastro sem trail`)
		end
	end
end

-- Golpes, tabela de tipos (matriz) e fusão (rodada 4).
local EFFECT_TYPES = { buff = true, debuff = true, shield = true, heal = true, status = true }
local STATS = { atk = true, def = true, spAtk = true, spDef = true, spd = true }
local CHART_VALUES = { [0] = true, [0.5] = true, [1] = true, [2] = true }

function ValidateConfig.round4(config: any, problems: { string })
	local skills = config.Skills
	if type(skills) == "table" and type(skills.list) == "table" then
		for _, element in config.Elements do
			local kit = config.skillsByElement and config.skillsByElement[element.id] or nil
			for _, kind in { "basic", "strong", "utility" } do
				if kit == nil or kit[kind] == nil then
					problem(problems, `Elemento "{element.id}" sem golpe "{kind}"`)
				end
			end
		end
		for _, skill in skills.list do
			local id = tostring(skill.id)
			if config.elementsById[skill.elementId] == nil then
				problem(problems, `Golpe "{id}" com elemento desconhecido`)
			end
			if type(skill.power) ~= "number" or skill.power < 0 then
				problem(problems, `Golpe "{id}" precisa de power >= 0`)
			end
			if skill.kind ~= "utility" and not isPositiveNumber(skill.power) then
				problem(problems, `Golpe de ataque "{id}" precisa de power > 0`)
			end
			if type(skill.cooldown) ~= "number" or skill.cooldown < 0 then
				problem(problems, `Golpe "{id}" precisa de cooldown >= 0`)
			end
			if skill.kind == "strong" and skill.cooldown < 1 then
				problem(problems, `Golpe forte "{id}" precisa de recarga`)
			end
			local effect = skill.effect
			if skill.kind == "utility" and effect == nil then
				problem(problems, `Golpe de suporte "{id}" precisa de effect`)
			end
			if effect ~= nil then
				if not EFFECT_TYPES[effect.type] then
					problem(problems, `Golpe "{id}" com effect.type inválido`)
				end
				if
					(effect.type == "buff" or effect.type == "debuff") and not STATS[effect.stat]
				then
					problem(problems, `Golpe "{id}" com stat inválido`)
				end
				if effect.type == "status" and skills.statuses[effect.status] == nil then
					problem(problems, `Golpe "{id}" com status desconhecido`)
				end
				if effect.type ~= "status" and not isPositiveNumber(effect.amount) then
					problem(problems, `Golpe "{id}" precisa de effect.amount > 0`)
				end
			end
		end
	end

	local chart = config.TypeChart
	if type(chart) == "table" and type(chart.matrix) == "table" then
		local order = chart.order or {}
		if #order ~= #config.Elements then
			problem(problems, "TypeChart.order precisa listar todos os elementos")
		end
		for index, elementId in order do
			if config.elementsById[elementId] == nil then
				problem(problems, `TypeChart.order tem elemento desconhecido "{elementId}"`)
			end
			local row = chart.matrix[index]
			if type(row) ~= "table" or #row ~= #order then
				problem(problems, `TypeChart.matrix linha {index} com tamanho errado`)
			else
				for _, value in row do
					if not CHART_VALUES[value] then
						problem(problems, `TypeChart.matrix linha {index} com valor {value}`)
					end
				end
			end
		end
	end

	local fusion = config.Fusion
	if type(fusion) == "table" and type(fusion.byRarity) == "table" then
		local highest = 0
		for _, rarity in config.Rarities do
			local entry = fusion.byRarity[rarity.id]
			if entry == nil then
				problem(problems, `Fusion.byRarity sem "{rarity.id}"`)
			else
				if not isPositiveNumber(entry.baseCost) then
					problem(problems, `Fusion "{rarity.id}" precisa de baseCost > 0`)
				end
				if not isPositiveNumber(entry.statPerStar) then
					problem(problems, `Fusion "{rarity.id}" precisa de statPerStar > 0`)
				end
				highest = math.max(highest, (entry.baseCost or 0) * (fusion.maxStars or 5))
			end
		end
		local previous = 0
		for _, bracket in fusion.robuxBrackets or {} do
			if not isPositiveNumber(bracket.maxCoins) or bracket.maxCoins <= previous then
				problem(problems, `Faixa de fusão "{bracket.id}" fora de ordem`)
			end
			previous = bracket.maxCoins or previous
			local product = config.devProductsById[bracket.productKey]
			if product == nil or product.fusionCredit ~= bracket.id then
				problem(problems, `Faixa de fusão "{bracket.id}" sem produto que a credite`)
			end
		end
		if previous < highest then
			problem(problems, `A maior faixa de fusão ({previous}) não cobre {highest} moedas`)
		end
	end
end

-- Nomes, mutantes, incubadora, trocas, frascos e eventos (rodada 5).
function ValidateConfig.round5(config: any, problems: { string })
	local names: { [string]: string } = {}
	for _, slime in config.AllSlimes or config.Slimes do
		local name = if type(slime.displayName) == "string"
			then string.lower(slime.displayName)
			else ""
		if names[name] ~= nil then
			problem(problems, `Nome repetido "{slime.displayName}" ({names[name]} e {slime.id})`)
		end
		names[name] = slime.id
		if string.find(slime.displayName or "", "%d") ~= nil then
			problem(problems, `Slime "{slime.id}" ainda tem nome genérico com número`)
		end
	end

	local pairOwners: { [string]: string } = {}
	for _, mutant in config.Mutants or {} do
		local id = tostring(mutant.id)
		if mutant.mutant ~= true then
			problem(problems, `Mutante "{id}" sem mutant = true`)
		end
		if config.raritiesById[mutant.rarityId] == nil then
			problem(problems, `Mutante "{id}" com raridade desconhecida`)
		end
		local parents = mutant.parents
		if type(parents) ~= "table" or #parents ~= 2 or parents[1] == parents[2] then
			problem(problems, `Mutante "{id}" precisa de 2 elementos pais diferentes`)
		else
			for _, elementId in parents do
				if config.elementsById[elementId] == nil then
					problem(problems, `Mutante "{id}" com elemento pai desconhecido "{elementId}"`)
				end
			end
			local a, b = parents[1], parents[2]
			if a > b then
				a, b = b, a
			end
			local key = `{a}|{b}`
			if pairOwners[key] ~= nil then
				problem(problems, `Par {key} com dois mutantes ({pairOwners[key]} e {id})`)
			end
			pairOwners[key] = id
			if mutant.elementId ~= parents[1] or mutant.secondaryElementId ~= parents[2] then
				problem(problems, `Mutante "{id}": elementId/secondaryElementId devem ser os pais`)
			end
		end
		local stats = mutant.baseStats
		if
			type(stats) ~= "table"
			or not isPositiveNumber(stats.hp)
			or not isPositiveNumber(stats.atk)
		then
			problem(problems, `Mutante "{id}" com baseStats inválido`)
		end
	end

	local breeding = config.Breeding
	if type(breeding) == "table" and type(breeding.byRarity) == "table" then
		for _, rarity in config.Rarities do
			local entry = breeding.byRarity[rarity.id]
			if
				type(entry) ~= "table"
				or not isPositiveNumber(entry.seconds)
				or type(entry.cost) ~= "number"
			then
				problem(problems, `Incubadora sem números para a raridade {rarity.id}`)
			end
		end
		local mutantChance = breeding.mutantChance
		if type(mutantChance) ~= "number" or mutantChance < 0 or mutantChance > 1 then
			problem(problems, "Breeding.mutantChance fora de [0, 1]")
		end
		for auraId in breeding.auraWeights or {} do
			if config.aurasById[auraId] == nil then
				problem(problems, `Breeding.auraWeights com aura desconhecida "{auraId}"`)
			end
		end
		local product = config.devProductsById[breeding.skipProductKey or ""]
		if product == nil or product.incubatorSkip ~= true then
			problem(problems, "Breeding.skipProductKey sem produto com incubatorSkip")
		end
	end

	local flasks = config.Flasks
	if type(flasks) == "table" and type(flasks.perMinute) == "table" then
		for _, rarity in config.Rarities do
			if type(flasks.perMinute[rarity.id]) ~= "number" then
				problem(problems, `Flasks.perMinute sem a raridade {rarity.id}`)
			end
		end
	end

	local trading = config.Trading
	if type(trading) == "table" and trading.enabled ~= nil then
		local fee = trading.feeRate
		if type(fee) ~= "number" or fee < 0 or fee >= 1 then
			problem(problems, "Trading.feeRate fora de [0, 1)")
		end
		if type(trading.lockSeconds) ~= "number" or trading.lockSeconds < 0 then
			problem(problems, "Trading.lockSeconds inválido")
		end
	end

	local events = config.WorldEvents
	if type(events) == "table" and type(events.events) == "table" then
		local seen: { [string]: boolean } = {}
		for _, event in events.events do
			local id = tostring(event.id)
			if seen[id] then
				problem(problems, `Evento repetido "{id}"`)
			end
			seen[id] = true
			local range = event.durationSeconds
			if
				type(range) ~= "table"
				or not isPositiveNumber(range[1])
				or (range[2] or 0) < range[1]
			then
				problem(problems, `Evento "{id}" com durationSeconds inválido`)
			end
			local mods = event.modifiers or {}
			for _, field in { "elementSpawnMult", "elementCaptureMult" } do
				for elementId in mods[field] or {} do
					if config.elementsById[elementId] == nil then
						problem(problems, `Evento "{id}" com elemento desconhecido "{elementId}"`)
					end
				end
			end
			if
				type(mods.bonusAura) == "table"
				and config.aurasById[mods.bonusAura.auraId] == nil
			then
				problem(problems, `Evento "{id}" com aura desconhecida`)
			end
		end
	end
end

-- Rodada 6: IV, categorias dos golpes e os sistemas de lançamento.
function ValidateConfig.round6(config: any, problems: { string })
	local potential = config.Potential
	if type(potential) == "table" and type(potential.stats) == "table" then
		if #potential.stats ~= 6 then
			problem(problems, "Potential.stats precisa dos 6 atributos")
		end
		local training = potential.training or {}
		if type(training.trainCap) ~= "number" or training.trainCap > 90 then
			problem(problems, "Treino não pode passar de 90 (acima é só captura/herança)")
		end
		local roll = potential.roll or {}
		if (roll.perfectChance or 0) + (roll.highChance or 0) > 0.05 then
			problem(problems, "IV acima de 90 na captura está comum demais")
		end
		if (roll.midCap or 90) > 90 then
			problem(problems, "midCap do IV não pode passar de 90")
		end
	end
	for _, skill in (config.Skills or {}).list or {} do
		if skill.category ~= "physical" and skill.category ~= "elemental" then
			problem(problems, `Golpe "{skill.id}" sem categoria Física/Elemental`)
		end
	end

	-- Recompensas (missões, login, Slimedex, treinadores, códigos, grupo).
	local function checkReward(label: string, reward: any)
		if type(reward) ~= "table" then
			problem(problems, `{label}: recompensa inválida`)
			return
		end
		for chargeId in reward.charges or {} do
			if config.chargesById[chargeId] == nil then
				problem(problems, `{label}: carga desconhecida "{chargeId}"`)
			end
		end
		for eggId in reward.eggTokens or {} do
			if config.eggsById[eggId] == nil then
				problem(problems, `{label}: ovo desconhecido "{eggId}"`)
			end
		end
		local cosmetics = {}
		if reward.cosmeticId ~= nil then
			table.insert(cosmetics, reward.cosmeticId)
		end
		for _, id in reward.cosmeticIds or {} do
			table.insert(cosmetics, id)
		end
		for _, id in cosmetics do
			if config.cosmeticsById[id] == nil then
				problem(problems, `{label}: cosmético desconhecido "{id}"`)
			end
		end
	end

	local missions = config.Missions or {}
	local tracks = {
		capture = true,
		capture_rare = true,
		capture_aura = true,
		hatch = true,
		battle_win = true,
		boss_win = true,
		trainer_win = true,
		fusion = true,
		mutation = true,
		train = true,
		coins_earned = true,
		trade = true,
	}
	for _, group in { "daily", "weekly" } do
		local list = missions[group] or {}
		local count = missions[group .. "Count"] or 3
		if #list < count + 1 then
			problem(
				problems,
				`Missões {group}: o grupo precisa de mais que {count} opções (reroll)`
			)
		end
		local ids = {}
		for _, mission in list do
			if ids[mission.id] then
				problem(problems, `Missão repetida "{mission.id}"`)
			end
			ids[mission.id] = true
			if not tracks[mission.track] then
				problem(problems, `Missão "{mission.id}" acompanha evento desconhecido`)
			end
			if not isPositiveNumber(mission.goal) then
				problem(problems, `Missão "{mission.id}" sem meta`)
			end
			checkReward(`Missão "{mission.id}"`, mission.reward)
		end
	end
	if #(missions.login or {}) ~= 7 then
		problem(problems, "Bônus de login precisa de 7 dias")
	end
	for day, reward in missions.login or {} do
		checkReward(`Login dia {day}`, reward)
	end

	local dexRewards = config.DexRewards or {}
	for _, element in config.Elements do
		local cosmeticId = (dexRewards.cosmeticPrefix or "rastro_dex_") .. string.lower(element.id)
		if config.cosmeticsById[cosmeticId] == nil then
			problem(problems, `Slimedex: falta o cosmético "{cosmeticId}"`)
		end
		if type((dexRewards.titles or {})[element.id]) ~= "string" then
			problem(problems, `Slimedex: falta o título do elemento {element.id}`)
		end
	end
	if dexRewards.complete ~= nil then
		checkReward("Slimedex completa", dexRewards.complete)
	end

	local biomesWithTrainer = {}
	for _, trainer in config.Trainers or {} do
		local label = `Treinador "{trainer.id}"`
		if config.biomesById[trainer.biomeId] == nil then
			problem(problems, `{label}: bioma desconhecido`)
		elseif biomesWithTrainer[trainer.biomeId] then
			problem(problems, `{label}: bioma com dois treinadores`)
		end
		biomesWithTrainer[trainer.biomeId] = true
		if trainer.requires ~= nil and config.trainersById[trainer.requires] == nil then
			problem(problems, `{label}: requisito desconhecido`)
		end
		if type(trainer.team) ~= "table" or #trainer.team == 0 or #trainer.team > 4 then
			problem(problems, `{label}: time precisa de 1 a 4 slimes`)
		end
		for _, member in trainer.team or {} do
			if config.slimesById[member[1]] == nil then
				problem(problems, `{label}: slime desconhecido "{tostring(member[1])}"`)
			end
		end
		checkReward(`{label} (1ª vitória)`, trainer.firstReward)
		checkReward(`{label} (revanche)`, trainer.rematchReward)
	end
	for _, biome in (config.Hunting or {}).biomes or {} do
		if #(config.Trainers or {}) > 0 and not biomesWithTrainer[biome.id] then
			problem(problems, `Bioma "{biome.id}" sem treinador`)
		end
	end

	local monetization = config.Monetization or {}
	for _, pass in monetization.gamePasses or {} do
		if type(pass.gamePassId) ~= "number" or pass.gamePassId < 0 then
			problem(problems, `Gamepass "{pass.id}" com id inválido`)
		end
		if pass.cosmeticId ~= nil and config.cosmeticsById[pass.cosmeticId] == nil then
			problem(problems, `Gamepass "{pass.id}" com cosmético desconhecido`)
		end
	end
	local codes = {}
	for _, entry in monetization.codes or {} do
		local code = string.upper(tostring(entry.code))
		if string.find(code, "[^%w]") ~= nil then
			problem(problems, `Código "{code}" só pode ter letras e números`)
		end
		if codes[code] then
			problem(problems, `Código repetido "{code}"`)
		end
		codes[code] = true
		checkReward(`Código "{code}"`, entry.reward)
	end
	if monetization.group ~= nil then
		checkReward("Bônus do grupo", monetization.group.reward)
	end
	for _, badge in config.Badges or {} do
		if type(badge.badgeId) ~= "number" or badge.badgeId < 0 then
			problem(problems, `Insígnia "{badge.id}" com id inválido`)
		end
	end
	for _, product in config.DevProducts or {} do
		for _, grant in product.grants or {} do
			if config.chargesById[grant.chargeId] == nil then
				problem(problems, `Produto "{product.id}" entrega carga desconhecida`)
			end
		end
	end
end

-- Rodada 7: evento sazonal (Config/Seasonal) e espécies de evento.
function ValidateConfig.round7(config: any, problems: { string })
	local seasonal = config.Seasonal
	if seasonal == nil then
		return
	end
	for _, slime in config.EventSlimes or {} do
		if type(slime.eventId) ~= "string" or config.seasonalById[slime.eventId] == nil then
			problem(problems, `Slime de evento "{slime.id}" com eventId desconhecido`)
		end
		if config.raritiesById[slime.rarityId] == nil then
			problem(problems, `Slime de evento "{slime.id}" com raridade desconhecida`)
		end
		for _, id in slime.defaultCosmetics or {} do
			if config.cosmeticsById[id] == nil then
				problem(problems, `Slime de evento "{slime.id}" usa cosmético desconhecido "{id}"`)
			end
		end
	end
	for _, event in seasonal.events do
		local label = `Evento sazonal "{event.id}"`
		local ok, startAt, endAt = pcall(function()
			-- Chave ordenável AAAAMMDDhhmmss (não precisa ser segundos de verdade).
			local function unix(parts: { number }): number
				return (
					(((parts[1] * 100 + parts[2]) * 100 + parts[3]) * 100 + (parts[4] or 0))
						* 100
					+ (parts[5] or 0)
				)
						* 100
					+ (parts[6] or 0)
			end
			return unix(event.startUtc), unix(event.endUtc)
		end)
		if not ok or startAt >= endAt then
			problem(problems, `{label}: startUtc precisa vir antes de endUtc`)
		end
		local biome = event.biome
		if type(biome) == "table" then
			if config.encountersById[biome.encounterId] == nil then
				problem(problems, `{label}: encontro selvagem desconhecido`)
			end
			if
				biome.bossEncounterId ~= ""
				and config.encountersById[biome.bossEncounterId] == nil
			then
				problem(problems, `{label}: chefe desconhecido`)
			end
		end
		for _, row in (event.egg or {}).loot or {} do
			if config.slimesById[row.slimeId] == nil then
				problem(problems, `{label}: ovo com slime desconhecido "{row.slimeId}"`)
			end
		end
		for _, item in event.shop or {} do
			if type(item.cost) ~= "number" or item.cost <= 0 then
				problem(problems, `{label}: item "{item.id}" sem preço`)
			end
			if item.kind == "cosmetic" and config.cosmeticsById[item.id] == nil then
				problem(problems, `{label}: cosmético desconhecido "{item.id}"`)
			end
		end
		for day, gift in (event.advent or {}).gifts or {} do
			if gift.cosmeticId ~= nil and config.cosmeticsById[gift.cosmeticId] == nil then
				problem(problems, `{label}: presente {day} com cosmético desconhecido`)
			end
			if gift.slimeId ~= nil and config.slimesById[gift.slimeId] == nil then
				problem(problems, `{label}: presente {day} com slime desconhecido`)
			end
			if gift.auraId ~= nil and config.aurasById[gift.auraId] == nil then
				problem(problems, `{label}: presente {day} com aura desconhecida`)
			end
			for chargeId in gift.charges or {} do
				if config.chargesById[chargeId] == nil then
					problem(problems, `{label}: presente {day} com carga desconhecida`)
				end
			end
		end
		if type(event.passId) == "string" and config.gamePassesById[event.passId] == nil then
			problem(problems, `{label}: passe desconhecido`)
		end
		if type(event.badgeId) == "string" and config.badgesById[event.badgeId] == nil then
			problem(problems, `{label}: insígnia desconhecida`)
		end
	end
	for _, worldEvent in (config.WorldEvents or { events = {} }).events do
		if worldEvent.seasonalId ~= nil and config.seasonalById[worldEvent.seasonalId] == nil then
			problem(problems, `Evento global "{worldEvent.id}" ligado a sazonal desconhecido`)
		end
	end
end

-- Rodada 16: rankings semanais, novos globais e prêmio cosmético semanal.
function ValidateConfig.round16(config: any, problems: { string })
	local rules = config.Leaderboards
	if type(rules) ~= "table" then
		return
	end
	local ids: { [string]: boolean } = {}
	local stores: { [string]: boolean } = {}
	local function checkBoard(board: any, weekly: boolean)
		local id = tostring(board.id)
		if type(board.id) ~= "string" or ids[id] then
			problem(problems, `Ranking "{id}" sem id ou repetido`)
		end
		ids[id] = true
		-- Decisão de design: nada de ranking de moedas nem de gasto em Robux.
		local lower = string.lower(id)
		if
			string.find(lower, "moeda")
			or string.find(lower, "coin")
			or string.find(lower, "robux")
		then
			problem(problems, `Ranking "{id}": não existe ranking de moedas/Robux`)
		end
		if not isPositiveNumber(board.maxValue) then
			problem(problems, `Ranking "{id}" precisa de maxValue (sanidade)`)
		end
		local storeName = if weekly then board.storePrefix else board.store
		if type(storeName) ~= "string" or storeName == "" or stores[storeName] then
			problem(problems, `Ranking "{id}" sem store ou store repetido`)
		else
			stores[storeName] = true
			-- Nome do store da semana: prefixo + "_W" + 6 dígitos <= 50 letras.
			if #storeName + 8 > 50 then
				problem(problems, `Ranking "{id}": nome de store longo demais`)
			end
		end
		if weekly then
			local counters = { captures = true, xp = true, rares = true }
			if not counters[board.counter or ""] then
				problem(problems, `Semanal "{id}" precisa de counter captures/xp/rares`)
			end
			local titles = (rules.weeklyPrize or {}).titles or {}
			if type(titles[id]) ~= "string" or titles[id] == "" then
				problem(problems, `Semanal "{id}" sem título de prêmio`)
			end
		end
	end
	for _, board in rules.boards or {} do
		checkBoard(board, false)
	end
	for _, board in rules.weekly or {} do
		checkBoard(board, true)
	end
	local prize = rules.weeklyPrize
	if type(prize) ~= "table" then
		problem(problems, "Leaderboards.weeklyPrize ausente")
		return
	end
	if not isPositiveNumber(prize.places) or #(prize.colors or {}) < prize.places then
		problem(problems, "weeklyPrize: places e uma cor por posição")
	end
	if type(prize.graceSeconds) ~= "number" or prize.graceSeconds < 0 then
		problem(problems, "weeklyPrize.graceSeconds inválido")
	end
	if not isPositiveNumber(prize.readCount) or prize.readCount < prize.places then
		problem(problems, "weeklyPrize.readCount precisa cobrir o pódio")
	end
	-- Regra de ouro: cosmético de ranking nunca tem preço nem produto.
	for _, field in { "price", "robux", "productId", "coins" } do
		if prize[field] ~= nil then
			problem(problems, `weeklyPrize.{field}: prêmio de ranking não é vendido`)
		end
	end
end

return ValidateConfig
