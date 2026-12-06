--!strict

-- Lutas em tempo real: time de slimes do jogador contra um selvagem ou um chefe.
-- O servidor roda uma rodada por `Hunting.battleRoundSeconds` e manda o HP para
-- a UI (remote "Battle"). Durante a luta, ou com o selvagem atordoado depois
-- da vitória, a Pistola de Vácuo tenta a captura. Menos HP = mais chance.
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
local Capture = require(Shared:WaitForChild("Capture")) :: any
local Team = require(Shared:WaitForChild("Team")) :: any
local CosmeticRules = require(Shared:WaitForChild("CosmeticRules")) :: any
local Potential = require(Shared:WaitForChild("Potential")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any
local PlayerLevel = require(Shared:WaitForChild("PlayerLevel")) :: any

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

local function applyDrop(player: Player, data: any, entry: any): string
	local amount = if type(entry.amount) == "number" then entry.amount else 1
	if entry.kind == "currency" then
		local got = Economy.earn(player, data, amount, "drop_luta", true)
		return `Drop: {got} moedas.`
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
			obtainedAt = os.time(),
			-- Rodada 7: drop de chefe pode vir com aura (Aurora Natalina).
			auraId = if type(entry.auraId) == "string" then entry.auraId else "",
			inFlask = true,
			stars = 0,
			ivs = Potential.roll(Config, ivRng),
			tradeLockedUntil = tradeLock(),
		})
		return `Drop: {entry.displayName} no frasco.`
	end
	return "Drop desconhecido."
end

-- Rodada 9 (auditoria): o drop é sorteado com um Random novo na hora da vitória.
-- Antes a semente vinha do id da sessão (que o cliente recebe) e dava para prever
-- o drop e fugir das lutas ruins.
local dropRandom = Random.new()

local function rollDrop(player: Player, data: any, encounter: any): string
	if data.dropPity == nil then
		data.dropPity = {}
	end
	local function dropRng(): number
		return dropRandom:NextNumber()
	end
	local dropEntry, nextPity =
		Drops.roll(encounter.drops, Luck.multiplier(player), dropRng, data.dropPity, true)
	data.dropPity = nextPity
	return if dropEntry ~= nil then applyDrop(player, data, dropEntry) else ""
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
		},
		stunnedLeft = if stunned then math.max(0, session.stunnedUntil - os.clock()) else 0,
		throwsLeft = session.throwsLeft,
		throwsPerFight = Config.Hunting.throwsPerFight,
		enemyPosition = enemyPosition(session),
		captureRows = {},
		pityLeft = 0,
		drops = {},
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
			payload.pityLeft = math.max(1, rarity.capturePity - pity)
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
	local dropNote = rollDrop(player, data, session.encounter)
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
	session.stunnedUntil = os.clock() + Config.Hunting.stunSeconds
	if session.wild ~= nil then
		WorldService.setWildHp(session.wild, 0, true)
	end
	local definition = Config.slimesById[session.slimeId]
	Remotes.push(
		player,
		`Vitória! {definition.displayName} está atordoado: aspire com a pistola agora (chance máxima). {dropNote}`
	)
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
				finishLost(player, session, `Seu time perdeu para {name}. Treine e volte!`)
				return
			else
				pushBattle(player, session)
			end
		elseif session.status == "stunned" then
			if os.clock() >= session.stunnedUntil then
				local definition = Config.slimesById[session.slimeId]
				finishLost(player, session, `{definition.displayName} acordou e fugiu.`)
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

function BattleService.fightWild(player: Player, wild: any)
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
	local encounter = Config.encountersById[wild.encounterId]
	-- Rodada 11: o servidor confere a distância (o prompt é disparado pelo cliente;
	-- um exploit podia puxar um super raro de um canto escondido do outro lado do mapa).
	local root = rootOf(player)
	if
		root == nil
		or (root.Position - wild.body.Position).Magnitude
			> Constants.WILD_PROMPT_DISTANCE + START_TOLERANCE
	then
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
	-- Rodada 10: ajuda de iniciante até a 1ª captura (Config/Tutorial.firstCapture.assist).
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
	sessions[player] = session
	Progress.record(player, "battle_start", { kind = "wild" })
	player:SetAttribute("AlvoLuta", wild.body.Position)
	local prefix = if wild.superRare then "SUPER RARO! " else ""
	Remotes.push(
		player,
		`{prefix}Luta contra {enemy.name}! Atire com a pistola a qualquer momento.{if assist
				~= nil
			then " Ajuda de iniciante: ele luta mais fraco até a sua 1ª captura."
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

local function attemptCapture(player: Player, chargeId: any)
	if not captureLimiter:allow(player, os.clock()) then
		Remotes.push(player, "Espere um instante para disparar de novo.")
		return
	end
	if type(chargeId) ~= "string" then
		return
	end
	local data = activeData(player)
	if data == nil then
		Remotes.push(player, "Dados ainda carregando.")
		return
	end
	local session = sessions[player]
	if session == nil or session.ended then
		Remotes.push(
			player,
			"Sem luta agora. Aperte E num slime selvagem para lutar e depois aspire."
		)
		return
	end
	if session.kind ~= "wild" then
		Remotes.push(player, "Chefes não podem ser aspirados. Vença para ganhar os drops.")
		return
	end
	-- Rodada 11: longe demais ou o selvagem já sumiu: a rodada da luta encerra.
	if gaveUp(player, session) or (session.wild ~= nil and session.wild.model.Parent == nil) then
		return
	end
	if os.clock() - session.lastShot < Config.Hunting.captureCooldownSeconds then
		return
	end
	if session.throwsLeft <= 0 then
		Remotes.push(player, "Sem arremessos nesta luta.")
		return
	end
	local charge = Config.chargesById[chargeId]
	if charge == nil then
		Remotes.push(player, "Carga desconhecida.")
		return
	end
	local chargeLevel = PlayerLevel.chargeLevel(Config, chargeId)
	if PlayerLevel.of(data, Config) < chargeLevel then
		Remotes.push(player, `{charge.displayName} libera no nível {chargeLevel}.`)
		return
	end
	if chargeCount(data, chargeId) <= 0 then
		Remotes.push(player, "Essa carga não está no pente.")
		return
	end
	if #data.inventory >= data.maxSlots then
		Remotes.push(player, "O laboratório está cheio.")
		return
	end
	session.lastShot = os.clock()
	session.throwsLeft -= 1

	local rarity = Config.raritiesById[session.rarityId]
	local rules = Config.Combat.capture
	-- Rodada 11: o atordoamento vence no relógio; entre o fim e a próxima rodada da
	-- luta (até 1 s) ainda dava para atirar com a chance máxima.
	if session.status == "stunned" and os.clock() >= session.stunnedUntil then
		session.lastShot = 0
		session.throwsLeft += 1
		Remotes.push(player, "Ele acordou! Tarde demais para aspirar.")
		return
	end
	local stunned = session.status == "stunned"
	local pityKey = Capture.pityKey(session.rarityId, session.superRare)
	local chance = Capture.chance(
		Capture.baseFor(rarity, session.superRare, Config.Hunting),
		Capture.chargeFactor(charge, rules),
		Battle.enemyHpFraction(session.sim),
		stunned,
		captureLuck(player, session.slimeId),
		gunLevelOf(data),
		rules,
		Config.Gun
	)
	if data.capturePity == nil then
		data.capturePity = {}
	end
	local pityCount = pityOf(data, pityKey)
	local shown = Capture.displayed(chance, pityCount, rarity.capturePity)
	if Capture.firstGuaranteed(Config, session.rarityId, stunned, capturesOf(data)) then
		shown = 1
	end
	data.charges[chargeId] = chargeCount(data, chargeId) - 1
	local success, nextPity = Capture.attempt(shown, function()
		return Random.new():NextNumber()
	end, pityCount, rarity.capturePity)
	data.capturePity[pityKey] = Capture.pityAfter(pityCount, success, nextPity, stunned)

	local definition = Config.slimesById[session.slimeId]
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

	local auraId = if type(charge.auraId) == "string" then charge.auraId else ""
	-- Lua Prisma: chance de aura extra se a carga não deu nenhuma.
	auraId = EventService.rollBonusAura(auraId)
	table.insert(data.inventory, {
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
	})
	if session.wild ~= nil then
		WorldService.removeWild(session.wild)
	end
	endSession(player, session)
	local captured = data.inventory[#data.inventory]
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
	Remotes.push(
		player,
		`{definition.displayName} foi aspirado para um frasco.{auraNote}{superNote}{LevelService.note(
			xpGained
		)}`
	)
end

local function buyCharge(player: Player, chargeId: any)
	if not shopLimiter:allow(player, os.clock()) then
		Remotes.push(player, "Calma! Espere um instante.")
		return
	end
	if type(chargeId) ~= "string" then
		return
	end
	local data = activeData(player)
	if data == nil then
		return
	end
	local charge = Config.chargesById[chargeId]
	if charge == nil or charge.softCost <= 0 then
		Remotes.push(player, "Essa carga não se compra com moedas.")
		return
	end
	local chargeLevel = PlayerLevel.chargeLevel(Config, chargeId)
	if PlayerLevel.of(data, Config) < chargeLevel then
		Remotes.push(player, `{charge.displayName} libera no nível {chargeLevel}.`)
		return
	end
	if data.coins < charge.softCost then
		Remotes.push(player, "Moedas insuficientes.")
		return
	end
	data.coins -= charge.softCost
	Economy.spent(player, data, charge.softCost, chargeId, "Shop")
	addCharge(data, chargeId, 1)
	Remotes.push(player, `Carga carregada: {charge.displayName}.`)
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

	Remotes.event("AttemptCapture").OnServerEvent:Connect(function(player: Player, chargeId: any)
		attemptCapture(player, chargeId)
	end)
	Remotes.event("BuyCharge").OnServerEvent:Connect(function(player: Player, chargeId: any)
		buyCharge(player, chargeId)
	end)
	Remotes.event("FleeBattle").OnServerEvent:Connect(function(player: Player)
		flee(player)
	end)
end

return BattleService
