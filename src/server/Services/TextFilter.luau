--!strict

-- Filtro de texto do Roblox (obrigatório para texto digitado que outros veem).
-- FilterStringAsync + GetNonChatStringForBroadcastAsync. Se o filtro falhar
-- (serviço fora do ar), o texto é RECUSADO: nunca mostramos texto sem filtro.

local TextService = game:GetService("TextService")

local TextFilter = {}

-- Devolve o texto filtrado para todo mundo ver, ou nil se falhou.
function TextFilter.forBroadcast(text: string, fromUserId: number): string?
	if text == "" then
		return ""
	end
	local ok, result = pcall(function()
		local filtered =
			TextService:FilterStringAsync(text, fromUserId, Enum.TextFilterContext.PublicChat)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if not ok or type(result) ~= "string" then
		warn(`[Slime Mutation Lab] Filtro de texto falhou: {tostring(result)}`)
		return nil
	end
	return result
end

return TextFilter
