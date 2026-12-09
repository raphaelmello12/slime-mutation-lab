--!strict

-- Golpes na luta: quem aprende o quê e qual golpe a luta automática escolhe.
-- Puro (roda no Lune). Os números ficam em Config/Skills.

local function load(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local TypeChart = load("TypeChart")

local SkillRules = {}

-- Ordem em que os golpes aparecem na UI.
SkillRules.KINDS = { "basic", "utility", "strong" }

SkillRules.KIND_NAMES = {
	basic = "Básico",
	utility = "Suporte",
	strong = "Forte",
}

-- Pontos de aprendizado = (ordem da raridade − 1) + estrelas.
function SkillRules.points(config: any, rarityId: string, stars: number?): number
	local rarity = config.raritiesById[rarityId]
	local order = if rarity ~= nil and type(rarity.order) == "number" then rarity.order else 1
	local starCount = if type(stars) == "number" then math.max(0, stars) else 0
	return (order - 1) + starCount
end

-- Golpes que este slime sabe, na ordem básico, suporte, forte.
-- `all` = true ensina os três (chefes).
function SkillRules.learned(
	config: any,
	elementId: string,
	rarityId: string,
	stars: number?,
	all: boolean?
): { any }
	local kit = config.skillsByElement[elementId]
	local list = {}
	if kit == nil then
		return list
	end
	local points = SkillRules.points(config, rarityId, stars)
	local unlock = config.Skills.unlock or {}
	for _, kind in SkillRules.KINDS do
		local skill = kit[kind]
		local needed = if type(unlock[kind]) == "number" then unlock[kind] else 0
		if skill ~= nil and (all == true or points >= needed) then
			table.insert(list, skill)
		end
	end
	return list
end

-- Pontos que faltam para aprender cada tipo (0 = já sabe). Para a UI.
function SkillRules.missingPoints(
	config: any,
	rarityId: string,
	stars: number?
): { [string]: number }
	local points = SkillRules.points(config, rarityId, stars)
	local unlock = config.Skills.unlock or {}
	local result: { [string]: number } = {}
	for _, kind in SkillRules.KINDS do
		local needed = if type(unlock[kind]) == "number" then unlock[kind] else 0
		result[kind] = math.max(0, needed - points)
	end
	return result
end

local function selfTarget(skill: any): boolean
	local effect = skill.effect
	if skill.kind ~= "utility" or effect == nil then
		return false
	end
	return effect.type == "buff" or effect.type == "heal" or effect.type == "shield"
end
SkillRules.selfTarget = selfTarget

-- O suporte vale a pena agora? (sem desperdiçar cura com HP cheio, etc.)
local function useful(skill: any, unit: any, target: any, config: any): boolean
	local effect = skill.effect
	if effect == nil then
		return false
	end
	local kind = effect.type
	if kind == "heal" then
		local below = if type(config.Skills.healBelow) == "number"
			then config.Skills.healBelow
			else 0.55
		return unit.hp / unit.maxHp < below
	end
	if kind == "shield" then
		return (unit.shield or 0) <= 0 and unit.hp / unit.maxHp < 0.95
	end
	if kind == "buff" then
		local current = unit.buffs ~= nil and unit.buffs[effect.stat] or nil
		return current == nil
	end
	if target == nil then
		return false
	end
	local multiplier = TypeChart.multiplier(config.TypeChart, skill.elementId, target.elementId)
	if multiplier <= 0 then
		return false
	end
	if kind == "debuff" then
		local current = target.debuffs ~= nil and target.debuffs[effect.stat] or nil
		return current == nil
	end
	if kind == "status" then
		return target.status == nil
	end
	return false
end

-- Escolhe o golpe da vez: suporte útil > forte pronto (com efeito) > básico.
-- `unit` precisa de skills, cooldowns, hp, maxHp, shield, buffs; `target` de
-- elementId, status, debuffs.
function SkillRules.choose(unit: any, target: any, config: any): any?
	local skills = unit.skills or {}
	local cooldowns = unit.cooldowns or {}
	local basic: any = nil
	local strongSkill: any = nil
	for _, skill in skills do
		local ready = (cooldowns[skill.id] or 0) <= 0
		if skill.kind == "utility" and ready and useful(skill, unit, target, config) then
			return skill
		elseif skill.kind == "strong" and ready then
			strongSkill = skill
		elseif skill.kind == "basic" then
			basic = skill
		end
	end
	if strongSkill ~= nil and target ~= nil then
		local multiplier =
			TypeChart.multiplier(config.TypeChart, strongSkill.elementId, target.elementId)
		if multiplier > 0 then
			return strongSkill
		end
	end
	return basic
end

-- Texto do pop-up de eficácia ("" quando é normal).
function SkillRules.effectivenessLabel(config: any, multiplier: number): string
	local labels = config.TypeChart.labels or {}
	if multiplier <= 0 then
		return labels.immune or "Sem efeito"
	elseif multiplier > 1 then
		return labels.super or "Super eficaz!"
	elseif multiplier < 1 then
		return labels.weak or "Pouco eficaz"
	end
	return ""
end

local STAT_NAMES = { atk = "ATQ", def = "DEF", spAtk = "PEL", spDef = "REL", spd = "VEL" }

SkillRules.CATEGORY_NAMES = { physical = "Físico", elemental = "Elemental" }

-- Descrição curta do efeito para a UI ("+35% ATK por 3 rodadas", "Escudo 25%").
function SkillRules.effectText(config: any, effect: any?): string
	if effect == nil then
		return ""
	end
	local amount = if type(effect.amount) == "number" then effect.amount else 0
	local percent = math.floor(amount * 100 + 0.5)
	local chance = if type(effect.chance) == "number" and effect.chance < 1
		then ` ({math.floor(effect.chance * 100 + 0.5)}%)`
		else ""
	local turns = if type(effect.turns) == "number" then ` por {effect.turns} rodadas` else ""
	local stat = STAT_NAMES[effect.stat or ""] or tostring(effect.stat)
	if effect.type == "buff" then
		return `+{percent}% {stat}{turns}{chance}`
	elseif effect.type == "debuff" then
		return `−{percent}% {stat} no alvo{turns}{chance}`
	elseif effect.type == "shield" then
		return `Escudo de {percent}% do HP`
	elseif effect.type == "heal" then
		return `Cura {percent}% do HP`
	elseif effect.type == "status" then
		local status = config.Skills.statuses[effect.status or ""]
		local name = if status ~= nil then status.displayName else tostring(effect.status)
		return `{name}{turns}{chance}`
	end
	return ""
end

return SkillRules
