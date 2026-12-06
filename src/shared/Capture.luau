--!strict

-- Captura só acontece dentro de uma luta (ou com o selvagem atordoado logo depois).
--
-- chance = base × fatorHP × carga × sorte × pistola, limitada a `chanceCap`.
--   base     = captureBase da raridade (× superRare.captureMultiplier se super raro)
--   fatorHP  = full + (low - full) × (1 - hp)^expoente; atordoado usa stunnedFactor
--   carga    = multiplier da carga; carga premium vale 1 se premiumAffectsChance = false
--   pistola  = 1 + (nível - 1) × bonusPerLevel
-- Pity por raridade, quando arma, mostra e garante 100%.

local Capture = {}

local function number(value: any, fallback: number): number
	if type(value) == "number" and value == value then
		return value
	end
	return fallback
end

function Capture.gunFactor(gunLevel: number, gun: any): number
	local level = if gunLevel >= 1 then gunLevel else 1
	return 1 + (level - 1) * number(gun.bonusPerLevel, 0)
end

-- Quanto o HP atual multiplica a chance. Menos HP = mais chance; atordoado = máximo.
function Capture.hpFactor(hpFraction: number, stunned: boolean, rules: any): number
	if stunned then
		return number(rules.stunnedFactor, 1)
	end
	local hp = math.clamp(hpFraction, 0, 1)
	local full = number(rules.hpFactorFull, 1)
	local low = number(rules.hpFactorLow, 1)
	local exponent = number(rules.hpCurveExponent, 1)
	return full + (low - full) * (1 - hp) ^ exponent
end

-- Multiplicador que a carga aplica na chance (premium só muda aura, por padrão).
function Capture.chargeFactor(charge: any, rules: any): number
	if charge.premium == true and rules.premiumAffectsChance ~= true then
		return 1
	end
	return number(charge.multiplier, 1)
end

-- Rodada 15 (B1): no super raro (Lendário/Mítico selvagem) os bônus de carga ×
-- sorte × pistola entram amortecidos: bônus^bonusExponent, no máximo maxBonus
-- (Hunting.superRare). Sem isso o jogador evoluído (Boa + pistola nv 10, sorte)
-- capturava com ~13 tentativas no Lendário e ~25 no Mítico, abaixo da meta
-- (15-25 e 30-45). Bônus <= 1 passa sem mudança.
function Capture.superBonus(hunting: any, bonus: number): number
	local rules = if type(hunting) == "table" then hunting.superRare else nil
	if type(rules) ~= "table" or not (bonus > 1) then
		return bonus
	end
	local exponent = number(rules.bonusExponent, 1)
	local cap = number(rules.maxBonus, math.huge)
	return math.min(bonus ^ exponent, math.max(1, cap))
end

-- Base da raridade, reduzida se o selvagem é um super raro.
function Capture.baseFor(rarity: any, superRare: boolean, hunting: any): number
	local base = number(rarity.captureBase, 0)
	-- Rodada 12: base própria do super raro (Hunting.superRare.captureBase).
	local own = if superRare
			and type(hunting) == "table"
			and type(hunting.superRare) == "table"
		then (hunting.superRare.captureBase or {})[rarity.id]
		else nil
	if type(own) == "number" then
		return own
	end
	if superRare then
		local multiplier = 1
		if type(hunting) == "table" and type(hunting.superRare) == "table" then
			multiplier = number(hunting.superRare.captureMultiplier, 1)
		end
		base *= multiplier
	end
	return base
end

function Capture.chance(
	base: number,
	chargeFactor: number,
	hpFraction: number,
	stunned: boolean,
	luck: number,
	gunLevel: number,
	rules: any,
	gun: any
): number
	local raw = base
		* Capture.hpFactor(hpFraction, stunned, rules)
		* chargeFactor
		* luck
		* Capture.gunFactor(gunLevel, gun)
	return math.clamp(raw, 0, number(rules.chanceCap, 1))
end

-- Rodada 12: tentativas até a pity garantir. Super raro tem a própria
-- (Hunting.superRare.capturePity); senão a da raridade.
function Capture.pityAt(config: any, rarityId: string, superRare: boolean?): number?
	if superRare == true then
		local own = ((config.Hunting.superRare or {}).capturePity or {})[rarityId]
		if type(own) == "number" then
			return own
		end
	end
	local rarity = config.raritiesById[rarityId]
	return if rarity ~= nil then rarity.capturePity else nil
end

function Capture.displayed(chance: number, pityCount: number, pityAt: number?): number
	if pityAt ~= nil and pityCount + 1 >= pityAt then
		return 1
	end
	return chance
end

function Capture.attempt(
	chance: number,
	rng: () -> number,
	pityCount: number,
	pityAt: number?
): (boolean, number)
	if pityAt ~= nil and pityCount + 1 >= pityAt then
		return true, 0
	end
	if rng() < chance then
		return true, 0
	end
	return false, pityCount + 1
end

-- Rodada 11: a pity só conta arremesso em selvagem ATORDOADO (antes uma carga
-- básica de 20 moedas no HP cheio enchia a pity igual a uma Mestra no atordoado)
-- e o super raro tem contador próprio (a pity juntada em Lendários normais
-- garantia o super raro Lendário, pulando o multiplicador dele).
function Capture.pityKey(rarityId: string, superRare: boolean?): string
	return if superRare == true then rarityId .. "_super" else rarityId
end

function Capture.pityAfter(
	pityCount: number,
	success: boolean,
	nextPity: number,
	stunned: boolean
): number
	if success then
		return 0
	end
	return if stunned then nextPity else pityCount
end

export type Target = {
	rarityId: string,
	superRare: boolean,
	hpFraction: number,
	stunned: boolean,
	-- Rodada 10: 1ª captura garantida (Capture.firstGuaranteed).
	guaranteed: boolean?,
}

-- Rodada 10 (parte 2): o jogador ainda não capturou nada, o selvagem está
-- atordoado e é Comum/Incomum (Config/Tutorial.firstCapture) → 100%.
function Capture.firstGuaranteed(
	config: any,
	rarityId: string,
	stunned: boolean,
	capturesSoFar: number
): boolean
	local rules = (config.Tutorial or {}).firstCapture
	if type(rules) ~= "table" or rules.guaranteed ~= true then
		return false
	end
	if capturesSoFar > 0 or not stunned then
		return false
	end
	local rarity = config.raritiesById[rarityId]
	return rarity ~= nil and rarity.order <= (tonumber(rules.maxRarityOrder) or 0)
end

-- Rodada 10: ajuda de iniciante na luta contra selvagem até a 1ª captura;
-- rodada 15: mais leve até a 3ª (Config/Tutorial.firstCapture.assistLater).
-- Devolve { hpScale, damageScale } ou nil.
function Capture.beginnerAssist(config: any, rarityId: string, capturesSoFar: number): any?
	local rules = (config.Tutorial or {}).firstCapture
	if type(rules) ~= "table" or type(rules.assist) ~= "table" then
		return nil
	end
	local captures = tonumber(capturesSoFar) or 0
	if captures ~= captures then
		captures = 0
	end
	local tiers = rules.assist
	if captures > 0 then
		-- Rodada 15 (A2): ajuda mais leve até a captura nº `assistUntilCaptures`.
		local untilCaptures = tonumber(rules.assistUntilCaptures) or 1
		if captures >= untilCaptures or type(rules.assistLater) ~= "table" then
			return nil
		end
		tiers = rules.assistLater
	end
	local assist = tiers[rarityId]
	if type(assist) ~= "table" then
		return nil
	end
	return assist
end

-- Rodada 9 (auditoria, conformidade): chances de captura com uma carga, por
-- raridade, para mostrar ANTES de comprar um pacote de cargas com Robux.
-- Selvagem atordoado, pistola nv 1, sorte 1, sem pity (o caso padrão).
function Capture.oddsText(config: any, chargeId: string): string
	local charge = config.chargesById[chargeId]
	if charge == nil then
		return ""
	end
	local rules = config.Combat.capture
	local parts = {}
	-- Rodada 12: Lendário e Mítico selvagens só aparecem como super raro.
	local superOnly = (config.Hunting.superRare or {}).wildRarities or {}
	for _, rarity in config.Rarities do
		local isSuper = table.find(superOnly, rarity.id) ~= nil
		local factor = Capture.chargeFactor(charge, rules)
		if isSuper then
			factor = Capture.superBonus(config.Hunting, factor)
		end
		local chance = Capture.chance(
			Capture.baseFor(rarity, isSuper, config.Hunting),
			factor,
			0,
			true,
			1,
			1,
			rules,
			config.Gun
		)
		local percent = math.floor(chance * 1000 + 0.5) / 10
		table.insert(parts, `{rarity.displayName} {percent}%`)
	end
	return `Chance de captura por arremesso com {charge.displayName} (selvagem atordoado, pistola nv 1): {table.concat(
		parts,
		" · "
	)}.`
end

-- Rodada 13: chance de UMA carga contra o alvo (sem pity). O painel (rows) e o
-- servidor (BattleService.finishCapture) usam esta mesma função, para a chance
-- mostrada ser sempre a aplicada.
function Capture.chargeChance(
	config: any,
	target: Target,
	chargeId: string,
	luck: number,
	gunLevel: number
): number
	local rarity = config.raritiesById[target.rarityId]
	local charge = config.chargesById[chargeId]
	if rarity == nil or charge == nil then
		return 0
	end
	local rules = config.Combat.capture
	local factor = Capture.chargeFactor(charge, rules)
	if target.superRare == true then
		-- Rodada 15 (B1): carga × sorte × pistola amortecidos no super raro.
		local bonus = factor * number(luck, 1) * Capture.gunFactor(gunLevel, config.Gun)
		return Capture.chance(
			Capture.baseFor(rarity, true, config.Hunting),
			Capture.superBonus(config.Hunting, bonus),
			target.hpFraction,
			target.stunned,
			1,
			1,
			rules,
			config.Gun
		)
	end
	return Capture.chance(
		Capture.baseFor(rarity, target.superRare, config.Hunting),
		factor,
		target.hpFraction,
		target.stunned,
		luck,
		gunLevel,
		rules,
		config.Gun
	)
end

-- Rodada 13: aura que a carga grava no slime capturado ("" = nenhuma).
function Capture.auraFor(config: any, chargeId: string): string
	local charge = config.chargesById[chargeId]
	if charge == nil or type(charge.auraId) ~= "string" then
		return ""
	end
	return if config.aurasById[charge.auraId] ~= nil then charge.auraId else ""
end

-- Uma linha por carga, com a chance que o jogador vê agora (já com pity).
-- `owned` é o mapa chargeId → quantidade do perfil.
function Capture.rows(
	config: any,
	target: Target,
	luck: number,
	gunLevel: number,
	pityCount: number,
	owned: any
): { any }
	local rarity = config.raritiesById[target.rarityId]
	local rows = {}
	if rarity == nil then
		return rows
	end
	for _, charge in config.Charges do
		local chance = Capture.chargeChance(config, target, charge.id, luck, gunLevel)
		local aura = config.aurasById[Capture.auraFor(config, charge.id)]
		local count = if type(owned) == "table" then owned[charge.id] else nil
		table.insert(rows, {
			chargeId = charge.id,
			displayName = charge.displayName,
			chance = if target.guaranteed == true
				then 1
				else Capture.displayed(
					chance,
					pityCount,
					Capture.pityAt(config, target.rarityId, target.superRare)
				),
			auraName = if aura ~= nil then aura.displayName else "",
			owned = if type(count) == "number" then count else 0,
		})
	end
	return rows
end

return Capture
