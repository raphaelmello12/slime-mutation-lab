--!strict

-- Chance = base da raridade × carga × bônus de HP × sorte × pistola, com teto.
-- A pistola soma bonusPerLevel por nível acima de 1.
-- Pity por raridade, quando arma, mostra e garante 100%.

local Capture = {}

function Capture.gunFactor(gunLevel: number, gun: any): number
	local level = if gunLevel >= 1 then gunLevel else 1
	local per = gun.bonusPerLevel
	if type(per) ~= "number" then
		per = 0
	end
	return 1 + (level - 1) * per
end

function Capture.chance(
	rarityBase: number,
	chargeMultiplier: number,
	hpFraction: number,
	luck: number,
	gunLevel: number,
	combat: any,
	gun: any
): number
	local hp = math.clamp(hpFraction, 0, 1)
	local scale = combat.captureHpBonusScale
	if type(scale) ~= "number" then
		scale = 0
	end
	local hpBonus = 1 + (1 - hp) * scale
	local cap = combat.captureChanceCap
	if type(cap) ~= "number" then
		cap = 1
	end
	local raw = rarityBase * chargeMultiplier * hpBonus * luck * Capture.gunFactor(gunLevel, gun)
	return math.clamp(raw, 0, cap)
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

return Capture
