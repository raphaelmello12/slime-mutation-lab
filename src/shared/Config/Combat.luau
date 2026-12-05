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
	-- Rodada 4: a base da raridade já é a chance com o selvagem derrotado, então
	-- atordoado e "quase sem HP" valem 1 e HP cheio vale 0,25 (Comum: 8% → 2%).
	capture = {
		hpFactorFull = 0.25,
		hpFactorLow = 1,
		hpCurveExponent = 1,
		stunnedFactor = 1,
		chanceCap = 0.95,
		-- Decisão do Raphael (rodada 4): a carga premium (Robux) multiplica a chance
		-- (~1,9x) E garante aura. false voltaria ao modo antigo (só aura).
		premiumAffectsChance = true,
	},
}

return Combat
