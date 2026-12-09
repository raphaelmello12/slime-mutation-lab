--!strict

-- Rodada 10 (parte 1): regras PURAS das auras no mundo (roda no Lune). O
-- cliente (client/AuraVisual) desenha. Valores em Config/RarityStyle.auras.
-- Aura é só visual: nada aqui mexe em renda, Poder ou luta.

local AuraRules = {}

local function rules(config: any): any
	local style = if type(config.RarityStyle) == "table" then config.RarityStyle else {}
	return if type(style.auras) == "table" then style.auras else {}
end

-- Partículas por segundo (com efeitos reduzidos, bem menos; nunca 0 se havia).
function AuraRules.rate(config: any, base: number, reduced: boolean): number
	if not reduced or base <= 0 then
		return base
	end
	return math.max(1, math.floor(base * (tonumber(rules(config).reducedRateFactor) or 0.35) + 0.5))
end

-- Pode criar mais um Highlight? `live` = quantos as auras já usam.
function AuraRules.canHighlight(config: any, live: number): boolean
	return live < (tonumber(rules(config).highlightBudget) or 20)
end

-- Cor das partículas: da cor da aura até a cor do elemento (misturada).
-- Devolve duas cores RGB { r, g, b } (início e fim do ColorSequence).
function AuraRules.particleColors(
	config: any,
	auraColor: { number },
	elementColor: { number }?
): ({ number }, { number })
	if type(elementColor) ~= "table" then
		return auraColor, auraColor
	end
	local t = math.clamp(tonumber(rules(config).elementTint) or 0.45, 0, 1)
	local mixed = {}
	for index = 1, 3 do
		local a = tonumber(auraColor[index]) or 255
		local b = tonumber(elementColor[index]) or 255
		mixed[index] = math.floor(a + (b - a) * t + 0.5)
	end
	return auraColor, mixed
end

-- Quantas estrelas orbitam no redemoinho.
function AuraRules.orbiters(config: any, reduced: boolean): number
	local all = rules(config)
	return if reduced then tonumber(all.reducedOrbiters) or 1 else tonumber(all.orbiters) or 2
end

return AuraRules
