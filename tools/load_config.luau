-- Espelho de src/shared/Config/init.luau para o Lune, que não tem `script`.

local Index = require("../src/shared/Index")

return Index.build({
	Rarities = require("../src/shared/Config/Rarities"),
	Mutations = require("../src/shared/Config/Mutations"),
	Elements = require("../src/shared/Config/Elements"),
	Zones = require("../src/shared/Config/Zones"),
	Slimes = require("../src/shared/Config/Slimes"),
	Eggs = require("../src/shared/Config/Eggs"),
	Auras = require("../src/shared/Config/Auras"),
	Charges = require("../src/shared/Config/Charges"),
	Encounters = require("../src/shared/Config/Encounters"),
	DevProducts = require("../src/shared/Config/DevProducts"),
	TypeChart = require("../src/shared/Config/TypeChart"),
	Combat = require("../src/shared/Config/Combat"),
	Gun = require("../src/shared/Config/Gun"),
	Showcase = require("../src/shared/Config/Showcase"),
	Hunting = require("../src/shared/Config/Hunting"),
	Tutorial = require("../src/shared/Config/Tutorial"),
	Cosmetics = require("../src/shared/Config/Cosmetics"),
	RarityAuras = require("../src/shared/Config/RarityAuras"),
	Skills = require("../src/shared/Config/Skills"),
	Fusion = require("../src/shared/Config/Fusion"),
	Pacing = require("../src/shared/Config/Pacing"),
	SlimeLooks = require("../src/shared/Config/SlimeLooks"),
	Mutants = require("../src/shared/Config/Mutants"),
	Breeding = require("../src/shared/Config/Breeding"),
	Trading = require("../src/shared/Config/Trading"),
	Flasks = require("../src/shared/Config/Flasks"),
	WorldEvents = require("../src/shared/Config/WorldEvents"),
	Nicknames = require("../src/shared/Config/Nicknames"),
})
