--!strict

-- Rodada 15 (bateria de bugs): junta os envios do estado completo do jogador.
-- Cada Remotes.push monta o snapshot inteiro (inventário, dex, evento, farm) e
-- manda pela rede. Vários remotes chamam push a cada pedido, inclusive quando
-- o limite de pedidos recusa ("Calma!"), então um cliente modificado mandando
-- pedidos em loop fazia o servidor montar centenas de snapshots por segundo.
-- Agora: no máximo 1 envio por `interval` por jogador; os pedidos no meio viram
-- UM envio atrasado com a mensagem mais recente (o cliente só mostrava a
-- última mesmo). Puro (Lune): o relógio vem de fora.

local PushGate = {}
PushGate.__index = PushGate

export type Decision = "now" | "schedule" | "merged"

function PushGate.new(interval: number)
	return setmetatable({ interval = interval, last = {}, pending = {}, message = {} }, PushGate)
end

-- Devolve "now" (envie já), "schedule" (agende um envio para daqui a `delay` s)
-- ou "merged" (já há um envio agendado; a mensagem foi guardada).
-- O 3º valor é a mensagem a mandar quando a decisão é "now".
function PushGate.request(
	self: any,
	key: any,
	now: number,
	message: string?
): (Decision, number, string?)
	if message ~= nil and message ~= "" then
		self.message[key] = message
	end
	if self.pending[key] then
		return "merged", 0, nil
	end
	local last = self.last[key]
	if last == nil or now - last >= self.interval then
		self.last[key] = now
		local text = self.message[key]
		self.message[key] = nil
		return "now", 0, text
	end
	self.pending[key] = true
	return "schedule", self.interval - (now - last), nil
end

-- O envio agendado saiu: devolve a mensagem guardada (ou nil).
function PushGate.flush(self: any, key: any, now: number): string?
	self.pending[key] = nil
	self.last[key] = now
	local text = self.message[key]
	self.message[key] = nil
	return text
end

function PushGate.forget(self: any, key: any)
	self.last[key] = nil
	self.pending[key] = nil
	self.message[key] = nil
end

return PushGate
