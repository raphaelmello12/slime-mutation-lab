--!strict

-- Lista espelhada em tools/load_config.luau (o Lune não tem `script`).

local Index = require(script.Parent.Index)

return Index.build({
	Rarities = require(script.Rarities),
	Mutations = require(script.Mutations),
	Elements = require(script.Elements),
	Zones = require(script.Zones),
	Slimes = require(script.Slimes),
	Eggs = require(script.Eggs),
	Auras = require(script.Auras),
	Charges = require(script.Charges),
	Encounters = require(script.Encounters),
	DevProducts = require(script.DevProducts),
	TypeChart = require(script.TypeChart),
	Combat = require(script.Combat),
	Gun = require(script.Gun),
	Showcase = require(script.Showcase),
	Hunting = require(script.Hunting),
	Tutorial = require(script.Tutorial),
	Cosmetics = require(script.Cosmetics),
	RarityAuras = require(script.RarityAuras),
	Skills = require(script.Skills),
	Fusion = require(script.Fusion),
	Pacing = require(script.Pacing),
	SlimeLooks = require(script.SlimeLooks),
	Mutants = require(script.Mutants),
	Breeding = require(script.Breeding),
	Trading = require(script.Trading),
	Flasks = require(script.Flasks),
	WorldEvents = require(script.WorldEvents),
	Nicknames = require(script.Nicknames),
	Potential = require(script.Potential),
	Missions = require(script.Missions),
	DexRewards = require(script.DexRewards),
	Trainers = require(script.Trainers),
	Monetization = require(script.Monetization),
	Badges = require(script.Badges),
	Leaderboards = require(script.Leaderboards),
	Audio = require(script.Audio),
})
