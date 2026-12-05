--!strict

-- Checagens para a tabela que um designer edita. O servidor recusa subir com erro aqui.

local ValidateConfig = {}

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

	return problems
end

return ValidateConfig
