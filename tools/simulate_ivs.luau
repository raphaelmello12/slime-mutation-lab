-- Distribuição do Potencial (IV) na captura, na carga Robux, nas notas e na herança.
-- `lune run tools/simulate_ivs`  (opcional: número de slimes, padrão 200000)

local process = require("@lune/process")

local config = require("./load_config")
local Potential = require("../src/shared/Potential")
local RNG = require("../src/shared/RNG")

local count = tonumber(process.args[1]) or 200000

local function percent(value: number): string
	return string.format("%6.3f%%", value * 100)
end

local function histogram(label: string, floor: number)
	local rng = RNG.makeStream(12345 + floor)
	local buckets = table.create(11, 0)
	local above90, perfect, mid = 0, 0, 0
	local total = count * 6
	local grades: { [string]: number } = {}
	local allPerfect = 0
	for _ = 1, count do
		local ivs = Potential.roll(config, rng, floor)
		local perfectHere = 0
		for _, stat in Potential.STATS do
			local value = ivs[stat]
			local bucket = math.min(10, math.floor(value / 10)) + 1
			buckets[bucket] += 1
			if value > 90 then
				above90 += 1
			end
			if value == 100 then
				perfect += 1
				perfectHere += 1
			end
			if value >= 20 and value <= 70 then
				mid += 1
			end
		end
		if perfectHere == 6 then
			allPerfect += 1
		end
		local grade = Potential.grade(config, ivs)
		grades[grade] = (grades[grade] or 0) + 1
	end
	print(`== {label} (piso {floor}) · {count} slimes ==`)
	for index = 1, 11 do
		local from = (index - 1) * 10
		local name = if index == 11 then "100   " else string.format("%2d-%2d ", from, from + 9)
		local share = buckets[index] / total
		print(`  {name} {percent(share)} {string.rep("#", math.floor(share * 200))}`)
	end
	print(`  entre 20 e 70: {percent(mid / total)}`)
	print(`  acima de 90:   {percent(above90 / total)}   (meta ~2%)`)
	print(`  exatamente 100:{percent(perfect / total)}   (meta ~0,3%)`)
	print(`  os 6 em 100:   {allPerfect} de {count} (esperado ≈ 0,003^6 = 7e-16)`)
	local order = { "F", "D", "C", "B", "A", "S", "S+" }
	local parts = {}
	for _, grade in order do
		table.insert(parts, `{grade} {percent((grades[grade] or 0) / count)}`)
	end
	print(`  notas: {table.concat(parts, " · ")}`)
	print("")
	return { above90 = above90 / total, perfect = perfect / total, mid = mid / total }
end

local base = histogram("Captura / choca (carga comum)", 0)
histogram("Carga Super (Robux)", Potential.chargeFloor(config, "carga_super"))
histogram("Carga Mestra (Robux)", Potential.chargeFloor(config, "carga_mestra"))

-- Herança: quantas gerações de incubadora (sempre cruzando com o melhor filhote)
-- até um atributo chegar a 100, partindo de pais medianos (50) e bons (80).
local function generations(start: number, seed: number): number
	local rng = RNG.makeStream(seed)
	local function make(value: number): any
		local ivs = {}
		for _, stat in Potential.STATS do
			ivs[stat] = value
		end
		return { ivs = ivs }
	end
	local a, b = make(start), make(start)
	for generation = 1, 400 do
		local child = { ivs = Potential.inherit(config, a, b, rng) }
		if child.ivs.atk >= 100 then
			return generation
		end
		-- Fica com os dois melhores em ATQ.
		if child.ivs.atk >= a.ivs.atk then
			a, b = child, a
		elseif child.ivs.atk >= b.ivs.atk then
			b = child
		end
	end
	return 400
end

for _, start in { 50, 80, 90 } do
	local runs, total = 400, 0
	local list = {}
	for seed = 1, runs do
		local value = generations(start, seed * 31)
		total += value
		table.insert(list, value)
	end
	table.sort(list)
	print(
		`Herança: pais com IV {start} → 1 atributo em 100 em média {string.format(
			"%.1f",
			total / runs
		)} ovos (mediana {list[runs // 2]})`
	)
end

return base
