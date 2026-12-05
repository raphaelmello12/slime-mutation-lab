--!strict

-- Rodada 6: áudio. IDs 0 = sem som ainda (escolha faixas/efeitos licenciados para
-- uso no Roblox na Creator Store e cole os ids aqui; ver NOTES-RODADA-6.md).
-- O jogador liga/desliga Música e Efeitos em Configurações (salvo no perfil).

local Audio = {
	music = {
		-- Toca em loop no hub/biomas.
		soundId = 0,
		volume = 0.35,
	},
	effects = {
		click = 0,
		capture = 0,
		hatch = 0,
		victory = 0,
		levelUp = 0,
		volume = 0.6,
	},
}

return Audio
