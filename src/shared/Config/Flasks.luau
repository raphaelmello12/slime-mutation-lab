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
		-- Rodada 15 (A3): 55→35 e 140→85. Com os raros por jogador (rodada 14) a
		-- prateleira enche de Lendários/Míticos e as moedas/h ativa do regular
		-- subiam +105% (nv 20-50) e +41% (nv 50-100) sobre a rodada 13. Com 35/85:
		-- +8% e −16% (tools/simulate_journey). Testados 30/70 (−18%/−33%, e o
		-- Lendário renderia igual ao Épico) e 40/100 (+31%/0%). O Lendário segue
		-- acima do Épico e o Mítico 5★ rende ~190 moedas/min.
		Lendario = 35,
		Mitico = 85,
	} :: { [string]: number },
	starBonus = 0.25,
	offlineFactor = 0.1,
	offlineCapSeconds = 8 * 3600,
}

return Flasks
