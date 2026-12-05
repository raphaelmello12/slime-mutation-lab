--!strict

-- Luta, drop e aspiração. O cliente manda só ids. Moeda, carga, pity e frasco ficam aqui.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Luck = require(script.Parent.Luck)
local WorldService = require(script.Parent.WorldService)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local RNG = require(Shared:WaitForChild("RNG")) :: any
local Battle = require(Shared:WaitForChild("Battle")) :: any
local CoopBoss = require(Shared:WaitForChild("CoopBoss")) :: any
local Drops = require(Shared:WaitForChild("Drops")) :: any
local Capture = require(Shared:WaitForChild("Capture")) :: any
local HatchRules = require(Shared:WaitForChild("HatchRules")) :: any
local Team = require(Shared:WaitForChild("Team")) :: any

local BattleService = {}

local function inPool(encounter: any, slimeId: any): boolean
	if type(slimeId) ~= "string" or type(encounter.slimePool) ~= "table" then
		return false
	end
	for _, entry in encounter.slimePool do
		if entry.slimeId == slimeId then
			return true
		end
	end
	return false
end

local pending: { [Player]: any } = {}
local battleLimiter =
	RateLimiter.new(Constants.BATTLE_RATE_LIMIT, Constants.BATTLE_RATE_WINDOW_SECONDS)
local captureLimiter =
	RateLimiter.new(Constants.CAPTURE_RATE_LIMIT, Constants.CAPTURE_RATE_WINDOW_SECONDS)
local shopLimiter = RateLimiter.new(Constants.SHOP_RATE_LIMIT, Constants.SHOP_RATE_WINDOW_SECONDS)

function BattleService.getPending(player: Player): any?
	return pending[player]
end

local function chargeCount(data: any, chargeId: string): number
	local bag = data.charges
	if type(bag) ~= "table" then
		return 0
	end
	local amount = bag[chargeId]
	if type(amount) ~= "number" then
		return 0
	end
	return amount
end

local function addCharge(data: any, chargeId: string, amount: number)
	if data.charges == nil then
		data.charges = {}
	end
	data.charges[chargeId] = chargeCount(data, chargeId) + amount
end

local function applyDrop(data: any, entry: any): string
	local amount = if type(entry.amount) == "number" then entry.amount else 1
	if entry.kind == "currency" then
		data.coins += amount
		return `Drop: {amount} moedas.`
	end
	if entry.kind == "charge" or entry.kind == "capsule" then
		addCharge(data, entry.chargeId or entry.capsuleId, amount)
		return `Drop: {entry.displayName}.`
	end
	if entry.kind == "egg" then
		if data.eggTokens == nil then
			data.eggTokens = {}
		end
		local eggId = entry.eggId
		data.eggTokens[eggId] = (data.eggTokens[eggId] or 0) + amount
		return `Drop: {entry.displayName}.`
	end
	if entry.kind == "catalyst" then
		if data.catalysts == nil then
			data.catalysts = {}
		end
		local catalystId = entry.catalystId
		data.catalysts[catalystId] = (data.catalysts[catalystId] or 0) + amount
		return `Drop: {entry.displayName}.`
	end
	if entry.kind == "cosmetic" then
		if data.cosmetics == nil then
			data.cosmetics = {}
		end
		local cosmeticId = entry.cosmeticId
		if table.find(data.cosmetics, cosmeticId) == nil then
			table.insert(data.cosmetics, cosmeticId)
		end
		return `Drop: {entry.displayName}.`
	end
	if entry.kind == "slime" then
		if #data.inventory >= data.maxSlots then
			if type(entry.pityGroup) == "string" and type(entry.pityAt) == "number" then
				data.dropPity[entry.pityGroup] = entry.pityAt - 1
			end
			return "Laboratório cheio. O slime raro continua na fila da pity."
		end
		table.insert(data.inventory, {
			uid = HttpService:GenerateGUID(false),
			slimeId = entry.slimeId,
			mutations = {},
			level = 1,
			obtainedAt = os.time(),
			auraId = "",
			inFlask = true,
		})
		return `Drop: {entry.displayName} no frasco.`
	end
	return "Drop desconhecido."
end

-- `wild` vem do prompt do slime no mapa (o servidor já sabe qual é e onde estava).
-- Pelo remote, `wild` é nil e o jogador precisa estar dentro da zona.
local function startEncounter(player: Player, encounterId: any, wild: any?)
	if not battleLimiter:allow(player, os.clock()) then
		Remotes.push(player, "Espere um instante para lutar de novo.")
		return
	end
	if type(encounterId) ~= "string" or #encounterId > 64 then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		Remotes.push(player, "Dados ainda carregando.")
		return
	end
	local encounter = Config.encountersById[encounterId]
	if encounter == nil then
		Remotes.push(player, "Encontro desconhecido.")
		return
	end
	local data = profile.Data
	if not HatchRules.hasZone(data.unlockedZones, encounter.zoneId) then
		Remotes.push(player, "Essa zona ainda está bloqueada.")
		return
	end
	if #data.inventory == 0 then
		Remotes.push(player, "Você precisa de um slime no laboratório.")
		return
	end
	if wild == nil and not WorldService.isInZone(player, encounter.zoneId) then
		local zone = Config.zonesById[encounter.zoneId]
		local zoneName = if zone ~= nil then zone.displayName else encounter.zoneId
		Remotes.push(player, `Vá até a {zoneName} para lutar.`)
		return
	end

	local seed = Random.new():NextInteger(1, 2147483646)
	local enemyTeam = {}
	local wildSlimeId = nil
	if encounter.kind == "wild" then
		if wild ~= nil and inPool(encounter, wild.slimeId) then
			wildSlimeId = wild.slimeId
		else
			local rng = RNG.makeStream(seed)
			local pool = {}
			for _, entry in encounter.slimePool do
				table.insert(pool, {
					id = entry.slimeId,
					weight = entry.weight,
					luckExponent = 0,
				})
			end
			wildSlimeId = RNG.roll(pool, 1, rng)
		end
		table.insert(enemyTeam, Battle.wildFighter(wildSlimeId, encounter.level, Config))
	else
		table.insert(enemyTeam, Battle.bossFighter(encounter))
	end

	local fighters = Team.resolve(data.inventory, data.team, Config.Combat.teamSize)
	local party = Battle.teamFromInventory(fighters, Config)
	local result = CoopBoss.resolve({ party }, enemyTeam, seed, Config)
	if result.status == "not_implemented" then
		Remotes.push(player, result.message)
		return
	end

	pending[player] = nil
	local note = `{encounter.displayName}: Poder {result.poderPlayer} contra {result.poderEnemy}. `
	if result.winner ~= "player" then
		Remotes.push(player, note .. "Derrota.")
		return
	end

	if data.dropPity == nil then
		data.dropPity = {}
	end
	local dropRng = RNG.makeStream(seed + 17)
	local dropEntry, nextPity =
		Drops.roll(encounter.drops, Luck.multiplier(player), dropRng, data.dropPity, true)
	data.dropPity = nextPity
	local dropNote = if dropEntry ~= nil then applyDrop(data, dropEntry) else ""

	if encounter.kind == "wild" and wildSlimeId ~= nil then
		local definition = Config.slimesById[wildSlimeId]
		local at = if wild ~= nil and typeof(wild.position) == "Vector3" then wild.position else nil
		pending[player] = {
			slimeId = wildSlimeId,
			level = encounter.level,
			hpFraction = result.captureHpFraction,
			rarityId = definition.rarityId,
			position = if at ~= nil then { at.X, at.Y, at.Z } else nil,
		}
		note ..= `Vitória! {definition.displayName} está fraco: aspire com a pistola. `
	else
		note ..= "Vitória. "
	end
	Remotes.push(player, note .. dropNote)
end

local function attemptCapture(player: Player, chargeId: any)
	if not captureLimiter:allow(player, os.clock()) then
		Remotes.push(player, "Espere um instante para disparar de novo.")
		return
	end
	if type(chargeId) ~= "string" then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		Remotes.push(player, "Dados ainda carregando.")
		return
	end
	local target = pending[player]
	if target == nil then
		Remotes.push(player, "Nenhum slime pronto para aspirar.")
		return
	end
	local charge = Config.chargesById[chargeId]
	if charge == nil then
		Remotes.push(player, "Carga desconhecida.")
		return
	end
	local data = profile.Data
	if chargeCount(data, chargeId) <= 0 then
		Remotes.push(player, "Essa carga não está no pente.")
		return
	end
	if #data.inventory >= data.maxSlots then
		Remotes.push(player, "O laboratório está cheio.")
		return
	end

	local rarity = Config.raritiesById[target.rarityId]
	local gunLevel = if type(data.gunLevel) == "number"
		then data.gunLevel
		else Config.Gun.startLevel
	local chance = Capture.chance(
		rarity.captureBase,
		charge.multiplier,
		target.hpFraction,
		Luck.multiplier(player),
		gunLevel,
		Config.Combat,
		Config.Gun
	)
	if data.capturePity == nil then
		data.capturePity = {}
	end
	local pityCount = data.capturePity[target.rarityId] or 0
	local shown = Capture.displayed(chance, pityCount, rarity.capturePity)
	data.charges[chargeId] = chargeCount(data, chargeId) - 1
	local success, nextPity = Capture.attempt(shown, function()
		return Random.new():NextNumber()
	end, pityCount, rarity.capturePity)
	data.capturePity[target.rarityId] = nextPity

	if not success then
		local percent = math.floor(shown * 1000 + 0.5) / 10
		Remotes.push(player, `O slime escapou do frasco (chance era {percent}%). Tente de novo.`)
		return
	end

	local auraId = if type(charge.auraId) == "string" then charge.auraId else ""
	table.insert(data.inventory, {
		uid = HttpService:GenerateGUID(false),
		slimeId = target.slimeId,
		mutations = {},
		level = target.level,
		obtainedAt = os.time(),
		auraId = auraId,
		inFlask = true,
	})
	pending[player] = nil
	local definition = Config.slimesById[target.slimeId]
	local aura = Config.aurasById[auraId]
	local auraNote = if aura ~= nil then ` Ele brilha com a aura {aura.displayName}!` else ""
	Remotes.push(player, `{definition.displayName} foi aspirado para um frasco.{auraNote}`)
end

local function buyCharge(player: Player, chargeId: any)
	if not shopLimiter:allow(player, os.clock()) then
		Remotes.push(player, "Calma! Espere um instante.")
		return
	end
	if type(chargeId) ~= "string" then
		return
	end
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return
	end
	local charge = Config.chargesById[chargeId]
	if charge == nil or charge.softCost <= 0 then
		Remotes.push(player, "Essa carga não se compra com moedas.")
		return
	end
	local data = profile.Data
	if data.coins < charge.softCost then
		Remotes.push(player, "Moedas insuficientes.")
		return
	end
	data.coins -= charge.softCost
	addCharge(data, chargeId, 1)
	Remotes.push(player, `Carga carregada: {charge.displayName}.`)
end

function BattleService.fightWild(player: Player, encounterId: string, slimeId: string, at: Vector3)
	startEncounter(player, encounterId, { slimeId = slimeId, position = at })
end

function BattleService.start()
	Remotes.setPendingProvider(function(player)
		return pending[player]
	end)
	WorldService.setWildHandler(BattleService.fightWild)

	DataService.onPlayerReleasing(function(player)
		pending[player] = nil
		battleLimiter:forget(player)
		captureLimiter:forget(player)
		shopLimiter:forget(player)
	end)

	Remotes.event("StartEncounter").OnServerEvent:Connect(function(player: Player, encounterId: any)
		startEncounter(player, encounterId)
	end)
	Remotes.event("AttemptCapture").OnServerEvent:Connect(function(player: Player, chargeId: any)
		attemptCapture(player, chargeId)
	end)
	Remotes.event("BuyCharge").OnServerEvent:Connect(function(player: Player, chargeId: any)
		buyCharge(player, chargeId)
	end)
end

return BattleService
