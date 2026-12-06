--!strict

-- Conserta um perfil carregado antes do jogo usar. Puro, roda no Lune.
-- Slime com id que saiu da config vai para `quarantine` (não some do save),
-- para a renda e a luta nunca quebrarem por causa de um item velho.

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Team = loadSibling("Team")
local Onboarding = loadSibling("Onboarding")
local CosmeticRules = loadSibling("CosmeticRules")
local Potential = loadSibling("Potential")
local Passes = loadSibling("Passes")
local Rankings = loadSibling("Rankings")

local ProfileData = {}

-- Rodada 15: teto de moedas (maior inteiro exato) e vagas padrão do laboratório
-- (o mesmo Constants.MAX_SLOTS do template do DataService).
local MAX_COINS = 2 ^ 53 - 1
local DEFAULT_SLOTS = loadSibling("Constants").MAX_SLOTS

local function nonNegative(value: any): number
	if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		return 0
	end
	return value
end

local function cleanSlime(slime: any, config: any)
	local mutations: { string } = {}
	if type(slime.mutations) == "table" then
		for _, mutationId in slime.mutations do
			if type(mutationId) == "string" and config.mutationsById[mutationId] ~= nil then
				table.insert(mutations, mutationId)
			end
		end
	end
	slime.mutations = mutations
	-- Rodada 7: sem nível de slime no v1 (as estrelas fazem esse papel).
	slime.level = nil
	if type(slime.auraId) ~= "string" or config.aurasById[slime.auraId] == nil then
		slime.auraId = ""
	end
	slime.inFlask = slime.inFlask == true
	if type(slime.obtainedAt) ~= "number" then
		slime.obtainedAt = 0
	end
	-- Estrelas da fusão (rodada 4). Saves antigos não têm o campo: 0.
	local maxStars = if type(config.Fusion) == "table" then config.Fusion.maxStars else 5
	local stars = slime.stars
	if type(stars) ~= "number" or stars ~= stars or stars < 0 then
		stars = 0
	end
	slime.stars = math.min(math.floor(stars), maxStars or 5)
	-- Rodada 5: apelido (já filtrado no servidor), trava de troca e recarga de pai.
	if type(slime.nickname) ~= "string" or #slime.nickname > 120 then
		slime.nickname = nil
	end
	if
		type(slime.tradeLockedUntil) ~= "number"
		or slime.tradeLockedUntil ~= slime.tradeLockedUntil
	then
		slime.tradeLockedUntil = nil
	end
	if type(slime.breedReadyAt) ~= "number" or slime.breedReadyAt ~= slime.breedReadyAt then
		slime.breedReadyAt = nil
	end
	-- Rodada 8: favorito, cadeado, origem paga aleatória e usos de reroll.
	-- Rodada 9: "paid" = comprado com Robux direto (slime à escolha).
	for _, flag in { "favorite", "locked", "paidRandom", "paid" } do
		if slime[flag] ~= true then
			slime[flag] = nil
		end
	end
	if type(slime.rerollCount) ~= "number" or type(slime.rerollWeek) ~= "number" then
		slime.rerollCount = nil
		slime.rerollWeek = nil
	end
	-- Rodada 6: IV nos 6 atributos (0..100). Inválido ou ausente = estável pelo uid.
	slime.ivs = Potential.clean(slime.ivs) or Potential.rollFromUid(config, slime.uid)
end

-- Devolve a lista de correções feitas (vazia quando o perfil já estava bom).
function ProfileData.sanitize(data: any, config: any, teamSize: number, now: number?): { string }
	local notes: { string } = {}

	-- Créditos de fusão (Robux): só faixas conhecidas e quantidades válidas.
	local credits: { [string]: number } = {}
	if type(data.fusionCredits) == "table" and type(config.Fusion) == "table" then
		for _, bracket in config.Fusion.robuxBrackets or {} do
			local amount = data.fusionCredits[bracket.id]
			if type(amount) == "number" and amount == amount and amount > 0 then
				credits[bracket.id] = math.floor(amount)
			end
		end
	end
	data.fusionCredits = credits
	if data.pendingFusion ~= nil and type(data.pendingFusion) ~= "table" then
		data.pendingFusion = nil
	end

	-- Rodada 15 (bateria de bugs): moedas em texto ou infinitas zeravam o saldo
	-- inteiro. Texto numérico vale; infinito vira o teto (2^53 - 1).
	local coins = tonumber(data.coins)
	if coins == math.huge then
		coins = MAX_COINS
	end
	data.coins = math.floor(math.min(nonNegative(coins), MAX_COINS))
	data.coinRemainder = nonNegative(data.coinRemainder)

	-- Rodada 15: números e contadores que o resto do jogo usa sem checar. Um
	-- valor estragado (texto, NaN, negativo, não-tabela) quebrava a coleta da
	-- incubadora e a troca (maxSlots em texto), tirava o limite do laboratório
	-- (maxSlots NaN), travava as vagas por nível (levelSlots NaN), travava a pity
	-- de captura (NaN) ou derrubava toda captura/vitória (pity não-tabela).
	data.xp = nonNegative(tonumber(data.xp))
	local maxSlots = tonumber(data.maxSlots)
	if maxSlots == nil or maxSlots ~= maxSlots or maxSlots < 1 or maxSlots == math.huge then
		if data.maxSlots ~= nil then
			table.insert(notes, "maxSlots inválido")
		end
		maxSlots = DEFAULT_SLOTS
	end
	data.maxSlots = math.floor(maxSlots)
	local levelSlots = tonumber(data.levelSlots)
	if levelSlots ~= nil then
		data.levelSlots = math.floor(math.min(nonNegative(levelSlots), data.maxSlots))
	end
	for _, key in { "capturePity", "dropPity", "hatchPity", "rareHunt" } do
		local counters: { [any]: number } = {}
		if type(data[key]) == "table" then
			for counterKey, value in data[key] do
				counters[counterKey] = math.floor(nonNegative(tonumber(value)))
			end
		elseif data[key] ~= nil then
			table.insert(notes, `{key} inválido`)
		end
		data[key] = counters
	end
	for _, rarityId in { "Epico", "Lendario", "Mitico" } do
		data.hatchPity[rarityId] = data.hatchPity[rarityId] or 0
	end
	-- Rodada 17: pity por ovo. Ovo desconhecido ou valor estragado sai.
	local byEgg: { [string]: { [string]: number } } = {}
	if type(data.hatchPityByEgg) == "table" then
		for eggId, counters in data.hatchPityByEgg do
			if
				type(eggId) == "string"
				and config.eggsById ~= nil
				and config.eggsById[eggId] ~= nil
			then
				local clean: { [string]: number } = {}
				if type(counters) == "table" then
					for rarityId, value in counters do
						if type(rarityId) == "string" then
							clean[rarityId] = math.floor(nonNegative(tonumber(value)))
						end
					end
				end
				byEgg[eggId] = clean
			end
		end
	elseif data.hatchPityByEgg ~= nil then
		table.insert(notes, "hatchPityByEgg inválido")
	end
	data.hatchPityByEgg = byEgg

	if type(data.quarantine) ~= "table" then
		data.quarantine = {}
	end
	local kept: { any } = {}
	local seen: { [string]: boolean } = {}
	if type(data.inventory) ~= "table" then
		data.inventory = {}
		table.insert(notes, "inventário inválido")
	end
	for _, slime in data.inventory do
		local valid = type(slime) == "table"
			and type(slime.uid) == "string"
			and slime.uid ~= ""
			and seen[slime.uid] == nil
			and type(slime.slimeId) == "string"
			and config.slimesById[slime.slimeId] ~= nil
		if valid then
			seen[slime.uid] = true
			cleanSlime(slime, config)
			table.insert(kept, slime)
		else
			table.insert(data.quarantine, slime)
			table.insert(notes, "slime em quarentena")
		end
	end
	data.inventory = kept
	-- Rodada 12: Depósito (slimes que não cabem no laboratório). Mesmas regras.
	local depot: { any } = {}
	for _, slime in (if type(data.depot) == "table" then data.depot else {}) do
		local valid = type(slime) == "table"
			and type(slime.uid) == "string"
			and slime.uid ~= ""
			and seen[slime.uid] == nil
			and type(slime.slimeId) == "string"
			and config.slimesById[slime.slimeId] ~= nil
		if valid then
			seen[slime.uid] = true
			cleanSlime(slime, config)
			slime.inFlask = false
			table.insert(depot, slime)
		elseif type(slime) == "table" then
			table.insert(data.quarantine, slime)
			table.insert(notes, "slime do depósito em quarentena")
		end
	end
	data.depot = depot

	if type(data.charges) ~= "table" then
		data.charges = {}
	end
	for chargeId, amount in data.charges do
		data.charges[chargeId] = math.floor(nonNegative(amount))
	end

	if type(data.unlockedZones) ~= "table" then
		data.unlockedZones = {}
	end
	local firstZone = config.Zones[1].id
	if table.find(data.unlockedZones, firstZone) == nil then
		table.insert(data.unlockedZones, 1, firstZone)
	end

	local showcase = config.Showcase
	local slots = data.shelfSlots
	if type(slots) ~= "number" or slots ~= math.floor(slots) then
		slots = showcase.baseSlots
	end
	slots = math.clamp(slots, showcase.baseSlots, Passes.shelfMax(data, config))
	data.shelfSlots = slots
	local shelf: { string } = {}
	local placed = if type(data.shelf) == "table" then data.shelf else {}
	for index = 1, slots do
		local uid = placed[index]
		local ok = type(uid) == "string" and uid ~= "" and table.find(shelf, uid) == nil
		if ok then
			local found = false
			for _, slime in data.inventory do
				if slime.uid == uid and slime.inFlask == true then
					found = true
					break
				end
			end
			ok = found
		end
		table.insert(shelf, if ok then uid else "")
	end
	data.shelf = shelf

	Team.prune(data, teamSize)

	if type(data.purchaseHistory) ~= "table" then
		data.purchaseHistory = {}
	end
	data.luckBoostUntil = nonNegative(data.luckBoostUntil)
	data.luckBoostBonus = nonNegative(data.luckBoostBonus)

	-- Rodada 3: tutorial, cosméticos equipados e materiais de chefe.
	Onboarding.initFlag(data)
	CosmeticRules.prune(data, config)
	if type(data.materials) ~= "table" then
		data.materials = {}
	end
	for materialId, amount in data.materials do
		data.materials[materialId] = math.floor(nonNegative(amount))
	end

	-- Rodada 5: Slimedex, incubadora, frascos pendentes e log de trocas.
	local dex: { [string]: boolean } = {}
	if type(data.dex) == "table" then
		for slimeId, flag in data.dex do
			if type(slimeId) == "string" and flag == true and config.slimesById[slimeId] ~= nil then
				dex[slimeId] = true
			end
		end
	end
	data.dex = dex
	data.incubatorSkips = math.floor(nonNegative(data.incubatorSkips))
	data.flaskPending = math.floor(nonNegative(data.flaskPending))
	-- Rodada 8: a mutação guarda o resultado já sorteado (`child`).
	local incubator = data.incubator
	if incubator ~= nil then
		local child = if type(incubator) == "table" then incubator.child else nil
		local ok = type(incubator) == "table"
			and type(incubator.readyAt) == "number"
			and type(child) == "table"
			and type(child.uid) == "string"
			and type(child.slimeId) == "string"
			and config.slimesById[child.slimeId] ~= nil
		if ok then
			cleanSlime(child, config)
		else
			data.incubator = nil
			table.insert(notes, "incubadora inválida")
		end
	end
	-- Rodada 8: ovos, reroll e créditos de compra direta.
	local bag = {}
	if type(data.eggBag) == "table" then
		for key, amount in data.eggBag do
			if type(key) == "string" and type(amount) == "number" and amount >= 1 then
				bag[key] = math.floor(amount)
			end
		end
	end
	data.eggBag = bag
	if type(data.eggBagMax) ~= "number" or data.eggBagMax ~= data.eggBagMax then
		data.eggBagMax = nil
	end
	for _, key in { "eggPity", "bossEggDay" } do
		if type(data[key]) ~= "table" then
			data[key] = {}
		end
	end
	data.rerollCredits = math.floor(nonNegative(data.rerollCredits))
	data.directSlimeCredits = math.floor(nonNegative(data.directSlimeCredits))
	-- Rodada 9 (auditoria): Sorte do Servidor salva e crédito de política.
	data.serverLuckCredits = math.floor(nonNegative(data.serverLuckCredits))
	data.policyRobuxCredit = math.floor(nonNegative(data.policyRobuxCredit))
	if data.policyLog ~= nil and type(data.policyLog) ~= "table" then
		data.policyLog = nil
	end
	if data.pendingReroll ~= nil and type(data.pendingReroll) ~= "table" then
		data.pendingReroll = nil
	end
	if type(data.rerollLog) ~= "table" then
		data.rerollLog = {}
	end
	if type(data.tradeLog) ~= "table" then
		data.tradeLog = {}
	end

	-- Rodada 16: contadores semanais, prêmio semanal e raros da vida inteira.
	-- Semana "do futuro" (relógio adiantado) volta para a atual zerada.
	Rankings.cleanWeekly(data, if type(now) == "number" then now else os.time())
	Rankings.cleanPrize(data, config)
	if type(data.lifetime) ~= "table" then
		data.lifetime = {}
	end
	for _, key in { "captures", "auraCaptures", "rareCaptures" } do
		if data.lifetime[key] ~= nil then
			data.lifetime[key] = Rankings.sane(data.lifetime[key])
		end
	end

	return notes
end

return ProfileData
