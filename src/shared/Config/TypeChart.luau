--!strict

-- Tabela de vantagens entre os 18 elementos, como MATRIZ.
-- Linha = elemento que ataca; coluna = elemento que defende (mesma ordem de `order`).
-- Valores: X = 2 (super eficaz), 1 = normal, H = 0,5 (pouco eficaz), Z = 0 (sem efeito).
-- A estrutura segue o modelo clássico de 18 tipos de RPG de monstros (só a mecânica).
-- Sugestões de identidade própria (nomes e 2-3 confrontos) estão em NOTES-RODADA-4.md;
-- nada daquilo foi aplicado aqui.
--
-- `chart` (mapa atacante → defensor → multiplicador) é derivado da matriz no fim do
-- arquivo; TypeChart.multiplier lê o mapa.

local X = 2
local H = 0.5
local Z = 0

local order = {
	"Normal",
	"Fogo",
	"Agua",
	"Planta",
	"Eletrico",
	"Gelo",
	"Lutador",
	"Veneno",
	"Terra",
	"Voador",
	"Psiquico",
	"Inseto",
	"Pedra",
	"Fantasma",
	"Dragao",
	"Sombrio",
	"Metal",
	"Fada",
}

-- stylua: ignore
local matrix = {
	--No Fo Ag Pl El Ge Lu Ve Te Vo Ps In Pe Fa Dr So Me Fd  (defensor)
	{ 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, H, Z, 1, 1, H, 1 }, -- Normal
	{ 1, H, H, X, 1, X, 1, 1, 1, 1, 1, X, H, 1, H, 1, X, 1 }, -- Fogo
	{ 1, X, H, H, 1, 1, 1, 1, X, 1, 1, 1, X, 1, H, 1, 1, 1 }, -- Agua
	{ 1, H, X, H, 1, 1, 1, H, X, H, 1, H, X, 1, H, 1, H, 1 }, -- Planta
	{ 1, 1, X, H, H, 1, 1, 1, Z, X, 1, 1, 1, 1, H, 1, 1, 1 }, -- Eletrico
	{ 1, H, H, X, 1, H, 1, 1, X, X, 1, 1, 1, 1, X, 1, H, 1 }, -- Gelo
	{ X, 1, 1, 1, 1, X, 1, H, 1, H, H, H, X, Z, 1, X, X, H }, -- Lutador
	{ 1, 1, 1, X, 1, 1, 1, H, H, 1, 1, 1, H, H, 1, 1, Z, X }, -- Veneno
	{ 1, X, 1, H, X, 1, 1, X, 1, Z, 1, H, X, 1, 1, 1, X, 1 }, -- Terra
	{ 1, 1, 1, X, H, 1, X, 1, 1, 1, 1, X, H, 1, 1, 1, H, 1 }, -- Voador
	{ 1, 1, 1, 1, 1, 1, X, X, 1, 1, H, 1, 1, 1, 1, Z, H, 1 }, -- Psiquico
	{ 1, H, 1, X, 1, 1, H, H, 1, H, X, 1, 1, H, 1, X, H, H }, -- Inseto
	{ 1, X, 1, 1, 1, X, H, 1, H, X, 1, X, 1, 1, 1, 1, H, 1 }, -- Pedra
	{ Z, 1, 1, 1, 1, 1, 1, 1, 1, 1, X, 1, 1, X, 1, H, 1, 1 }, -- Fantasma
	{ 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, X, 1, H, Z }, -- Dragao
	{ 1, 1, 1, 1, 1, 1, H, 1, 1, 1, X, 1, 1, X, 1, H, 1, H }, -- Sombrio
	{ 1, H, H, 1, H, X, 1, 1, 1, 1, 1, 1, X, 1, 1, 1, H, X }, -- Metal
	{ 1, H, 1, 1, 1, 1, X, H, 1, 1, 1, 1, 1, 1, X, X, H, 1 }, -- Fada
}

local chart: { [string]: { [string]: number } } = {}
for row, attacker in order do
	local line: { [string]: number } = {}
	for column, defender in order do
		local value = matrix[row][column]
		if value ~= 1 then
			line[defender] = value
		end
	end
	chart[attacker] = line
end

local TypeChartConfig = {
	defaultMultiplier = 1,
	order = order,
	matrix = matrix,
	chart = chart,
	-- Textos do pop-up de eficácia na luta.
	labels = {
		super = "Super eficaz!",
		weak = "Pouco eficaz",
		immune = "Sem efeito",
	},
}

return TypeChartConfig
