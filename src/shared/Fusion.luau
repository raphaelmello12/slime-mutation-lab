--!strict

-- Fusão de estrelas. Puro (roda no Lune); o servidor (FusionService) valida e grava.
-- Regras e números em Config/Fusion.luau:
-- 2 slimes da mesma espécie e mesmas estrelas → 1 slime com +1 estrela (máx. 5).
-- Sempre 100% de sucesso. Paga em moedas OU com um crédito de fusão (Robux).
-- Fica o slime A (o escolhido primeiro), com a melhor aura, a melhor mutação,
-- o maior nível e o obtainedAt mais antigo dos dois. O slime B some: sai do time
-- e da prateleira, e os cosméticos equipados nele voltam a ficar livres.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Inventory = loadSibling("Inventory")
local Power = loadSibling("Power")
local Potential = loadSibling("Potential")

local Fusion = {}

function Fusion.starsOf(slime: any): number
	local stars = slime.stars
	if type(stars) ~= "number" or stars ~= stars or stars < 0 then
		return 0
	end
	return math.floor(stars)
end

-- Cópias de 0★ necessárias para chegar a `stars` (2^estrelas).
function Fusion.copiesFor(stars: number): number
	return 2 ^ math.max(0, stars)
end

function Fusion.maxStars(config: any): number
	return config.Fusion.maxStars or 5
end

function Fusion.rarityOf(config: any, slime: any): string
	local definition = config.slimesById[slime.slimeId]
	return if definition ~= nil then definition.rarityId else ""
end

-- Custo em moedas para subir para `targetStars`.
function Fusion.cost(config: any, rarityId: string, targetStars: number): number
	local entry = config.Fusion.byRarity[rarityId]
	if entry == nil then
		return 0
	end
	local milestone = if type(config.Fusion.milestoneMult) == "table"
		then config.Fusion.milestoneMult[targetStars] or 1
		else 1
	return entry.baseCost * targetStars * milestone
end

-- Moedas para levar uma cópia de 0★ até `stars`, somando todas as fusões.
function Fusion.totalCost(config: any, rarityId: string, stars: number): number
	local total = 0
	for target = 1, stars do
		-- Para fazer 1 slime de `stars`, há 2^(stars - target) fusões até `target`.
		total += Fusion.cost(config, rarityId, target) * 2 ^ (stars - target)
	end
	return total
end

-- Faixa de Robux para um custo em moedas (a menor que cobre). nil = nenhuma.
function Fusion.bracketFor(config: any, coins: number): any?
	for _, bracket in config.Fusion.robuxBrackets do
		if coins <= bracket.maxCoins then
			return bracket
		end
	end
	return nil
end

local function bracketIndex(config: any, bracketId: string): number?
	for index, bracket in config.Fusion.robuxBrackets do
		if bracket.id == bracketId then
			return index
		end
	end
	return nil
end

-- Créditos de fusão (Robux já confirmado) que cobrem este custo. Devolve a menor
-- faixa disponível que serve, ou nil.
function Fusion.creditFor(data: any, config: any, coins: number): string?
	local needed = Fusion.bracketFor(config, coins)
	if needed == nil then
		return nil
	end
	local credits = if type(data.fusionCredits) == "table" then data.fusionCredits else {}
	local start = bracketIndex(config, needed.id) or 1
	for index = start, #config.Fusion.robuxBrackets do
		local bracket = config.Fusion.robuxBrackets[index]
		local amount = credits[bracket.id]
		if type(amount) == "number" and amount > 0 then
			return bracket.id
		end
	end
	return nil
end

function Fusion.addCredit(data: any, bracketId: string, amount: number)
	if type(data.fusionCredits) ~= "table" then
		data.fusionCredits = {}
	end
	local current = data.fusionCredits[bracketId]
	data.fusionCredits[bracketId] = (if type(current) == "number" then current else 0) + amount
end

local function find(data: any, uid: any): any?
	if type(uid) ~= "string" or type(data.inventory) ~= "table" then
		return nil
	end
	for _, slime in data.inventory do
		if slime.uid == uid then
			return slime
		end
	end
	return nil
end
Fusion.find = find

-- uids que podem fundir com `uid` (mesma espécie, mesmas estrelas, não é ele).
function Fusion.partners(data: any, config: any, uid: string): { string }
	local list: { string } = {}
	local base = find(data, uid)
	if base == nil or Fusion.starsOf(base) >= Fusion.maxStars(config) then
		return list
	end
	for _, slime in data.inventory do
		if
			slime.uid ~= uid
			and slime.slimeId == base.slimeId
			and Fusion.starsOf(slime) == Fusion.starsOf(base)
			-- Rodada 9 (auditoria S10): favorito e cadeado não são consumidos.
			and slime.favorite ~= true
			and slime.locked ~= true
		then
			table.insert(list, slime.uid)
		end
	end
	return list
end

-- Códigos: "missing", "same", "species", "stars", "max", "protected", "incubating".
function Fusion.deny(data: any, config: any, uidA: any, uidB: any): string?
	local a = find(data, uidA)
	local b = find(data, uidB)
	if a == nil or b == nil then
		return "missing"
	end
	if uidA == uidB then
		return "same"
	end
	if a.slimeId ~= b.slimeId then
		return "species"
	end
	if Fusion.starsOf(a) ~= Fusion.starsOf(b) then
		return "stars"
	end
	if Fusion.starsOf(a) >= Fusion.maxStars(config) then
		return "max"
	end
	-- Rodada 9 (auditoria S10): B é consumido; favorito/cadeado ficam protegidos.
	if b.favorite == true or b.locked == true then
		return "protected"
	end
	-- Pais de um ovo na incubadora ficam presos até a coleta (rodada 5).
	local incubator = data.incubator
	if type(incubator) == "table" then
		for _, uid in { uidA, uidB } do
			if incubator.a == uid or incubator.b == uid then
				return "incubating"
			end
		end
	end
	return nil
end

-- Custo desta fusão (em moedas) e a faixa de Robux que a cobre.
function Fusion.quote(data: any, config: any, uidA: string): (number, any?)
	local a = find(data, uidA)
	if a == nil then
		return 0, nil
	end
	local coins = Fusion.cost(config, Fusion.rarityOf(config, a), Fusion.starsOf(a) + 1)
	return coins, Fusion.bracketFor(config, coins)
end

-- Pagamento: "coins" ou "credit". Códigos: "not_enough_coins", "no_credit", "bad_method".
function Fusion.payDeny(data: any, config: any, uidA: string, method: any): string?
	local coins = Fusion.quote(data, config, uidA)
	if method == "coins" then
		if type(data.coins) ~= "number" or data.coins < coins then
			return "not_enough_coins"
		end
		return nil
	elseif method == "credit" then
		if Fusion.creditFor(data, config, coins) == nil then
			return "no_credit"
		end
		return nil
	end
	return "bad_method"
end

local function bestAura(config: any, first: string, second: string): string
	local a = config.aurasById[first]
	local b = config.aurasById[second]
	if a == nil then
		return if b ~= nil then second else ""
	end
	if b == nil then
		return first
	end
	return if (b.rank or 0) > (a.rank or 0) then second else first
end

local function bestMutation(config: any, lists: { { string } }): { string }
	local best: any = nil
	for _, list in lists do
		for _, mutationId in list do
			local mutation = config.mutationsById[mutationId]
			if mutation ~= nil and (best == nil or (mutation.rank or 0) > (best.rank or 0)) then
				best = mutation
			end
		end
	end
	return if best ~= nil then { best.id } else {}
end

-- Faz a fusão. Chame só depois de `deny` e `payDeny` darem nil.
-- Devolve o slime resultante (o próprio A, alterado).
-- `now` (opcional) liga a trava de troca do slime fundido (Trading.lockSeconds).
function Fusion.apply(
	data: any,
	config: any,
	uidA: string,
	uidB: string,
	method: string,
	now: number?
): any
	local a = find(data, uidA) :: any
	local b = find(data, uidB) :: any
	local coins = Fusion.quote(data, config, uidA)
	if method == "coins" then
		data.coins -= coins
	else
		local bracketId = Fusion.creditFor(data, config, coins) :: string
		data.fusionCredits[bracketId] -= 1
	end
	a.stars = Fusion.starsOf(a) + 1
	a.auraId = bestAura(config, a.auraId or "", b.auraId or "")
	a.mutations = bestMutation(config, { a.mutations or {}, b.mutations or {} })
	-- Rodada 6: o resultado fica com o MAIOR IV de cada atributo.
	a.ivs = Potential.mergeMax(a, b)
	a.obtainedAt = math.min(a.obtainedAt or 0, b.obtainedAt or 0)
	a.inFlask = a.inFlask == true or b.inFlask == true
	-- Rodada 9 (auditoria S4): marca de compra paga passa adiante (não "lava").
	if b.paidRandom == true then
		a.paidRandom = true
	end
	if b.paid == true then
		a.paid = true
	end
	if now ~= nil and type(config.Trading) == "table" then
		a.tradeLockedUntil = now + (config.Trading.lockSeconds or 0)
	end
	-- B sai do inventário, do time e da prateleira (Inventory.release não deixa
	-- tirar o último slime, mas aqui sempre sobra o A).
	Inventory.release(data, uidB)
	-- Cosméticos equipados em B voltam a ficar livres (o jogador continua dono).
	if type(data.equipped) == "table" then
		data.equipped[uidB] = nil
	end
	return a
end

-- Atributos antes/depois (para a tela de confirmação). Rodada 6: usa os IVs do
-- slime (a fusão mantém o MAIOR IV de cada atributo entre os dois).
function Fusion.preview(config: any, slime: any): any
	local definition = config.slimesById[slime.slimeId]
	if definition == nil then
		return nil
	end
	local stars = Fusion.starsOf(slime)
	local mutations = if type(slime.mutations) == "table" then slime.mutations else {}
	local ivs = if type(slime.ivs) == "table" then slime.ivs else nil
	local function snapshot(count: number): any
		local stats = Power.effectiveStats(
			definition.baseStats,
			0,
			definition.rarityId,
			mutations,
			config,
			count,
			ivs
		)
		local result: any = {
			stars = count,
			power = Power.value(stats, config.Combat.weights),
		}
		for key, value in stats do
			if type(value) == "number" then
				result[key] = math.floor(value + 0.5)
			end
		end
		return result
	end
	return {
		before = snapshot(stars),
		after = snapshot(math.min(stars + 1, Fusion.maxStars(config))),
		bonusPerStar = config.Fusion.byRarity[definition.rarityId].statPerStar,
	}
end

return Fusion
