--!strict

-- Visual das auras. Só cosmético: não altera atributo nenhum.
-- - Aura de captura (Brilho/Prisma, Config/Auras): Highlight + partículas.
-- - Aura de raridade (Lendário/Mítico, Config/RarityAuras), soma com a de captura:
--   "raios" = raios dourados saindo do corpo + luz; "redemoinho" = estrelas
--   girando em volta (anexos que orbitam) + contorno cósmico.

-- Rodada 10 (parte 1): orçamento de Highlights (o Roblox desenha até 31; acima
-- disso a aura vira uma luz na mesma cor), partículas misturadas com a cor do
-- elemento do slime e "efeitos reduzidos" (menos partículas, menos estrelas).
-- Regras puras em shared/AuraRules.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AuraRules = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AuraRules")) :: any

local AuraVisual = {}

local reduced = false
local auraConfig: any = {}
-- Highlights vivos das auras. Tabela FORTE: em tabela fraca o Luau pode soltar
-- a referência da Instance mesmo com ela viva (o contador errava). Quem sai do
-- jogo (Parent nil) é removido na próxima contagem.
local liveHighlights: { [Highlight]: boolean } = {}

-- Rodada 11: emissores vivos com a taxa base, para "efeitos reduzidos" valer na
-- hora (antes só valia para auras criadas depois de mudar a opção).
local liveEmitters: { [ParticleEmitter]: number } = {}

local trackedSinceSweep = 0

local function trackEmitter(emitter: ParticleEmitter, base: number)
	trackedSinceSweep += 1
	if trackedSinceSweep >= 100 then
		trackedSinceSweep = 0
		for other in liveEmitters do
			if not other:IsDescendantOf(game) then
				liveEmitters[other] = nil
			end
		end
	end
	liveEmitters[emitter] = base
	emitter.Rate = AuraRules.rate(auraConfig, base, reduced)
end

local function liveCount(): number
	local count = 0
	for highlight in liveHighlights do
		-- Rodada 11: modelo tirado do jogo sem Destroy não segura vaga do orçamento.
		if highlight:IsDescendantOf(game) then
			count += 1
		else
			liveHighlights[highlight] = nil
		end
	end
	return count
end

-- Chamado pelas Configurações (efeitos reduzidos ou gráficos leves).
function AuraVisual.setReduced(flag: boolean)
	if reduced == flag then
		return
	end
	reduced = flag
	for emitter, base in liveEmitters do
		if emitter.Parent == nil then
			liveEmitters[emitter] = nil
		else
			emitter.Rate = AuraRules.rate(auraConfig, base, reduced)
		end
	end
end

function AuraVisual.liveHighlights(): number
	return liveCount()
end

-- Cria um Highlight se couber no orçamento; senão devolve nil.
local function budgetHighlight(part: BasePart, name: string): Highlight?
	if not AuraRules.canHighlight(auraConfig, liveCount()) then
		return nil
	end
	local highlight = Instance.new("Highlight")
	highlight.Name = name
	highlight.Adornee = part
	liveHighlights[highlight] = true
	return highlight
end

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

-- Anexos que orbitam (redemoinho). Rodada 10: tabela forte (a fraca perdia
-- anexos vivos e a estrela parava); o loop remove quem saiu do jogo.
local orbiters: { [Attachment]: { radius: number, speed: number, phase: number } } = {}
local orbitConnection: RBXScriptConnection? = nil

local function colorFrom(channels: any): Color3
	if type(channels) ~= "table" then
		return Color3.new(1, 1, 1)
	end
	return Color3.fromRGB(channels[1] or 255, channels[2] or 255, channels[3] or 255)
end

local function ensureOrbitLoop()
	if orbitConnection ~= nil then
		return
	end
	orbitConnection = RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for attachment, spec in orbiters do
			if attachment.Parent == nil then
				orbiters[attachment] = nil
			else
				local angle = t * spec.speed + spec.phase
				attachment.Position = Vector3.new(
					math.cos(angle) * spec.radius,
					math.sin(angle * 2) * spec.radius * 0.25,
					math.sin(angle) * spec.radius
				)
			end
		end
	end)
end

function AuraVisual.clear(part: Instance)
	for _, name in
		{
			"AuraHighlight",
			"AuraParticles",
			"AuraLuz",
			"RaridadeAura",
			"RaridadeLuz",
			"RaridadeContorno",
		}
	do
		local found = part:FindFirstChild(name)
		while found ~= nil do
			found:Destroy()
			found = part:FindFirstChild(name)
		end
	end
	for _, child in part:GetChildren() do
		if child:IsA("Attachment") and child.Name == "RaridadeOrbita" then
			child:Destroy()
		end
	end
end

-- Aura de captura num BasePart. Sem aura, remove o que havia.
function AuraVisual.attach(
	part: BasePart,
	auraId: string?,
	aurasById: any,
	elementColor: { number }?
)
	if auraId == nil or auraId == "" or aurasById == nil then
		return
	end
	local aura = aurasById[auraId]
	if type(aura) ~= "table" then
		return
	end

	local highlight = budgetHighlight(part, "AuraHighlight")
	if highlight ~= nil then
		highlight.FillColor = colorFrom(aura.highlightColor)
		highlight.OutlineColor = colorFrom(aura.particleColor)
		highlight.FillTransparency = 0.6
		highlight.Parent = part
	else
		local glow = Instance.new("PointLight")
		glow.Name = "AuraLuz"
		glow.Color = colorFrom(aura.highlightColor)
		glow.Range = 5 + part.Size.Y * 2
		glow.Brightness = 1.2
		glow.Parent = part
	end
	local first, last = AuraRules.particleColors(auraConfig, aura.particleColor, elementColor)

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "AuraParticles"
	emitter.Texture = SPARKLE
	trackEmitter(emitter, aura.particleRate or 8)
	emitter.Lifetime = NumberRange.new(0.5, 1.1)
	emitter.Speed = NumberRange.new(0.6, 1.6)
	emitter.LightEmission = 0.7
	emitter.Size = NumberSequence.new(0.25 * math.max(1, part.Size.Y))
	emitter.Color = ColorSequence.new(colorFrom(first), colorFrom(last))
	emitter.Parent = part
end

-- Aura exclusiva de raridade (Lendário/Mítico). `rarityAura` = linha de RarityAuras.
function AuraVisual.attachRarity(part: BasePart, rarityAura: any)
	if type(rarityAura) ~= "table" then
		return
	end
	local primary = colorFrom(rarityAura.primaryColor)
	local secondary = colorFrom(rarityAura.secondaryColor)
	local size = math.max(part.Size.X, part.Size.Y)

	local light = Instance.new("PointLight")
	light.Name = "RaridadeLuz"
	light.Color = primary
	light.Range = 6 + size * 2
	light.Brightness = 1.5
	light.Parent = part

	if rarityAura.style == "raios" then
		-- Raios: partículas esticadas saindo em todas as direções.
		local rays = Instance.new("ParticleEmitter")
		rays.Name = "RaridadeAura"
		rays.Texture = SPARKLE
		trackEmitter(rays, 14)
		rays.Lifetime = NumberRange.new(0.5, 0.9)
		rays.Speed = NumberRange.new(size * 1.5, size * 2.5)
		rays.SpreadAngle = Vector2.new(180, 180)
		rays.Orientation = Enum.ParticleOrientation.VelocityParallel
		rays.Squash = NumberSequence.new(2.5)
		rays.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15 * size),
			NumberSequenceKeypoint.new(1, 0.02),
		})
		rays.LightEmission = 1
		rays.Color = ColorSequence.new(primary, secondary)
		rays.Parent = part
		return
	end

	-- Redemoinho cósmico: duas "estrelas" orbitando com rastro de partículas.
	local outline = budgetHighlight(part, "RaridadeContorno")
	if outline ~= nil then
		outline.FillTransparency = 1
		outline.OutlineColor = secondary
		outline.OutlineTransparency = 0.2
		outline.Parent = part
	end
	local count = AuraRules.orbiters(auraConfig, reduced)
	for index = 0, count - 1 do
		local orbit = Instance.new("Attachment")
		orbit.Name = "RaridadeOrbita"
		orbit.Parent = part
		local stars = Instance.new("ParticleEmitter")
		stars.Name = "RaridadeAura"
		stars.Texture = SPARKLE
		trackEmitter(stars, 30)
		stars.Lifetime = NumberRange.new(0.6, 1)
		stars.Speed = NumberRange.new(0, 0.2)
		stars.LockedToPart = false
		stars.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2 * size),
			NumberSequenceKeypoint.new(1, 0),
		})
		stars.LightEmission = 1
		stars.Color = ColorSequence.new(if index == 0 then primary else secondary)
		stars.Parent = orbit
		orbiters[orbit] = { radius = size * 0.85, speed = 3, phase = index * 2 * math.pi / count }
	end
	ensureOrbitLoop()
end

-- Liga as duas auras conforme o "visual" (CosmeticRules.visual) do slime.
function AuraVisual.applyVisual(part: BasePart, visual: any, config: any)
	AuraVisual.clear(part)
	if type(visual) ~= "table" then
		return
	end
	auraConfig = config
	local definition = config.slimesById[visual.slimeId or ""]
	local element = if definition ~= nil then config.elementsById[definition.elementId] else nil
	AuraVisual.attach(
		part,
		visual.auraId,
		config.aurasById,
		if element ~= nil then element.color else nil
	)
	local rarityAura = config.rarityAurasByRarity[visual.rarityId or ""]
	if rarityAura ~= nil then
		AuraVisual.attachRarity(part, rarityAura)
	end
end

-- Cores para os retratos (ViewportFrame não mostra partículas).
function AuraVisual.portraitColors(visual: any, config: any): (Color3?, Color3?)
	if type(visual) ~= "table" then
		return nil, nil
	end
	local capture = config.aurasById[visual.auraId or ""]
	local rarity = config.rarityAurasByRarity[visual.rarityId or ""]
	return if capture ~= nil then colorFrom(capture.highlightColor) else nil,
		if rarity ~= nil then colorFrom(rarity.primaryColor) else nil
end

return AuraVisual
