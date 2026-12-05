--!strict

-- Eventos globais rotativos (rodada 5). Agenda um evento a cada 30–45 min
-- (Config/WorldEvents), que dura 5–10 min. Publica o estado em atributos do
-- ReplicatedStorage para o cliente mostrar aviso e efeitos no céu:
--   EventoId / EventoFim (os.time do fim) / EventoProximoId / EventoProximo (início).
-- Os outros serviços leem os modificadores por EventService.current().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local WorldEvents = require(Shared:WaitForChild("WorldEvents")) :: any

local EventService = {}

local random = Random.new()
local active: any? = nil
local endsAt = 0
local nextEvent: any? = nil
local nextAt = 0
local listeners: { (any?) -> () } = {}

local function rng(): number
	return random:NextNumber()
end

local function today(): (number, number)
	local date = os.date("!*t", os.time()) :: any
	return date.month, date.day
end

local function publish()
	ReplicatedStorage:SetAttribute("EventoId", if active ~= nil then active.id else "")
	ReplicatedStorage:SetAttribute("EventoFim", if active ~= nil then endsAt else 0)
	ReplicatedStorage:SetAttribute("EventoProximoId", if nextEvent ~= nil then nextEvent.id else "")
	ReplicatedStorage:SetAttribute("EventoProximo", nextAt)
end

local function scheduleNext(first: boolean?)
	local month, day = today()
	nextAt = os.time() + WorldEvents.interval(Config, rng, first)
	-- Rodada 7: o SeasonalService publica o evento sazonal ativo neste atributo.
	local seasonal = ReplicatedStorage:GetAttribute("EventoSazonal")
	nextEvent = WorldEvents.pick(
		Config,
		month,
		day,
		rng,
		if active ~= nil then active.id else nil,
		if type(seasonal) == "string" then seasonal else nil
	)
end

local function notify()
	for _, listener in listeners do
		task.spawn(listener, active)
	end
end

local function begin(event: any, seconds: number)
	active = event
	endsAt = os.time() + seconds
	nextEvent = nil
	nextAt = 0
	publish()
	notify()
end

local function finish()
	active = nil
	endsAt = 0
	scheduleNext(false)
	publish()
	notify()
end

-- Evento ativo agora (definição da config) ou nil.
function EventService.current(): any?
	if active ~= nil and os.time() >= endsAt then
		return nil
	end
	return active
end

function EventService.onChanged(listener: (any?) -> ())
	table.insert(listeners, listener)
end

-- Força um evento (StudioDebug). id "" encerra o atual.
function EventService.force(id: string, seconds: number?): boolean
	if id == "" then
		if active ~= nil then
			finish()
		end
		return true
	end
	for _, event in Config.WorldEvents.events do
		if event.id == id then
			begin(event, seconds or WorldEvents.duration(event, rng))
			return true
		end
	end
	return false
end

-- Atalhos para os serviços.
function EventService.spawnMods(): any?
	return WorldEvents.spawnMods(EventService.current())
end

function EventService.breedingMods(): any?
	return WorldEvents.breedingMods(EventService.current())
end

function EventService.captureMult(elementId: string): number
	return WorldEvents.captureMult(EventService.current(), elementId)
end

-- Rodada 7: Nevasca dobra os Flocos.
function EventService.flocosMult(): number
	return WorldEvents.flocosMult(EventService.current())
end

function EventService.flaskMult(): number
	return WorldEvents.flaskMult(EventService.current())
end

function EventService.rollBonusAura(currentAuraId: string): string
	return WorldEvents.rollBonusAura(EventService.current(), currentAuraId, rng)
end

function EventService.start()
	scheduleNext(true)
	publish()
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.time()
			if active ~= nil then
				if now >= endsAt then
					finish()
				end
			elseif nextAt > 0 and now >= nextAt then
				local event = nextEvent
				if event ~= nil then
					begin(event, WorldEvents.duration(event, rng))
				else
					scheduleNext(false)
					publish()
				end
			end
		end
	end)
end

return EventService
