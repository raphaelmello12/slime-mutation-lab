--!strict

-- Rodada 5: frascos que rendem. Só slimes EXPOSTOS na prateleira produzem
-- moedas (o resto da bolsa não rende mais). Regras puras em shared/Income.luau.
--
-- moedas/min = perMinute[raridade] × (1 + starBonus × estrelas) × mutação
-- Offline: a mesma renda × offlineFactor, até offlineCapSeconds, creditada ao
-- entrar (aviso "Seus frascos renderam X").
-- Slots: Showcase.baseSlots até Showcase.maxSlots, comprados com moedas
-- (Showcase.upgradeCosts).

local Flasks = {
	perMinute = {
		Comum = 2,
		Incomum = 5,
		Raro = 12,
		Epico = 30,
		-- Rodada 10 (5c): Lendário 90→55 e Mítico 360→140. Com a prateleira cheia de
		-- Míticos 5★ a renda passava de 900 mil/h e o saldo acumulava sem uso.
		Lendario = 55,
		Mitico = 140,
	} :: { [string]: number },
	starBonus = 0.25,
	offlineFactor = 0.1,
	offlineCapSeconds = 8 * 3600,
}

return Flasks
