--!strict

-- Rodada 10 (parte 0 / 5c-d): multiplicador de moedas com teto combinado.
-- Puro (roda no Lune). Config/Engagement.coinBonus.
--
--   passes  = Moedas x2 × VIP (+10%)                    (Passes.coinMultiplier)
--   social  = amigos × 10% (até 3) + Premium 10%         (teto socialCap)
--   total   = min(passes × (1 + social), totalCap)
--
-- ctx = { friends = n, premium = bool, offline = bool }
-- offline = true (coleta dos frascos de quando estava fora): só os passes valem.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Passes = loadSibling("Passes")

local CoinBonus = {}

local function rules(config: any): any
	local engagement = config.Engagement
	return if type(engagement) == "table" and type(engagement.coinBonus) == "table"
		then engagement.coinBonus
		else { perFriend = 0, maxFriends = 0, premium = 0, socialCap = 0, totalCap = math.huge }
end

local function count(value: any): number
	if type(value) ~= "number" or value ~= value or value < 0 then
		return 0
	end
	return math.floor(value)
end

-- Bônus social somado (0,4 = +40%), já com o teto.
function CoinBonus.social(config: any, ctx: any?): number
	local r = rules(config)
	local c = if type(ctx) == "table" then ctx else {}
	if c.offline == true then
		return 0
	end
	local friends = math.min(count(c.friends), r.maxFriends or 0)
	local bonus = friends * (r.perFriend or 0)
	if c.premium == true then
		bonus += r.premium or 0
	end
	return math.clamp(bonus, 0, math.max(r.socialCap or 0, 0))
end

function CoinBonus.multiplier(data: any, config: any, ctx: any?): number
	local r = rules(config)
	local passes = Passes.coinMultiplier(data, config)
	local total = passes * (1 + CoinBonus.social(config, ctx))
	return math.min(total, r.totalCap or math.huge)
end

-- Linhas para a UI ("Amigos +20%", "Premium +10%"...).
function CoinBonus.describe(data: any, config: any, ctx: any?): { any }
	local r = rules(config)
	local c = if type(ctx) == "table" then ctx else {}
	local rows = {}
	local friends = math.min(count(c.friends), r.maxFriends or 0)
	table.insert(rows, {
		id = "amigos",
		value = friends * (r.perFriend or 0),
		friends = friends,
		maxFriends = r.maxFriends or 0,
	})
	table.insert(rows, { id = "premium", value = if c.premium == true then r.premium or 0 else 0 })
	table.insert(rows, { id = "passes", value = Passes.coinMultiplier(data, config) - 1 })
	return rows
end

return CoinBonus
