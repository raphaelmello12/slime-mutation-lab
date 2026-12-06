--!strict

-- Rodada 14: Lendário e Mítico selvagens POR JOGADOR. Puro (roda no Lune).
-- Números em Config/Hunting.wildRare.
--
-- Dois sistemas somados (pedido do Raphael: "é o anti-azar + um sistema
-- aleatório do bioma"):
--   (a) Sorteio do bioma (shared/WildRare): cada slime derrotado renasce; com a
--       chance `chance[raridade]` ele renasce como Lendário/Mítico do bioma,
--       perto de quem derrotou. Sem dividir pelos jogadores: mais gente
--       derrotando = mais renascimentos = mais raros no servidor.
--       Só renascimento depois de DERROTA sorteia. Renascimento por distância
--       (andar em círculo faz os selvagens longe sumirem e nascerem perto) não
--       sorteia, senão correr pelo mapa virava farm de raro. AFK (farm da
--       estação) não derrota ninguém, então não sorteia.
--   (b) Anti-azar individual: contador por jogador e por raridade de derrotas
--       desde o último raro DELE (data.rareHunt). Ao chegar em `antiAzar[raridade]`
--       nasce um garantido perto dele. Salvo no perfil.
--
-- O raro que nasce para um jogador fica RESERVADO para ele por `reserveSeconds`;
-- depois fica livre. Teto de raros vivos por bioma: o sorteio respeita
-- `maxAlivePerBiome`; o anti-azar respeita só o teto duro `hardMaxPerBiome`
-- (se lotar, espera a próxima derrota sem perder o contador).

local RareHunt = {}

export type Rarity = "Lendario" | "Mitico"

-- Mítico primeiro (se os dois vencem na mesma derrota, o Mítico tem prioridade).
RareHunt.RARITIES = { "Mitico", "Lendario" }

local function rules(config: any): any
	return (config.Hunting or {}).wildRare or {}
end

local function count(value: any): number
	if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return 0
	end
	return math.floor(value)
end

-- Garante data.rareHunt = { Lendario = n, Mitico = n } (save antigo não tem).
function RareHunt.state(data: any): { [string]: number }
	if type(data.rareHunt) ~= "table" then
		data.rareHunt = {}
	end
	local state = data.rareHunt
	for _, rarityId in RareHunt.RARITIES do
		state[rarityId] = count(state[rarityId])
	end
	return state
end

function RareHunt.threshold(config: any, rarityId: string): number?
	local value = (rules(config).antiAzar or {})[rarityId]
	return if type(value) == "number" and value >= 1 then math.floor(value) else nil
end

-- Derrotas que faltam para o garantido daquela raridade (0 = já vence).
function RareHunt.left(data: any, config: any, rarityId: string): number?
	local limit = RareHunt.threshold(config, rarityId)
	if limit == nil then
		return nil
	end
	return math.max(0, limit - RareHunt.state(data)[rarityId])
end

-- O jogador está na farm AFK (estação ligada)? AFK não conta nem sorteia.
function RareHunt.isAfk(data: any): boolean
	local farm = data.afkFarm
	return type(farm) == "table" and farm.active == true
end

-- Uma derrota de selvagem feita PELO PRÓPRIO jogador. Soma 1 em cada contador e
-- devolve a raridade que venceu (Mítico tem prioridade) ou nil. NÃO zera: quem
-- zera é `RareHunt.reset`, quando o raro nasce de fato (com teto lotado o
-- contador fica e tenta de novo na próxima derrota).
function RareHunt.onDefeat(data: any, config: any): string?
	if RareHunt.isAfk(data) then
		return nil
	end
	local state = RareHunt.state(data)
	local due: string? = nil
	for _, rarityId in RareHunt.RARITIES do
		local limit = RareHunt.threshold(config, rarityId)
		if limit ~= nil then
			state[rarityId] = math.min(state[rarityId] + 1, limit)
			if due == nil and state[rarityId] >= limit then
				due = rarityId
			end
		end
	end
	return due
end

-- Um raro daquela raridade nasceu PARA este jogador (sorteio ou garantido).
-- Devolve o valor do contador antes de zerar (para RareHunt.restore).
function RareHunt.reset(data: any, rarityId: string): number
	local state = RareHunt.state(data)
	local before = state[rarityId] or 0
	state[rarityId] = 0
	return before
end

-- Rodada 15 (bateria de bugs): o dono saiu do jogo sem capturar o raro que
-- nasceu para ele. O contador tinha sido zerado no nascimento e ficava salvo
-- assim: o garantido do anti-azar se perdia. Devolve o contador ao valor de
-- antes do nascimento (sem nunca baixar o atual).
function RareHunt.restore(data: any, rarityId: string, before: number?)
	if type(before) ~= "number" or before ~= before or before <= 0 then
		return
	end
	local state = RareHunt.state(data)
	if state[rarityId] == nil then
		return
	end
	state[rarityId] = math.max(state[rarityId], math.floor(before))
end

-- Cabe mais um raro vivo no bioma? `source` = "sorteio" | "garantia".
function RareHunt.fits(config: any, alive: number, source: string): boolean
	local r = rules(config)
	local cap = if source == "garantia"
		then tonumber(r.hardMaxPerBiome) or math.huge
		else tonumber(r.maxAlivePerBiome) or math.huge
	return alive < cap
end

-- Reserva ------------------------------------------------------------------------------

function RareHunt.reserveSeconds(config: any): number
	return tonumber(rules(config).reserveSeconds) or 0
end

-- Pode `userId` lutar com o raro? wild = { reservedFor?, reservedUntil? }.
-- Devolve nil (pode) ou os segundos que faltam da reserva de outro jogador.
function RareHunt.reservedFor(wild: any, userId: number, now: number): number?
	local owner = wild.reservedFor
	local untilAt = tonumber(wild.reservedUntil) or 0
	if owner == nil or owner == userId or now >= untilAt then
		return nil
	end
	return untilAt - now
end

-- Raro livre (sem ninguém lutando) que passou do tempo de vida some.
function RareHunt.expired(config: any, spawnedAt: number, now: number): boolean
	local life = tonumber(rules(config).lifetimeSeconds)
	return life ~= nil and now - spawnedAt >= life
end

-- Tempo que o raro fica atordoado (renova a cada tentativa e a cada compra).
function RareHunt.stunSeconds(config: any): number
	return tonumber(rules(config).stunSeconds) or (config.Hunting or {}).stunSeconds or 25
end

-- Aviso ---------------------------------------------------------------------------------

-- "server" = todos do servidor; "near" = o dono e quem está a até nearRadius.
function RareHunt.noticeScope(config: any, rarityId: string): string
	local list = (rules(config).announce or {}).serverWide or {}
	return if table.find(list, rarityId) ~= nil then "server" else "near"
end

function RareHunt.noticeRadius(config: any): number
	return tonumber((rules(config).announce or {}).nearRadius) or 200
end

-- Texto curto do relógio da reserva (0:45).
function RareHunt.clock(seconds: number): string
	local total = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", math.floor(total / 60), total % 60)
end

-- Rodada 15 (bateria de bugs): o raro não some ao ser vencido (ele espera a
-- captura). Sem esta marca, fugir/perder e lutar de novo pagava a vitória
-- inteira de novo (moedas, XP ×3, drop, missões, ovos) e contava no anti-azar,
-- que podia fazer nascer OUTRO raro. Só a 1ª vitória de cada jogador paga.
-- Devolve true se é a 1ª vitória deste jogador contra este raro (e marca).
function RareHunt.firstWin(wild: any, userId: number): boolean
	if type(wild) ~= "table" then
		return true
	end
	if type(wild.beatenBy) ~= "table" then
		wild.beatenBy = {}
	end
	if wild.beatenBy[userId] == true then
		return false
	end
	wild.beatenBy[userId] = true
	return true
end

return RareHunt
