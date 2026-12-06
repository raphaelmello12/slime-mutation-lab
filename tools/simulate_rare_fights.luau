-- Rodada 14: a luta contra Lendário/Mítico selvagem é vencível?
-- `lune run tools/simulate_rare_fights [hpVsNormal=2.5] [damageVsNormal=1.5]`
-- Para cada bioma escolhe o time mais fraco da escada que vence >= 90% dos
-- selvagens normais e mede a vitória contra cada raro, com a força relativa
-- de Battle.rareWildScale (Config/Hunting.superRare.fight).
local config = require("./load_config")
local Battle = require("../src/shared/Battle")
local WildRare = require("../src/shared/WildRare")
local process = require("@lune/process")
local function team(entries)
	local list = {}
	for i, e in entries do
		table.insert(
			list,
			Battle.fighterFromSlime(
				{
					uid = "p" .. i,
					slimeId = e[1],
					stars = e[2],
					mutations = {},
					ivs = { hp = 50, atk = 50, def = 50, spAtk = 50, spDef = 50, spd = 50 },
				},
				config,
				"p" .. i
			)
		)
	end
	return list
end
local currentEncounter: any = nil
local ladder = {
	{ "T1 ~1h", { { "slime_fogo_01", 1 }, { "slime_planta_03", 0 }, { "slime_normal_01", 0 } } },
	{ "T2 ~3h", { { "slime_fogo_02", 1 }, { "slime_agua_02", 1 }, { "slime_planta_03", 2 } } },
	{ "T3 épicos2-3★", { { "slime_fogo_04", 2 }, { "slime_agua_04", 2 }, { "slime_fada_03", 3 } } },
	{ "T4 épicos4-5★", { { "slime_fogo_04", 4 }, { "slime_agua_04", 4 }, { "slime_fada_03", 5 } } },
	{ "T5 lend 3★", { { "slime_fogo_05", 3 }, { "slime_agua_05", 3 }, { "slime_dragao_04", 3 } } },
}
config.Hunting.superRare.fight = {
	hpVsNormal = tonumber(process.args[1]) or 2.5,
	damageVsNormal = tonumber(process.args[2]) or 1.5,
}
local function rate(t, slimeId, diff, scale)
	local wins = 0
	for seed = 1, 60 do
		local e = Battle.wildFighter(slimeId, diff, config)
		if scale then
			e.hpScale, e.damageScale = Battle.rareWildScale(config, currentEncounter, slimeId, diff)
		end
		local r = Battle.resolve(team(t), { e }, seed * 7919, config)
		if r.winner == "player" then
			wins += 1
		end
	end
	return wins / 60
end
for _, biome in config.Hunting.biomes do
	local enc = config.encountersById[biome.encounterId]
	currentEncounter = enc
	local chosen
	for _, t in ladder do
		local tot, n = 0, 0
		for _, e in enc.slimePool do
			tot += rate(t[2], e.slimeId, enc.difficulty) * e.weight
			n += e.weight
		end
		if tot / n >= 0.9 then
			chosen = t
			print(biome.id, "time", t[1], string.format("normais %.0f%%", tot / n * 100))
			break
		end
	end
	if chosen then
		for _, rarity in { "Lendario", "Mitico" } do
			local parts = {}
			for _, id in WildRare.pool(config, biome, rarity) do
				table.insert(
					parts,
					string.format(
						"%s %.0f%%",
						id,
						rate(
							chosen[2],
							id,
							enc.difficulty + config.Hunting.superRare.difficultyBonus,
							true
						) * 100
					)
				)
			end
			print("   ", rarity, table.concat(parts, " | "))
		end
	else
		print(biome.id, "nenhum time >=90%")
	end
end
