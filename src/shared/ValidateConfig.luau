--!strict

-- Checagens para a tabela que um designer edita. O servidor recusa subir com erro aqui.

local ValidateConfig = {}

local SLOTS = { cabeca = true, rosto = true, costas = true, rastro = true }
local SOURCES = { loja = true, robux = true, chefe = true, drop = true }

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
			for _, statName in { "hp", "atk", "def", "spd" } do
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
			if not isPositiveNumber(product.productId) then
				problem(problems, `Produto "{product.id}" precisa de productId > 0`)
			elseif productIds[product.productId] then
				problem(problems, `Produto "{product.id}" repete o productId {product.productId}`)
			else
				productIds[product.productId] = true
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

return ValidateConfig
