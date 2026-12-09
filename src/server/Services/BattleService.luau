--!strict

-- Lutas em tempo real: time de slimes do jogador contra um selvagem ou um chefe.
-- O servidor roda uma rodada por `Hunting.battleRoundSeconds` e manda o HP para
-- a UI (remote "Battle").
-- Rodada 12: a Pistola de Vácuo é o centro da caça (remote "Pistola"):
--   "lutar"(chave)        mirar e clicar num selvagem começa a luta de longe
--                         (alcance da pistola; o servidor mede a distância);
--   "aspirar"(id, carga)  com o selvagem ATORDOADO, começa a aspirar (segurando);
--   "soltar"()            soltou antes do fim: cancela sem gastar a carga;
--   "concluir"(id)        segurou o tempo todo: o servidor confere o tempo que
--                         ele mesmo mediu e sorteia a captura (chance de sempre).
-- Chefes não são capturáveis: só dão drop e voltam depois de um tempo.
-- O cliente manda só ids. Moeda, carga, pity e frasco ficam aqui.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Luck = require(script.Parent.Luck)
local WorldService = require(script.Parent.WorldService)
local EventService = require(script.Parent.EventService)
local Remotes = require(script.Parent.Parent.Remotes)
local Progress = require(script.Parent.Progress)
local Economy = require(script.Parent.Economy)
local LevelService = require(script.Parent.LevelService)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local RNG = require(Shared:WaitForChild("RNG")) :: any
local Battle = require(Shared:WaitForChild("Battle")) :: any
local Drops = require(Shared:WaitForChild("Drops")) :: any
local SellRules = require(Shared:WaitForChild("SellRules")) :: any
local Capture = require(Shared:WaitForChild("Capture")) :: any
local Team = require(Shared:WaitForChild("Team")) :: any
local CosmeticRules = require(Shared:WaitForChild("CosmeticRules")) :: any
local Potential = require(Shared:WaitForChild("Potential")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any
local PlayerLevel = require(Shared:WaitForChild("PlayerLevel")) :: any
local Storage = require(Shared:WaitForChild("Storage")) :: any
local GunRules = require(Shared:WaitForChild("GunRules")) :: any
local CoinRewards = require(Shared:WaitForChild("CoinRewards")) :: any
local ChargeShop = require(Shared:WaitForChild("ChargeShop")) :: any
local RareHunt = require(Shared:WaitForChild("RareHunt")) :: any

-- Gerador para o sorteio de IV (servidor).
local ivRandom = Random.new()
local function ivRng(): number
	return ivRandom:NextNumber()
end

-- Sorte da captura com o bônus de elemento do evento global (Tempestade Elétrica).
-- Entra no mesmo fator `luck` da fórmula, então a chance mostrada é a sorteada.
local function captureLuck(player: Player, slimeId: string): number
	local definition = Config.slimesById[slimeId]
	local elementId = if definition ~= nil then definition.elementId else ""
	return Luck.multiplier(player) * EventService.captureMult(elementId)
end

-- Trava de troca para slime recém-obtido (Config/Trading.lockSeconds).
-- Rodada 10: capturas já feitas (para a 1ª captura garantida).
local function capturesOf(data: any): number
	local lifetime = data.lifetime
	return if type(lifetime) == "table" then tonumber(lifetime.captures) or 0 else 0
end

local function tradeLock(): number
	return os.time() + (Config.Trading.lockSeconds or 0)
end

local BattleService = {}

-- Distância (studs) em que o jogador desiste da luta se se afastar.
local LEASH_DISTANCE = 90

type Session = {
	id: number,
	kind: string,
	encounter: any,
	wild: any?,
	boss: any?,
	sim: any,
	status: string,
	slimeId: string,
	rarityId: string,
	superRare: boolean,
	difficulty: number,
	stunnedUntil: number,
	lastShot: number,
	throwsLeft: number,
	xpGiven: boolean?,
	at: Vector3,
	ended: boolean,
	trainer: any?,
	-- Rodada 12: aspiração em andamento (carga e quando começou, relógio do servidor).
	aspire: { chargeId: string, startedAt: number, retry: boolean? }?,
}

local sessions: { [Player]: Session } = {}
local sessionCounter = 0
local battleLimiter =
	RateLimiter.new(Constants.BATTLE_RATE_LIMIT, Constants.BATTLE_RATE_WINDOW_SECONDS)
local captureLimiter =
	RateLimiter.new(Constants.CAPTURE_RATE_LIMIT, Constants.CAPTURE_RATE_WINDOW_SECONDS)
local shopLimiter = RateLimiter.new(Constants.SHOP_RATE_LIMIT, Constants.SHOP_RATE_WINDOW_SECONDS)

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

-- Rodada 13: moedas do drop escalam com o nível do selvagem (bônus de vitória)
-- e com a zona do chefe. `scale(amount)` vem de rollDrop.
local function applyDrop(
	player: Player,
	data: any,
	entry: any,
	scale: ((number) -> number)?
): string
	local amount = if type(entry.amount) == "number" then entry.amount else 1
	if entry.kind == "currency" then
		local scaled = if scale ~= nil then scale(amount) else amount
		local got = Economy.earn(player, data, scaled, "drop_luta", true)
		return `Drop: +{got} moedas.`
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
	if entry.kind == "material" then
		if type(data.materials) ~= "table" then
			data.materials = {}
		end
		local materialId = entry.materialId
		data.materials[materialId] = (data.materials[materialId] or 0) + amount
		return `Drop: {entry.displayName}.`
	end
	if entry.kind == "cosmetic" then
		local added = CosmeticRules.grant(data, { entry.cosmeticId })
		if added == 0 then
			Economy.earn(player, data, 50, "cosmetico_repetido", false)
			return `Drop: {entry.displayName} (repetido, virou 50 moedas).`
		end
		return `Drop: {entry.displayName}! Equipe na Bolsa.`
	end
	if entry.kind == "slime" then
		if Storage.captureTarget(data, Config) == nil then
			if Drops.whenFull(entry, data.dropPity) == "queued" then
				return "Laboratório e Depósito cheios. O slime raro continua na fila da pity."
			end
			-- Rodada 15: drop sem pity não se perde mais: vira o preço de venda.
			local value = SellRules.price(Config, {
				slimeId = entry.slimeId,
				mutations = {},
				stars = 0,
				auraId = if type(entry.auraId) == "string" then entry.auraId else "",
			}, LevelService.levelOf(player))
			local got = Economy.earn(player, data, value, "drop_sem_espaco", false)
			return `Laboratório e Depósito cheios: {entry.displayName} virou {got} moedas. Libere espaço para os próximos!`
		end
		local where = Storage.addNew(data, Config, {
			uid = HttpService:GenerateGUID(false),
			slimeId = entry.slimeId,
			mutations = {},
			obtainedAt = os.time(),
			-- Rodada 7: drop de chefe pode vir com aura (Aurora Natalina).
			auraId = if type(entry.auraId) == "string" then entry.auraId else "",
			inFlask = true,
			stars = 0,
			ivs = Potential.roll(Config, ivRng),
			tradeLockedUntil = tradeLock(),
		})
		if where == "depot" then
			return `Drop: {entry.displayName} (laboratório cheio: foi para o Depósito).`
		end
		return `Drop: {entry.displayName} no frasco.`
	end
	return "Drop desconhecido."
end

-- Rodada 9 (auditoria): o drop é sorteado com um Random novo na hora da vitória.
-- Antes a semente vinha do id da sessão (que o cliente recebe) e dava para prever
-- o drop e fugir das lutas ruins.
local dropRandom = Random.new()

local function rollDrop(
	player: Player,
	data: any,
	encounter: any,
	scale: ((number) -> number)?
): string
	if data.dropPity == nil then
		data.dropPity = {}
	end
	local function dropRng(): number
		return dropRandom:NextNumber()
	end
	local dropEntry, nextPity =
		Drops.roll(encounter.drops, Luck.multiplier(player), dropRng, data.dropPity, true)
	data.dropPity = nextPity
	return if dropEntry ~= nil then applyDrop(player, data, dropEntry, scale) else ""
end

local function activeData(player: Player): any?
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function gunLevelOf(data: any): number
	return if type(data.gunLevel) == "number" then data.gunLevel else Config.Gun.startLevel
end

local function pityOf(data: any, rarityId: string): number
	if type(data.capturePity) == "table" and type(data.capturePity[rarityId]) == "number" then
		return data.capturePity[rarityId]
	end
	return 0
end

-- Rodada 13: nível do selvagem (zona + raridade; Config/Economy.wildLevel).
local function wildLevelOf(session: Session): number
	return CoinRewards.wildLevel(
		Config,
		CoinRewards.zoneOf(Config, session.encounter.zoneId),
		session.rarityId
	)
end

-- Onde o inimigo está no mundo (para os efeitos dos golpes no cliente).
local function enemyPosition(session: Session): Vector3
	if session.wild ~= nil and session.wild.body.Parent ~= nil then
		return session.wild.body.Position
	end
	local boss = session.boss
	if boss ~= nil and boss.body ~= nil and boss.body.Parent ~= nil then
		return boss.body.Position
	end
	return session.at
end

-- Payload leve da luta para a UI (não manda o snapshot inteiro a cada rodada).
local function battlePayload(player: Player, session: Session, note: string?): any
	local data = activeData(player)
	local enemyHp = if session.kind == "trainer"
		then Battle.teamHpFraction(session.sim.enemies)
		else Battle.enemyHpFraction(session.sim)
	local stunned = session.status == "stunned"
	local definition = Config.slimesById[session.slimeId]
	local rarity = Config.raritiesById[session.rarityId]
	local element = if definition ~= nil
		then Config.elementsById[definition.elementId]
		else Config.elementsById[session.encounter.elementId or ""]
	local payload: any = {
		active = true,
		id = session.id,
		kind = session.kind,
		status = session.status,
		note = note or "",
		view = Battle.view(session.sim),
		enemy = {
			name = if session.kind == "boss" or session.kind == "trainer"
				then session.encounter.displayName
				else (if definition ~= nil then definition.displayName else session.slimeId),
			rarityName = if rarity ~= nil then rarity.displayName else "",
			rarityColor = if rarity ~= nil then rarity.color else { 255, 255, 255 },
			elementName = if element ~= nil then element.displayName else "",
			elementColor = if element ~= nil then element.color else nil,
			-- Rodada 7: ícones de elemento na UI da luta.
			elementId = if element ~= nil then element.id else "",
			secondaryElementId = if definition ~= nil
				then definition.secondaryElementId or ""
				else "",
			superRare = session.superRare,
			hpFraction = enemyHp,
			-- Rodada 13: nível do selvagem (mais alto = mais moedas).
			level = if session.kind == "wild" then wildLevelOf(session) else 0,
		},
		stunnedLeft = if stunned then math.max(0, session.stunnedUntil - os.clock()) else 0,
		throwsLeft = session.throwsLeft,
		throwsPerFight = Config.Hunting.throwsPerFight,
		-- Rodada 14: super raro não foge ao falhar (tenta até capturar).
		rareNoFlee = session.superRare == true,
		enemyPosition = enemyPosition(session),
		captureRows = {},
		pityLeft = 0,
		drops = {},
		-- Rodada 12: alvo da pistola e tempo segurando para aspirar.
		wildKey = if session.wild ~= nil then session.wild.key else "",
		aspireSeconds = if data ~= nil then GunRules.aspireSeconds(Config, data) else 2,
		gunRange = if data ~= nil then GunRules.range(Config, data) else 30,
		aspiring = session.aspire ~= nil,
	}
	if session.kind == "wild" and data ~= nil then
		local pity = pityOf(data, Capture.pityKey(session.rarityId, session.superRare))
		payload.captureRows = Capture.rows(Config, {
			rarityId = session.rarityId,
			superRare = session.superRare,
			hpFraction = enemyHp,
			stunned = stunned,
			guaranteed = Capture.firstGuaranteed(
				Config,
				session.rarityId,
				stunned,
				capturesOf(data)
			),
		}, captureLuck(player, session.slimeId), gunLevelOf(data), pity, data.charges)
		if rarity ~= nil then
			payload.pityLeft = math.max(
				1,
				(Capture.pityAt(Config, session.rarityId, session.superRare) or 0) - pity
			)
		end
	end
	if session.kind == "boss" then
		for _, row in RNG.probabilities(session.encounter.drops, Luck.multiplier(player)) do
			local entry = nil
			for _, drop in session.encounter.drops do
				if drop.id == row.id then
					entry = drop
				end
			end
			table.insert(payload.drops, {
				displayName = if entry ~= nil then entry.displayName else row.id,
				probability = row.probability,
			})
		end
	end
	return payload
end

local function pushBattle(player: Player, session: Session, note: string?)
	Remotes.pushBattle(player, battlePayload(player, session, note))
end

local function endSession(player: Player, session: Session)
	if session.ended then
		return
	end
	session.ended = true
	if sessions[player] == session then
		sessions[player] = nil
	end
	player:SetAttribute("AlvoLuta", nil)
	Remotes.pushBattle(player, { active = false, id = session.id })
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root ~= nil and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function gaveUp(player: Player, session: Session): boolean
	if player.Parent ~= Players then
		return true
	end
	local root = rootOf(player)
	if root == nil then
		return true
	end
	local humanoid = (player.Character :: Model):FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil and humanoid.Health <= 0 then
		return true
	end
	return (root.Position - session.at).Magnitude > LEASH_DISTANCE
end

local function finishLost(player: Player, session: Session, reason: string)
	if session.kind == "wild" and session.wild ~= nil then
		WorldService.releaseWild(session.wild)
	elseif session.boss ~= nil then
		WorldService.releaseBoss(session.boss)
	end
	endSession(player, session)
	Remotes.push(player, reason)
end

-- Rodada 6: vitória contra Treinador de Elemento (insígnia e prêmio no TrainerService).
local trainerHandler: ((Player, any) -> string)? = nil

function BattleService.setTrainerHandler(handler: (Player, any) -> string)
	trainerHandler = handler
end

-- Rodada 13: nunca travado. Sem nenhuma carga e sem moedas para uma Básica,
-- ganha Básicas grátis (com espera entre um pedido e outro).
local function rescueCharges(player: Player, silent: boolean?): boolean
	local data = activeData(player)
	if data == nil then
		return false
	end
	local now = os.time()
	local denial, left = ChargeShop.rescueDeny(data, Config, now)
	if denial ~= nil then
		if silent ~= true then
			local text = if denial == "cooldown"
				then `Cargas grátis de novo em {left} s. Enquanto isso: venda um slime no Comprador ou faça uma missão.`
				elseif denial == "has_coins" then "Você tem moedas para comprar cargas Básicas."
				else "Você ainda tem cargas."
			Remotes.push(player, text)
		end
		return false
	end
	local amount = ChargeShop.rescue(data, Config, now)
	local note = `Sem cargas e sem moedas: você ganhou {amount} Cargas Básicas grátis!`
	local session = sessions[player]
	if session ~= nil and not session.ended then
		pushBattle(player, session, note)
	end
	Remotes.push(player, note)
	return true
end

local function onWin(player: Player, session: Session)
	local data = activeData(player)
	if data == nil then
		finishLost(player, session, "Dados indisponíveis.")
		return
	end
	if session.kind == "trainer" then
		endSession(player, session)
		Progress.record(
			player,
			"battle_win",
			{ kind = "trainer", encounterId = session.encounter.id }
		)
		local handler = trainerHandler
		local note = if handler ~= nil then handler(player, session.trainer) else ""
		Remotes.push(player, note)
		return
	end
	-- Rodada 15: raro já vencido por este jogador (ele fugiu/perdeu e voltou):
	-- volta a ficar atordoado, sem pagar a vitória de novo (RareHunt.firstWin).
	if
		session.kind == "wild"
		and session.superRare
		and session.wild ~= nil
		and not RareHunt.firstWin(session.wild, player.UserId)
	then
		session.xpGiven = true
		session.status = "stunned"
		session.stunnedUntil = os.clock() + RareHunt.stunSeconds(Config)
		WorldService.setWildHp(session.wild, 0, true)
		Remotes.push(
			player,
			"Vitória! Ele está atordoado de novo: segure o clique nele com a pistola para aspirar. (Você já recebeu a recompensa deste raro.)"
		)
		rescueCharges(player, true)
		pushBattle(player, session)
		return
	end
	-- Rodada 13: moedas escalam com o nível do selvagem / a zona do chefe.
	local zone = CoinRewards.zoneOf(Config, session.encounter.zoneId)
	local wildLevel = wildLevelOf(session)
	local dropNote = rollDrop(player, data, session.encounter, function(amount: number): number
		if session.kind == "boss" then
			return CoinRewards.boss(Config, amount, zone)
		end
		return CoinRewards.wildBonus(Config, wildLevel)
	end)
	if session.kind == "wild" then
		local got = Economy.earn(
			player,
			data,
			CoinRewards.wildWin(Config, wildLevel),
			"vitoria_selvagem",
			true
		)
		dropNote = `+{got} moedas (Nv {wildLevel}). {dropNote}`
	end
	Progress.record(
		player,
		"battle_win",
		{ kind = session.kind, encounterId = session.encounter.id }
	)
	if session.kind == "boss" then
		if session.boss ~= nil then
			WorldService.defeatBoss(session.boss)
		end
		endSession(player, session)
		local gained = LevelService.onBoss(player, session.encounter.zoneId, session.encounter.xp)
		Remotes.push(
			player,
			`Você derrotou {session.encounter.displayName}!{LevelService.note(gained)} {dropNote}`
		)
		return
	end
	-- Rodada 7: XP do jogador pela derrota do selvagem.
	session.xpGiven = true
	local xpGained = LevelService.onWildDefeated(
		player,
		session.rarityId,
		session.encounter.zoneId,
		session.superRare
	)
	dropNote = LevelService.note(xpGained) .. " " .. dropNote
	session.status = "stunned"
	-- Rodada 14: super raro fica atordoado mais tempo (renova a cada tentativa).
	session.stunnedUntil = os.clock()
		+ (if session.superRare then RareHunt.stunSeconds(Config) else Config.Hunting.stunSeconds)
	if session.wild ~= nil then
		WorldService.setWildHp(session.wild, 0, true)
	end
	local definition = Config.slimesById[session.slimeId]
	-- Rodada 14: anti-azar e sorteio do renascimento (raro nasce perto, reservado).
	local rareRarity, rareSource = WorldService.onWildDefeated(player, session.wild, data)
	local rareNote = ""
	if rareRarity ~= nil then
		local rarityDef = Config.raritiesById[rareRarity]
		rareNote =
			` ★ Um {if rarityDef ~= nil then rarityDef.displayName else rareRarity} {if rareSource
					== "garantia"
				then "garantido (anti-azar)"
				else "selvagem"} nasceu perto de você, reservado por {math.floor(
				RareHunt.reserveSeconds(Config)
			)} s!`
	end
	Remotes.push(
		player,
		`Vitória! {definition.displayName} está atordoado: segure o clique nele com a pistola para aspirar. {dropNote}{rareNote}`
	)
	-- Rodada 13: sem carga nenhuma e sem moedas → Básicas grátis na hora (com espera).
	rescueCharges(player, true)
	pushBattle(player, session)
end

local function runSession(player: Player, session: Session)
	local roundSeconds = Config.Hunting.battleRoundSeconds
	task.wait(0.6)
	while not session.ended do
		if gaveUp(player, session) then
			finishLost(player, session, "Você se afastou e a luta acabou.")
			return
		end
		-- Rodada 11: o selvagem sumiu no meio da luta (fim do evento sazonal, limpeza).
		if session.kind == "wild" and session.wild ~= nil and session.wild.model.Parent == nil then
			finishLost(player, session, "O slime sumiu e a luta acabou.")
			return
		end
		if session.status == "fighting" then
			Battle.stepRound(session.sim)
			local fraction = Battle.enemyHpFraction(session.sim)
			if session.wild ~= nil then
				WorldService.setWildHp(session.wild, fraction, false)
			elseif session.boss ~= nil then
				WorldService.setBossHp(session.boss, fraction)
			end
			local outcome = Battle.outcome(session.sim)
			if outcome == "player" then
				onWin(player, session)
			elseif outcome == "enemy" then
				local name = if session.kind == "boss" or session.kind == "trainer"
					then session.encounter.displayName
					else Config.slimesById[session.slimeId].displayName
				-- Rodada 13: derrota contra selvagem paga um consolo (fugir não paga).
				local consolation = ""
				local data = activeData(player)
				if session.kind == "wild" and data ~= nil then
					local got = Economy.earn(
						player,
						data,
						CoinRewards.wildLoss(Config, wildLevelOf(session)),
						"derrota_selvagem",
						true
					)
					if got > 0 then
						consolation = ` Consolo: +{got} moedas.`
					end
				end
				finishLost(
					player,
					session,
					`Seu time perdeu para {name}. Treine e volte!{consolation}`
				)
				return
			else
				pushBattle(player, session)
			end
		elseif session.status == "stunned" then
			if os.clock() >= session.stunnedUntil then
				local definition = Config.slimesById[session.slimeId]
				finishLost(
					player,
					session,
					if session.superRare
						then `{definition.displayName} acordou e voltou a andar. Sua garantia de captura continua salva: lute de novo com ele.`
						else `{definition.displayName} acordou e fugiu.`
				)
				return
			end
			pushBattle(player, session)
		end
		task.wait(roundSeconds)
	end
end

local function canFight(player: Player): any?
	if not battleLimiter:allow(player, os.clock()) then
		Remotes.push(player, "Espere um instante para lutar de novo.")
		return nil
	end
	local data = activeData(player)
	if data == nil then
		Remotes.push(player, "Dados ainda carregando.")
		return nil
	end
	if data.tutorialDone ~= true then
		Remotes.push(player, "Choque seu primeiro ovo no laboratório antes de caçar.")
		return nil
	end
	if #data.inventory == 0 then
		Remotes.push(player, "Você precisa de um slime no laboratório.")
		return nil
	end
	if sessions[player] ~= nil then
		Remotes.push(player, "Você já está numa luta.")
		return nil
	end
	return data
end

local function newSession(kind: string, encounter: any, sim: any, at: Vector3): Session
	sessionCounter += 1
	return {
		id = sessionCounter,
		kind = kind,
		encounter = encounter,
		wild = nil,
		boss = nil,
		sim = sim,
		status = "fighting",
		slimeId = "",
		rarityId = "",
		superRare = false,
		difficulty = encounter.difficulty,
		stunnedUntil = 0,
		lastShot = 0,
		throwsLeft = Config.Hunting.throwsPerFight or 1,
		at = at,
		ended = false,
	}
end

-- Rodada 7: só lutam os slimes liberados pelo NÍVEL DO JOGADOR (raridade +
-- estrelas). Os outros podem ficar no time como acompanhantes, mas pulam a luta.
local function eligibleInventory(data: any): { any }
	local list = {}
	for _, slime in data.inventory do
		if PlayerLevel.canBattle(data, Config, slime) then
			table.insert(list, slime)
		end
	end
	return list
end

local function partyOf(data: any): { any }
	local size = Passes.teamSize(data, Config)
	local fighters = Team.resolve(eligibleInventory(data), data.team, size)
	return Battle.teamFromInventory(fighters, Config, size)
end

-- Recusa se nenhum slime pode lutar ou se a zona ainda não foi liberada pelo nível.
local function levelDenial(player: Player, data: any, biomeId: string?): boolean
	if #eligibleInventory(data) == 0 then
		Remotes.push(
			player,
			"Nenhum slime seu pode lutar no seu nível. Capture um Comum para lutar (veja o cadeado na Bolsa)."
		)
		return true
	end
	if biomeId ~= nil then
		local zone = LevelService.zoneOf(biomeId)
		if not PlayerLevel.canEnterZone(data, Config, zone) then
			Remotes.push(
				player,
				`Essa zona libera no nível {PlayerLevel.zoneLevel(Config, zone)}.`
			)
			return true
		end
	end
	return false
end

local START_TOLERANCE = 14
local startWildSession: (Player, any, any, any) -> ()

-- `reach` (rodada 12): distância máxima aceita. Pela pistola é o alcance dela
-- (mais a folga); pelo prompt "E" é o alcance do prompt mais START_TOLERANCE.
function BattleService.fightWild(player: Player, wild: any, reach: number?)
	local data = canFight(player)
	if data == nil then
		return
	end
	-- Rodada 9 (auditoria S16): o selvagem é de quem chegou primeiro; trava antes
	-- de qualquer coisa que possa ceder a thread.
	if wild.busy or wild.model.Parent == nil then
		Remotes.push(player, "Esse slime já está em luta com outro jogador.")
		return
	end
	-- Rodada 14: raro reservado para quem o fez nascer.
	local reserved = WorldService.reservationDenial(player, wild)
	if reserved ~= nil then
		Remotes.push(player, reserved)
		return
	end
	local encounter = Config.encountersById[wild.encounterId]
	-- Rodada 11: o servidor confere a distância (o prompt é disparado pelo cliente;
	-- um exploit podia puxar um super raro de um canto escondido do outro lado do mapa).
	local root = rootOf(player)
	if
		root == nil
		or (root.Position - wild.body.Position).Magnitude
			> (reach or Constants.WILD_PROMPT_DISTANCE + START_TOLERANCE)
	then
		if reach ~= nil then
			Remotes.push(player, "Longe demais: chegue mais perto ou melhore o alcance da pistola.")
		end
		return
	end
	if levelDenial(player, data, encounter.zoneId) then
		return
	end
	WorldService.engageWild(wild, player.DisplayName)
	-- Rodada 11: se algo der erro depois de travar, solta o selvagem (antes ficava
	-- "⚔ Em luta" para sempre, sem prompt, ocupando a vaga do spawn).
	local ok, err = pcall(startWildSession, player, data, wild, encounter)
	if not ok then
		warn(`[Slime Mutation Lab] início da luta falhou: {tostring(err)}`)
		sessions[player] = nil
		player:SetAttribute("AlvoLuta", nil)
		WorldService.releaseWild(wild)
		Remotes.push(player, "Não foi possível começar a luta. Tente de novo.")
	end
end

startWildSession = function(player: Player, data: any, wild: any, encounter: any)
	local seed = Random.new():NextInteger(1, 2147483646)
	local enemy = Battle.wildFighter(wild.slimeId, wild.difficulty, Config)
	if wild.superRare then
		-- Rodada 14: luta proporcional aos normais do bioma (a dificuldade é a captura).
		enemy.hpScale, enemy.damageScale =
			Battle.rareWildScale(Config, encounter, wild.slimeId, wild.difficulty)
	end
	-- Rodada 10: ajuda de iniciante até a 1ª captura (Config/Tutorial.firstCapture.assist);
	-- rodada 15: mais leve até a 3ª (assistLater).
	local assist =
		Capture.beginnerAssist(Config, Config.slimesById[wild.slimeId].rarityId, capturesOf(data))
	if assist ~= nil then
		enemy.hpScale = assist.hpScale
		enemy.damageScale = assist.damageScale
	end
	local sim = Battle.newSim(partyOf(data), { enemy }, seed, Config)
	local session = newSession("wild", encounter, sim, wild.body.Position)
	session.wild = wild
	session.slimeId = wild.slimeId
	session.rarityId = Config.slimesById[wild.slimeId].rarityId
	session.superRare = wild.superRare
	session.difficulty = wild.difficulty
	if wild.superRare then
		-- Rodada 14: super raro não foge ao falhar a captura.
		session.throwsLeft = 9999
	end
	sessions[player] = session
	Progress.record(player, "battle_start", { kind = "wild" })
	player:SetAttribute("AlvoLuta", wild.body.Position)
	local prefix = if wild.superRare then "SUPER RARO! " else ""
	Remotes.push(
		player,
		`{prefix}Luta contra {enemy.name}! Quando ele cair atordoado, segure o clique nele com a pistola para aspirar.{if assist
				~= nil
			then ` Ajuda de iniciante: ele luta mais fraco até a sua {tonumber(
				Config.Tutorial.firstCapture.assistUntilCaptures
			) or 1}ª captura.`
			else ""}`
	)
	pushBattle(player, session)
	task.spawn(runSession, player, session)
end

function BattleService.fightBoss(player: Player, boss: any)
	local data = canFight(player)
	if data == nil then
		return
	end
	local encounter = Config.encountersById[boss.encounterId]
	if levelDenial(player, data, encounter.zoneId) then
		return
	end
	local seed = Random.new():NextInteger(1, 2147483646)
	local sim = Battle.newSim(partyOf(data), { Battle.bossFighter(encounter) }, seed, Config)
	local at = if boss.body ~= nil then boss.body.Position else boss.marker.Position
	local session = newSession("boss", encounter, sim, at)
	session.boss = boss
	session.rarityId = encounter.rarityId
	sessions[player] = session
	WorldService.engageBoss(boss, player.DisplayName)
	player:SetAttribute("AlvoLuta", at)
	Remotes.push(
		player,
		`Chefe! {encounter.displayName} não pode ser capturado: vença para ganhar drops.`
	)
	pushBattle(player, session)
	task.spawn(runSession, player, session)
end

-- Rodada 6: luta contra um Treinador de Elemento (time de slimes, sem captura).
-- `at` é a posição do NPC (quem se afasta perde a luta).
function BattleService.fightTrainer(player: Player, trainer: any, at: Vector3): boolean
	local data = canFight(player)
	if data == nil then
		return false
	end
	if levelDenial(player, data, nil) then
		return false
	end
	local enemies = {}
	for index, member in trainer.team do
		local iv = member[4] or 50
		local fighter = Battle.fighterFromSlime({
			slimeId = member[1],
			stars = member[3],
			mutations = {},
			ivs = { hp = iv, atk = iv, def = iv, spAtk = iv, spDef = iv, spd = iv },
		}, Config, `t{index}`)
		fighter.difficulty = member[2]
		fighter.side = "enemy"
		fighter.capturable = false
		table.insert(enemies, fighter)
	end
	local seed = Random.new():NextInteger(1, 2147483646)
	local sim = Battle.newSim(partyOf(data), enemies, seed, Config)
	local first = Config.slimesById[trainer.team[1][1]]
	local session = newSession("trainer", {
		id = trainer.id,
		displayName = trainer.displayName,
		difficulty = trainer.team[1][2],
		elementId = if first ~= nil then first.elementId else "Normal",
		drops = {},
	}, sim, at)
	session.trainer = trainer
	session.rarityId = if first ~= nil then first.rarityId else ""
	sessions[player] = session
	Progress.record(player, "battle_start", { kind = "trainer" })
	player:SetAttribute("AlvoLuta", at)
	Remotes.push(player, `{trainer.displayName}: "{trainer.greeting}"`)
	pushBattle(player, session)
	task.spawn(runSession, player, session)
	return true
end

-- Rodada 10 (5d): animação de captura no cliente (client/CaptureFx). Só visual:
-- o resultado já foi decidido e salvo antes disto.
local function captureFx(player: Player, session: Session, result: string, captured: any?)
	local wild = session.wild
	local payload: { [string]: any } = {
		result = result,
		slimeId = session.slimeId,
		rarityId = session.rarityId,
		superRare = session.superRare == true,
		hidden = wild ~= nil and wild.hidden == true,
		position = session.at,
	}
	if captured ~= nil then
		local ivs = Potential.of(captured)
		payload.uid = captured.uid
		payload.auraId = captured.auraId or ""
		payload.stars = captured.stars or 0
		payload.ivs = ivs
		payload.ivAverage = math.floor(Potential.average(ivs) + 0.5)
		payload.ivGrade = Potential.grade(Config, ivs)
	end
	Remotes.event("CapturaFx"):FireClient(player, payload)
end

-- Rodada 12: dados para validar o começo da aspiração (GunRules.aspireStartDeny).
local function aspireInput(
	player: Player,
	data: any,
	session: Session?,
	wildKey: any,
	chargeId: any
): any
	local input: any = { hasSession = session ~= nil and not session.ended }
	if session == nil or session.ended then
		return input
	end
	input.kind = session.kind
	local wild = session.wild
	input.sameTarget = wild ~= nil and wild.model.Parent ~= nil and wild.key == wildKey
	input.stunned = session.status == "stunned"
	input.stunnedLeft = session.stunnedUntil - os.clock()
	local root = rootOf(player)
	input.distance = if root ~= nil and wild ~= nil
		then (root.Position - wild.body.Position).Magnitude
		else math.huge
	input.range = GunRules.range(Config, data)
	local charge = if type(chargeId) == "string" then Config.chargesById[chargeId] else nil
	-- Rodada 13: sem trava de nível no USO (só na compra com moedas).
	input.chargeKnown = charge ~= nil
	input.chargeOwned = if charge ~= nil then chargeCount(data, chargeId) else 0
	input.throwsLeft = session.throwsLeft
	input.space = Storage.captureTarget(data, Config) ~= nil
	return input
end

local ASPIRE_DENIAL: { [string]: string } = {
	no_fight = "Sem luta agora. Mire e clique num slime selvagem com a pistola para lutar.",
	not_wild = "Chefes e treinadores não podem ser aspirados. Vença para ganhar os prêmios.",
	not_yours = "Mire no slime da SUA luta para aspirar.",
	not_stunned = "Primeiro vença a luta: aspire quando ele cair atordoado.",
	woke = "Ele acordou! Tarde demais para aspirar.",
	far = "Longe demais para aspirar: chegue mais perto.",
	no_charge = "Você não tem essa carga. Escolha outra (teclas 1-4) ou compre com moedas: menu 💰 Cargas ou Vendedor de Cargas.",
	bad_charge = "Carga desconhecida. Escolha outra (teclas 1-4).",
	no_throws = "Sem arremessos nesta luta.",
}

-- Laboratório E Depósito cheios: o cliente abre o aviso com os atalhos.
local function inventoryFull(player: Player, data: any, source: string)
	Remotes.event("InventarioCheio"):FireClient(player, {
		source = source,
		used = Storage.used(data),
		max = data.maxSlots,
		depotUsed = Storage.depotUsed(data),
		depotMax = Storage.depotMax(Config),
	})
end

local function startAspire(player: Player, sessionId: any, wildKey: any, chargeId: any)
	if not captureLimiter:allow(player, os.clock()) then
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	local session = sessions[player]
	if session ~= nil and session.id ~= sessionId then
		return
	end
	local denial =
		GunRules.aspireStartDeny(Config, aspireInput(player, data, session, wildKey, chargeId))
	if denial == "no_space" then
		inventoryFull(player, data, "capture")
		Remotes.push(player, "Laboratório e Depósito cheios: libere espaço para aspirar.")
		return
	end
	if denial ~= nil then
		Remotes.push(player, ASPIRE_DENIAL[denial] or "Não dá para aspirar agora.")
		return
	end
	local active = session :: Session
	active.aspire = { chargeId = chargeId, startedAt = os.clock() }
	pushBattle(player, active)
end

local function cancelAspire(player: Player)
	local session = sessions[player]
	if session ~= nil and session.aspire ~= nil then
		session.aspire = nil
		pushBattle(player, session, "Você soltou: a carga não foi gasta.")
	end
end

-- A captura em si (rodada 12: só depois de segurar o tempo todo no atordoado).
local finishCapture: (Player, any) -> ()
finishCapture = function(player: Player, sessionId: any)
	local data = activeData(player)
	local session = sessions[player]
	if data == nil or session == nil or session.ended or session.id ~= sessionId then
		return
	end
	local aspire = session.aspire
	local finishDenial = GunRules.aspireFinishDeny(
		Config,
		if aspire ~= nil then aspire.startedAt else nil,
		os.clock(),
		GunRules.aspireSeconds(Config, data)
	)
	if finishDenial == "too_soon" then
		-- Rodada 15: com atraso na rede o "concluir" do cliente chega antes do
		-- tempo medido aqui, e a captura falhava calada (barra cheia, nada
		-- acontecia). Agora conclui sozinho quando o tempo fecha, se o jogador
		-- ainda estiver segurando (soltar zera session.aspire).
		if aspire ~= nil and not aspire.retry then
			aspire.retry = true
			local remaining = GunRules.aspireSeconds(Config, data)
				- (Config.Gun.aspireTolerance or 0)
				- (os.clock() - aspire.startedAt)
			task.delay(math.max(0, remaining) + 0.05, function()
				if sessions[player] == session and session.aspire == aspire then
					finishCapture(player, sessionId)
				end
			end)
		end
		return
	end
	session.aspire = nil
	if finishDenial ~= nil or aspire == nil then
		pushBattle(player, session)
		return
	end
	local chargeId = aspire.chargeId
	-- Revalida tudo no fim (a carga, o atordoamento e a distância podem ter mudado).
	local denial = GunRules.aspireStartDeny(
		Config,
		aspireInput(player, data, session, session.wild ~= nil and session.wild.key or "", chargeId)
	)
	if denial == "no_space" then
		inventoryFull(player, data, "capture")
		Remotes.push(player, "Laboratório e Depósito cheios: libere espaço para aspirar.")
		pushBattle(player, session)
		return
	end
	if denial ~= nil then
		Remotes.push(player, ASPIRE_DENIAL[denial] or "Não dá para aspirar agora.")
		pushBattle(player, session)
		return
	end
	if gaveUp(player, session) then
		return
	end
	session.lastShot = os.clock()
	session.throwsLeft -= 1

	local stunned = session.status == "stunned"
	local pityKey = Capture.pityKey(session.rarityId, session.superRare)
	-- Rodada 13: a mesma função do painel (Capture.rows), para a chance bater.
	local chance = Capture.chargeChance(Config, {
		rarityId = session.rarityId,
		superRare = session.superRare,
		hpFraction = Battle.enemyHpFraction(session.sim),
		stunned = stunned,
	}, chargeId, captureLuck(player, session.slimeId), gunLevelOf(data))
	if data.capturePity == nil then
		data.capturePity = {}
	end
	local pityCount = pityOf(data, pityKey)
	local pityAt = Capture.pityAt(Config, session.rarityId, session.superRare)
	local shown = Capture.displayed(chance, pityCount, pityAt)
	if Capture.firstGuaranteed(Config, session.rarityId, stunned, capturesOf(data)) then
		shown = 1
	end
	data.charges[chargeId] = chargeCount(data, chargeId) - 1
	local success, nextPity = Capture.attempt(shown, function()
		return Random.new():NextNumber()
	end, pityCount, pityAt)
	data.capturePity[pityKey] = Capture.pityAfter(pityCount, success, nextPity, stunned)

	local definition = Config.slimesById[session.slimeId]
	if not success and session.superRare then
		-- Rodada 14: não foge; o atordoamento renova e a garantia avança.
		session.stunnedUntil =
			math.max(session.stunnedUntil, os.clock() + RareHunt.stunSeconds(Config))
		local percent = math.floor(shown * 1000 + 0.5) / 10
		local left = math.max(1, (pityAt or 0) - data.capturePity[pityKey])
		local text =
			`{definition.displayName} escapou do feixe (chance era {percent}%). Ele não foge: tente de novo. Garantido em {left}.`
		captureFx(player, session, "escape", nil)
		Remotes.push(player, text)
		pushBattle(player, session, text)
		return
	end
	if not success then
		local percent = math.floor(shown * 1000 + 0.5) / 10
		if session.throwsLeft <= 0 then
			-- Acabaram os arremessos: rompe o feixe e foge (a carga já foi gasta).
			local text =
				`{definition.displayName} rompeu o feixe e fugiu! (chance era {percent}%; a carga foi gasta)`
			if session.wild ~= nil then
				WorldService.removeWild(session.wild)
			end
			captureFx(player, session, "fled", nil)
			endSession(player, session)
			Remotes.push(player, text)
			return
		end
		local text = `{definition.displayName} escapou do feixe (chance era {percent}%).`
		captureFx(player, session, "escape", nil)
		Remotes.push(player, text)
		pushBattle(player, session, text)
		return
	end

	local auraId = Capture.auraFor(Config, chargeId)
	-- Lua Prisma: chance de aura extra se a carga não deu nenhuma.
	auraId = EventService.rollBonusAura(auraId)
	local captured = {
		uid = HttpService:GenerateGUID(false),
		slimeId = session.slimeId,
		mutations = {},
		obtainedAt = os.time(),
		auraId = auraId,
		inFlask = true,
		stars = 0,
		-- Rodada 6: IV sorteado na captura; carga Robux sobe só o piso do meio.
		ivs = Potential.roll(Config, ivRng, Potential.chargeFloor(Config, chargeId)),
		tradeLockedUntil = tradeLock(),
	}
	-- Rodada 12: laboratório cheio → Depósito (antes o slime era perdido).
	local where = Storage.addNew(data, Config, captured)
	if session.wild ~= nil then
		WorldService.removeWild(session.wild)
	end
	endSession(player, session)
	captureFx(player, session, "success", captured)
	Progress.record(player, "capture", {
		slimeId = session.slimeId,
		rarityId = session.rarityId,
		auraId = auraId,
		superRare = session.superRare,
		hidden = session.wild ~= nil and session.wild.hidden == true,
		ivs = captured.ivs,
	})
	-- Rodada 7: XP da captura (+50% da derrota). Captura antes de vencer também
	-- conta a derrota.
	local xpGained = 0
	if session.xpGiven ~= true then
		session.xpGiven = true
		xpGained += LevelService.onWildDefeated(
			player,
			session.rarityId,
			session.encounter.zoneId,
			session.superRare
		)
	end
	xpGained += LevelService.onCapture(
		player,
		session.rarityId,
		session.encounter.zoneId,
		session.superRare
	)
	local aura = Config.aurasById[auraId]
	local auraNote = if aura ~= nil then ` Ele brilha com a aura {aura.displayName}!` else ""
	local superNote = if session.superRare then " SUPER RARO capturado!" else ""
	local whereNote = if where == "depot"
		then " Laboratório cheio: ele foi para o Depósito (Armazém → Depósito)."
		else ""
	Remotes.push(
		player,
		`Capturado! {definition.displayName} foi aspirado para um frasco.{auraNote}{superNote}{whereNote}{LevelService.note(
			xpGained
		)}`
	)
	if where == "depot" then
		inventoryFull(player, data, "capture_depot")
	end
end

-- Rodada 13: mercado de cargas com moedas (x1, x10, x50 com desconto;
-- shared/ChargeShop). `amount` ausente = 1 (cliente antigo).
local function buyCharge(player: Player, chargeId: any, amount: any)
	if not shopLimiter:allow(player, os.clock()) then
		Remotes.push(player, "Calma! Espere um instante.")
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	local quantity = if amount == nil then 1 else amount
	local chargeLevel = if type(chargeId) == "string"
		then PlayerLevel.chargeLevel(Config, chargeId)
		else 1
	local denial = ChargeShop.buyDeny(
		data,
		Config,
		chargeId,
		quantity,
		PlayerLevel.of(data, Config),
		chargeLevel
	)
	local charge = if type(chargeId) == "string" then Config.chargesById[chargeId] else nil
	if denial == "bad_charge" or denial == "bad_amount" then
		return
	elseif denial == "not_coins" then
		Remotes.push(player, "Essa carga é premium: vem em pacotes Robux, chefes e missões.")
		return
	elseif denial == "level" then
		Remotes.push(
			player,
			`{charge.displayName} se compra com moedas a partir do nível {chargeLevel}.`
		)
		return
	elseif denial == "coins" then
		local price = ChargeShop.price(Config, chargeId, quantity) or 0
		Remotes.push(
			player,
			`Moedas insuficientes: {quantity}x {charge.displayName} custa {price} (você tem {math.floor(
				data.coins
			)}).`
		)
		return
	elseif denial ~= nil then
		return
	end
	local price = ChargeShop.buy(data, Config, chargeId, quantity)
	Economy.spent(player, data, price, chargeId, "Shop")
	local note =
		`Comprou {quantity}x {charge.displayName} por {price} moedas. Agora você tem {chargeCount(
			data,
			chargeId
		)}.`
	local session = sessions[player]
	if session ~= nil and not session.ended then
		-- Rodada 14: comprou no meio da luta com um raro atordoado: o tempo renova.
		if session.superRare and session.status == "stunned" then
			session.stunnedUntil =
				math.max(session.stunnedUntil, os.clock() + RareHunt.stunSeconds(Config))
		end
		pushBattle(player, session, note)
	end
	Remotes.push(player, note)
end

-- Desiste da luta (botão "Fugir").
local function flee(player: Player)
	local session = sessions[player]
	if session ~= nil and not session.ended then
		finishLost(player, session, "Você fugiu da luta.")
	end
end

function BattleService.isFighting(player: Player): boolean
	return sessions[player] ~= nil
end

function BattleService.start()
	WorldService.setWildHandler(BattleService.fightWild)
	WorldService.setBossHandler(BattleService.fightBoss)

	DataService.onPlayerReleasing(function(player)
		local session = sessions[player]
		if session ~= nil then
			finishLost(player, session, "")
		end
		battleLimiter:forget(player)
		captureLimiter:forget(player)
		shopLimiter:forget(player)
	end)

	-- Rodada 12: o clique antigo (tiro instantâneo) não captura mais.
	Remotes.event("AttemptCapture").OnServerEvent:Connect(function(player: Player)
		Remotes.push(player, "Segure o clique no slime atordoado com a pistola para aspirar.")
	end)
	Remotes.event("Pistola").OnServerEvent
		:Connect(function(player: Player, action: any, a: any, b: any, c: any)
			if action == "lutar" then
				local data = activeData(player)
				local wild = if type(a) == "string" then WorldService.wildByKey(a) else nil
				if data == nil or wild == nil then
					return
				end
				local root = rootOf(player)
				local denial = GunRules.fightDeny(Config, {
					alive = wild.model.Parent ~= nil,
					busy = wild.busy,
					fighting = sessions[player] ~= nil,
					distance = if root ~= nil
						then (root.Position - wild.body.Position).Magnitude
						else math.huge,
					range = GunRules.range(Config, data),
				})
				if denial == "busy" then
					Remotes.push(player, "Esse slime já está em luta com outro jogador.")
					return
				elseif denial == "fighting" then
					return
				elseif denial == "far" then
					Remotes.push(
						player,
						"Longe demais: chegue mais perto ou melhore o alcance da pistola."
					)
					return
				elseif denial == "gone" then
					-- Rodada 15: antes saía calado (o slime sumiu ou foi capturado).
					Remotes.push(player, "Esse slime não está mais aqui.")
					return
				elseif denial ~= nil then
					return
				end
				BattleService.fightWild(
					player,
					wild,
					GunRules.range(Config, data) + (Config.Gun.rangeTolerance or 0)
				)
			elseif action == "aspirar" then
				startAspire(player, a, b, c)
			elseif action == "soltar" then
				cancelAspire(player)
			elseif action == "concluir" then
				finishCapture(player, a)
			end
		end)
	Remotes.event("BuyCharge").OnServerEvent
		:Connect(function(player: Player, chargeId: any, amount: any)
			if chargeId == "gratis" then
				if shopLimiter:allow(player, os.clock()) then
					rescueCharges(player, false)
				end
				return
			end
			buyCharge(player, chargeId, amount)
		end)
	Remotes.event("FleeBattle").OnServerEvent:Connect(function(player: Player)
		flee(player)
	end)
end

return BattleService
