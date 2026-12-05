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
	-- Bônus de captura quando o alvo está machucado: 1 + (1 - hpRestante) * escala.
	captureHpBonusScale = 0.5,
	-- Teto da chance mostrada e rolada, antes da pity.
	captureChanceCap = 1,
}

return Combat
