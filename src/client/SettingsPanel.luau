--!strict

-- Rodada 6: Configurações (Som, Música, Gráficos leves) e idioma.
-- Aplica só neste cliente; o servidor guarda no perfil para a próxima sessão.
-- Gráficos leves: sem sombras, sem pós-efeitos e sem partículas (inclusive as
-- criadas depois), menos peças decorativas visíveis.

local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Ui = require(script.Parent:WaitForChild("Ui")) :: any
local Locale = require(
	game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Locale")
) :: any

local AuraVisual = require(script.Parent:WaitForChild("AuraVisual")) :: any

local SettingsPanel = {}

local current = {
	sound = true,
	music = true,
	lowGraphics = false,
	skipHatch = false,
	notifications = true,
	reduceFx = false,
}
local config: any = nil
local musicGroup: SoundGroup? = nil
local effectsGroup: SoundGroup? = nil
local music: Sound? = nil
local lowConnection: RBXScriptConnection? = nil
-- Rodada 15: chaves fracas. Com "gráficos leves" ligado, todo efeito criado no
-- mundo entrava aqui e ficava preso na memória depois de destruído.
local savedEffects: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local savedShadows: boolean? = nil

local function group(name: string): SoundGroup
	local existing = SoundService:FindFirstChild(name)
	if existing ~= nil and existing:IsA("SoundGroup") then
		return existing
	end
	local created = Instance.new("SoundGroup")
	created.Name = name
	created.Parent = SoundService
	return created
end

local function dim(instance: Instance)
	if instance:IsA("ParticleEmitter") or instance:IsA("Trail") or instance:IsA("Beam") then
		if savedEffects[instance] == nil then
			savedEffects[instance] = (instance :: any).Enabled
		end
		(instance :: any).Enabled = false
	elseif instance:IsA("PostEffect") then
		if savedEffects[instance] == nil then
			savedEffects[instance] = instance.Enabled
		end
		instance.Enabled = false
	end
end

local function applyGraphics(low: boolean)
	if low then
		if savedShadows == nil then
			savedShadows = Lighting.GlobalShadows
		end
		Lighting.GlobalShadows = false
		for _, child in Lighting:GetChildren() do
			dim(child)
		end
		for _, descendant in Workspace:GetDescendants() do
			dim(descendant)
		end
		if lowConnection == nil then
			lowConnection = Workspace.DescendantAdded:Connect(dim)
		end
	else
		if lowConnection ~= nil then
			lowConnection:Disconnect()
			lowConnection = nil
		end
		if savedShadows ~= nil then
			Lighting.GlobalShadows = savedShadows
			savedShadows = nil
		end
		for instance, enabled in savedEffects do
			if instance.Parent ~= nil then
				(instance :: any).Enabled = enabled
			end
		end
		table.clear(savedEffects)
	end
end

function SettingsPanel.setConfig(shared: any)
	config = shared
	musicGroup = group("Musica")
	effectsGroup = group("Efeitos")
	local audio = shared.Audio or {}
	local id = tonumber((audio.music or {}).soundId) or 0
	if id > 0 then
		local sound = Instance.new("Sound")
		sound.Name = "MusicaFundo"
		sound.SoundId = `rbxassetid://{id}`
		sound.Looped = true
		sound.Volume = (audio.music or {}).volume or 0.35
		sound.SoundGroup = musicGroup
		sound.Parent = SoundService
		music = sound
	end
end

-- Toca um efeito curto de Config/Audio.effects (id 0 = silêncio).
function SettingsPanel.play(effect: string)
	if config == nil or not current.sound then
		return
	end
	local effects = (config.Audio or {}).effects or {}
	local id = tonumber(effects[effect]) or 0
	if id <= 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = `rbxassetid://{id}`
	sound.Volume = effects.volume or 0.6
	sound.SoundGroup = effectsGroup
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

function SettingsPanel.apply(settings: any)
	if type(settings) ~= "table" then
		return
	end
	local changedGraphics = (settings.lowGraphics == true) ~= current.lowGraphics
	-- Rodada 10: guarda TODAS as opções (antes, mudar o som zerava o "sempre pular
	-- chocagem", que não estava nesta tabela).
	current = {
		sound = settings.sound ~= false,
		music = settings.music ~= false,
		lowGraphics = settings.lowGraphics == true,
		skipHatch = settings.skipHatch == true,
		notifications = settings.notifications ~= false,
		reduceFx = settings.reduceFx == true,
	}
	AuraVisual.setReduced(current.reduceFx or current.lowGraphics)
	if musicGroup ~= nil then
		(musicGroup :: SoundGroup).Volume = if current.music then 1 else 0
	end
	if effectsGroup ~= nil then
		(effectsGroup :: SoundGroup).Volume = if current.sound then 1 else 0
	end
	local track = music
	if track ~= nil then
		if current.music and not track.IsPlaying then
			track:Play()
		elseif not current.music and track.IsPlaying then
			track:Stop()
		end
	end
	if changedGraphics then
		applyGraphics(current.lowGraphics)
	end
end

function SettingsPanel.isLow(): boolean
	return current.lowGraphics
end

-- Rodada 10: animações mais curtas e com menos partículas (captura, chocagem).
function SettingsPanel.reduceFx(): boolean
	return current.reduceFx or current.lowGraphics
end

function SettingsPanel.render(body: Instance, _state: any, actions: any)
	local card = Ui.card(body, "Opcoes", 0)
	local function toggle(order: number, key: string, label: string)
		local on = (current :: any)[key] == true
		Ui.button(
			card,
			`{label}: {if on then Locale.t("settings.on") else Locale.t("settings.off")}`,
			if on then "primary" else "normal",
			UDim2.new(1, 0, 0, 44),
			function()
				local nextSettings = table.clone(current) :: any
				nextSettings[key] = not on
				SettingsPanel.apply(nextSettings)
				actions.rewards("settings", nextSettings)
				actions.refreshPanel()
			end
		).LayoutOrder =
			order
	end
	toggle(1, "sound", Locale.t("settings.sound"))
	toggle(2, "music", Locale.t("settings.music"))
	toggle(3, "lowGraphics", Locale.t("settings.low"))
	Ui.paragraph(card, Locale.t("settings.lowHint"), 11, Ui.COLORS.muted).LayoutOrder = 4
	-- Rodada 10.
	toggle(5, "reduceFx", Locale.t("settings.reduceFx"))
	toggle(6, "notifications", Locale.t("settings.notifications"))
	Ui.paragraph(card, Locale.t("settings.notificationsHint"), 11, Ui.COLORS.muted).LayoutOrder = 7

	local language = Ui.card(body, "Idioma", 1)
	Ui.label(language, Locale.t("settings.language"), 14, Ui.COLORS.accent).LayoutOrder = 0
	local row = Ui.row(language, 1, 40)
	local half = UDim2.new(0.5, -3, 1, 0)
	Ui.button(
		row,
		"Português",
		if Locale.language == "pt" then "primary" else "normal",
		half,
		function()
			actions.setLanguage("pt")
		end
	)
	Ui.button(
		row,
		"English",
		if Locale.language == "en" then "primary" else "normal",
		half,
		function()
			actions.setLanguage("en")
		end
	)
end

Ui.clickSound = function()
	SettingsPanel.play("click")
end

return SettingsPanel
