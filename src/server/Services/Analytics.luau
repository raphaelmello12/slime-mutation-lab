--!strict

-- Rodada 6: AnalyticsService centralizado (só servidor).
--   Economia: moeda "Moedas", fonte/gasto com transactionType e sku.
--   Funil do tutorial (onboarding): passos fixos, um log por passo por jogador.
--   Eventos customizados: contadores somados e enviados a cada 30 s.
-- No Studio os eventos não chegam ao painel (o Roblox descarta), mas as chamadas
-- passam por pcall e não quebram o jogo. Limite global: 120 + 20 × CCU por minuto,
-- por isso a renda passiva e os contadores são agrupados.

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")

local RateLimiter = require(script.Parent.RateLimiter)
local TelemetryRules = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("TelemetryRules")
) :: any

local Analytics = {}

Analytics.CURRENCY = "Moedas"

-- Passos do funil do tutorial. Nunca renumere: só acrescente no fim.
Analytics.TUTORIAL = {
	{ step = 1, name = "Entrou no jogo" },
	{ step = 2, name = "Escolheu o elemento" },
	{ step = 3, name = "Saiu do laboratório" },
	{ step = 4, name = "Primeira luta" },
	{ step = 5, name = "Primeira vitória" },
	{ step = 6, name = "Primeira captura" },
	{ step = 7, name = "Primeiro ovo chocado" },
	{ step = 8, name = "Primeira fusão" },
	{ step = 9, name = "Primeira missão resgatada" },
}

local stepByName: { [string]: any } = {}
for _, entry in Analytics.TUTORIAL do
	stepByName[entry.name] = entry
end

local loggedSteps: { [Player]: { [number]: boolean } } = {}
local counters: { [Player]: { [string]: number } } = {}
-- Moedas agrupadas por (jogador, fonte) para não estourar o limite.
local pendingIncome: { [Player]: { [string]: number } } = {}
local lastBalance: { [Player]: number } = {}

local warned: { [string]: boolean } = {}

local function safe(fn: () -> ())
	local ok, err = pcall(fn)
	if not ok then
		-- Sem spam no Output: só avisa uma vez por tipo de erro.
		local key = tostring(err)
		if not warned[key] then
			warned[key] = true
			warn(`[Slime Mutation Lab] Analytics: {key}`)
		end
	end
end

local function transactionName(kind: string): string
	local ok, value = pcall(function()
		return (Enum.AnalyticsEconomyTransactionType :: any)[kind].Name
	end)
	return if ok and type(value) == "string" then value else kind
end

-- Fonte de moedas. `kind`: Gameplay, TimedReward, Onboarding, IAP, Shop.
function Analytics.coinsSource(
	player: Player,
	amount: number,
	balance: number,
	kind: string,
	sku: string?
)
	if amount <= 0 then
		return
	end
	safe(function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Source,
			Analytics.CURRENCY,
			math.floor(amount),
			math.floor(balance),
			transactionName(kind),
			sku
		)
	end)
end

-- Gasto de moedas. `kind`: Shop, Gameplay, ContextualPurchase.
function Analytics.coinsSink(
	player: Player,
	amount: number,
	balance: number,
	kind: string,
	sku: string?
)
	if amount <= 0 then
		return
	end
	safe(function()
		AnalyticsService:LogEconomyEvent(
			player,
			Enum.AnalyticsEconomyFlowType.Sink,
			Analytics.CURRENCY,
			math.floor(amount),
			math.floor(balance),
			transactionName(kind),
			sku
		)
	end)
end

-- Renda passiva: soma e manda junto a cada minuto.
function Analytics.addIncome(player: Player, sku: string, amount: number, balance: number)
	local bag = pendingIncome[player]
	if bag == nil then
		bag = {}
		pendingIncome[player] = bag
	end
	bag[sku] = (bag[sku] or 0) + amount
	lastBalance[player] = balance
end

function Analytics.tutorialStep(player: Player, name: string)
	local entry = stepByName[name]
	if entry == nil then
		warn(`[Slime Mutation Lab] Passo de funil desconhecido: {name}`)
		return
	end
	local done = loggedSteps[player]
	if done == nil then
		done = {}
		loggedSteps[player] = done
	end
	if done[entry.step] then
		return
	end
	done[entry.step] = true
	safe(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, entry.step, entry.name)
	end)
end

-- Contador customizado (agrupado). Ex.: "Captura", "LutaVencida", "TrocaFeita".
function Analytics.count(player: Player, eventName: string, amount: number?)
	local bag = counters[player]
	if bag == nil then
		bag = {}
		counters[player] = bag
	end
	bag[eventName] = (bag[eventName] or 0) + (amount or 1)
end

-- Evento customizado imediato (raro: compra de passe, insígnia, código...).
function Analytics.event(player: Player, eventName: string, value: number?, field: string?)
	safe(function()
		local fields = nil
		if field ~= nil then
			fields = { [Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = field }
		end
		AnalyticsService:LogCustomEvent(player, eventName, value or 1, fields)
	end)
end

local function flush(player: Player)
	local bag = counters[player]
	counters[player] = nil
	if bag ~= nil then
		for name, value in bag do
			safe(function()
				AnalyticsService:LogCustomEvent(player, name, value)
			end)
		end
	end
	local income = pendingIncome[player]
	pendingIncome[player] = nil
	if income ~= nil then
		for sku, amount in income do
			Analytics.coinsSource(player, amount, lastBalance[player] or 0, "Gameplay", sku)
		end
	end
end

-- Rodada 10 (parte 2): funil da LOJA (recorrente, um por visita):
--   1 Abriu a loja → 2 Pediu uma compra → 3 Compra concluída.
Analytics.SHOP_FUNNEL = "Loja"
Analytics.SHOP_STEPS = {
	{ step = 1, name = "Abriu a loja" },
	{ step = 2, name = "Pediu uma compra" },
	{ step = 3, name = "Compra concluída" },
}
local shopSession: { [Player]: string } = {}

function Analytics.shopStep(player: Player, step: number)
	local entry = Analytics.SHOP_STEPS[step]
	if entry == nil then
		return
	end
	if step == 1 or shopSession[player] == nil then
		shopSession[player] = HttpService:GenerateGUID(false)
	end
	local session = shopSession[player]
	safe(function()
		AnalyticsService:LogFunnelStepEvent(
			player,
			Analytics.SHOP_FUNNEL,
			session,
			entry.step,
			entry.name
		)
	end)
end

-- Primeira compra da conta (Robux: produto ou passe). Marca no perfil e manda 1x.
function Analytics.purchase(player: Player, data: any, sku: string, robux: number)
	Analytics.shopStep(player, 3)
	if type(data) == "table" and data.firstPurchaseAt == nil then
		data.firstPurchaseAt = os.time()
		Analytics.event(player, "PrimeiraCompra", robux, `PrimeiraCompra - {sku}`)
	end
end

-- Erros de script (servidor e cliente), agrupados e com teto por minuto
-- (shared/TelemetryRules). Vão como evento "ErroScript" com a origem resumida.
local errorWindow = TelemetryRules.newWindow()

function Analytics.scriptError(player: Player?, origin: string, message: string)
	local now = os.clock()
	local names = {}
	for _, other in Players:GetPlayers() do
		table.insert(names, other.Name)
		table.insert(names, other.DisplayName)
	end
	local key = TelemetryRules.errorKey(origin, message, names)
	if not TelemetryRules.allowError(errorWindow, key, now) then
		return
	end
	if RunService:IsStudio() then
		return
	end
	local target = player or Players:GetPlayers()[1]
	if target == nil then
		return
	end
	Analytics.event(target, "ErroScript", 1, key)
end

local clientErrorCount: { [Player]: number } = {}

-- Rodada 15: "loja"/"pedido_passe" iam direto para o AnalyticsService a cada
-- evento (e "loja" abria um funil novo). Um cliente em loop gastava a cota.
local telemetryLimiter = RateLimiter.new(5, 10)

local function onTelemetry(player: Player, payload: any)
	if type(payload) ~= "table" or not telemetryLimiter:allow(player, os.clock()) then
		return
	end
	if payload.kind == "loja" then
		Analytics.shopStep(player, 1)
	elseif payload.kind == "pedido_passe" then
		Analytics.shopStep(player, 2)
	elseif payload.kind == "erro" and type(payload.message) == "string" then
		local count = (clientErrorCount[player] or 0) + 1
		clientErrorCount[player] = count
		if count <= TelemetryRules.MAX_CLIENT_ERRORS then
			Analytics.scriptError(player, "cliente", string.sub(payload.message, 1, 300))
		end
	end
end

function Analytics.start()
	ScriptContext.Error:Connect(function(message, _trace, script)
		local origin = if script ~= nil then script.Name else "servidor"
		Analytics.scriptError(nil, origin, message)
	end)
	local folder = game:GetService("ReplicatedStorage"):WaitForChild("Remotes", 10)
	local remote = if folder ~= nil then folder:WaitForChild("Telemetria", 10) else nil
	if remote ~= nil and remote:IsA("RemoteEvent") then
		remote.OnServerEvent:Connect(onTelemetry)
	end
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				flush(player)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		flush(player)
		loggedSteps[player] = nil
		lastBalance[player] = nil
		shopSession[player] = nil
		clientErrorCount[player] = nil
		telemetryLimiter:forget(player)
	end)
end

return Analytics
