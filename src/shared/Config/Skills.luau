--!strict

-- Golpes por elemento: 3 por elemento (18 × 3 = 54).
--   kind "basic":   ataque básico, sem recarga. Todo slime sabe.
--   kind "strong":  ataque forte com recarga (em rodadas).
--   kind "utility": golpe de suporte (buff, debuff, escudo, cura ou status).
-- Nomes originais em pt-BR. O conceito lembra golpes clássicos de RPG de
-- monstros (faísca, jato de chamas, esguicho, chicote de planta, pedrada,
-- raio de gelo...), mas nenhum nome vem de franquia.
--
-- Rodada 6: cada golpe é Físico (Ataque × Defesa) ou Elemental (Poder Elemental ×
-- Resistência Elemental), em `categoryById` no fim do arquivo. Todo golpe, físico
-- ou elemental, tem elemento e SEMPRE passa pela tabela de tipos e pelo bônus de
-- mesmo elemento. A fórmula fica em Config/Combat (estilo clássico).
--
-- Efeitos (`effect`):
--   buff     { stat, amount, turns }       no próprio slime (atk/def/spd, +fração)
--   debuff   { stat, amount, turns }       no alvo (−fração)
--   shield   { amount }                    escudo = fração do HP máximo
--   heal     { amount }                    cura = fração do HP máximo
--   status   { status, chance, turns }     no alvo (ver Skills.statuses)
--   Ataque forte pode ter `effect` com `chance` (aplica depois do dano).
--
-- Quem aprende o quê (`unlock`): pontos = (ordem da raridade − 1) + estrelas.
--   básico sempre; suporte com ≥ 1 ponto; forte com ≥ 2 pontos.
--   Comum: suporte com 1★, forte com 2★. Incomum: suporte já, forte com 1★.
--   Raro ou melhor: os três. Chefes sabem os três.
--
-- `fx` é a chave do efeito visual (client/SkillFx). `visual` descreve o efeito.

export type SkillEffect = {
	type: string,
	stat: string?,
	amount: number?,
	turns: number?,
	status: string?,
	chance: number?,
}

export type SkillDef = {
	id: string,
	displayName: string,
	elementId: string,
	kind: string,
	-- "physical" ou "elemental" (preenchido por categoryById).
	category: string?,
	power: number,
	cooldown: number,
	effect: SkillEffect?,
	fx: string,
	description: string,
	visual: string,
}

local function basic(
	id: string,
	name: string,
	elementId: string,
	description: string,
	visual: string
): SkillDef
	return {
		id = id,
		displayName = name,
		elementId = elementId,
		kind = "basic",
		power = 40,
		cooldown = 0,
		effect = nil,
		fx = id,
		description = description,
		visual = visual,
	}
end

local function strong(
	id: string,
	name: string,
	elementId: string,
	power: number,
	cooldown: number,
	effect: SkillEffect?,
	description: string,
	visual: string
): SkillDef
	return {
		id = id,
		displayName = name,
		elementId = elementId,
		kind = "strong",
		power = power,
		cooldown = cooldown,
		effect = effect,
		fx = id,
		description = description,
		visual = visual,
	}
end

local function utility(
	id: string,
	name: string,
	elementId: string,
	cooldown: number,
	effect: SkillEffect,
	description: string,
	visual: string
): SkillDef
	return {
		id = id,
		displayName = name,
		elementId = elementId,
		kind = "utility",
		power = 0,
		cooldown = cooldown,
		effect = effect,
		fx = id,
		description = description,
		visual = visual,
	}
end

local list: { SkillDef } = {
	-- Normal -------------------------------------------------------------------------
	basic(
		"normal_trombada",
		"Trombada Gelatinosa",
		"Normal",
		"Investe com o corpo mole.",
		"o atacante dá um bote até o alvo; anel de poeira branca no impacto"
	),
	strong(
		"normal_pancada",
		"Pancada Elástica",
		"Normal",
		80,
		3,
		nil,
		"Estica, ganha impulso e acerta com tudo.",
		"onda de choque em anel branco-creme que cresce no alvo + estrelinhas"
	),
	utility(
		"normal_grito",
		"Grito Fofo",
		"Normal",
		4,
		{ type = "debuff", stat = "atk", amount = 0.25, turns = 3 },
		"Um grito tão fofo que o alvo perde a vontade de bater (−25% ATK).",
		"anéis sonoros (círculos finos) saindo do atacante em direção ao alvo"
	),
	-- Fogo ---------------------------------------------------------------------------
	basic(
		"fogo_fagulha",
		"Fagulha Saltitante",
		"Fogo",
		"Cospe brasas que quicam até o alvo.",
		"3 bolinhas de brasa laranja quicando em arco até o alvo, faíscas"
	),
	strong(
		"fogo_jato",
		"Jato Escaldante",
		"Fogo",
		85,
		3,
		{ type = "status", status = "queimadura", chance = 0.3, turns = 3 },
		"Jato contínuo de chamas (30% de queimar).",
		"jato de chamas contínuo (feixe + partículas de fogo) do atacante ao alvo"
	),
	utility(
		"fogo_brasas",
		"Brasas Hipnóticas",
		"Fogo",
		4,
		{ type = "status", status = "queimadura", chance = 0.85, turns = 3 },
		"Chamas azuladas que rodeiam o alvo e queimam (85%).",
		"3 chamas azul-violeta girando em volta do alvo"
	),
	-- Água ---------------------------------------------------------------------------
	basic(
		"agua_esguicho",
		"Esguicho Borbulhante",
		"Agua",
		"Um esguicho de água com bolhas.",
		"filete de água (feixe azul) com bolhas, respingo no alvo"
	),
	strong(
		"agua_mare",
		"Canhão de Maré",
		"Agua",
		85,
		3,
		nil,
		"Dispara uma coluna de água pressurizada.",
		"feixe grosso de água que gira (espiral) + respingo grande"
	),
	utility(
		"agua_bolha",
		"Bolha Protetora",
		"Agua",
		4,
		{ type = "shield", amount = 0.25 },
		"Se envolve numa bolha que absorve 25% do HP máximo.",
		"bolha transparente azul em volta do atacante, aparece e pulsa"
	),
	-- Planta -------------------------------------------------------------------------
	basic(
		"planta_laco",
		"Laço de Trepadeira",
		"Planta",
		"Uma trepadeira estala no alvo.",
		"cipó verde (cilindros encadeados) que se estica e chicoteia o alvo"
	),
	strong(
		"planta_petalas",
		"Ciclone de Pétalas",
		"Planta",
		80,
		3,
		nil,
		"Folhas e pétalas afiadas em redemoinho.",
		"muitas folhas/pétalas (peças finas) girando em espiral até o alvo"
	),
	utility(
		"planta_esporos",
		"Esporos Sonolentos",
		"Planta",
		5,
		{ type = "status", status = "sono", chance = 0.75, turns = 2 },
		"Nuvem de esporos que faz dormir (75%).",
		"nuvem de partículas amarelo-esverdeadas caindo sobre o alvo"
	),
	-- Elétrico -----------------------------------------------------------------------
	basic(
		"eletrico_faisca",
		"Faísca Zigue-Zague",
		"Eletrico",
		"Um raiozinho em zigue-zague.",
		"raio pequeno em zigue-zague (segmentos neon amarelos) do atacante ao alvo"
	),
	strong(
		"eletrico_trovoada",
		"Trovoada Estática",
		"Eletrico",
		85,
		3,
		{ type = "status", status = "paralisia", chance = 0.3, turns = 2 },
		"Um raio cai do céu no alvo (30% de paralisar).",
		"raio grande em zigue-zague caindo do céu no alvo + clarão"
	),
	utility(
		"eletrico_campo",
		"Campo Formigante",
		"Eletrico",
		4,
		{ type = "status", status = "paralisia", chance = 0.8, turns = 2 },
		"Onda de estática que paralisa (80%).",
		"anel elétrico amarelo que se expande no chão em volta do alvo"
	),
	-- Gelo ---------------------------------------------------------------------------
	basic(
		"gelo_estilhaco",
		"Estilhaço Gelado",
		"Gelo",
		"Atira lascas de gelo.",
		"3 lascas de gelo (cunhas azul-claras) voando retas até o alvo"
	),
	strong(
		"gelo_feixe",
		"Feixe Polar",
		"Gelo",
		85,
		3,
		{ type = "status", status = "congelado", chance = 0.2, turns = 1 },
		"Raio congelante (20% de congelar).",
		"feixe azul-claro brilhante + cristais de gelo aparecendo no alvo"
	),
	utility(
		"gelo_sopro",
		"Sopro Congelante",
		"Gelo",
		5,
		{ type = "status", status = "congelado", chance = 0.6, turns = 1 },
		"Sopro gelado que pode congelar (60%).",
		"cone de névoa branca/flocos saindo do atacante; bloco de gelo no alvo"
	),
	-- Lutador ------------------------------------------------------------------------
	basic(
		"lutador_soco",
		"Soco Molenga",
		"Lutador",
		"Um soco de gelatina.",
		"punho (bloco arredondado) voando até o alvo + estalo"
	),
	strong(
		"lutador_chute",
		"Chute Pião",
		"Lutador",
		85,
		3,
		nil,
		"Gira e acerta um chute.",
		"anel/rodamoinho laranja girando no alvo + impacto"
	),
	utility(
		"lutador_zen",
		"Concentração Zen",
		"Lutador",
		4,
		{ type = "buff", stat = "atk", amount = 0.35, turns = 3 },
		"Respira fundo e se concentra (+35% ATK).",
		"aura vermelha subindo do atacante (partículas para cima)"
	),
	-- Veneno -------------------------------------------------------------------------
	basic(
		"veneno_gota",
		"Gota Ácida",
		"Veneno",
		"Cospe uma gota de ácido.",
		"bolha roxa em arco até o alvo, chiado (fumaça) ao acertar"
	),
	strong(
		"veneno_lama",
		"Onda de Lodo Tóxico",
		"Veneno",
		80,
		3,
		{ type = "status", status = "veneno", chance = 0.3, turns = 3 },
		"Onda de lodo tóxico (30% de envenenar).",
		"onda/muro de lodo roxo que avança pelo chão até o alvo"
	),
	utility(
		"veneno_nevoa",
		"Névoa Venenosa",
		"Veneno",
		4,
		{ type = "status", status = "veneno", chance = 0.9, turns = 3 },
		"Névoa roxa que envenena (90%).",
		"nuvem roxa densa (partículas de fumaça) cobrindo o alvo"
	),
	-- Terra --------------------------------------------------------------------------
	basic(
		"terra_lama",
		"Punhado de Lama",
		"Terra",
		"Joga um punhado de lama.",
		"bola marrom em arco que espirra ao acertar"
	),
	strong(
		"terra_tremor",
		"Tremor Rachador",
		"Terra",
		90,
		4,
		nil,
		"Faz o chão tremer e rachar.",
		"rachaduras (blocos finos escuros) correndo pelo chão até o alvo + poeira"
	),
	utility(
		"terra_poeira",
		"Cortina de Poeira",
		"Terra",
		4,
		{ type = "debuff", stat = "atk", amount = 0.25, turns = 3 },
		"Poeira nos olhos do alvo (−25% ATK).",
		"nuvem de poeira bege subindo em volta do alvo"
	),
	-- Voador -------------------------------------------------------------------------
	basic(
		"voador_penas",
		"Rajada de Penas",
		"Voador",
		"Uma lufada com penas.",
		"várias penas brancas (peças finas) voando até o alvo"
	),
	strong(
		"voador_ciclone",
		"Mergulho Ciclone",
		"Voador",
		85,
		3,
		nil,
		"Mergulha envolto em vento.",
		"tornado (anéis empilhados girando) no alvo"
	),
	utility(
		"voador_vento",
		"Vento a Favor",
		"Voador",
		4,
		{ type = "buff", stat = "spd", amount = 0.5, turns = 3 },
		"O vento empurra (+50% VEL).",
		"linhas de vento (trails brancos) passando pelo atacante"
	),
	-- Psíquico -----------------------------------------------------------------------
	basic(
		"psiquico_pulso",
		"Pulso Mental",
		"Psiquico",
		"Anéis de energia mental.",
		"anéis rosa que viajam do atacante até o alvo"
	),
	strong(
		"psiquico_onda",
		"Onda Caleidoscópio",
		"Psiquico",
		85,
		3,
		{ type = "debuff", stat = "spDef", amount = 0.25, turns = 2, chance = 0.3 },
		"Feixe ondulado de cores (30% de −25% Res. Elemental).",
		"feixe ondulado multicor (rosa/roxo/azul) até o alvo"
	),
	utility(
		"psiquico_barreira",
		"Barreira Cintilante",
		"Psiquico",
		4,
		{ type = "shield", amount = 0.3 },
		"Painel de luz que absorve 30% do HP máximo.",
		"painel hexagonal rosa translúcido na frente do atacante"
	),
	-- Inseto -------------------------------------------------------------------------
	basic(
		"inseto_picada",
		"Picada Ligeira",
		"Inseto",
		"Uma ferroada rápida.",
		"agulha verde-limão fina voando reta até o alvo"
	),
	strong(
		"inseto_enxame",
		"Enxame Zumbidor",
		"Inseto",
		80,
		3,
		nil,
		"Um enxame de bichinhos ataca.",
		"vários pontinhos/insetos pequenos voando em nuvem até o alvo"
	),
	utility(
		"inseto_teia",
		"Teia Grudenta",
		"Inseto",
		4,
		{ type = "debuff", stat = "spd", amount = 0.4, turns = 3 },
		"Teia que gruda (−40% VEL).",
		"teia branca (fios cruzados) aparecendo no alvo"
	),
	-- Pedra --------------------------------------------------------------------------
	basic(
		"pedra_pedrada",
		"Pedrada Certeira",
		"Pedra",
		"Arremessa uma pedra.",
		"uma pedra (bloco cinza irregular) voando em arco até o alvo"
	),
	strong(
		"pedra_desabamento",
		"Desabamento Rochoso",
		"Pedra",
		90,
		4,
		nil,
		"Pedras caem do alto no alvo.",
		"várias pedras caindo de cima sobre o alvo"
	),
	utility(
		"pedra_casca",
		"Casca de Granito",
		"Pedra",
		4,
		{ type = "buff", stat = "def", amount = 0.4, turns = 3 },
		"Endurece a casca (+40% DEF).",
		"placas de pedra surgindo em volta do atacante"
	),
	-- Fantasma -----------------------------------------------------------------------
	basic(
		"fantasma_toque",
		"Toque Arrepiante",
		"Fantasma",
		"Uma mão fantasma encosta no alvo.",
		"mão/esfera roxa translúcida flutuando até o alvo"
	),
	strong(
		"fantasma_orbe",
		"Orbe da Penumbra",
		"Fantasma",
		85,
		3,
		{ type = "debuff", stat = "spDef", amount = 0.25, turns = 2, chance = 0.2 },
		"Orbe escuro e frio (20% de −25% Res. Elemental).",
		"esfera roxo-escura com partículas girando, viaja e explode"
	),
	utility(
		"fantasma_ecto",
		"Ectoplasma Restaurador",
		"Fantasma",
		5,
		{ type = "heal", amount = 0.25 },
		"Absorve ectoplasma e recupera 25% do HP.",
		"névoa verde-espectral espiralando para dentro do atacante"
	),
	-- Dragão -------------------------------------------------------------------------
	basic(
		"dragao_arranhao",
		"Arranhão Escamoso",
		"Dragao",
		"Arranha com escamas afiadas.",
		"3 riscos de garra (peças finas neon roxas) no alvo"
	),
	strong(
		"dragao_sopro",
		"Sopro Ancestral",
		"Dragao",
		90,
		4,
		{ type = "status", status = "paralisia", chance = 0.2, turns = 2 },
		"Sopro de energia antiga (20% de paralisar).",
		"cone de chama azul-violeta do atacante ao alvo"
	),
	utility(
		"dragao_danca",
		"Dança Escamosa",
		"Dragao",
		4,
		{ type = "buff", stat = "atk", amount = 0.3, turns = 3 },
		"Uma dança que inflama o espírito (+30% ATK).",
		"espiral de escamas brilhantes subindo em volta do atacante"
	),
	-- Sombrio ------------------------------------------------------------------------
	basic(
		"sombrio_dentada",
		"Dentada Noturna",
		"Sombrio",
		"Uma mordida no escuro.",
		"duas fileiras de dentes (cunhas) fechando no alvo"
	),
	strong(
		"sombrio_rasgo",
		"Rasgo Crepuscular",
		"Sombrio",
		85,
		3,
		{ type = "debuff", stat = "def", amount = 0.25, turns = 2, chance = 0.2 },
		"Corte em meia-lua sombria (20% de −25% DEF).",
		"lâmina em meia-lua escura voando até o alvo"
	),
	utility(
		"sombrio_provocacao",
		"Provocação Maliciosa",
		"Sombrio",
		4,
		{ type = "debuff", stat = "def", amount = 0.35, turns = 3 },
		"Tira o alvo do sério (−35% DEF).",
		"risadinha: símbolos escuros girando sobre o alvo"
	),
	-- Metal --------------------------------------------------------------------------
	basic(
		"metal_martelada",
		"Martelada Metálica",
		"Metal",
		"Bate com a cabeça de metal.",
		"bloco prateado que avança e faísca no impacto"
	),
	strong(
		"metal_disparo",
		"Disparo Cromado",
		"Metal",
		85,
		3,
		{ type = "debuff", stat = "def", amount = 0.25, turns = 2, chance = 0.2 },
		"Feixe prateado ofuscante (20% de −25% DEF).",
		"feixe prateado brilhante + clarão branco"
	),
	utility(
		"metal_blindagem",
		"Blindagem Polida",
		"Metal",
		4,
		{ type = "buff", stat = "def", amount = 0.5, turns = 3 },
		"Pole a blindagem (+50% DEF).",
		"placas metálicas brilhantes encaixando no atacante"
	),
	-- Fada ---------------------------------------------------------------------------
	basic(
		"fada_purpurina",
		"Brisa de Purpurina",
		"Fada",
		"Uma brisa cheia de brilho.",
		"rajada de partículas rosa brilhantes até o alvo"
	),
	strong(
		"fada_cometa",
		"Cometa Encantado",
		"Fada",
		85,
		3,
		{ type = "debuff", stat = "spAtk", amount = 0.25, turns = 2, chance = 0.3 },
		"Uma estrela rosa cai no alvo (30% de −25% Poder Elemental).",
		"estrela rosa (peças) caindo do céu com rastro até o alvo"
	),
	utility(
		"fada_orvalho",
		"Orvalho Encantado",
		"Fada",
		5,
		{ type = "heal", amount = 0.3 },
		"Gotas de orvalho que curam 30% do HP.",
		"gotinhas rosa brilhantes caindo sobre o atacante"
	),
}

-- Rodada 6: categoria de cada golpe. Físico usa Ataque contra Defesa; Elemental usa
-- Poder Elemental contra Resistência Elemental. Os de suporte também têm categoria
-- (aparece na UI), mas não causam dano.
local P, E = "physical", "elemental"
local categoryById: { [string]: string } = {
	normal_trombada = P,
	normal_pancada = P,
	normal_grito = P,
	fogo_fagulha = E,
	fogo_jato = E,
	fogo_brasas = E,
	agua_esguicho = E,
	agua_mare = E,
	agua_bolha = E,
	planta_laco = P,
	planta_petalas = E,
	planta_esporos = E,
	eletrico_faisca = E,
	eletrico_trovoada = E,
	eletrico_campo = E,
	gelo_estilhaco = P,
	gelo_feixe = E,
	gelo_sopro = E,
	lutador_soco = P,
	lutador_chute = P,
	lutador_zen = P,
	veneno_gota = E,
	veneno_lama = E,
	veneno_nevoa = E,
	terra_lama = E,
	terra_tremor = P,
	terra_poeira = P,
	voador_penas = P,
	voador_ciclone = P,
	voador_vento = P,
	psiquico_pulso = E,
	psiquico_onda = E,
	psiquico_barreira = E,
	inseto_picada = P,
	inseto_enxame = P,
	inseto_teia = P,
	pedra_pedrada = P,
	pedra_desabamento = P,
	pedra_casca = P,
	fantasma_toque = P,
	fantasma_orbe = E,
	fantasma_ecto = E,
	dragao_arranhao = P,
	dragao_sopro = E,
	dragao_danca = P,
	sombrio_dentada = P,
	sombrio_rasgo = P,
	sombrio_provocacao = P,
	metal_martelada = P,
	metal_disparo = E,
	metal_blindagem = P,
	fada_purpurina = E,
	fada_cometa = E,
	fada_orvalho = E,
}
for _, skill in list do
	skill.category = categoryById[skill.id]
end

local Skills = {
	-- power deste valor = dano do ataque antigo (ATK cheio).
	basePower = 40,
	-- Pontos = (ordem da raridade − 1) + estrelas.
	unlock = {
		basic = 0,
		utility = 1,
		strong = 2,
	},
	-- Status: efeito por rodada. Só um status por vez (o novo não substitui).
	statuses = {
		queimadura = { displayName = "Queimado", damagePerTurn = 0.06, skipChance = 0 },
		veneno = { displayName = "Envenenado", damagePerTurn = 0.08, skipChance = 0 },
		paralisia = { displayName = "Paralisado", damagePerTurn = 0, skipChance = 0.3 },
		congelado = { displayName = "Congelado", damagePerTurn = 0, skipChance = 1 },
		sono = { displayName = "Dormindo", damagePerTurn = 0, skipChance = 1, wakeOnHit = true },
	},
	-- Escudo e buffs não passam destes tetos.
	maxShieldFraction = 0.5,
	maxStatChange = 0.6,
	-- A IA usa a cura abaixo desta fração de HP.
	healBelow = 0.55,
	list = list,
}

return Skills
