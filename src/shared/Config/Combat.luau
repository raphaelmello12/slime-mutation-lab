--!strict

-- Fórmula de batalha e de Poder. Tudo aqui é placeholder.

local Combat = {
	-- Rodada 7: não existe nível de slime no v1 (as estrelas fazem esse papel).
	-- Só inimigos de NPC têm `difficulty` (selvagem da zona, chefe, treinador):
	-- cada ponto soma isso aos atributos efetivos, em fração, e 1 ao termo de dano.
	difficultyGrowth = 0.08,
	-- Poder = piso da soma ponderada dos 6 atributos efetivos (rodada 6).
	weights = {
		hp = 0.5,
		atk = 1,
		def = 0.75,
		spAtk = 1,
		spDef = 0.75,
		spd = 1,
	},
	-- Rodada 6: fórmula de dano no estilo clássico.
	--   L = baseLevel + dificuldade (só NPC) + rarityLevelBonus[raridade]
	--   base = (2 × L / 5 + 2) × poder do golpe × A / D / divisor + flat
	--   dano = base × mesmo elemento (stab) × tipo × variação [varianceMin, varianceMax]
	-- A/D = Ataque/Defesa (Físico) ou Poder Elemental/Resistência Elemental (Elemental),
	-- já com buffs e debuffs. Tipo 0 = sem dano. Dano mínimo 1.
	-- O bônus de raridade no nível mantém lutas entre Épicos tão curtas quanto entre
	-- Comuns (o HP cresce com a raridade).
	damage = {
		-- Termo fixo da fórmula (não é nível de slime).
		baseLevel = 1,
		divisor = 25,
		flat = 2,
		stab = 1.25,
		rarityLevelBonus = {
			Comum = 0,
			Incomum = 3,
			Raro = 6,
			Epico = 10,
			Lendario = 15,
			Mitico = 20,
		},
	},
	varianceMin = 0.85,
	varianceMax = 1,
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
