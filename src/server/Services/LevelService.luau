--!strict

-- Rodada 7: NÍVEL DO JOGADOR (não do slime). XP só é dado pelo servidor:
-- selvagens derrotados/capturados, chefes, treinadores NPC e missões.
-- Lutas entre jogadores não dão XP (Config.PlayerLevel.pvpXp = 0).
-- Nada de XP vendido por Robux: o único bônus pago é o VIP (+10%).
--
-- O nível vai no snapshot (state.level) e num atributo do jogador ("Nivel"),
-- que o cliente usa para a barra do HUD e para destravar portais de zona.
-- Ao subir, o cliente recebe o evento "NivelSubiu" (efeito de level up).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local Progress = require(script.Parent.Progress)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local PlayerLevel = require(Shared:WaitForChild("PlayerLevel")) :: any
local Passes = require(Shared:WaitForChild("Passes")) :: any
local Storage = require(Shared:WaitForChild("Storage")) :: any
local ZoneGate = require(Shared:WaitForChild("ZoneGate")) :: any
local Hints = require(Shared:WaitForChild("Hints")) :: any

local LevelService = {}

local function activeData(player: Player): any?
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

local function publish(player: Player, data: any)
	local level = PlayerLevel.of(data, Config)
	if player:GetAttribute("Nivel") ~= level then
		player:SetAttribute("Nivel", level)
	end
end

-- Zona (1..6) de um bioma: a ordem dele. Bioma de evento usa `xpZone`.
function LevelService.zoneOf(biomeId: string?): number
	local biome = if type(biomeId) == "string" then Config.biomesById[biomeId] else nil
	if biome == nil then
		return 1
	end
	return if type(biome.xpZone) == "number" then biome.xpZone else biome.order
end

-- Dá XP (já soma o VIP). Devolve o XP somado. `source` vai para o Analytics.
function LevelService.grant(player: Player, amount: number, source: string): number
	local data = activeData(player)
	if data == nil or amount <= 0 then
		return 0
	end
	local total = amount * PlayerLevel.multiplier(Config, Passes.isVip(data, Config))
	local before, after, gained = PlayerLevel.add(data, Config, total)
	if gained <= 0 then
		return 0
	end
	Analytics.event(player, `xp_{source}`, gained)
	-- Rodada 16: ranking semanal de XP (LeaderboardService soma na semana).
	Progress.record(player, "xp", { amount = gained, source = source })
	if after > before then
		PlayerLevel.syncZones(data, Config)
		publish(player, data)
		-- Rodada 12: vagas de slime pelo nível e celebração de área nova.
		local slots = Storage.syncLevelSlots(data, Config, after)
		Remotes.event("NivelSubiu"):FireClient(player, { from = before, to = after, slots = slots })
		for _, biome in ZoneGate.unlockedBetween(Config, before, after) do
			Remotes.event("ZonaLiberada"):FireClient(player, {
				biomeId = biome.id,
				name = biome.displayName,
				level = ZoneGate.levelFor(Config, biome),
			})
		end
		Progress.record(player, "level_up", { level = after, from = before })
		Analytics.event(player, "level_up", after)
	end
	return gained
end

function LevelService.levelOf(player: Player): number
	local data = activeData(player)
	return if data ~= nil then PlayerLevel.of(data, Config) else 1
end

-- Selvagem derrotado (ou capturado sem ter sido derrotado antes).
function LevelService.onWildDefeated(
	player: Player,
	rarityId: string,
	biomeId: string,
	superRare: boolean
): number
	return LevelService.grant(
		player,
		PlayerLevel.wildXp(Config, rarityId, LevelService.zoneOf(biomeId), superRare),
		"selvagem"
	)
end

function LevelService.onCapture(
	player: Player,
	rarityId: string,
	biomeId: string,
	superRare: boolean
): number
	return LevelService.grant(
		player,
		PlayerLevel.captureXp(Config, rarityId, LevelService.zoneOf(biomeId), superRare),
		"captura"
	)
end

function LevelService.onBoss(player: Player, biomeId: string, override: number?): number
	local amount = if type(override) == "number"
		then override
		else PlayerLevel.bossXp(Config, LevelService.zoneOf(biomeId))
	return LevelService.grant(player, amount, "chefe")
end

function LevelService.onTrainer(player: Player, biomeId: string, first: boolean): number
	return LevelService.grant(
		player,
		PlayerLevel.trainerXp(Config, LevelService.zoneOf(biomeId), first),
		if first then "treinador" else "revanche"
	)
end

function LevelService.onMission(player: Player, group: string): number
	local sources = Config.PlayerLevel.sources
	local amount = if group == "weekly" then sources.weeklyMission else sources.dailyMission
	return LevelService.grant(player, amount, `missao_{group}`)
end

-- Barra de texto curta ("+25 XP").
function LevelService.note(gained: number): string
	return if gained > 0 then ` +{gained} XP.` else ""
end

function LevelService.start()
	Remotes.event("NivelSubiu")
	DataService.onPlayerReady(function(player: Player)
		local data = activeData(player)
		if data ~= nil then
			PlayerLevel.syncZones(data, Config)
			publish(player, data)
			Storage.syncLevelSlots(data, Config, PlayerLevel.of(data, Config))
		end
	end)
	-- Rodada 12: dica do tutorial já vista (some de vez).
	Remotes.event("DicaVista").OnServerEvent:Connect(function(player: Player, id: any)
		local data = activeData(player)
		if data ~= nil then
			Hints.markSeen(data, id)
		end
	end)
end

return LevelService
