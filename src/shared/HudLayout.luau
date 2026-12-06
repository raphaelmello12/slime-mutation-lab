--!strict

-- Rodada 17 (layout no celular, P1/P2/P3): zonas da tela calculadas pelo tamanho
-- REAL da área da interface (depois do topbar e da área segura). Puro: roda no
-- cliente (Hud aplica) e no Lune (tools/round17_tests confere todos os
-- aparelhos do Device Simulator, em pé e deitado, sem sobreposição).
--
-- Tudo em unidades "virtuais" (antes do UIScale do Hud): px = virtual × scale.
--
-- Regras:
--   * escala: pela altura (como antes), mas em pé a largura de projeto é 440
--     (antes 760: no celular em pé tudo ficava com ~45% e os botões com ~17 px);
--   * em pé com o painel aberto: o painel ocupa a largura toda, então Bolsa/
--     Menu/Convidar somem enquanto ele está aberto (o painel tem "Fechar");
--   * luta + painel sem espaço lado a lado (em pé, PC/janela pequena): a luta
--     fica embaixo com a largura toda e o painel termina logo acima dela;
--   * nenhuma largura fixa passa da tela: status, aviso, painel lateral, luta e
--     HUD da pistola usam min(projeto, espaço livre);
--   * luta no PC/tablet: embaixo, no vão entre o menu (esquerda) e o HUD da
--     pistola (direita); com o painel lateral aberto, o vão termina no painel
--     (P2: antes os dois se sobrepunham em telas até ~1350 px);
--   * luta no celular deitado (tela baixa): "modo compacto". Os botões da
--     esquerda (Bolsa, Menu, Convidar) e as barras de nível somem durante a luta,
--     a luta sobe para baixo do status e ocupa a esquerda; à direita ficam o HUD
--     da pistola e, embaixo dele, os botões Pistola e Aspirar lado a lado (P1:
--     antes eles caíam em cima do seletor de cargas). Nada encosta no botão de
--     pulo do Roblox;
--   * em pé: tudo empilhado (status, HUD da pistola, botões, luta) acima da
--     área do joystick/pulo;
--   * faixas do topo (aviso, tutorial, evento mundial) empilhadas logo abaixo
--     do bloco de status (P3: antes tutorial e evento ficavam no mesmo y≈100);
--   * a luta mais alta que o espaço livre encolhe (`battleFit`, UIScale dela).

local HudLayout = {}

export type Rect = { x: number, y: number, w: number, h: number }

HudLayout.DESIGN_HEIGHT = 760
HudLayout.DESIGN_WIDTH = 760
HudLayout.DESIGN_WIDTH_PORTRAIT = 420
HudLayout.MAX = 1.3
HudLayout.TOUCH_MIN = 0.85
HudLayout.DESKTOP_MIN = 0.62

HudLayout.MARGIN = 12
HudLayout.GAP = 6
HudLayout.STATUS_W = 640
HudLayout.STATUS_H = 40
-- Status + nível + "próxima área" (fora da luta compacta).
HudLayout.TOP_BLOCK = 88
-- Só o status (luta compacta).
HudLayout.TOP_COMPACT = 50
HudLayout.PANEL_W = 460
HudLayout.BATTLE_W = 700
HudLayout.BATTLE_MIN_W = 360
HudLayout.PISTOL_W_TOUCH = 300
HudLayout.PISTOL_W_PC = 330
HudLayout.GUN_BUTTON = { w = 140, h = 40 }
HudLayout.ASPIRE = { w = 150, h = 64 }
HudLayout.PC_MENU = { w = 3 * 88, rowH = 41 }
-- Abaixo disto (altura virtual) o celular deitado usa a luta compacta.
HudLayout.COMPACT_HEIGHT = 560
-- Altura reservada para 1 aviso de 2 linhas.
HudLayout.BANNER_H = 56

function HudLayout.scale(width: number, height: number, touch: boolean): number
	local minimum = if touch then HudLayout.TOUCH_MIN else HudLayout.DESKTOP_MIN
	local designWidth = if height > width
		then HudLayout.DESIGN_WIDTH_PORTRAIT
		else HudLayout.DESIGN_WIDTH
	local byHeight = math.clamp(height / HudLayout.DESIGN_HEIGHT, minimum, HudLayout.MAX)
	local value = math.min(byHeight, width / designWidth)
	-- No toque o mínimo vale sempre (botões de pelo menos ~34 px); a tela estreita
	-- só ganha menos espaço virtual.
	return if touch then math.max(value, minimum) else value
end

-- Controles de toque do Roblox (TouchGui), em px da área da interface. Medidos
-- no Studio (Galaxy A06 deitado: pulo 70×70 em (W−95, H−90); joystick em
-- (29, H−93)); tela grande (lado menor > 500 px): pulo 120×120 em (W−170, H−210).
function HudLayout.touchControls(width: number, height: number): (Rect, Rect)
	local small = math.min(width, height) <= 500
	if small then
		return { x = width - 95, y = height - 90, w = 70, h = 70 }, {
			x = 29,
			y = height - 93,
			w = 74,
			h = 74,
		}
	end
	return { x = width - 170, y = height - 210, w = 120, h = 120 }, {
		x = 40,
		y = height - 200,
		w = 140,
		h = 140,
	}
end

export type Input = {
	width: number, -- px da área da interface (sem topbar/área segura)
	height: number,
	touch: boolean,
	battle: boolean?,
	panel: boolean?,
	-- Alturas medidas no cliente (virtuais); padrões são estimativas.
	battleHeight: number?,
	pistolHeight: number?,
	menuRows: number?,
}

function HudLayout.compute(input: Input): any
	local scale = HudLayout.scale(input.width, input.height, input.touch)
	local W = input.width / scale
	local H = input.height / scale
	local M = HudLayout.MARGIN
	local G = HudLayout.GAP
	local portrait = input.height > input.width
	local touch = input.touch
	local battle = input.battle == true
	local panelOpen = input.panel == true
	local compact = touch and battle and not portrait and H < HudLayout.COMPACT_HEIGHT
	local out: any = {
		scale = scale,
		W = W,
		H = H,
		portrait = portrait,
		compact = compact,
		touch = touch,
		-- Bolsa, Menu (toque), Convidar, nível e próxima área.
		showExtras = not compact,
	}

	-- Topo -------------------------------------------------------------------------
	local statusW = math.min(HudLayout.STATUS_W, W - 2 * M)
	if touch and not portrait then
		-- Deitado no toque: o status não pode cobrir a coluna da Bolsa/Menu.
		statusW = math.min(statusW, W - 2 * (M + 96))
	end
	-- Em pé o texto do status quebra em 2 linhas (medido no iPhone 16 Pro Max).
	local statusH = if portrait then HudLayout.STATUS_H + 18 else HudLayout.STATUS_H
	out.status = { x = (W - statusW) / 2, y = 6, w = statusW, h = statusH }
	local top = if compact
		then HudLayout.TOP_COMPACT
		else HudLayout.TOP_BLOCK + (statusH - HudLayout.STATUS_H)
	out.top = top
	out.banners = { x = M, y = top + 4, w = W - 2 * M, toastW = math.min(640, W - 2 * M) }

	-- Coluna esquerda (toque): Bolsa, botão do Menu e Convidar.
	if touch then
		local leftY = if portrait then top + 4 else 56
		-- Bolsa fechada = moldura 96×44 (BagMenu), medida no Studio.
		out.bag = { x = M, y = leftY, w = 96, h = 44 }
		out.menuToggle = { x = M, y = leftY + 44 + G, w = 84, h = 44 }
		out.invite = { x = M, y = leftY + 44 + G + 44 + G, w = 110, h = 34 }
		-- Grade do Menu (4 colunas × 88): ao lado da coluna; se não couber (em pé),
		-- embaixo dela, na largura da tela.
		local gridW = 4 * 88
		if M + 96 + G + gridW <= W - M then
			out.menuGrid = { x = M + 96 + G, y = leftY, w = gridW }
		else
			out.menuGrid = {
				x = math.max(M, (W - gridW) / 2),
				y = out.invite.y + out.invite.h + G,
				w = gridW,
			}
		end
	else
		out.bag = { x = M, y = 56, w = 96, h = 44 }
		out.invite = { x = M, y = 6, w = 110, h = 34 }
		local rows = input.menuRows or 5
		local menuH = rows * HudLayout.PC_MENU.rowH
		out.pcMenu = { x = M, y = H - M - menuH, w = HudLayout.PC_MENU.w, h = menuH }
	end

	-- Bolsa aberta (lista): até o menu do PC; no toque até o fim da tela (ela
	-- abre por cima da própria coluna).
	local bagBottom = if out.pcMenu ~= nil then out.pcMenu.y - G else H - M
	out.bagOpenH = math.max(bagBottom - out.bag.y, 120)

	-- Painel lateral -----------------------------------------------------------------
	local panelW = math.min(HudLayout.PANEL_W, W - 2 * M)
	if compact and panelOpen then
		-- Luta compacta + painel: a luta fica à esquerda com pelo menos 300.
		panelW = math.clamp(W - 3 * M - 300, 300, panelW)
	end
	local panelY = if portrait then top + 4 else 56
	out.panel = { x = W - M - panelW, y = panelY, w = panelW, h = H - panelY - M }

	-- HUD da pistola + botões ----------------------------------------------------------
	local pistolW =
		math.min(if touch then HudLayout.PISTOL_W_TOUCH else HudLayout.PISTOL_W_PC, W - 2 * M)
	if touch and portrait and out.invite ~= nil then
		-- Em pé: a coluna da esquerda (Bolsa/Menu/Convidar) fica ao lado do HUD.
		pistolW = math.min(pistolW, W - 2 * M - out.invite.w - G)
	end
	local pistolH = input.pistolHeight or (if touch then 120 else 110)
	local gunB = HudLayout.GUN_BUTTON
	local asp = HudLayout.ASPIRE
	local jump, thumb = HudLayout.touchControls(input.width, input.height)
	local jumpV = { x = jump.x / scale, y = jump.y / scale, w = jump.w / scale, h = jump.h / scale }
	local thumbV =
		{ x = thumb.x / scale, y = thumb.y / scale, w = thumb.w / scale, h = thumb.h / scale }
	out.jump = jumpV
	out.thumb = thumbV
	if not touch then
		-- PC: canto de baixo à direita; botão da pistola embaixo, HUD em cima.
		out.gunButton = { x = W - M - gunB.w, y = H - M - gunB.h, w = gunB.w, h = gunB.h }
		out.pistol =
			{ x = W - M - pistolW, y = H - M - gunB.h - G - pistolH, w = pistolW, h = pistolH }
		out.aspire = nil
	else
		local pistolY = if compact then top else (if portrait then top + 4 else 112)
		if not compact and not portrait then
			-- Tela baixa explorando: o HUD sobe (até logo abaixo do status) para
			-- não encostar no pulo.
			local statusBottom = out.status.y + out.status.h + G
			pistolY = math.max(statusBottom, math.min(pistolY, jumpV.y - G - pistolH))
		end
		out.pistol = { x = W - M - pistolW, y = pistolY, w = pistolW, h = pistolH }
		-- Botões numa linha embaixo do HUD, alinhados à direita: [Pistola][Aspirar].
		local rowY = pistolY + pistolH + G
		out.aspire = { x = W - M - asp.w, y = rowY, w = asp.w, h = asp.h }
		out.gunButton = {
			x = W - M - asp.w - G - gunB.w,
			y = rowY + (asp.h - gunB.h) / 2,
			w = gunB.w,
			h = gunB.h,
		}
		-- Pouca altura: os botões não podem encostar no pulo. Sobem para o lado
		-- esquerdo do HUD da pistola.
		if rowY + asp.h > jumpV.y - G and not portrait then
			local leftX = W - M - pistolW - G
			out.aspire = { x = leftX - asp.w, y = pistolY, w = asp.w, h = asp.h }
			out.gunButton = { x = leftX - gunB.w, y = pistolY + asp.h + G, w = gunB.w, h = gunB.h }
			if not compact or leftX - asp.w - M - M < 300 then
				-- Explorando (tela baixa) ou tela estreita demais na luta (iPhone 7
				-- com notch): os botões vão para baixo, à esquerda do pulo. No meio
				-- da tela eles ficavam embaixo do tutorial (medido no A06).
				local rowBottom = math.min(H - M, jumpV.y + jumpV.h)
				local right = jumpV.x - G
				out.aspire = { x = right - asp.w, y = rowBottom - asp.h, w = asp.w, h = asp.h }
				out.gunButton = {
					x = right - asp.w - G - gunB.w,
					y = rowBottom - gunB.h,
					w = gunB.w,
					h = gunB.h,
				}
				out.buttonsBottomRow = true
			end
		end
	end

	-- Luta -------------------------------------------------------------------------------
	local battleH = input.battleHeight or 250
	local rightEdge = W - M
	-- Luta + painel: lado a lado se couber; senão empilhados (luta embaixo com a
	-- largura toda, painel acima dela).
	local stacked = false
	if panelOpen and battle and not compact then
		local leftNeed = if not touch and out.pcMenu ~= nil
			then out.pcMenu.x + out.pcMenu.w + M
			else (if touch and not portrait then thumbV.x + thumbV.w + G else M)
		stacked = portrait or out.panel.x - M - leftNeed < HudLayout.BATTLE_MIN_W
	end
	if panelOpen and not stacked then
		rightEdge = math.min(rightEdge, out.panel.x - M)
	end
	local bx, by, bw, maxH, anchorBottom
	if compact then
		-- À esquerda do HUD da pistola e dos botões, logo abaixo do status.
		local rightObstacle = if out.buttonsBottomRow
			then out.pistol.x
			else math.min(out.pistol.x, out.aspire.x, out.gunButton.x)
		rightEdge = math.min(rightEdge, rightObstacle - M)
		bx = M
		bw = math.max(rightEdge - bx, 1)
		by = top
		maxH = H - M - by
		if out.buttonsBottomRow and not panelOpen then
			-- Termina acima da linha de botões de baixo.
			maxH = math.min(out.aspire.y, out.gunButton.y) - G - by
		end
		-- E acima do joystick (canto de baixo à esquerda; medido no Studio: o
		-- "Fugir da luta" ficava embaixo dele).
		maxH = math.min(maxH, thumbV.y - G - by)
		anchorBottom = false
	elseif portrait and stacked then
		-- Em pé com painel: a pistola some (painel aberto); luta logo acima do
		-- joystick/pulo, com a largura toda.
		bw = math.min(HudLayout.BATTLE_W, W - 2 * M)
		bx = (W - bw) / 2
		local bottom = math.min(jumpV.y, thumbV.y) - G
		maxH = bottom - out.panel.y - 160
		by = bottom - math.min(battleH, maxH)
		anchorBottom = true
	elseif portrait then
		local buttonsBottom = math.max(
			out.pistol.y + out.pistol.h,
			if out.aspire then out.aspire.y + out.aspire.h else 0,
			out.gunButton.y + out.gunButton.h
		)
		bx = M
		bw = math.min(HudLayout.BATTLE_W, rightEdge - M)
		bx = M + (rightEdge - M - bw) / 2
		by = buttonsBottom + G
		-- Acima do joystick e do pulo, deixando uma faixa para os avisos.
		maxH = math.min(jumpV.y, thumbV.y) - G - by - (HudLayout.BANNER_H + G)
		anchorBottom = false
	else
		-- Embaixo, no vão entre os obstáculos de baixo.
		local leftEdge = M
		if not touch and out.pcMenu ~= nil then
			leftEdge = out.pcMenu.x + out.pcMenu.w + M
		elseif touch then
			leftEdge = thumbV.x + thumbV.w + G
		end
		local rightLimit = rightEdge
		if stacked then
			-- Painel aberto: pistola e botões estão escondidos.
			rightLimit = if touch then jumpV.x - G else W - M
		elseif not touch then
			rightLimit = math.min(rightLimit, out.pistol.x - M, out.gunButton.x - M)
		else
			rightLimit = math.min(rightLimit, jumpV.x - G)
		end
		local span = rightLimit - leftEdge
		bw = math.min(HudLayout.BATTLE_W, span)
		bx = leftEdge + (span - bw) / 2
		local bottom = H - M
		maxH = bottom - top - 4
		if touch then
			-- A luta não pode subir em cima do HUD da pistola/botões (direita).
			local rightTop = math.max(
				out.pistol.y + out.pistol.h,
				if out.aspire then out.aspire.y + out.aspire.h else 0,
				out.gunButton.y + out.gunButton.h
			)
			if not stacked and bx + bw > math.min(out.pistol.x, out.gunButton.x, out.aspire.x) then
				maxH = bottom - rightTop - G
			end
		end
		by = bottom - math.min(battleH, maxH)
		anchorBottom = true
	end
	maxH = math.max(maxH, 40)
	if stacked then
		-- O painel termina logo acima da luta (e dos pop-ups dela).
		local battleTop = by
		out.panel.h = math.max(battleTop - G - out.panel.y, 120)
	end
	out.stacked = stacked
	if portrait and panelOpen then
		-- O painel cobre a largura toda: a coluna da esquerda some enquanto ele
		-- está aberto.
		out.showExtras = false
	end
	local fit = math.min(1, maxH / math.max(battleH, 1))
	out.battle = {
		x = bx,
		y = by,
		w = bw,
		h = math.min(battleH, maxH),
		maxH = maxH,
		anchorBottom = anchorBottom,
	}
	out.battleFit = fit
	if not portrait and not compact then
		-- Faixas do topo entre a coluna da esquerda e a coluna da pistola (toque)
		-- e à esquerda do painel aberto: antes cobriam o HUD da pistola e o painel.
		local left = if touch then M + 110 + G else M + 96 + G
		local right = W - M
		if touch then
			right = math.min(right, out.pistol.x - G)
		end
		if panelOpen then
			right = math.min(right, out.panel.x - G)
		end
		local width = math.max(right - left, 200)
		-- Celular estreito com painel aberto: o aviso passa por cima do painel.
		out.bannersOverPanel = panelOpen and right - left < 200
		out.banners = {
			x = left,
			y = top + 4,
			w = width,
			toastW = math.min(640, width),
		}
	end
	if portrait then
		-- Em pé: avisos/tutorial logo abaixo da coluna (ou da luta), na largura
		-- toda; no topo eles cobriam a Bolsa e o HUD da pistola.
		local below = math.max(
			if out.invite ~= nil then out.invite.y + out.invite.h else 0,
			out.pistol.y + out.pistol.h,
			if out.aspire ~= nil then out.aspire.y + out.aspire.h else 0,
			out.gunButton.y + out.gunButton.h
		)
		if battle then
			below = out.battle.y + out.battle.h
		end
		if panelOpen then
			-- O painel cobre a largura toda: avisos logo abaixo do título dele.
			below = out.panel.y + 40
		end
		out.banners = {
			x = M,
			y = below + G,
			w = W - 2 * M,
			toastW = math.min(640, W - 2 * M),
		}
	end
	if compact then
		-- Luta compacta: avisos/tutorial embaixo, entre o joystick e o pulo
		-- (medido no Studio: no topo eles cobriam a luta e o HUD da pistola).
		local left = thumbV.x + thumbV.w + G
		local right = jumpV.x - G
		if out.buttonsBottomRow then
			right = math.min(right, out.gunButton.x - G)
		end
		out.banners = {
			x = left,
			y = H - M,
			w = math.max(right - left, 200),
			toastW = math.max(right - left, 200),
			anchorBottom = true,
		}
		if right - left < 200 then
			-- Sem espaço embaixo (botões na linha de baixo): entre o HUD da
			-- pistola e os botões, na coluna da direita.
			out.banners = {
				x = out.pistol.x,
				y = math.min(out.aspire.y, out.gunButton.y, jumpV.y) - G,
				w = out.pistol.w,
				toastW = out.pistol.w,
				anchorBottom = true,
			}
		end
	end
	-- Pop-ups da luta: faixa logo acima da luta (ou por cima dela no topo).
	local popupH = 100
	if anchorBottom and by - popupH - G >= top then
		out.popups = { x = bx, y = by - popupH - G, w = bw, h = popupH }
	else
		out.popups = { x = bx, y = by, w = bw, h = math.min(popupH, out.battle.h) }
	end
	return out
end

-- Retângulos que não podem se sobrepor (para testes e para o diagnóstico no
-- Studio). `visible` diz o que está na tela.
function HudLayout.solids(layout: any, visible: { [string]: boolean }): { [string]: Rect }
	local list: { [string]: Rect } = {}
	list.status = layout.status
	if visible.pistol then
		list.pistol = layout.pistol
	end
	if visible.gunButton then
		list.gunButton = layout.gunButton
	end
	if visible.aspire and layout.aspire ~= nil then
		list.aspire = layout.aspire
	end
	if visible.battle then
		list.battle = layout.battle
	end
	if visible.panel then
		list.panel = layout.panel
	end
	if layout.showExtras then
		list.bag = layout.bag
		list.invite = layout.invite
		if layout.menuToggle ~= nil then
			list.menuToggle = layout.menuToggle
		end
	end
	if layout.pcMenu ~= nil then
		list.pcMenu = layout.pcMenu
	end
	if visible.banners and layout.banners ~= nil then
		-- Altura estimada de 1 aviso de 2 linhas.
		local b = layout.banners
		local h = HudLayout.BANNER_H
		list.banners = {
			x = b.x + (b.w - b.toastW) / 2,
			y = if b.anchorBottom then b.y - h else b.y,
			w = b.toastW,
			h = h,
		}
	end
	if layout.touch then
		list.jump = layout.jump
		list.thumb = layout.thumb
	end
	return list
end

function HudLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w - 0.5
		and b.x < a.x + a.w - 0.5
		and a.y < b.y + b.h - 0.5
		and b.y < a.y + a.h - 0.5
end

-- Pares que se sobrepõem e retângulos fora da tela.
function HudLayout.problems(layout: any, visible: { [string]: boolean }): { string }
	local problems: { string } = {}
	local solids = HudLayout.solids(layout, visible)
	local names: { string } = {}
	for name in solids do
		table.insert(names, name)
	end
	table.sort(names)
	for i = 1, #names do
		local r = solids[names[i]]
		if r.x < -0.5 or r.y < -0.5 or r.x + r.w > layout.W + 0.5 or r.y + r.h > layout.H + 0.5 then
			table.insert(problems, `{names[i]} fora da tela`)
		end
		for j = i + 1, #names do
			-- O painel lateral pode cobrir a coluna da direita (pistola/botões):
			-- quando ele abre, o Hud esconde a pistola (PistolClient.setHidden).
			local a, b = names[i], names[j]
			local pair = a .. "+" .. b
			local allowed = pair == "gunButton+panel"
				or pair == "aspire+panel"
				or pair == "panel+pistol"
				or (a == "jump" or b == "jump" or a == "thumb" or b == "thumb") and (a == "panel" or b == "panel")
				-- Painel na largura toda (em pé) ou na luta compacta: o aviso
				-- passa por cima dele por alguns segundos.
				or pair == "banners+panel"
					and (layout.portrait or layout.compact or layout.bannersOverPanel)
			if not allowed and HudLayout.overlaps(r, solids[b]) then
				table.insert(problems, `{a} × {b}`)
			end
		end
	end
	return problems
end

return HudLayout
