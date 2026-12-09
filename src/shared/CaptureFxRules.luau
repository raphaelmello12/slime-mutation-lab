--!strict

-- Rodada 10 (5d): regras PURAS da animação de captura (roda no Lune). O cliente
-- (client/CaptureFx) só desenha o que o plano manda. Valores em
-- Config/RarityStyle.capture.
--
-- Escalonamento:
--   quick (Comum/Incomum): puxão + 1 balanço + estouro + cartão curto. Menos de
--     1,5 s no total; pula a qualquer momento.
--   glow  (Raro/Épico): brilho na cor da raridade, clarão, 2 balanços.
--   epic  (Lendário/Mítico, super raro, canto escondido): zoom da câmera, raios,
--     tela escurecida, confete, som próprio, banner no servidor; Pular só depois
--     de `skipAfter`.
-- Efeitos reduzidos: menos partículas, sem zoom e sem raios (mesmo resultado).

local CaptureFxRules = {}

local DEFAULT = { tier = "quick", shakes = 1, seconds = 1.0, particles = 10 }

local TIER_RANK = { quick = 1, glow = 2, epic = 3 }

local function rules(config: any): any
	local style = if type(config.RarityStyle) == "table" then config.RarityStyle else {}
	return if type(style.capture) == "table" then style.capture else { byRarity = {} }
end

local function clampShakes(value: any): number
	return math.clamp(math.floor(tonumber(value) or 1), 1, 3)
end

export type Plan = {
	result: string,
	tier: string,
	shakes: number,
	pullSeconds: number,
	shakeSeconds: number,
	cardSeconds: number,
	particles: number,
	skipAfter: number,
	flash: boolean,
	glow: boolean,
	zoom: boolean,
	rays: boolean,
	darken: boolean,
	confetti: boolean,
	soundKey: string,
	special: boolean,
}

-- Nível da animação para uma raridade (com promoção de super raro/escondido).
function CaptureFxRules.tier(config: any, rarityId: string, special: boolean): string
	local all = rules(config)
	local row = (all.byRarity or {})[rarityId] or DEFAULT
	local tier = if TIER_RANK[row.tier] ~= nil then row.tier else "quick"
	if special then
		local promoted = all.specialTier or "epic"
		if (TIER_RANK[promoted] or 0) > TIER_RANK[tier] then
			tier = promoted
		end
	end
	return tier
end

-- payload = { result = "success"|"escape"|"fled", rarityId, superRare, hidden }
-- reduced = efeitos reduzidos ligados.
function CaptureFxRules.plan(config: any, payload: any, reduced: boolean): Plan
	local all = rules(config)
	local rarityId = tostring(payload.rarityId or "")
	local row = (all.byRarity or {})[rarityId] or DEFAULT
	local special = payload.superRare == true or payload.hidden == true
	local tier = CaptureFxRules.tier(config, rarityId, special)
	local result = if payload.result == "success" or payload.result == "fled"
		then payload.result
		else "escape"
	local shakes = clampShakes(row.shakes)
	if tier == "epic" then
		shakes = 3
	end
	local pull = tonumber(all.pullSeconds) or 0.35
	local shake = tonumber(all.shakeSeconds) or 0.22
	local card = tonumber(row.seconds) or 1
	local particles = math.floor(tonumber(row.particles) or 10)
	if special and particles < 44 then
		particles = 44
	end
	if special then
		card = math.max(card, tonumber(all.specialSeconds) or 3)
	end
	if result ~= "success" then
		-- Escape/fuga: um balanço e o slime pula fora. Sempre curto, sem cartão.
		shakes = 1
		card = tonumber(all.escapeSeconds) or 0.9
		particles = math.floor(particles / 2)
	end
	if tier == "quick" and result == "success" then
		-- Garante o teto de 1,5 s: puxão + balanços + cartão.
		local maxTotal = tonumber(all.quickMaxSeconds) or 1.5
		local used = pull + shakes * shake
		card = math.min(card, math.max(0.3, maxTotal - used))
	end
	if reduced then
		particles = math.floor(particles * (tonumber(all.reducedParticleFactor) or 0.4))
	end
	local pool = math.floor(tonumber(all.poolSize) or 80)
	particles = math.clamp(particles, 0, pool)
	local epic = tier == "epic" and result == "success"
	local soundKey = if result ~= "success"
		then "captura_escape"
		elseif tier == "epic" then "captura_epica"
		elseif tier == "glow" then "captura_brilho"
		else "captura_ok"
	return {
		result = result,
		tier = tier,
		shakes = shakes,
		pullSeconds = pull,
		shakeSeconds = shake,
		cardSeconds = card,
		particles = particles,
		skipAfter = if epic then tonumber(all.skipAfter) or 1 else 0,
		flash = result == "success" and tier ~= "quick",
		glow = result == "success" and tier ~= "quick",
		zoom = epic and not reduced,
		rays = epic and not reduced,
		darken = epic,
		confetti = epic,
		soundKey = soundKey,
		special = special,
	}
end

-- Duração total (sem pular) — usada nos testes e no cliente para a fila.
function CaptureFxRules.totalSeconds(plan: Plan): number
	return plan.pullSeconds + plan.shakes * plan.shakeSeconds + plan.cardSeconds
end

return CaptureFxRules
