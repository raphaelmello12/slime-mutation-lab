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
		-- Rodada 8: chocagem (racha, revelação por raridade), música do Mítico e anúncio.
		racha = 0,
		choca = 0,
		choca_raro = 0,
		choca_epico = 0,
		choca_lendario = 0,
		choca_mitico = 0,
		musica_mitico = 0,
		anuncio = 0,
		-- Rodada 10 (5d): captura (feixe, balanço do frasco, sucesso por nível, escape).
		captura_feixe = 0,
		captura_balanco = 0,
		captura_ok = 0,
		captura_brilho = 0,
		captura_epica = 0,
		captura_escape = 0,
		volume = 0.6,
	},
}

return Audio
