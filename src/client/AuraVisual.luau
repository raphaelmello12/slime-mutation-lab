--!strict

-- Liga o visual da aura num BasePart. Sem aura, remove o que havia.
-- Highlight e ParticleEmitter não alteram atributo nenhum.

local AuraVisual = {}

local function colorFrom(channels: { number }): Color3
	return Color3.fromRGB(channels[1] or 255, channels[2] or 255, channels[3] or 255)
end

function AuraVisual.clear(part: Instance)
	local highlight = part:FindFirstChild("AuraHighlight")
	if highlight ~= nil then
		highlight:Destroy()
	end
	local particles = part:FindFirstChild("AuraParticles")
	if particles ~= nil then
		particles:Destroy()
	end
end

function AuraVisual.attach(part: BasePart, auraId: string?, aurasById: any)
	AuraVisual.clear(part)
	if auraId == nil or auraId == "" or aurasById == nil then
		return
	end
	local aura = aurasById[auraId]
	if type(aura) ~= "table" then
		return
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = "AuraHighlight"
	highlight.Adornee = part
	highlight.FillColor = colorFrom(aura.highlightColor)
	highlight.OutlineColor = colorFrom(aura.particleColor)
	highlight.FillTransparency = 0.6
	highlight.Parent = part

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "AuraParticles"
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Rate = aura.particleRate or 8
	emitter.Lifetime = NumberRange.new(0.5, 1.1)
	emitter.Speed = NumberRange.new(0.6, 1.6)
	emitter.LightEmission = 0.7
	emitter.Size = NumberSequence.new(0.25)
	emitter.Color = ColorSequence.new(colorFrom(aura.particleColor))
	emitter.Parent = part
end

return AuraVisual
