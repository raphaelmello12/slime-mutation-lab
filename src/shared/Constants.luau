--!strict

-- Números de regra do jogo. Economia fina (preço, renda, pesos) fica em Config/.

local Constants = {
	STARTING_COINS = 150,
	MAX_SLOTS = 25,
	-- Renda passiva continua por no máximo 8 horas fora do servidor.
	OFFLINE_CAP_SECONDS = 8 * 60 * 60,
	INCOME_TICK_SECONDS = 1,
	-- Sorte base. Gamepass de 2x entra neste multiplicador, no servidor.
	BASE_LUCK = 1,
	DATASTORE_NAME = "SlimeLab_PlayerData_v1",
	-- Pedidos de choca por jogador. Auto-hatch futuro não passa por esse remote.
	HATCH_RATE_LIMIT = 5,
	HATCH_RATE_WINDOW_SECONDS = 1,
	STATE_RATE_LIMIT = 4,
	STATE_RATE_WINDOW_SECONDS = 2,
	BATTLE_RATE_LIMIT = 3,
	BATTLE_RATE_WINDOW_SECONDS = 2,
	CAPTURE_RATE_LIMIT = 4,
	CAPTURE_RATE_WINDOW_SECONDS = 2,
	SHOP_RATE_LIMIT = 4,
	SHOP_RATE_WINDOW_SECONDS = 2,
}

return Constants
