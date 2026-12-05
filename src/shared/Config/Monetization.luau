--!strict

-- Rodada 6: gamepasses, bônus de grupo, códigos promocionais e sorte do servidor.
-- TODOS os ids são placeholders (0). Crie no Creator Hub e troque aqui
-- (instruções em NOTES-RODADA-6.md). Com id 0 o passe não é consultado no Roblox:
-- só vale no Studio pelo botão "Simular (Studio)" (atributo de teste na sessão).
--
-- Os Developer Products (Robux por compra) ficam em Config/DevProducts.

local Monetization = {
	gamePasses = {
		{
			id = "sorte_x2",
			displayName = "Sorte x2",
			description = "Dobra a sorte em ovos, capturas e drops. Para sempre.",
			gamePassId = 0,
			robuxLabel = 199,
			luckMultiplier = 2,
		},
		{
			id = "moedas_x2",
			displayName = "Moedas x2",
			description = "Dobra as moedas dos frascos, das lutas e das coletas.",
			gamePassId = 0,
			robuxLabel = 249,
			coinMultiplier = 2,
		},
		{
			id = "vip",
			displayName = "VIP",
			description = "Tag VIP, Sala VIP ao lado do laboratório, +10% de moedas e a Faixa VIP.",
			gamePassId = 0,
			robuxLabel = 299,
			coinBonus = 0.1,
			vip = true,
			cosmeticId = "faixa_vip",
		},
		{
			id = "acompanhante_4",
			displayName = "4º Acompanhante",
			description = "Leve 4 slimes no time e seguindo você.",
			gamePassId = 0,
			robuxLabel = 149,
			extraTeamSlots = 1,
		},
		{
			id = "espaco_extra",
			displayName = "Espaço Extra",
			description = "+30 espaços na bolsa e +2 frascos na prateleira.",
			gamePassId = 0,
			robuxLabel = 99,
			extraSlots = 30,
			extraShelf = 2,
		},
		-- Rodada 7: Passe de Natal (opcional). +50% de Flocos e o Manto Natalino.
		-- Não trava nenhum slime do evento. Só aparece na loja durante o evento
		-- (`seasonalId`); quem comprou fica com o manto para sempre.
		{
			id = "passe_natal",
			displayName = "Passe de Natal",
			description = "+50% de Flocos no evento de Natal e o cosmético Manto Natalino.",
			gamePassId = 0,
			robuxLabel = 149,
			seasonalId = "natal",
			cosmeticId = "manto_noel",
		},
	},
	-- Sorte do Servidor (dev product `sorte_servidor`): todos no servidor ganham.
	serverLuck = {
		multiplier = 2,
		durationSeconds = 15 * 60,
		-- Comprar de novo soma tempo até este teto.
		capSeconds = 60 * 60,
	},
	-- Bônus de entrar no grupo do Roblox. groupId 0 = desligado.
	group = {
		groupId = 0,
		reward = { coins = 1500, charges = { carga_boa = 5 } },
		-- Enquanto estiver no grupo: +X na sorte (0 = nada).
		luckBonus = 0.1,
	},
	-- Códigos promocionais. Uso único por conta. `expiresAt` em segundos UTC
	-- (0 = não expira). O texto é comparado sem diferenciar maiúsculas.
	codes = {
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
	},
	codeMaxLength = 24,
}

return Monetization
