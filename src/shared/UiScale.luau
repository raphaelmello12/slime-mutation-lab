--!strict

-- Rodada 10 (UI mobile/PC): escala única das telas (HUD, chocagem, captura,
-- anúncios). Pura: roda no cliente e no Lune.
--
-- Pela ALTURA (celular deitado ~0,85; TV ~1,25), com mínimo maior no toque para
-- os botões ficarem com ~40 px. E nunca mais largo que a tela: o maior painel de
-- tamanho fixo (luta, 700 px) cabe com margem em DESIGN_WIDTH. A largura vence o
-- mínimo do toque (celular pequeno ou em pé).

local UiScale = {}

UiScale.DESIGN_HEIGHT = 760
UiScale.DESIGN_WIDTH = 760
UiScale.MAX = 1.3
UiScale.TOUCH_MIN = 0.85
UiScale.DESKTOP_MIN = 0.62

function UiScale.compute(width: number, height: number, minimum: number): number
	local byHeight = math.clamp(height / UiScale.DESIGN_HEIGHT, minimum, UiScale.MAX)
	return math.min(byHeight, width / UiScale.DESIGN_WIDTH)
end

return UiScale
