--!strict

-- Poção de sorte com prazo. Puro: o servidor passa `now` (os.time()).
-- Comprar de novo soma o tempo, até `capSeconds` a partir de agora.

local Boosts = {}

function Boosts.remaining(untilTime: any, now: number): number
	if type(untilTime) ~= "number" or untilTime <= now then
		return 0
	end
	return untilTime - now
end

function Boosts.extend(
	untilTime: any,
	now: number,
	durationSeconds: number,
	capSeconds: number
): number
	if durationSeconds < 0 then
		error("Duração negativa", 2)
	end
	local base = now + Boosts.remaining(untilTime, now)
	return math.min(base + durationSeconds, now + math.max(capSeconds, 0))
end

function Boosts.luckMultiplier(base: number, untilTime: any, bonus: any, now: number): number
	if Boosts.remaining(untilTime, now) <= 0 then
		return base
	end
	if type(bonus) ~= "number" or bonus <= 0 then
		return base
	end
	return base + bonus
end

return Boosts
