--!strict

-- Rodada 7: espécies de EVENTO SAZONAL (Natal). Originais do jogo, nomes pt-BR.
-- Só aparecem durante o evento (Vila Nevada, Ovo de Natal, chefe e calendário);
-- depois ficam como raridade de coleção (continuam no save, na Slimedex na
-- categoria "Eventos", em trocas, fusão etc.). Nunca entram em ovo comum,
-- bioma normal, super raro ou incubadora.
--
-- Mesmo formato de SlimeDef (o Index junta em `slimesById`/`AllSlimes`).
-- `defaultCosmetics` = acessórios de Natal que a espécie já usa (gorro, cachecol,
-- pisca-pisca...); somem se o jogador equipar outro item no mesmo slot.

export type EventSlimeDef = {
	id: string,
	displayName: string,
	elementId: string,
	secondaryElementId: string?,
	rarityId: string,
	baseIncome: number,
	baseStats: { hp: number, atk: number, def: number, spAtk: number, spDef: number, spd: number },
	eventId: string,
	defaultCosmetics: { string },
	description: string,
}

local INCOME: { [string]: number } =
	{ Comum = 0.005, Incomum = 0.02, Raro = 0.06, Epico = 0.2, Lendario = 0.7 }

local function slime(
	id: string,
	displayName: string,
	elementId: string,
	secondary: string?,
	rarityId: string,
	stats: { number },
	cosmetics: { string },
	description: string
): EventSlimeDef
	return {
		id = id,
		displayName = displayName,
		elementId = elementId,
		secondaryElementId = secondary,
		rarityId = rarityId,
		baseIncome = INCOME[rarityId] or 0.005,
		baseStats = {
			hp = stats[1],
			atk = stats[2],
			def = stats[3],
			spAtk = stats[4],
			spDef = stats[5],
			spd = stats[6],
		},
		eventId = "natal",
		defaultCosmetics = cosmetics,
		description = description,
	}
end

local EventSlimes: { EventSlimeDef } = {
	slime(
		"evt_floquinho",
		"Floquinho",
		"Gelo",
		nil,
		"Comum",
		{ 43, 10, 11, 12, 13, 10 },
		{ "gorro_natal" },
		"Nasce do primeiro floco de neve da noite e nunca tira o gorro."
	),
	slime(
		"evt_biscoitinho",
		"Biscoitinho",
		"Normal",
		nil,
		"Comum",
		{ 44, 11, 10, 10, 11, 11 },
		{ "cachecol_natal" },
		"Cheira a gengibre e canela. Adora ficar perto do forno."
	),
	slime(
		"evt_pinheirinho",
		"Pinheirinho",
		"Planta",
		"Gelo",
		"Incomum",
		{ 58, 13, 14, 14, 14, 11 },
		{ "pisca_pisca" },
		"Um pinheiro de geleia todo enfeitado de luzinhas."
	),
	slime(
		"evt_sinetinho",
		"Sinetinho",
		"Metal",
		nil,
		"Raro",
		{ 74, 16, 21, 15, 18, 13 },
		{ "laco_natal" },
		"Toca um sininho a cada pulo. Dá para ouvir de longe."
	),
	slime(
		"evt_estrelucia",
		"Estrelúcia",
		"Fada",
		"Gelo",
		"Epico",
		{ 104, 18, 18, 28, 24, 19 },
		{ "estrela_natal" },
		"Brilha como a estrela do topo da árvore."
	),
	slime(
		"evt_renilho",
		"Renilho",
		"Voador",
		"Gelo",
		"Epico",
		{ 102, 24, 17, 20, 18, 24 },
		{ "chifre_rena" },
		"Puxa trenós de neve pela Vila Nevada. Só aparece com o chefe ou de presente."
	),
}

return EventSlimes
