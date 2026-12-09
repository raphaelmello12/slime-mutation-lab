--!strict

-- Rodada 8: espécies "ápice". Todo elemento passa a ter ao menos 1 Lendário e
-- 1 Mítico (regra do reroll de elemento e dos ovos). Os 72 base continuam em
-- Config/Slimes; estas entram em `AllSlimes`/`slimesById` e em `ApexSlimes`.
--
-- Ids: slime_<elemento>_05 = Lendário, slime_<elemento>_06 = Mítico.
-- Fada já tem a Celestina (Mítico, drop EXCLUSIVO de chefe); por isso ganha a
-- Feérica, que é a Mítica de Fada usada em ovos, mutação e reroll (a Celestina
-- continua só de chefe e nunca é paga).
--
-- Onde aparecem (todas grátis): super raro em qualquer bioma, Ovo de Bioma dos
-- biomas do elemento, Ovo de Chefe / Premium e Laboratório de Mutação.
-- Atributos: perfil do Comum _01 do mesmo elemento × fator da raridade.
-- Nomes originais em pt-BR (nada de marca, personagem ou franquia).

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Slimes = loadSibling("Slimes")

local FACTOR = { Lendario = 3.3, Mitico = 3.8 }
local INCOME = { Lendario = 0.7, Mitico = 4 }

-- elemento → { prefixo, nome Lendário (ou false), nome Mítico (ou false), descrição }
local ROWS: { { any } } = {
	{ "Normal", "normal", "Pudimperador", "Gelatíssimo" },
	{ "Fogo", "fogo", "Labaredão", "Astrochama" },
	{ "Agua", "agua", "Tsunamelo", "Abissálio" },
	{ "Planta", "planta", "Selvarco", "Gaiafolha" },
	{ "Eletrico", "eletrico", "Voltarca", "Tempestrovo" },
	{ "Gelo", "gelo", "Glaciarca", "Auroragelo" },
	{ "Lutador", "lutador", "Punhorei", "Titanopunho" },
	{ "Veneno", "veneno", "Peçonhaldo", "Miasmor" },
	{ "Terra", "terra", "Terremolho", "Tectônio" },
	{ "Voador", "voador", false, "Ventauro" },
	{ "Psiquico", "psiquico", false, "Oraculim" },
	{ "Inseto", "inseto", false, "Escaravelux" },
	{ "Pedra", "pedra", false, "Megalítio" },
	{ "Fantasma", "fantasma", false, "Espectralis" },
	{ "Dragao", "dragao", false, "Dracolume" },
	{ "Sombrio", "sombrio", "Breuzarca", false },
	{ "Metal", "metal", "Cromarca", false },
	{ "Fada", "fada", "Encantália", "Feérica" },
}

local function commonStats(prefix: string): any
	for _, slime in Slimes do
		if slime.id == `slime_{prefix}_01` then
			return slime.baseStats
		end
	end
	error(`ApexSlimes: falta slime_{prefix}_01`)
end

local function scaled(stats: any, factor: number): any
	return {
		hp = math.floor(stats.hp * factor * 1.15 + 0.5),
		atk = math.floor(stats.atk * factor + 0.5),
		def = math.floor(stats.def * factor + 0.5),
		spAtk = math.floor(stats.spAtk * factor + 0.5),
		spDef = math.floor(stats.spDef * factor + 0.5),
		spd = math.floor(stats.spd * factor * 0.9 + 0.5),
	}
end

local ApexSlimes = {}
for _, row in ROWS do
	local elementId, prefix = row[1], row[2]
	local base = commonStats(prefix)
	for index, rarityId in { "Lendario", "Mitico" } do
		local name = row[2 + index]
		if type(name) == "string" then
			table.insert(ApexSlimes, {
				id = `slime_{prefix}_0{4 + index}`,
				displayName = name,
				elementId = elementId,
				rarityId = rarityId,
				baseIncome = INCOME[rarityId],
				baseStats = scaled(base, FACTOR[rarityId]),
				apex = true,
			})
		end
	end
end

return ApexSlimes
