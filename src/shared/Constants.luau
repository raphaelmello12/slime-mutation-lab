--!strict

-- Números de regra do jogo. Economia fina (preço, renda, pesos) fica em Config/.

local Constants = {
	STARTING_COINS = 150,
	MAX_SLOTS = 25,
	-- Renda passiva continua por no máximo 8 horas fora do servidor.
	OFFLINE_CAP_SECONDS = 8 * 60 * 60,
	-- Rodada 4: offline rende só esta fração da renda (para a renda passiva não
	-- encher o bolso de quem não joga e as cópias continuarem escassas).
	OFFLINE_INCOME_FACTOR = 0.1,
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
	-- Time, prateleira e liberar.
	LAB_RATE_LIMIT = 6,
	LAB_RATE_WINDOW_SECONDS = 2,
	-- Recibos lembrados por perfil para não creditar o mesmo PurchaseId duas vezes.
	RECEIPT_HISTORY_LIMIT = 200,
	-- Poção de sorte acumula até este total a partir de agora.
	LUCK_BOOST_CAP_SECONDS = 2 * 60 * 60,
	-- Quanto o ProcessReceipt espera o perfil carregar e o save confirmar.
	RECEIPT_PROFILE_WAIT_SECONDS = 15,
	RECEIPT_SAVE_WAIT_SECONDS = 20,
	-- Distância máxima (studs) do prompt de luta com um slime selvagem.
	WILD_PROMPT_DISTANCE = 12,
}

return Constants
