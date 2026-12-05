--!strict

-- Apelido de slime (rodada 5). Puro: limpa e valida o texto ANTES do filtro.
-- O filtro de verdade (TextService) roda só no servidor, e só a versão filtrada
-- é salva em `slime.nickname`. Vazio = nome da espécie.

local Nickname = {}

-- Tira caracteres de controle, junta espaços e corta as pontas.
function Nickname.clean(text: any): string
	if type(text) ~= "string" then
		return ""
	end
	local cleaned = string.gsub(text, "%c", " ")
	cleaned = string.gsub(cleaned, "%s+", " ")
	cleaned = string.gsub(cleaned, "^%s+", "")
	cleaned = string.gsub(cleaned, "%s+$", "")
	return cleaned
end

-- Quantidade de caracteres (UTF-8). Texto inválido conta como muito longo.
function Nickname.length(text: string): number
	local count = utf8.len(text)
	return if count == nil then math.huge else count
end

-- Devolve (texto limpo, código de recusa). Códigos: "too_long", "bad_text".
-- Texto vazio é válido (volta ao nome da espécie).
function Nickname.validate(text: any, maxLength: number): (string, string?)
	if type(text) ~= "string" then
		return "", "bad_text"
	end
	if #text > maxLength * 4 then
		return "", "too_long"
	end
	local cleaned = Nickname.clean(text)
	if utf8.len(cleaned) == nil then
		return "", "bad_text"
	end
	if Nickname.length(cleaned) > maxLength then
		return "", "too_long"
	end
	return cleaned, nil
end

-- Nome para mostrar: "Apelido (Espécie)" ou só a espécie.
function Nickname.display(slime: any, speciesName: string): string
	local nickname = if type(slime) == "table" then slime.nickname else nil
	if type(nickname) == "string" and nickname ~= "" then
		return `{nickname} ({speciesName})`
	end
	return speciesName
end

-- O filtro do Roblox troca palavras por "#". Só hashtags = recusado.
function Nickname.fullyFiltered(filtered: string): boolean
	return string.find(filtered, "[^#%s]") == nil
end

return Nickname
