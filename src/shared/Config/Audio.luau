--!strict

-- Rodada 6: áudio. IDs 0 = sem som ainda (escolha faixas/efeitos licenciados para
-- uso no Roblox na Creator Store e cole os ids aqui; ver NOTES-RODADA-6.md).
-- Rodada 10 (parte 2): efeitos preenchidos SÓ com áudio publicado pela própria
-- Roblox (série "Roblox_UI_*") e pelo APM Music (biblioteca licenciada que a
-- Roblox oferece de graça). Todos carregaram no Studio. Ouça e troque à vontade
-- (lista e motivo de cada um no NOTES-RODADA-10). Música de fundo segue 0.
-- O jogador liga/desliga Música e Efeitos em Configurações (salvo no perfil).

local Audio = {
	music = {
		-- Toca em loop no hub/biomas.
		soundId = 0,
		volume = 0.35,
	},
	effects = {
		click = 15675059323,
		capture = 15675055424,
		hatch = 15675055424,
		victory = 15675043410,
		levelUp = 1839881844,
		-- Rodada 8: chocagem (racha, revelação por raridade), música do Mítico e anúncio.
		racha = 15675032796,
		choca = 15675055424,
		choca_raro = 15675043410,
		choca_epico = 15675085146,
		choca_lendario = 9038514384,
		choca_mitico = 9038514384,
		musica_mitico = 0,
		anuncio = 15675085146,
		-- Rodada 10 (5d): captura (feixe, balanço do frasco, sucesso por nível, escape).
		captura_feixe = 15674975792,
		captura_balanco = 15675032796,
		captura_ok = 15675055424,
		captura_brilho = 15675043410,
		captura_epica = 9038514384,
		captura_escape = 15675081158,
		volume = 0.6,
	},
}

return Audio
