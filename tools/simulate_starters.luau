-- Rodada 15 (A2): quanto cada inicial vence SOZINHO na Clareira.
-- Uso: `lune run tools/simulate_starters [lutas por par]`
--
-- Para cada inicial (Config/Tutorial.choices) e cada selvagem da Clareira
-- (pesos reais de Spawning.odds), simula lutas 1x1 com IVs sorteados como no
-- jogo. Mostra a taxa de vitória ponderada pela tabela de spawn:
--   - "sem ajuda": a luta normal (depois da ajuda de iniciante acabar);
--   - "ajuda (N capturas)": a ajuda de Config/Tutorial.firstCapture.assist
--     enquanto o jogador tem N capturas.

local process = require("@lune/process")
local config = require("./load_config")
local Starters = require("./starter_odds")

local fightsPerPair = tonumber(process.args[1]) or 200

print("| Inicial | Sem ajuda | Ajuda (0 capturas) | Ajuda (1 captura) | Ajuda (2 capturas) |")
print("|---|---|---|---|---|")
for _, choice in config.Tutorial.choices do
	local cells = {}
	table.insert(
		cells,
		string.format("%.0f%%", 100 * Starters.winRate(config, choice.slimeId, nil, fightsPerPair))
	)
	for captures = 0, 2 do
		table.insert(
			cells,
			string.format(
				"%.0f%%",
				100 * Starters.winRate(config, choice.slimeId, captures, fightsPerPair)
			)
		)
	end
	print(`| {choice.elementId} | {table.concat(cells, " | ")} |`)
end
