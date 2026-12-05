--!strict

-- Regras do tutorial do primeiro acesso. Puro (roda no Lune).
-- Config em Config/Tutorial.luau. O servidor aplica e grava.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Potential = loadSibling("Potential")

local Onboarding = {}

-- Perfil novo não tem o campo. Quem já jogou (tem slime, choca ou lastSeen) pula.
function Onboarding.initFlag(data: any)
	if type(data.tutorialDone) == "boolean" then
		return
	end
	local inventory = if type(data.inventory) == "table" then data.inventory else {}
	local hatches = if type(data.stats) == "table" then data.stats.hatches else 0
	local lastSeen = data.lastSeen
	data.tutorialDone = #inventory > 0
		or (type(hatches) == "number" and hatches > 0)
		or (type(lastSeen) == "number" and lastSeen > 0)
end

function Onboarding.isLocked(data: any): boolean
	return data.tutorialDone ~= true
end

function Onboarding.choiceFor(config: any, elementId: any): any?
	if type(elementId) ~= "string" then
		return nil
	end
	for _, choice in config.Tutorial.choices do
		if choice.elementId == elementId then
			return choice
		end
	end
	return nil
end

-- Código de recusa ou nil. Códigos: "done", "unknown_element", "inventory_full".
function Onboarding.deny(data: any, config: any, elementId: any): string?
	if data.tutorialDone == true then
		return "done"
	end
	if Onboarding.choiceFor(config, elementId) == nil then
		return "unknown_element"
	end
	if type(data.inventory) == "table" and #data.inventory >= (data.maxSlots or 0) then
		return "inventory_full"
	end
	return nil
end

-- Primeiro slime: sempre o Comum escolhido, sem mutação, sem aura, nível 1.
-- Entra no time (acompanhante) e no primeiro frasco livre da prateleira.
function Onboarding.complete(
	data: any,
	config: any,
	elementId: string,
	uid: string,
	now: number
): any
	local choice = Onboarding.choiceFor(config, elementId)
	assert(choice ~= nil, "elemento inválido no tutorial")
	local slime = {
		uid = uid,
		slimeId = choice.slimeId,
		mutations = {},
		level = 1,
		obtainedAt = now,
		auraId = "",
		inFlask = true,
		stars = 0,
		-- Rodada 6: IV do inicial sai do uid (aleatório no servidor), mesma distribuição.
		ivs = Potential.rollFromUid(config, uid),
	}
	if type(data.inventory) ~= "table" then
		data.inventory = {}
	end
	table.insert(data.inventory, slime)
	if type(data.team) ~= "table" then
		data.team = {}
	end
	if #data.team == 0 then
		table.insert(data.team, uid)
	end
	if type(data.shelf) == "table" then
		for index, placed in data.shelf do
			if placed == "" then
				data.shelf[index] = uid
				break
			end
		end
	end
	if type(data.stats) == "table" and type(data.stats.hatches) == "number" then
		data.stats.hatches += 1
	end
	data.tutorialDone = true
	return slime
end

return Onboarding
