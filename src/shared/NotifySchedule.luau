--!strict

-- Rodada 10 (parte 0, item 4): quando avisar o jogador fora do jogo.
-- Puro (roda no Lune). Config/Engagement.notifications.
--
-- Avisos (cada um só se a string do Creator Hub estiver configurada):
--   "mutacao": a mutação da incubadora fica pronta depois que o jogador saiu.
--   "ovo_chefe": o Ovo de Chefe diário volta (meia-noite UTC) se ele pegou hoje.
-- O jogador desliga em Opções (settings.notifications = false). O Roblox ainda
-- exige opt-in na conta (PromptOptIn) e manda no máximo 1 por dia por jogo.

local NotifySchedule = {}

local function rules(config: any): any
	return (config.Engagement or {}).notifications or {}
end

function NotifySchedule.enabled(data: any): boolean
	return not (type(data.settings) == "table" and data.settings.notifications == false)
end

function NotifySchedule.messageId(config: any, kind: string): string
	local r = rules(config)
	local id = if kind == "mutacao"
		then r.mutationReadyMessageId
		elseif kind == "ovo_chefe" then r.bossEggMessageId
		else nil
	return if type(id) == "string" then id else ""
end

function NotifySchedule.mutationDue(data: any, config: any, now: number): number?
	local incubator = data.incubator
	if type(incubator) ~= "table" or type(incubator.readyAt) ~= "number" then
		return nil
	end
	if incubator.readyAt - now < (rules(config).minDelaySeconds or 0) then
		return nil
	end
	return incubator.readyAt
end

function NotifySchedule.bossEggDue(data: any, config: any, now: number): number?
	local today = math.floor(now / 86400)
	if type(data.bossEggDay) ~= "table" then
		return nil
	end
	for _, day in data.bossEggDay do
		if day == today then
			return (today + 1) * 86400 + (rules(config).bossEggOffsetSeconds or 0)
		end
	end
	return nil
end

-- Lista de avisos a agendar quando o jogador sai: { kind, at, messageId }.
function NotifySchedule.plan(data: any, config: any, now: number): { any }
	local list = {}
	if not NotifySchedule.enabled(data) then
		return list
	end
	local checks = {
		{ kind = "mutacao", at = NotifySchedule.mutationDue(data, config, now) },
		{ kind = "ovo_chefe", at = NotifySchedule.bossEggDue(data, config, now) },
	}
	for _, check in checks do
		local messageId = NotifySchedule.messageId(config, check.kind)
		if check.at ~= nil and messageId ~= "" then
			table.insert(list, { kind = check.kind, at = check.at, messageId = messageId })
		end
	end
	return list
end

return NotifySchedule
