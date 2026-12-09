--!strict

-- Rodada 5: trocas entre jogadores. Regras puras em shared/Trade.luau.
--
-- Só moedas, slimes e materiais de chefe. NUNCA Robux, cargas, poções, créditos
-- de fusão, pulos da incubadora ou cosméticos (itens comprados com Robux não
-- entram em troca). Não existe nada aleatório numa troca (sem aposta).
-- Fluxo: pedido → janela → os dois aceitam → contagem de `countdownSeconds`
-- (qualquer mudança zera os aceites) → troca atômica no servidor → save + log.
-- Taxa: `feeRate` das moedas oferecidas some da economia (quem recebe ganha o resto).

local Trading = {
	enabled = true,
	-- Idade mínima da CONTA Roblox (Player.AccountAge, em dias) dos dois lados.
	minAccountAgeDays = 3,
	-- Slime recém-capturado, chocado, nascido na incubadora ou fundido fica preso.
	lockSeconds = 24 * 3600,
	-- Slime recebido numa troca também volta a travar (evita repasse rápido).
	relockOnTrade = true,
	feeRate = 0.05,
	countdownSeconds = 3,
	maxSlimesPerSide = 6,
	maxCoinsPerSide = 10000000,
	-- Pedido sem resposta expira.
	requestSeconds = 30,
	-- Pedidos por jogador (anti-spam).
	requestCooldownSeconds = 5,
	-- Entradas do log de trocas guardadas no perfil.
	profileLogLimit = 30,
	-- Log global (DataStore separado, uma chave por troca).
	logStoreName = "SlimeLab_TradeLog_v1",
	-- Praça de trocas (hub).
	stallCount = 6,
	stallTextMax = 40,
	stallShowcaseMax = 3,
	-- Materiais de chefe que podem ser trocados.
	tradableMaterials = { "nucleo_magma", "perola_lodo", "cristal_ancestral" },
}

return Trading
