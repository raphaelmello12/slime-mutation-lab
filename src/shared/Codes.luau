--!strict

-- Rodada 6: códigos promocionais. Puro (roda no Lune). Lista em Config/Monetization.
-- Uso único por conta (data.redeemedCodes[CÓDIGO] = os.time()) e expiração em UTC.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Rewards = loadSibling("Rewards")

local Codes = {}

-- Só letras e números ASCII, em maiúsculas: " lancamento! " vira "LANCAMENTO".
function Codes.normalize(text: any, maxLength: number?): string?
	if type(text) ~= "string" then
		return nil
	end
	if #text > (maxLength or 24) * 4 then
		return nil
	end
	local clean = string.upper((string.gsub(text, "[^%w]", "")))
	if clean == "" or #clean > (maxLength or 24) then
		return nil
	end
	return clean
end

function Codes.find(config: any, code: string): any?
	for _, entry in (config.Monetization or {}).codes or {} do
		if string.upper(entry.code) == code then
			return entry
		end
	end
	return nil
end

-- Resgata. Devolve (código de recusa ou nil, texto da recompensa, moedas).
-- Recusas: "invalid", "unknown", "expired", "used".
function Codes.redeem(data: any, config: any, text: any, now: number): (string?, string, number)
	local code = Codes.normalize(text, (config.Monetization or {}).codeMaxLength)
	if code == nil then
		return "invalid", "", 0
	end
	local entry = Codes.find(config, code)
	if entry == nil then
		return "unknown", "", 0
	end
	if type(entry.expiresAt) == "number" and entry.expiresAt > 0 and now >= entry.expiresAt then
		return "expired", "", 0
	end
	if type(data.redeemedCodes) ~= "table" then
		data.redeemedCodes = {}
	end
	if data.redeemedCodes[code] ~= nil then
		return "used", "", 0
	end
	data.redeemedCodes[code] = now
	local rewardText, coins = Rewards.grant(data, config, entry.reward, 0)
	return nil, rewardText, coins
end

return Codes
