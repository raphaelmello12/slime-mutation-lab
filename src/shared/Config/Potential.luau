--!strict

-- Rodada 6: atributos e Potencial (IV).
--
-- Seis atributos, no modelo dos jogos de criatura clássicos:
--   hp    Vida
--   atk   Ataque                 (golpes Físicos)
--   def   Defesa                 (reduz golpes Físicos)
--   spAtk Poder Elemental        (golpes Elementais)
--   spDef Resistência Elemental  (reduz golpes Elementais)
--   spd   Velocidade             (quem age primeiro)
--
-- Cada slime tem um IV de 0 a 100 em cada atributo. O IV soma um bônus sobre o
-- atributo: atributo × (1 + bonusAtMax × IV / 100). Padrão: IV 100 = +20%.
--
-- Captura, choca e drop sorteiam o IV com distribuição puxada para o meio
-- (soma de 3 uniformes entre `floor` e `midCap`). À parte, em cada atributo:
--   `perfectChance` de sair exatamente 100 e `highChance` de sair entre 91 e 99.
-- Ou seja: acima de 90 ≈ 2,0% por atributo, 100 ≈ 0,3% por atributo; os seis em
-- 100 ao mesmo tempo ≈ 0,003^6 (praticamente impossível na captura).
-- A carga Robux só sobe o piso do meio (não mexe na cauda acima de 90).
--
-- Treino (estação no Laboratório) sobe 1 atributo por vez e só até `trainCap` (90).
-- Acima disso, só captura ou herança na incubadora de mutação.

local Potential = {
	stats = { "hp", "atk", "def", "spAtk", "spDef", "spd" },
	names = {
		hp = "Vida",
		atk = "Ataque",
		def = "Defesa",
		spAtk = "Poder Elemental",
		spDef = "Resistência Elemental",
		spd = "Velocidade",
	},
	short = {
		hp = "VID",
		atk = "ATQ",
		def = "DEF",
		spAtk = "PEL",
		spDef = "REL",
		spd = "VEL",
	},
	-- IV 100 = +20% no atributo.
	bonusAtMax = 0.2,
	-- Nota geral pela média dos 6 IVs. S+ só com média 100 (os seis perfeitos).
	-- Lista do menor piso para o maior. Na captura a média fica perto de 45
	-- (F/D/C/B/A ≈ 6/27/40/22/6%); S pede treino (até 90) ou herança.
	grades = {
		{ id = "F", min = 0 },
		{ id = "D", min = 36 },
		{ id = "C", min = 43 },
		{ id = "B", min = 50 },
		{ id = "A", min = 57 },
		{ id = "S", min = 75 },
		{ id = "S+", min = 100 },
	},
	gradeColors = {
		F = { 150, 150, 160 },
		D = { 176, 184, 196 },
		C = { 96, 196, 120 },
		B = { 80, 160, 240 },
		A = { 176, 112, 232 },
		S = { 255, 196, 60 },
		["S+"] = { 255, 96, 160 },
	},
	roll = {
		perfectChance = 0.003,
		-- Chance de 91–99 (somada à de 100 dá ~2% acima de 90).
		highChance = 0.017,
		floor = 0,
		midCap = 90,
		-- Piso do meio por carga (cargas Robux). Melhora levemente, sem garantir 100.
		chargeFloor = {
			carga_super = 8,
			carga_mestra = 15,
		},
	},
	-- Herança na Incubadora de Mutação: para cada atributo, pega o
	-- IV de um dos pais (50/50) e soma uma variação inteira em [variationMin, variationMax].
	-- A variação puxa um pouco para cima, então gerações seguidas chegam a 100.
	inherit = {
		variationMin = -3,
		variationMax = 5,
		-- Chance extra, por atributo, de o filhote pegar o MAIOR IV dos pais.
		bestParentChance = 0.15,
	},
	training = {
		-- Treino só leva até aqui. Acima: captura ou herança.
		trainCap = 90,
		-- Moedas: +gain por sessão, custo crescente, recarga e limite diário (UTC).
		coins = {
			gain = 3,
			-- custo = baseCost × raridade × (1 + IV atual / growthDiv)^2, arredondado para 10.
			baseCost = 150,
			growthDiv = 30,
			cooldownSeconds = 10 * 60,
			dailySessions = 6,
		},
		-- Robux (dev product "treino_turbo"): +gain na hora, sem recarga e sem limite
		-- diário, mas também só até trainCap.
		robux = {
			gain = 10,
		},
		rarityCostMult = {
			Comum = 1,
			Incomum = 1.5,
			Raro = 2.5,
			Epico = 4,
			Lendario = 6,
			Mitico = 10,
		},
	},
}

return Potential
