--!strict

-- Rodada 8: Ateliê 2.0 no servidor (regras em shared/CosmeticShop).
-- Loja do dia, destaques, pacotes, compra com moedas, pedido de compra com Robux
-- (o servidor confere a temporada e só então abre o prompt; o recibo passa pelo
-- ReceiptService de sempre, idempotente), traje do personagem, esconder traje,
-- conjuntos favoritos e skin da Pistola de Vácuo.
--
-- Remotes próprios (criados aqui na pasta Remotes, sem mexer no Remotes.luau):
--   CosmeticShop       cliente → servidor { action = "...", ... }
--   CosmeticShopState  servidor → cliente CosmeticShop.view (estado leve)
-- Visível para todos:
--   atributo "Traje" do jogador (ids separados por vírgula; OutfitVisual desenha);
--   acessórios de slime vão no atributo "Acompanhantes" (Remotes.push);
--   skin da pistola recolore a Tool no servidor (replica sozinha).
-- Cosmético é só visual: nada aqui toca em atributo, renda, captura ou luta.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local DataService = require(script.Parent.DataService)
local RateLimiter = require(script.Parent.RateLimiter)
local Economy = require(script.Parent.Economy)
local Remotes = require(script.Parent.Parent.Remotes)

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config")) :: any
local Constants = require(Shared:WaitForChild("Constants")) :: any
local CosmeticShop = require(Shared:WaitForChild("CosmeticShop")) :: any
local GunSkin = require(Shared:WaitForChild("GunSkin")) :: any

local CosmeticShopService = {}

local GUN_NAME = "Pistola de Vácuo"
local MAX_ID = 64
local MAX_UID = 80

local limiter = RateLimiter.new(Constants.LAB_RATE_LIMIT, Constants.LAB_RATE_WINDOW_SECONDS)
local stateEvent: RemoteEvent? = nil
local connections: { [Player]: { RBXScriptConnection } } = {}

local DENIAL: { [string]: string } = {
	unknown = "Esse item não existe.",
	owned = "Você já tem esse item.",
	not_for_coins = "Esse item não se compra com moedas.",
	off_season = "Fora de temporada: esse item volta no próximo evento.",
	not_enough_coins = "Moedas insuficientes.",
	no_product = "Esse item não tem compra com Robux.",
	owned_all = "Você já tem todos os itens desse pacote.",
	partly_owned = "Você já tem parte do pacote: complete com moedas (só paga o que falta).",
	price_changed = "O preço mudou (virou o dia da loja). Confira o novo preço.",
	bad_slot = "Lugar inválido.",
	not_owned = "Você ainda não tem esse item.",
	wrong_slot = "Esse item não vai nesse lugar.",
	bad_index = "Conjunto inválido.",
	missing_slime = "Esse slime não está no laboratório.",
}

-- Eventos forçados (só no Studio): ForcarEventoCosmetico = "halloween,pascoa",
-- forceInStudio na config, ou o Natal forçado pelo ForcarEventoSazonal.
function CosmeticShopService.forced(): { [string]: boolean }?
	if not RunService:IsStudio() then
		return nil
	end
	local set: { [string]: boolean } = {}
	local seasonalForced = Workspace:GetAttribute("ForcarEventoSazonal")
	for _, event in Config.CosmeticCatalog.events do
		if event.forceInStudio == true then
			set[event.id] = true
		end
		if event.seasonalId ~= nil then
			local seasonal = Config.seasonalById[event.seasonalId]
			if
				seasonalForced == event.seasonalId
				or (seasonal ~= nil and seasonal.forceInStudio == true)
			then
				set[event.id] = true
			end
		end
	end
	local value = Workspace:GetAttribute("ForcarEventoCosmetico")
	if type(value) == "string" then
		for id in string.gmatch(value, "[^,%s]+") do
			set[id] = true
		end
	end
	return set
end

local function profileData(player: Player): any?
	local profile = DataService.getProfile(player)
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

function CosmeticShopService.sendState(player: Player)
	local event = stateEvent
	local data = profileData(player)
	if event == nil or data == nil or player.Parent == nil then
		return
	end
	event:FireClient(
		player,
		CosmeticShop.view(data, Config, os.time(), CosmeticShopService.forced())
	)
end

-- Skin da pistola em todas as cópias da Tool (mochila, mão e StarterGear).
local function applyGunSkin(player: Player, data: any)
	local skin = CosmeticShop.gunSkin(data, Config)
	local skinId = CosmeticShop.outfitOf(data).pistola or ""
	for _, container in
		{
			player:FindFirstChild("Backpack"),
			player.Character,
			player:FindFirstChild("StarterGear"),
		}
	do
		local tool = if container ~= nil then container:FindFirstChild(GUN_NAME) else nil
		if tool ~= nil and tool:IsA("Tool") then
			GunSkin.apply(tool, if skin ~= nil then skin else nil, skinId)
		end
	end
end

-- Traje (atributo) e skin da pistola.
function CosmeticShopService.refreshAppearance(player: Player)
	local data = profileData(player)
	if data == nil then
		return
	end
	local encoded = CosmeticShop.outfitAttribute(data)
	if player:GetAttribute("Traje") ~= encoded then
		player:SetAttribute("Traje", encoded)
	end
	applyGunSkin(player, data)
end

local function track(player: Player, connection: RBXScriptConnection)
	local list = connections[player]
	if list == nil then
		list = {}
		connections[player] = list
	end
	table.insert(list, connection)
end

-- A pistola nasce de novo a cada respawn (StarterGear → Backpack): pinta quando chega.
local function watchTools(player: Player)
	local function onChild(child: Instance)
		if child.Name == GUN_NAME and child:IsA("Tool") then
			task.defer(CosmeticShopService.refreshAppearance, player)
		end
	end
	-- Rodada 11: as ligações do personagem anterior saem a cada respawn (antes
	-- acumulavam até o jogador sair).
	local perCharacter: { RBXScriptConnection } = {}
	local function onCharacter(character: Model)
		for _, connection in perCharacter do
			connection:Disconnect()
		end
		table.clear(perCharacter)
		table.insert(perCharacter, character.ChildAdded:Connect(onChild))
		local backpack = player:WaitForChild("Backpack", 10)
		if backpack ~= nil and character.Parent ~= nil then
			table.insert(perCharacter, backpack.ChildAdded:Connect(onChild))
		end
		task.defer(CosmeticShopService.refreshAppearance, player)
	end
	track(
		player,
		{
			Disconnect = function()
				for _, connection in perCharacter do
					connection:Disconnect()
				end
				table.clear(perCharacter)
			end,
		} :: any
	)
	track(player, player.CharacterAdded:Connect(onCharacter))
	if player.Character ~= nil then
		task.spawn(onCharacter, player.Character)
	end
end

local function finish(player: Player, message: string)
	Remotes.push(player, message)
	CosmeticShopService.refreshAppearance(player)
	CosmeticShopService.sendState(player)
end

local function deny(player: Player, code: string)
	Remotes.push(player, DENIAL[code] or "Não foi possível.")
	CosmeticShopService.sendState(player)
end

local function nameOf(id: string): string
	local item = Config.cosmeticsById[id]
	return if item ~= nil then item.displayName else id
end

local function promptProduct(player: Player, productKey: string)
	local product = Config.devProductsById[productKey]
	if product == nil or product.productId <= 0 then
		if RunService:IsStudio() then
			Remotes.push(
				player,
				`Produto "{productKey}" ainda não criado (id 0). No Studio use "Simular".`
			)
		else
			Remotes.push(player, "Essa compra ainda não está disponível.")
		end
		return
	end
	MarketplaceService:PromptProductPurchase(player, product.productId)
end

local function shortString(value: any, limit: number): boolean
	return type(value) == "string" and #value <= limit
end

local function handle(player: Player, payload: any)
	if type(payload) ~= "table" or type(payload.action) ~= "string" then
		return
	end
	if not limiter:allow(player, os.clock()) then
		if payload.action ~= "state" then
			Remotes.push(player, "Calma! Espere um instante.")
		end
		return
	end
	local data = profileData(player)
	if data == nil then
		return
	end
	local action = payload.action
	local now = os.time()
	local forced = CosmeticShopService.forced()

	if action == "state" then
		CosmeticShopService.sendState(player)
	elseif action == "buy" then
		local id = payload.id
		if not shortString(id, MAX_ID) then
			return
		end
		local denial = CosmeticShop.buyDeny(data, Config, id, now, forced)
		-- Rodada 11: o cliente manda o preço que viu; se a Loja do Dia virou no meio
		-- (desconto acabou), não cobra um valor diferente do mostrado.
		if
			denial == nil
			and type(payload.price) == "number"
			and payload.price ~= CosmeticShop.coinPrice(Config, Config.cosmeticsById[id], now)
		then
			denial = "price_changed"
		end
		if denial ~= nil then
			deny(player, denial)
			return
		end
		local price = CosmeticShop.buy(data, Config, id, now)
		Economy.spent(player, data, price, id, "Shop")
		finish(player, `Comprado: {nameOf(id)}. Equipe no Guarda-roupa.`)
	elseif action == "buyRobux" then
		local id = payload.id
		if not shortString(id, MAX_ID) then
			return
		end
		local denial = CosmeticShop.robuxDeny(data, Config, id, now, forced)
		if denial ~= nil then
			deny(player, denial)
			return
		end
		promptProduct(player, Config.cosmeticsById[id].productKey)
	elseif action == "bundle" then
		local id = payload.id
		if not shortString(id, MAX_ID) then
			return
		end
		local denial = CosmeticShop.bundleDeny(data, Config, id, now, forced)
		if denial ~= nil then
			deny(player, denial)
			return
		end
		local price, added = CosmeticShop.buyBundle(data, Config, id)
		Economy.spent(player, data, price, id, "Shop")
		local bundle = CosmeticShop.bundle(Config, id)
		finish(player, `{bundle.displayName}: {added} itens novos no Guarda-roupa!`)
	elseif action == "bundleRobux" then
		local id = payload.id
		if not shortString(id, MAX_ID) then
			return
		end
		local denial = CosmeticShop.bundleRobuxDeny(data, Config, id, now, forced)
		if denial ~= nil then
			deny(player, denial)
			return
		end
		promptProduct(player, CosmeticShop.bundle(Config, id).productKey)
	elseif action == "outfit" then
		local slot, id = payload.slot, payload.id
		if not shortString(slot, 16) or not shortString(id, MAX_ID) then
			return
		end
		local denial = CosmeticShop.outfitDeny(data, Config, slot, id)
		if denial ~= nil then
			deny(player, denial)
			return
		end
		CosmeticShop.equipOutfit(data, slot, id)
		finish(player, if id == "" then "Item guardado." else `{nameOf(id)} equipado.`)
	elseif action == "hide" then
		CosmeticShop.setHidden(data, payload.hidden == true)
		finish(player, if payload.hidden == true then "Traje escondido." else "Traje à mostra.")
	elseif action == "saveSet" then
		local uid = payload.uid
		if uid ~= nil and not shortString(uid, MAX_UID) then
			return
		end
		local denial = CosmeticShop.saveSetDeny(data, Config, payload.index)
		if denial ~= nil then
			deny(player, denial)
			return
		end
		CosmeticShop.saveSet(data, Config, payload.index, uid)
		finish(player, "Conjunto salvo.")
	elseif action == "applySet" then
		local uid = payload.uid
		if uid ~= nil and not shortString(uid, MAX_UID) then
			return
		end
		local denial = CosmeticShop.applySetDeny(data, payload.index, uid)
		if denial ~= nil then
			deny(player, denial)
			return
		end
		local applied = CosmeticShop.applySet(data, Config, payload.index, uid)
		finish(player, `Conjunto vestido ({applied} itens).`)
	elseif action == "deleteSet" then
		if type(payload.index) ~= "number" then
			return
		end
		CosmeticShop.deleteSet(data, payload.index)
		finish(player, "Conjunto apagado.")
	end
end

local function ensureRemote(folder: Instance, name: string): RemoteEvent
	local existing = folder:FindFirstChild(name)
	if existing ~= nil and existing:IsA("RemoteEvent") then
		return existing
	end
	local event = Instance.new("RemoteEvent")
	event.Name = name
	event.Parent = folder
	return event
end

local catalogProducts: { [number]: boolean } = {}

function CosmeticShopService.start()
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	ensureRemote(folder, "CosmeticShop").OnServerEvent:Connect(handle)
	stateEvent = ensureRemote(folder, "CosmeticShopState")

	for _, product in Config.DevProducts do
		if product.catalog == true and product.productId > 0 then
			catalogProducts[product.productId] = true
		end
	end
	-- Depois de comprar com Robux, o recibo (ReceiptService) credita; manda o
	-- estado de novo para o Guarda-roupa mostrar o item.
	MarketplaceService.PromptProductPurchaseFinished:Connect(
		function(userId: number, productId: number, purchased: boolean)
			if not purchased or not catalogProducts[productId] then
				return
			end
			local player = Players:GetPlayerByUserId(userId)
			if player == nil then
				return
			end
			for _, delay in { 1.5, 5 } do
				task.delay(delay, CosmeticShopService.sendState, player)
			end
		end
	)

	DataService.onPlayerReady(function(player)
		watchTools(player)
		CosmeticShopService.refreshAppearance(player)
		CosmeticShopService.sendState(player)
	end)
	DataService.onPlayerReleasing(function(player)
		limiter:forget(player)
		for _, connection in connections[player] or {} do
			connection:Disconnect()
		end
		connections[player] = nil
	end)
	-- Evento forçado no Studio muda a vitrine na hora.
	if RunService:IsStudio() then
		for _, attribute in { "ForcarEventoCosmetico", "ForcarEventoSazonal" } do
			Workspace:GetAttributeChangedSignal(attribute):Connect(function()
				for _, player in Players:GetPlayers() do
					CosmeticShopService.sendState(player)
				end
			end)
		end
	end
end

return CosmeticShopService
