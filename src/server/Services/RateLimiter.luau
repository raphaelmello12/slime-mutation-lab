--!strict

-- Janela deslizante. A chave é o jogador no servidor; os testes usam string.
-- Não depende de Roblox, então o Lune cobre o limite.

local RateLimiter = {}

-- Rodada 9 (auditoria B7): todos os limitadores criados, para esquecer o jogador
-- de uma vez no PlayerRemoving (mesmo se o perfil nunca carregou).
local all: { any } = {}

export type Limiter = {
	allow: (self: Limiter, key: any, now: number) -> boolean,
	forget: (self: Limiter, key: any) -> (),
}

function RateLimiter.new(limit: number, windowSeconds: number): Limiter
	if limit < 1 then
		error("O limite precisa ser pelo menos 1", 2)
	end
	if windowSeconds <= 0 then
		error("A janela precisa ser maior que zero", 2)
	end

	local stamps: { [any]: { number } } = {}

	local limiter = {} :: Limiter

	function limiter:allow(key: any, now: number): boolean
		local list = stamps[key]
		if list == nil then
			list = {}
			stamps[key] = list
		end

		local cutoff = now - windowSeconds
		local kept: { number } = {}
		for _, stamp in list do
			if stamp > cutoff then
				table.insert(kept, stamp)
			end
		end

		if #kept >= limit then
			stamps[key] = kept
			return false
		end

		table.insert(kept, now)
		stamps[key] = kept
		return true
	end

	function limiter:forget(key: any)
		stamps[key] = nil
	end

	table.insert(all, limiter)
	return limiter
end

function RateLimiter.forgetAll(key: any)
	for _, limiter in all do
		limiter:forget(key)
	end
end

return RateLimiter
