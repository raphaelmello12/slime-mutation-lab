--!strict

-- Rodada 12: dicas do tutorial que aparecem UMA vez (data.hintsSeen). Puro (Lune).
--   "zonas":  depois da 1ª captura, explica que subir de nível libera áreas;
--   "limite": na 1ª vez que o laboratório fica quase cheio, explica o que fazer.
-- Rodada 13:
--   "cargas": logo depois do tutorial, mostra onde comprar cargas com moedas.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local ZoneGate = loadSibling("ZoneGate")

local Hints = {}

Hints.IDS = { "zonas", "limite", "cargas" }

Hints.CHARGES_TEXT =
	"Cada aspiração gasta 1 carga. Compre cargas com moedas no Vendedor de Cargas 💰 (perto da porta do laboratório e em todo ponto de viagem ✈) ou no menu 💰 Cargas. Pacote x50 sai 20% mais barato. Sem cargas e sem moedas? Você ganha Básicas grátis."

local function seen(data: any, id: string): boolean
	return type(data.hintsSeen) == "table" and data.hintsSeen[id] == true
end

local function captures(data: any): number
	local lifetime = data.lifetime
	return if type(lifetime) == "table" then tonumber(lifetime.captures) or 0 else 0
end

-- A dica a mostrar agora ({ id, text }) ou nil.
function Hints.next(data: any, config: any): any?
	if data.tutorialDone ~= true then
		return nil
	end
	if not seen(data, "cargas") then
		return { id = "cargas", text = Hints.CHARGES_TEXT }
	end
	local used = if type(data.inventory) == "table" then #data.inventory else 0
	local max = tonumber(data.maxSlots) or 0
	local hintFree = (config.Storage or {}).hintFree or 3
	if not seen(data, "limite") and max - used <= hintFree then
		return {
			id = "limite",
			text = `Laboratório quase cheio ({used}/{max})! Venda ao Comprador (moedas), solte no Armazém ou guarde no Depósito. Captura com o laboratório cheio vai para o Depósito. Mais espaço: subir de nível e a melhoria Armazém Ampliado.`,
		}
	end
	if not seen(data, "zonas") and captures(data) >= 1 then
		local area = ZoneGate.nextArea(data, config)
		if area ~= nil then
			return {
				id = "zonas",
				text = `Subir de nível libera áreas novas! Próxima: {area.name} no nível {area.level}. Ganhe XP lutando, capturando e fazendo missões (barra "Próxima área" no topo).`,
			}
		end
	end
	return nil
end

-- Marca como vista (só ids conhecidos).
function Hints.markSeen(data: any, id: any): boolean
	if type(id) ~= "string" or table.find(Hints.IDS, id) == nil then
		return false
	end
	if type(data.hintsSeen) ~= "table" then
		data.hintsSeen = {}
	end
	data.hintsSeen[id] = true
	return true
end

return Hints
