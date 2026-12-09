-- Testes dos DADOS de aparência (Config/SlimeLooks). O SlimeModel usa Instance.new
-- e não roda no Lune; aqui só conferimos que a config está completa e coerente.

local MATERIALS = {
	SmoothPlastic = true,
	Plastic = true,
	Neon = true,
	Glass = true,
	Foil = true,
	Metal = true,
	Slate = true,
	Basalt = true,
	Ice = true,
	Snow = true,
	Mud = true,
	Sand = true,
	Fabric = true,
	Grass = true,
	ForceField = true,
	Marble = true,
	Pebble = true,
}

local function setOf(list: { string }): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for _, item in list do
		set[item] = true
	end
	return set
end

local function isNumber(value: any): boolean
	return type(value) == "number" and value == value
end

-- Confere uma peça; devolve mensagem de erro ou nil.
local function checkPart(spec: any, looks: any, shapes: { [string]: boolean }, tokens: any): string?
	if type(spec) ~= "table" then
		return "peça não é tabela"
	end
	if not shapes[spec.shape] then
		return `forma inválida {tostring(spec.shape)}`
	end
	local size = spec.size
	local needed = if spec.shape == "Ball" then 1 elseif spec.shape == "Band" then 2 else 3
	if type(size) ~= "table" or #size < needed then
		return `size curto para {spec.shape}`
	end
	for index = 1, needed do
		if not isNumber(size[index]) or size[index] <= 0 or size[index] > 2.5 then
			return `size[{index}] inválido`
		end
	end
	local offset = spec.offset
	if type(offset) ~= "table" or #offset ~= 3 then
		return "offset precisa de 3 números"
	end
	for index = 1, 3 do
		if not isNumber(offset[index]) or math.abs(offset[index]) > 1.5 then
			return `offset[{index}] inválido`
		end
	end
	if spec.rot ~= nil then
		if type(spec.rot) ~= "table" or #spec.rot ~= 3 then
			return "rot precisa de 3 números"
		end
		for index = 1, 3 do
			if not isNumber(spec.rot[index]) then
				return `rot[{index}] inválido`
			end
		end
	end
	local color = spec.color
	if type(color) == "string" then
		if not tokens[color] then
			return `token de cor desconhecido {color}`
		end
	elseif type(color) == "table" then
		for index = 1, 3 do
			local channel = color[index]
			if not isNumber(channel) or channel < 0 or channel > 255 then
				return "cor fora de 0..255"
			end
		end
	else
		return "cor faltando"
	end
	if spec.material ~= nil and not MATERIALS[spec.material] then
		return `material desconhecido {tostring(spec.material)}`
	end
	if spec.transparency ~= nil then
		if not isNumber(spec.transparency) or spec.transparency < 0 or spec.transparency > 1 then
			return "transparency fora de 0..1"
		end
	end
	if spec.particles ~= nil and looks.particles[spec.particles] == nil then
		return `partícula desconhecida {tostring(spec.particles)}`
	end
	if spec.light ~= nil and (type(spec.light) ~= "table" or not isNumber(spec.light[1])) then
		return "light inválida"
	end
	return nil
end

local function checkList(
	list: any,
	label: string,
	looks: any,
	shapes: { [string]: boolean },
	tokens: any
)
	assert(type(list) == "table", `{label}: lista de peças faltando`)
	for index, spec in list do
		local problem = checkPart(spec, looks, shapes, tokens)
		if problem ~= nil then
			error(`{label} peça {index}: {problem}`, 2)
		end
	end
end

local function size(list: any): number
	return if type(list) == "table" then #list else 0
end

return function(test, eq, _close, config)
	local looks = config.SlimeLooks
	if looks == nil or looks.elements == nil then
		looks = require("../src/shared/Config/SlimeLooks")
	end
	local shapes = setOf(looks.shapes)
	local tokens = setOf(looks.tokens)

	test("todo elemento tem kit com corpo e 3+ peças válidas", function()
		for _, element in config.Elements do
			local kit = looks.elements[element.id]
			assert(kit ~= nil, `sem kit para {element.id}`)
			assert(#kit.parts >= 3, `{element.id}: kit com menos de 3 peças`)
			assert(#kit.grand >= 1, `{element.id}: sem peças grand`)
			assert(kit.body.width > 0.7 and kit.body.width < 1.4, `{element.id}: largura`)
			assert(kit.body.depth > 0.7 and kit.body.depth < 1.4, `{element.id}: profundidade`)
			assert(MATERIALS[kit.body.material], `{element.id}: material do corpo`)
			for _, key in { "accent", "eye", "glint" } do
				eq(type(kit[key]), "table", `{element.id}.{key}`)
			end
			if kit.particles ~= nil then
				assert(looks.particles[kit.particles] ~= nil, `{element.id}: partícula`)
			end
			checkList(kit.parts, `{element.id}.parts`, looks, shapes, tokens)
			checkList(kit.grand, `{element.id}.grand`, looks, shapes, tokens)
		end
	end)

	test("todas as variantes têm peças válidas", function()
		for _, category in looks.categories do
			local pool = looks.variants[category]
			assert(pool ~= nil, `sem variantes de {category}`)
			for key, list in pool do
				checkList(list, `{category}.{key}`, looks, shapes, tokens)
			end
		end
		-- Todo olho visível tem pelo menos uma peça "Olho".
		for key, list in looks.variants.eyes do
			local named = false
			for _, spec in list do
				if spec.name == "Olho" then
					named = true
				end
			end
			assert(named, `olhos {key} sem peça Olho`)
		end
	end)

	test("os 72 slimes têm espécie com variantes que existem", function()
		local count = 0
		for _, slime in config.Slimes do
			local entry = looks.species[slime.id]
			assert(entry ~= nil, `sem espécie para {slime.id}`)
			for _, category in looks.categories do
				local key = entry[category]
				assert(
					looks.variants[category][key] ~= nil,
					`{slime.id}: {category} "{tostring(key)}" não existe`
				)
			end
			eq(entry.grand, string.sub(slime.id, -2) == "04", `{slime.id}: grand só nos _04`)
			count += 1
		end
		eq(count, 72, "quantidade de slimes")
		for id in looks.species do
			assert(config.slimesById[id] ~= nil, `espécie órfã {id}`)
		end
	end)

	test("as 4 espécies de cada elemento diferem em 2+ categorias", function()
		local byElement: { [string]: { any } } = {}
		for _, slime in config.Slimes do
			local list = byElement[slime.elementId] or {}
			byElement[slime.elementId] = list
			table.insert(list, { id = slime.id, look = looks.species[slime.id] })
		end
		for elementId, list in byElement do
			eq(#list, 4, `{elementId}: 4 espécies`)
			for a = 1, #list do
				for b = a + 1, #list do
					local diff = 0
					for _, category in looks.categories do
						if list[a].look[category] ~= list[b].look[category] then
							diff += 1
						end
					end
					assert(diff >= 2, `{list[a].id} e {list[b].id} diferem só em {diff}`)
				end
			end
		end
	end)

	test("estrelas: 3★ cresce ~12% com detalhe, 5★ tem coroa e asas", function()
		local three = looks.stars[3]
		local five = looks.stars[5]
		assert(three ~= nil and five ~= nil, "faltam degraus 3 e 5")
		assert(math.abs(three.sizeBonus - 0.12) < 1e-9, "3★ deve crescer 12%")
		assert(#three.parts >= 1, "3★ sem detalhe")
		assert(#five.parts >= 4, "5★ sem coroa/asas")
		checkList(three.parts, "stars[3]", looks, shapes, tokens)
		checkList(five.parts, "stars[5]", looks, shapes, tokens)
	end)

	test("mutações: as 3 da config existem e trocam o corpo", function()
		for _, mutation in config.Mutations do
			local look = looks.mutations[mutation.id]
			assert(look ~= nil, `sem visual para a mutação {mutation.id}`)
			assert(type(look.body) == "table" and type(look.body.color) == "table", mutation.id)
			assert(MATERIALS[look.body.material], `{mutation.id}: material`)
			assert(#look.parts >= 1, `{mutation.id}: sem peças`)
			if look.particles ~= nil then
				assert(looks.particles[look.particles] ~= nil, `{mutation.id}: partícula`)
			end
			checkList(look.parts, `mutations.{mutation.id}`, looks, shapes, tokens)
		end
		eq(looks.mutations.Dourado.body.material, "Foil", "Dourado é metálico")
	end)

	test("quantidade de peças por slime fica razoável", function()
		local smallest, largest = math.huge, 0
		local worstMutation = 0
		for _, look in looks.mutations do
			worstMutation = math.max(worstMutation, size(look.parts))
		end
		local starParts = size(looks.stars[3].parts) + size(looks.stars[5].parts)
		for _, slime in config.Slimes do
			local entry = looks.species[slime.id]
			local kit = looks.elements[slime.elementId]
			local count = 1 + size(kit.parts)
			for _, category in looks.categories do
				count += size(looks.variants[category][entry[category]])
			end
			local plain = count + (if entry.grand then size(kit.grand) else 0)
			-- Pior caso: 5★ (liga grand) + a mutação com mais peças.
			local maxed = count + size(kit.grand) + starParts + worstMutation
			smallest = math.min(smallest, plain)
			largest = math.max(largest, maxed)
			assert(plain >= 8 and plain <= 32, `{slime.id}: {plain} peças`)
			assert(maxed <= 45, `{slime.id}: {maxed} peças no pior caso`)
		end
		print(`     peças por slime: mín {smallest} (0★), máx {largest} (5★ + mutação)`)
	end)
end
