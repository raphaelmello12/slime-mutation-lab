--!strict

-- Rodada 10 (parte 0, aprovada pelo Raphael): convite, favorito, Premium,
-- notificações e Modo Laboratório / farm AFK. Regras puras em shared/CoinBonus,
-- shared/AfkFarm e shared/NotifySchedule.
--
-- Bônus de moedas (CoinBonus):
--   multiplicador = passes (Moedas x2, VIP) × (1 + min(soma dos bônus sociais, socialCap))
--   e o total nunca passa de totalCap. Bônus sociais: amigos no servidor,
--   Premium e o bônus da farm. Nada disso vale para a coleta offline dos frascos.

local Engagement = {
	coinBonus = {
		-- +10% por amigo do Roblox no mesmo servidor, até 3 amigos (+30%).
		perFriend = 0.10,
		maxFriends = 3,
		-- +10% para assinantes Roblox Premium.
		premium = 0.10,
		-- Soma máxima dos bônus sociais (amigos + Premium) = +40%.
		socialCap = 0.40,
		-- Teto do multiplicador inteiro (passes × social). 2 × 1,1 × 1,4 = 3,08 → 3.
		totalCap = 3.0,
		-- De quanto em quanto tempo o servidor reconta os amigos de cada jogador.
		friendRecheckSeconds = 30,
	},
	invite = {
		-- Texto do convite (SocialService:PromptGameInvite). Sem recompensa por
		-- convidar: o bônus só vale com o amigo jogando no mesmo servidor.
		promptMessage = "Vem caçar slimes comigo no Slime Mutation Lab!",
	},
	favorite = {
		-- Pedido de favoritar UMA vez, logo depois da 1ª captura Rara (ou melhor).
		-- SEM recompensa (regra do Roblox).
		afterRarityOrder = 3,
		delaySeconds = 4,
	},
	notifications = {
		-- Ids das strings criadas no Creator Hub (Engajamento → Notificações).
		-- Vazio = desligado (nada é enviado). Passo manual do Raphael.
		mutationReadyMessageId = "",
		bossEggMessageId = "",
		-- Pedir permissão (ExperienceNotificationService:PromptOptIn) só num momento
		-- que justifica: ao começar a 1ª mutação. O próprio Roblox limita a 1x/30 dias.
		promptOnFirstMutation = true,
		-- Só agenda se faltar pelo menos isto (não notifica coisa que já está pronta).
		minDelaySeconds = 10 * 60,
		-- O ovo de chefe volta à meia-noite UTC; avisa com este atraso (21h → 21h05 BRT).
		bossEggOffsetSeconds = 5 * 60,
		-- MemoryStore: fila global; um servidor qualquer envia quando vence.
		pollSeconds = 60,
		maxPerPoll = 50,
		-- Itens esquecidos na fila somem depois disto.
		ttlSeconds = 2 * 86400,
	},
	afk = {
		-- Estação de Farm do laboratório. Ligada, rende moedas por minuto (além dos
		-- frascos), sem kick de inatividade.
		-- moedas/min = (base + perLevel × nível) × degrau
		base = 2,
		perLevel = 0.2,
		-- Degraus por tempo CONTÍNUO na estação. Zera ao sair da estação ou do jogo.
		tiers = {
			{ minutes = 0, mult = 1.0 },
			{ minutes = 15, mult = 1.25 },
			{ minutes = 30, mult = 1.5 },
			{ minutes = 60, mult = 2.0 },
		},
		-- Precisa estar a até isto da estação.
		radius = 14,
		tickSeconds = 10,
		-- Volta da reconexão automática (anti-kick) em até isto: o tempo contínuo segue.
		resumeGraceSeconds = 180,
		-- Inativo há isto (Player.Idled), o cliente pede para reconectar antes do kick
		-- de 20 min do Roblox (que não dá para desligar).
		rejoinAfterIdleSeconds = 17 * 60,
		-- Fora da estação: aviso quando faltar isto para o kick.
		warnIdleSeconds = 15 * 60,
		-- Teto de horas que a farm rende por dia (dia UTC). Depois disso fica em 0.
		maxHoursPerDay = 8,
		-- Com a farm ligada (jogador parado) os frascos da prateleira rendem só esta
		-- fração. Sem isso, parado rendia quase o mesmo que caçar (os frascos são a
		-- maior fonte do jogo). Offline continua 10% (Config/Flasks).
		-- Rodada 13: 0,25 → 0,12. A hora AFK rendia 22–34% da hora ativa e o
		-- jogador AFK ganhava 3–4× mais por dia do que conseguia gastar; agora fica
		-- em 16–22% (tools/simulate_economy, perfil afk).
		flaskFactor = 0.12,
	},
}

return Engagement
