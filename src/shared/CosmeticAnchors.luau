--!strict

-- Rodada 8: onde cada slot de cosmético encaixa em cada silhueta de elemento.
-- Puro (roda no Lune). O SlimeModel usa para montar; o teste confere que todo
-- item × todo elemento cai num lugar finito e dentro do corpo.
--
-- Os itens são desenhados no "slime unitário" (Config/Cosmetics): corpo
-- elipsoide 1,2 × 1 × 1,2, topo em y = 0,5, frente -Z. Cada elemento muda a
-- largura (X) e a profundidade (Z) do corpo (Config/SlimeLooks, kit.body) — são
-- as 18 silhuetas. A âncora de um slot diz:
--   sx, sz  → quanto esticar o offset em X/Z (acompanha a silhueta);
--   lift    → quanto subir (cabeça: crista/ponta alta do kit, ex. Fogo e Água);
--   scale   → escala automática do tamanho das peças (chapéu largo em corpo largo).
-- Rastro e efeito usam `origin` (ponto do corpo) e `spread` (raio do efeito).

local CosmeticAnchors = {}

CosmeticAnchors.SLOTS = { "cabeca", "rosto", "costas", "corpo", "rastro", "efeito" }

-- Limites da escala automática (nada fica minúsculo nem gigante).
CosmeticAnchors.MIN_SCALE = 0.9
CosmeticAnchors.MAX_SCALE = 1.2
-- Subida máxima da cabeça (fração do corpo).
CosmeticAnchors.MAX_LIFT = 0.1

-- Caixa onde toda peça de cosmético tem que cair (espaço do slime unitário,
-- já esticado). Asas e anéis podem sair um pouco do corpo, mas não muito.
CosmeticAnchors.BOUNDS = {
	x = 1.75,
	yMin = -0.8,
	yMax = 1.9,
	z = 1.75,
	maxSize = 2.6,
}

export type Anchor = {
	slot: string,
	sx: number,
	sz: number,
	lift: number,
	scale: number,
	origin: { number },
	spread: number,
}

local function finite(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

local function bodyOf(kit: any): (number, number)
	local body = if type(kit) == "table" and type(kit.body) == "table" then kit.body else {}
	local width = tonumber(body.width) or 1
	local depth = tonumber(body.depth) or 1
	if not finite(width) or width <= 0 then
		width = 1
	end
	if not finite(depth) or depth <= 0 then
		depth = 1
	end
	return width, depth
end

-- Altura (meia) de uma peça do kit, para achar o topo da cabeça.
local function halfHeight(spec: any): number
	local size = if type(spec.size) == "table" then spec.size else { 0.2, 0.2, 0.2 }
	if spec.shape == "Ball" then
		return (tonumber(size[1]) or 0.2) / 2
	end
	return (tonumber(size[2]) or 0.2) / 2
end

-- Quanto o que o kit tem no alto da cabeça (crista, ponta de gota...) passa do
-- topo do corpo. Só conta peça perto do centro (não chifres nas laterais).
function CosmeticAnchors.crownTop(kit: any): number
	local top = 0.5
	if type(kit) ~= "table" or type(kit.parts) ~= "table" then
		return top
	end
	for _, spec in kit.parts do
		local offset = if type(spec) == "table" then spec.offset else nil
		if type(offset) == "table" then
			local x = tonumber(offset[1]) or 0
			local y = tonumber(offset[2]) or 0
			local z = tonumber(offset[3]) or 0
			if math.abs(x) <= 0.2 and math.abs(z) <= 0.25 and y > 0.35 then
				top = math.max(top, y + halfHeight(spec))
			end
		end
	end
	return top
end

local function clampScale(value: number): number
	return math.clamp(value, CosmeticAnchors.MIN_SCALE, CosmeticAnchors.MAX_SCALE)
end

-- Âncora de um slot para um kit de elemento (nil/sem kit = slime liso).
function CosmeticAnchors.forKit(slot: string, kit: any): Anchor
	local width, depth = bodyOf(kit)
	local average = (width + depth) / 2
	local anchor: Anchor = {
		slot = slot,
		sx = width,
		sz = depth,
		lift = 0,
		scale = 1,
		origin = { 0, 0, 0 },
		spread = 0.6 * math.max(width, depth),
	}
	if slot == "cabeca" then
		local crown = CosmeticAnchors.crownTop(kit)
		anchor.lift = math.clamp((crown - 0.62) * 0.25, 0, CosmeticAnchors.MAX_LIFT)
		anchor.scale = clampScale(average)
		anchor.origin = { 0, 0.5 + anchor.lift, 0 }
	elseif slot == "rosto" then
		-- Rosto não cresce (olhos do kit têm tamanho fixo); só acompanha a frente.
		anchor.scale = clampScale(1 + (width - 1) * 0.5)
		anchor.origin = { 0, 0.1, -0.6 * depth }
	elseif slot == "costas" then
		anchor.scale = clampScale(average)
		anchor.origin = { 0, 0.1, 0.6 * depth }
	elseif slot == "rastro" then
		anchor.origin = { 0, -0.1, 0.45 * depth }
		anchor.scale = clampScale(average)
	else
		-- corpo e efeito: centro do corpo, escala pela silhueta.
		anchor.scale = clampScale(average)
	end
	return anchor
end

-- Posição e tamanho de uma peça (espaço do slime unitário) com a âncora.
-- Devolve offset {x, y, z} e size (mesma forma que a peça).
function CosmeticAnchors.place(anchor: Anchor, spec: any): ({ number }, { number })
	local offset = if type(spec.offset) == "table" then spec.offset else { 0, 0, 0 }
	local size = if type(spec.size) == "table" then spec.size else { 0.2, 0.2, 0.2 }
	local placed = {
		(tonumber(offset[1]) or 0) * anchor.sx,
		(tonumber(offset[2]) or 0) + anchor.lift,
		(tonumber(offset[3]) or 0) * anchor.sz,
	}
	local scaled: { number } = {}
	for index, value in size do
		scaled[index] = (tonumber(value) or 0) * anchor.scale
	end
	return placed, scaled
end

-- Todos os elementos de um SlimeLooks (para o teste e para a prévia).
function CosmeticAnchors.elementIds(looks: any): { string }
	local list: { string } = {}
	if type(looks) == "table" and type(looks.elements) == "table" then
		for id in looks.elements do
			table.insert(list, id)
		end
	end
	table.sort(list)
	return list
end

-- Confere um item numa silhueta. Devolve nil (ok) ou a descrição do problema.
function CosmeticAnchors.check(item: any, kit: any): string?
	local anchor = CosmeticAnchors.forKit(item.slot, kit)
	for _, field in { "sx", "sz", "lift", "scale", "spread" } do
		if not finite((anchor :: any)[field]) then
			return `âncora {field} não é finita`
		end
	end
	if anchor.scale < CosmeticAnchors.MIN_SCALE or anchor.scale > CosmeticAnchors.MAX_SCALE then
		return "escala fora do limite"
	end
	for _, value in anchor.origin do
		if not finite(value) then
			return "origem não é finita"
		end
	end
	local bounds = CosmeticAnchors.BOUNDS
	for index, spec in item.parts or {} do
		local offset, size = CosmeticAnchors.place(anchor, spec)
		for axis, value in offset do
			if not finite(value) then
				return `peça {index}: offset {axis} não é finito`
			end
		end
		if math.abs(offset[1]) > bounds.x or math.abs(offset[3]) > bounds.z then
			return `peça {index}: fora do corpo em X/Z`
		end
		if offset[2] < bounds.yMin or offset[2] > bounds.yMax then
			return `peça {index}: fora do corpo em Y ({offset[2]})`
		end
		if #size == 0 then
			return `peça {index}: sem tamanho`
		end
		for axis, value in size do
			if not finite(value) or value <= 0 or value > bounds.maxSize then
				return `peça {index}: tamanho {axis} inválido`
			end
		end
	end
	return nil
end

-- Trajes do personagem ----------------------------------------------------------
--
-- Cada peça de traje tem `at` (região do corpo). A região diz em qual parte do
-- personagem soldar e como transformar offset/size (Config/CatalogOutfits):
--   "head"         → studs de uma cabeça de referência 1,2 (escala uniforme pela cabeça);
--   "torso"        → fração do tronco (faces em ±0,5);
--   "lhand"/"rhand"→ fração da mão (R15) ou do quarto de baixo do braço (R6);
--   "lleg"/"rleg"  → fração da coxa (R15) ou da metade de cima da perna (R6).

CosmeticAnchors.OUTFIT_SLOTS = { "chapeu", "oculos", "roupa", "mochila", "luvas", "pistola" }

CosmeticAnchors.REGIONS = {
	head = { R15 = "Head", R6 = "Head" },
	torso = { R15 = "UpperTorso", R6 = "Torso" },
	lhand = { R15 = "LeftHand", R6 = "Left Arm" },
	rhand = { R15 = "RightHand", R6 = "Right Arm" },
	lleg = { R15 = "LeftUpperLeg", R6 = "Left Leg" },
	rleg = { R15 = "RightUpperLeg", R6 = "Right Leg" },
}

-- Tamanhos de referência (personagem padrão) para o teste e a prévia.
CosmeticAnchors.REFERENCE_SIZES = {
	R15 = {
		Head = { 1.2, 1.2, 1.2 },
		UpperTorso = { 2, 1.6, 1 },
		LeftHand = { 0.6, 0.3, 0.6 },
		RightHand = { 0.6, 0.3, 0.6 },
		LeftUpperLeg = { 0.7, 0.9, 0.7 },
		RightUpperLeg = { 0.7, 0.9, 0.7 },
	},
	R6 = {
		Head = { 2, 1, 1 },
		Torso = { 2, 2, 1 },
		["Left Arm"] = { 1, 2, 1 },
		["Right Arm"] = { 1, 2, 1 },
		["Left Leg"] = { 1, 2, 1 },
		["Right Leg"] = { 1, 2, 1 },
	},
}

local HEAD_REFERENCE = 1.2

export type OutfitPlacement = {
	partName: string,
	offset: { number },
	size: { number },
}

-- Onde e de que tamanho fica uma peça de traje numa parte do corpo de tamanho
-- `partSize` ({x, y, z}). `rig` = "R15" ou "R6". nil = região desconhecida.
function CosmeticAnchors.outfitPlace(spec: any, rig: string, partSize: { number }): OutfitPlacement?
	local region = CosmeticAnchors.REGIONS[spec.at]
	if region == nil then
		return nil
	end
	local partName = if rig == "R6" then region.R6 else region.R15
	local offset = if type(spec.offset) == "table" then spec.offset else { 0, 0, 0 }
	local size = if type(spec.size) == "table" then spec.size else { 0.2, 0.2, 0.2 }
	local px = tonumber(partSize[1]) or 1
	local py = tonumber(partSize[2]) or 1
	local pz = tonumber(partSize[3]) or 1
	-- Caixa da região dentro da parte: centro (cy) e tamanho (rx, ry, rz).
	local cy, rx, ry, rz = 0, px, py, pz
	if rig == "R6" and (spec.at == "lhand" or spec.at == "rhand") then
		cy, ry = -py * 0.375, py * 0.25
	elseif rig == "R6" and (spec.at == "lleg" or spec.at == "rleg") then
		cy, ry = py * 0.25, py * 0.5
	end
	local placedOffset: { number }
	local placedSize: { number } = {}
	if spec.at == "head" then
		-- R6: a cabeça visível é ~1,25 (malha) num bloco 2 × 1 × 1.
		local headSize = if rig == "R6" then 1.25 else math.min(px, py, pz)
		local s = headSize / HEAD_REFERENCE
		placedOffset = {
			(tonumber(offset[1]) or 0) * s,
			(tonumber(offset[2]) or 0) * s,
			(tonumber(offset[3]) or 0) * s,
		}
		for index, value in size do
			placedSize[index] = (tonumber(value) or 0) * s
		end
	else
		placedOffset = {
			(tonumber(offset[1]) or 0) * rx,
			cy + (tonumber(offset[2]) or 0) * ry,
			(tonumber(offset[3]) or 0) * rz,
		}
		local axes = { rx, ry, rz }
		if spec.shape == "Ball" then
			-- Bola vira elipsoide esticado pela região (na cabeça fica redonda).
			local d = tonumber(size[1]) or 0.2
			placedSize = { d * rx, d * ry, d * rz }
		elseif spec.shape == "VCylinder" then
			placedSize = {
				(tonumber(size[1]) or 0.2) * rx,
				(tonumber(size[2]) or 0.2) * ry,
				(tonumber(size[3]) or 0.2) * rz,
			}
		else
			for index, value in size do
				placedSize[index] = (tonumber(value) or 0) * (axes[index] or 1)
			end
		end
	end
	return { partName = partName, offset = placedOffset, size = placedSize }
end

-- Confere uma peça de traje nos dois rigs com os tamanhos de referência.
function CosmeticAnchors.checkOutfit(item: any): string?
	if item.slot == "pistola" then
		local skin = item.skin
		if type(skin) ~= "table" then
			return "skin sem tabela"
		end
		for _, role in { "metal", "dark", "accent", "glow" } do
			if type(skin[role]) ~= "table" or #skin[role] ~= 3 then
				return `skin sem cor {role}`
			end
		end
		for index, spec in skin.decor or {} do
			for _, value in spec.offset or {} do
				if not finite(value) or math.abs(value) > 2 then
					return `decoração {index} longe da pistola`
				end
			end
		end
		return nil
	end
	if type(item.parts) ~= "table" or #item.parts == 0 then
		return "traje sem peças"
	end
	for rig, sizes in CosmeticAnchors.REFERENCE_SIZES do
		for index, spec in item.parts do
			local region = CosmeticAnchors.REGIONS[spec.at]
			if region == nil then
				return `peça {index}: região "{tostring(spec.at)}" desconhecida`
			end
			local partSize = sizes[if rig == "R6" then region.R6 else region.R15]
			local placed = CosmeticAnchors.outfitPlace(spec, rig, partSize)
			if placed == nil then
				return `peça {index}: sem lugar no {rig}`
			end
			for _, value in placed.offset do
				if not finite(value) or math.abs(value) > 4 then
					return `peça {index}: offset fora do corpo no {rig}`
				end
			end
			if #placed.size == 0 then
				return `peça {index}: sem tamanho`
			end
			for _, value in placed.size do
				if not finite(value) or value <= 0 or value > 4 then
					return `peça {index}: tamanho inválido no {rig}`
				end
			end
		end
	end
	return nil
end

return CosmeticAnchors
