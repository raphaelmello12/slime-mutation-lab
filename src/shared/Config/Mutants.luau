--!strict

-- Rodada 5: espécies mutantes (híbridas). Só nascem na Incubadora de Mutação
-- (Config/Breeding), quando os dois pais têm exatamente o par de elementos
-- `parents` (a ordem não importa). Nunca aparecem em ovo, bioma, super raro ou loja.
--
-- `elementId` é o elemento usado na luta (golpes e tabela de tipos);
-- `secondaryElementId` é só visual (cor misturada e peças do segundo kit).
-- Mesmo formato de SlimeDef: o Index junta tudo em `slimesById`.

export type MutantDef = {
	id: string,
	displayName: string,
	elementId: string,
	secondaryElementId: string,
	rarityId: string,
	baseIncome: number,
	baseStats: { hp: number, atk: number, def: number, spAtk: number, spDef: number, spd: number },
	mutant: boolean,
	parents: { string },
	description: string,
}

local function mutant(
	id: string,
	displayName: string,
	a: string,
	b: string,
	rarityId: string,
	stats: { number },
	description: string
): MutantDef
	local income = ({ Raro = 0.06, Epico = 0.2, Lendario = 0.7 } :: { [string]: number })[rarityId]
	return {
		id = id,
		displayName = displayName,
		elementId = a,
		secondaryElementId = b,
		rarityId = rarityId,
		baseIncome = income or 0.06,
		baseStats = {
			hp = stats[1],
			atk = stats[2],
			def = stats[3],
			spAtk = stats[4],
			spDef = stats[5],
			spd = stats[6],
		},
		mutant = true,
		parents = { a, b },
		description = description,
	}
end

local Mutants: { MutantDef } = {
	mutant(
		"mut_vaporelo",
		"Vaporelo",
		"Fogo",
		"Agua",
		"Raro",
		{ 80, 17, 14, 22, 16, 16 },
		"Vive soltando nuvenzinhas de vapor."
	),
	mutant(
		"mut_pimentinho",
		"Pimentinho",
		"Fogo",
		"Planta",
		"Raro",
		{ 78, 19, 13, 24, 15, 16 },
		"Uma pimenta que arde só de olhar."
	),
	mutant(
		"mut_aguape",
		"Aguapé",
		"Agua",
		"Planta",
		"Raro",
		{ 84, 15, 17, 19, 19, 14 },
		"Flutua em qualquer poça com uma folha na cabeça."
	),
	mutant(
		"mut_geladinho",
		"Geladinho",
		"Gelo",
		"Agua",
		"Raro",
		{ 82, 17, 14, 21, 19, 14 },
		"Docinho gelado que nunca derrete."
	),
	mutant(
		"mut_lamacudo",
		"Lamaçudo",
		"Terra",
		"Agua",
		"Raro",
		{ 88, 20, 20, 15, 16, 12 },
		"Adora pular em poças de lama."
	),
	mutant(
		"mut_grilofolha",
		"Grilofolha",
		"Inseto",
		"Planta",
		"Raro",
		{ 77, 21, 15, 14, 14, 18 },
		"Canta à noite escondido entre as folhas."
	),
	mutant(
		"mut_cogumelento",
		"Cogumelento",
		"Veneno",
		"Planta",
		"Raro",
		{ 80, 18, 15, 21, 18, 14 },
		"Solta esporos coloridos quando espirra."
	),
	mutant(
		"mut_granizo",
		"Granizo",
		"Pedra",
		"Gelo",
		"Raro",
		{ 84, 19, 26, 14, 15, 11 },
		"Duro por fora, gelado por dentro."
	),
	mutant(
		"mut_enguicho",
		"Enguicho",
		"Eletrico",
		"Agua",
		"Epico",
		{ 106, 21, 16, 30, 18, 21 },
		"Dá choquinhos quando fica animado na água."
	),
	mutant(
		"mut_vulcanito",
		"Vulcanito",
		"Fogo",
		"Terra",
		"Epico",
		{ 112, 23, 19, 30, 22, 15 },
		"Um vulcão de bolso com o topo sempre quente."
	),
	mutant(
		"mut_parafusca",
		"Parafusca",
		"Eletrico",
		"Metal",
		"Epico",
		{ 108, 20, 20, 29, 22, 19 },
		"Parafusos que soltam faísca quando giram."
	),
	mutant(
		"mut_sonhim",
		"Sonhim",
		"Psiquico",
		"Fada",
		"Epico",
		{ 106, 19, 16, 32, 23, 20 },
		"Quem dorme perto dele tem sonhos coloridos."
	),
	mutant(
		"mut_trovoante",
		"Trovoante",
		"Voador",
		"Eletrico",
		"Epico",
		{ 104, 29, 17, 21, 17, 23 },
		"Plana dentro das nuvens de tempestade."
	),
	mutant(
		"mut_punhaco",
		"Punhaço",
		"Lutador",
		"Metal",
		"Epico",
		{ 110, 34, 23, 19, 20, 16 },
		"Treina socando bigornas."
	),
	mutant(
		"mut_assombreu",
		"Assombreu",
		"Fantasma",
		"Sombrio",
		"Lendario",
		{ 148, 31, 22, 41, 29, 25 },
		"Some no escuro e reaparece atrás de você."
	),
	mutant(
		"mut_fornalhudo",
		"Fornalhudo",
		"Dragao",
		"Fogo",
		"Lendario",
		{ 154, 38, 26, 38, 26, 21 },
		"Guarda uma fornalha antiga dentro da barriga."
	),
}

return Mutants
