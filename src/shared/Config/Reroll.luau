--!strict

-- Rodada 8 (parte 0.11): estação de Reroll de Elemento. Regras em shared/Reroll.
--
-- O slime vira a espécie EQUIVALENTE (mesma raridade) do novo elemento e MANTÉM
-- estrelas, IV, aura, mutações, apelido e cosméticos. Depois entra na trava de
-- troca de 24 h (Trading.lockSeconds) e o reroll vai para o log do perfil.
--
-- - Aleatório com MOEDAS (caminho grátis): uniforme entre os OUTROS elementos que
--   têm espécie equivalente (nunca sorteia o elemento atual). Custo alto e
--   crescente por uso no MESMO slime, zera toda semana (segunda 00:00 UTC).
-- - Escolher o elemento GARANTIDO com Robux: dev product `reroll_escolher`, preço
--   fixo, compra direta (não aleatória), liberada em todas as regiões.

local Reroll = {
	-- Raridades com reroll. Épico vem desligado (config para habilitar).
	rarities = { Lendario = true, Mitico = true, Epico = false },
	-- Custo do 1º reroll da semana no mesmo slime; cada uso seguinte × `growth`.
	baseCost = { Epico = 25000, Lendario = 60000, Mitico = 150000 },
	growth = 2,
	-- Nunca vira (nem sai de) estas espécies (Celestina: exclusiva de chefe).
	excludedSlimeIds = { "slime_fada_04" },
	productKey = "reroll_escolher",
	-- Pedido pago guardado esperando o recibo (como a fusão com Robux).
	pendingSeconds = 10 * 60,
	logLimit = 30,
}

return Reroll
