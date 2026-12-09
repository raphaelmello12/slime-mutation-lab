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
	-- Rodada 9 (auditoria S15): tira invisíveis e marcas de direção do Unicode
	-- (U+200B–U+200F, U+202A–U+202E, U+2066–U+2069, U+FEFF).
	if utf8.len(text) ~= nil then
		local kept = {}
		for _, code in utf8.codes(text) do
			local invisible = (code >= 0x200B and code <= 0x200F)
				or (code >= 0x202A and code <= 0x202E)
				or (code >= 0x2066 and code <= 0x2069)
				or code == 0xFEFF
			if not invisible then
				table.insert(kept, utf8.char(code))
			end
		end
		text = table.concat(kept)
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
