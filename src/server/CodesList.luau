--!strict

-- Rodada 9 (auditoria S6): códigos promocionais SÓ no servidor (ServerScriptService).
-- Uso único por conta. `expiresAt` em segundos UTC (0 = não expira). O texto é
-- comparado sem diferenciar maiúsculas. O init do servidor copia esta lista para
-- Config.Monetization.codes (só na cópia do servidor; o cliente não vê).

return {
	{
		code = "LANCAMENTO",
		reward = { coins = 1000, charges = { carga_boa = 3 } },
		expiresAt = 1798761600, -- 2027-01-01 00:00 UTC
	},
	{
		code = "SLIMEFOFO",
		reward = { coins = 500 },
		expiresAt = 0,
	},
	{
		code = "MUTACAO",
		reward = { charges = { carga_super = 1 } },
		expiresAt = 1801440000, -- 2027-02-01 00:00 UTC
	},
}
