--!strict

-- Fórmula de batalha e de Poder. Tudo aqui é placeholder.

local Combat = {
	-- Cada nível acima de 1 soma isso aos atributos efetivos, em fração.
	levelGrowth = 0.08,
	-- Poder = piso da soma ponderada dos atributos efetivos.
	weights = {
		hp = 0.5,
		atk = 2,
		def = 1.5,
		spd = 1,
	},
	-- Quanto da DEF vira redução plana do dano.
	defenseFactor = 0.45,
	varianceMin = 0.9,
	varianceMax = 1.1,
	maxTurns = 250,
	teamSize = 3,
	-- Captura (só dentro de uma luta):
	-- chance = base da raridade × fator de HP × carga × sorte × pistola, com teto.
	-- fator de HP = hpFactorFull + (hpFactorLow - hpFactorFull) × (1 - hp)^hpCurveExponent
	-- Atordoado (HP 0, vencido) usa stunnedFactor, o maior de todos.
	capture = {
		hpFactorFull = 0.35,
		hpFactorLow = 1.6,
		hpCurveExponent = 1,
		stunnedFactor = 2.2,
		chanceCap = 0.95,
		-- false = carga premium só muda a aura, nunca a chance.
		premiumAffectsChance = false,
	},
}

return Combat
