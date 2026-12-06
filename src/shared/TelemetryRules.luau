--!strict

-- Rodada 10 (parte 2): regras PURAS da telemetria de erros (roda no Lune).
-- Agrupa erros iguais e limita quantos vão para o Analytics por minuto (o
-- AnalyticsService tem limite global de 120 + 20 × CCU eventos por minuto).

local TelemetryRules = {}

-- Erros diferentes por minuto (no servidor inteiro).
TelemetryRules.MAX_PER_MINUTE = 10
-- Mesmo erro só de novo depois disto (segundos).
TelemetryRules.REPEAT_SECONDS = 300
-- Erros de cliente aceitos por jogador por sessão.
TelemetryRules.MAX_CLIENT_ERRORS = 10
-- Tamanho do texto que vai no campo do evento.
TelemetryRules.KEY_LENGTH = 60

export type Window = { startedAt: number, count: number, lastSeen: { [string]: number } }

function TelemetryRules.newWindow(): Window
	return { startedAt = -math.huge, count = 0, lastSeen = {} }
end

-- Nome de jogador nunca vai para o Analytics: troca o que vem depois de
-- "Players." e os nomes passados em `names` (jogadores do servidor, cujos
-- personagens aparecem como "Workspace.<nome>").
local function escapePattern(text: string): string
	return (string.gsub(text, "[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

-- "origem: mensagem" curta, sem caminho de script nem números de linha (agrupa
-- o mesmo erro vindo de lugares parecidos).
function TelemetryRules.errorKey(origin: string, message: string, names: { string }?): string
	local text = tostring(message)
	text = string.gsub(text, "^[%w%._]+:%d+: ", "")
	text = string.gsub(text, "Players%.[%w_]+", "Players.<jogador>")
	for _, name in names or {} do
		if #name >= 3 then
			text = string.gsub(text, escapePattern(name), "<jogador>")
		end
	end
	text = string.gsub(text, "%d+", "#")
	text = string.gsub(text, "%s+", " ")
	local key = `{origin}: {text}`
	return string.sub(key, 1, TelemetryRules.KEY_LENGTH)
end

function TelemetryRules.allowError(window: Window, key: string, now: number): boolean
	local last = window.lastSeen[key]
	if last ~= nil and now - last < TelemetryRules.REPEAT_SECONDS then
		return false
	end
	if now - window.startedAt >= 60 then
		window.startedAt = now
		window.count = 0
	end
	if window.count >= TelemetryRules.MAX_PER_MINUTE then
		return false
	end
	window.count += 1
	window.lastSeen[key] = now
	return true
end

return TelemetryRules
