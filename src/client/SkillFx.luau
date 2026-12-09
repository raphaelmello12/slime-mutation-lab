--!strict

-- Efeitos visuais dos golpes de batalha (só client, só visual).
-- Tudo construído em código: partes Neon, Beams, Trails, ParticleEmitters (texturas embutidas)
-- e TweenService. Cada efeito roda na própria thread, cria as peças numa pasta própria e a pasta
-- some sozinha em LIFETIME segundos (Debris), mesmo se o efeito der erro no meio.
--
-- Golpes de suporte em si mesmo (buff/escudo/cura) tocam em volta do atacante (fromPos);
-- golpes de debuff/status tocam no alvo (toPos). Cada efeito sabe onde tocar.
-- A chave é o `fx` de Config/Skills (igual ao id do golpe).

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SkillFx = {}

type Ctx = {
	folder: Folder,
	from: Vector3,
	to: Vector3,
	s: number,
	color: Color3,
}

type EmitOpts = {
	texture: string?,
	size: number?,
	sizeEnd: number?,
	alpha: number?,
	life: number?,
	speed: number?,
	spread: number?,
	gravity: number?,
	drag: number?,
	light: number?,
	color2: Color3?,
	rot: number?,
	rate: number?,
	dir: Enum.NormalId?,
	box: number?,
}

type FlyOpts = {
	height: number?,
	face: boolean?,
	spin: Vector3?,
	ease: string?,
	offset: CFrame?,
}

type Piece = { part: BasePart, offset: CFrame }

local LIFETIME = 2.4
local TEX_SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local TEX_FIRE = "rbxasset://textures/particles/fire_main.dds"
local TEX_SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local UP = Vector3.yAxis
local TAU = math.pi * 2
local FLAT = CFrame.Angles(0, 0, math.pi / 2) -- cilindro (eixo X) deitado: disco no chão
local HORIZ = CFrame.Angles(math.pi / 2, 0, 0) -- plano XY local vira horizontal
local CYL = CFrame.Angles(0, math.pi / 2, 0) -- eixo X do cilindro alinhado ao LookVector
local WHITE = Color3.new(1, 1, 1)

local ELEMENT_COLORS: { [string]: Color3 } = {
	Normal = Color3.fromRGB(214, 214, 200),
	Fogo = Color3.fromRGB(255, 120, 70),
	Agua = Color3.fromRGB(80, 160, 255),
	Planta = Color3.fromRGB(110, 210, 100),
	Eletrico = Color3.fromRGB(255, 220, 60),
	Gelo = Color3.fromRGB(170, 235, 255),
	Lutador = Color3.fromRGB(200, 90, 70),
	Veneno = Color3.fromRGB(170, 90, 210),
	Terra = Color3.fromRGB(200, 160, 90),
	Voador = Color3.fromRGB(170, 190, 255),
	Psiquico = Color3.fromRGB(255, 110, 170),
	Inseto = Color3.fromRGB(170, 200, 60),
	Pedra = Color3.fromRGB(160, 140, 110),
	Fantasma = Color3.fromRGB(120, 100, 170),
	Dragao = Color3.fromRGB(110, 80, 230),
	Sombrio = Color3.fromRGB(90, 80, 90),
	Metal = Color3.fromRGB(180, 185, 200),
	Fada = Color3.fromRGB(255, 170, 220),
}

-- Prefixo do id do golpe -> elemento (para a cor quando options.elementId não vem).
local PREFIX_ELEMENT: { [string]: string } = {
	normal = "Normal",
	fogo = "Fogo",
	agua = "Agua",
	planta = "Planta",
	eletrico = "Eletrico",
	gelo = "Gelo",
	lutador = "Lutador",
	veneno = "Veneno",
	terra = "Terra",
	voador = "Voador",
	psiquico = "Psiquico",
	inseto = "Inseto",
	pedra = "Pedra",
	fantasma = "Fantasma",
	dragao = "Dragao",
	sombrio = "Sombrio",
	metal = "Metal",
	fada = "Fada",
}

local rng = Random.new()

-- Utilidades ---------------------------------------------------------------------------------

local function rand(lo: number, hi: number): number
	return rng:NextNumber(lo, hi)
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local function seq(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function easeOut(t: number): number
	return 1 - (1 - t) * (1 - t)
end

local function easeIn(t: number): number
	return t * t
end

local function backOut(t: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (t - 1) ^ 3 + c1 * (t - 1) ^ 2
end

-- 0..1 dentro da janela [t0, t1].
local function window(t: number, t0: number, t1: number): number
	return math.clamp((t - t0) / (t1 - t0), 0, 1)
end

-- Roda `step(t, elapsed)` a cada frame por `duration` segundos (bloqueia a thread do efeito).
local function animate(duration: number, step: (number, number) -> ())
	local start = os.clock()
	while true do
		local elapsed = os.clock() - start
		local t = math.min(elapsed / duration, 1)
		step(t, elapsed)
		if t >= 1 then
			break
		end
		RunService.Heartbeat:Wait()
	end
end

local function tween(
	inst: Instance,
	time: number,
	props: { [string]: any },
	style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?,
	delay: number?
): Tween
	local info = TweenInfo.new(
		time,
		style or Enum.EasingStyle.Quad,
		direction or Enum.EasingDirection.Out,
		0,
		false,
		delay or 0
	)
	local tw = TweenService:Create(inst, info, props)
	tw:Play()
	return tw
end

local function safeLook(a: Vector3, b: Vector3): CFrame
	if (b - a).Magnitude < 1e-3 then
		return CFrame.new(a)
	end
	return CFrame.lookAt(a, b)
end

-- Frente, lado (direita) e cima relativos à linha a -> b.
local function basis(a: Vector3, b: Vector3): (Vector3, Vector3, Vector3)
	local d = b - a
	local fwd = if d.Magnitude > 1e-3 then d.Unit else -Vector3.zAxis
	local side = fwd:Cross(UP)
	if side.Magnitude < 1e-2 then
		side = Vector3.xAxis
	end
	side = side.Unit
	local up = side:Cross(fwd).Unit
	return fwd, side, up
end

-- Direção horizontal de a para b.
local function flatDir(a: Vector3, b: Vector3): Vector3
	local d = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	return if d.Magnitude > 1e-3 then d.Unit else -Vector3.zAxis
end

local function arcPoint(a: Vector3, b: Vector3, height: number, t: number): Vector3
	return a:Lerp(b, t) + UP * math.sin(math.pi * t) * height
end

-- Chão aproximado sob o centro de um corpo.
local function groundOf(ctx: Ctx, p: Vector3): Vector3
	return p - UP * 1.1 * ctx.s
end

-- Peças --------------------------------------------------------------------------------------

-- shape: "Block" | "Ball" | "Cylinder" | "Wedge" | "Sphere" (bloco com malha elipsoide).
local function makePart(
	ctx: Ctx,
	shape: string,
	size: Vector3,
	color: Color3,
	cf: CFrame,
	transparency: number?,
	material: Enum.Material?
): BasePart
	local part: BasePart
	if shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local p = Instance.new("Part")
		if shape == "Ball" then
			p.Shape = Enum.PartType.Ball
		elseif shape == "Cylinder" then
			p.Shape = Enum.PartType.Cylinder
		elseif shape == "Sphere" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		end
		part = p
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = material or Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency or 0
	part.Size = size
	part.CFrame = cf
	part.Parent = ctx.folder
	return part
end

-- Peça invisível para segurar emissores, luzes e anexos.
local function anchor(ctx: Ctx, cf: CFrame, size: Vector3?): BasePart
	return makePart(ctx, "Block", size or Vector3.one * 0.2, WHITE, cf, 1)
end

local function setT(parts: { BasePart }, value: number)
	for _, part in parts do
		part.Transparency = value
	end
end

local function fadeAll(parts: { BasePart }, time: number)
	for _, part in parts do
		tween(part, time, { Transparency = 1 })
	end
end

-- Bloco de a até b.
local function place(part: BasePart, a: Vector3, b: Vector3, thick: number)
	local d = b - a
	part.Size = Vector3.new(thick, thick, math.max(d.Magnitude, 0.05))
	part.CFrame = safeLook((a + b) / 2, b)
end

-- Bloco achatado (largura x altura) de a até b.
local function placeFlat(part: BasePart, a: Vector3, b: Vector3, width: number, height: number)
	local d = b - a
	part.Size = Vector3.new(width, height, math.max(d.Magnitude, 0.05))
	part.CFrame = safeLook((a + b) / 2, b)
end

-- Cilindro de a até b.
local function placeCyl(part: BasePart, a: Vector3, b: Vector3, thick: number)
	local d = b - a
	part.Size = Vector3.new(math.max(d.Magnitude, 0.05), thick, thick)
	part.CFrame = safeLook((a + b) / 2, b) * CYL
end

local function drawPath(parts: { BasePart }, pts: { Vector3 }, thick: number)
	for i, part in parts do
		local p0, p1 = pts[i], pts[i + 1]
		if p0 ~= nil and p1 ~= nil then
			place(part, p0, p1, thick)
		end
	end
end

local function makeSet(
	ctx: Ctx,
	n: number,
	shape: string,
	color: Color3,
	material: Enum.Material?
): { BasePart }
	local parts = {}
	for i = 1, n do
		parts[i] = makePart(ctx, shape, Vector3.one * 0.1, color, CFrame.new(ctx.to), 1, material)
	end
	return parts
end

-- Dispõe as peças num arco no plano XY local de `cf` (normal = LookVector).
-- Sem a0/a1 é um anel fechado. `jitter` desloca cada peça fora do plano (anel elétrico).
local function placeArc(
	parts: { BasePart },
	cf: CFrame,
	radius: number,
	thick: number,
	a0: number?,
	a1: number?,
	jitter: number?
)
	local n = #parts
	local startAngle = a0 or 0
	local endAngle = a1 or TAU
	local full = math.abs(endAngle - startAngle) >= TAU - 1e-3
	local step = if full
		then (endAngle - startAngle) / n
		else (endAngle - startAngle) / math.max(n - 1, 1)
	local len = math.max(math.abs(step) * radius * 1.12, 0.05)
	for i, part in parts do
		local th = startAngle + (i - 1) * step
		local c, sn = math.cos(th), math.sin(th)
		local z = if jitter ~= nil then rand(-jitter, jitter) else 0
		local pos = cf:PointToWorldSpace(Vector3.new(c * radius, sn * radius, z))
		local tangent = cf:VectorToWorldSpace(Vector3.new(-sn, c, 0))
		part.Size = Vector3.new(thick, thick, len)
		part.CFrame = CFrame.lookAt(pos, pos + tangent, cf.LookVector)
	end
end

local function moveGroup(pieces: { Piece }, cf: CFrame)
	for _, piece in pieces do
		piece.part.CFrame = cf * piece.offset
	end
end

local function groupParts(pieces: { Piece }): { BasePart }
	local parts = {}
	for i, piece in pieces do
		parts[i] = piece.part
	end
	return parts
end

-- Pontos de um raio em zigue-zague (n segmentos, n + 1 pontos).
local function zigzag(a: Vector3, b: Vector3, n: number, jitter: number): { Vector3 }
	local _, side, up = basis(a, b)
	local pts = { a }
	for i = 1, n - 1 do
		local p = a:Lerp(b, i / n) + side * rand(-jitter, jitter) + up * rand(-jitter, jitter)
		table.insert(pts, p)
	end
	table.insert(pts, b)
	return pts
end

-- Emissores, rastros, luzes, feixes -------------------------------------------------------------

local function makeEmitter(parent: Instance, color: Color3, o: EmitOpts?): ParticleEmitter
	local opts: EmitOpts = o or {}
	local e = Instance.new("ParticleEmitter")
	e.Texture = opts.texture or TEX_SPARK
	e.Color = ColorSequence.new(color, opts.color2 or color)
	e.Size = seq(opts.size or 0.6, opts.sizeEnd or 0)
	e.Transparency = seq(opts.alpha or 0, 1)
	local life = opts.life or 0.6
	e.Lifetime = NumberRange.new(life * 0.7, life)
	local speed = opts.speed or 6
	e.Speed = NumberRange.new(speed * 0.5, speed)
	local spread = opts.spread or 180
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Acceleration = Vector3.new(0, opts.gravity or 0, 0)
	e.Drag = opts.drag or 0
	e.LightEmission = opts.light or 1
	e.LightInfluence = 0
	e.Rotation = NumberRange.new(0, 360)
	local rot = opts.rot or 90
	e.RotSpeed = NumberRange.new(-rot, rot)
	e.Rate = opts.rate or 0
	e.EmissionDirection = opts.dir or Enum.NormalId.Top
	e.Parent = parent
	return e
end

-- Rajada única de partículas num ponto.
local function burst(ctx: Ctx, pos: Vector3, color: Color3, count: number, o: EmitOpts?)
	local opts: EmitOpts = o or {}
	local holder = anchor(ctx, CFrame.new(pos), Vector3.one * (opts.box or 0.2))
	local e = makeEmitter(holder, color, opts)
	e:Emit(count)
	return e
end

local function addTrail(
	part: BasePart,
	color: Color3,
	width: number,
	life: number,
	color2: Color3?
): Trail
	local at0 = Instance.new("Attachment")
	at0.Position = Vector3.new(0, width / 2, 0)
	at0.Parent = part
	local at1 = Instance.new("Attachment")
	at1.Position = Vector3.new(0, -width / 2, 0)
	at1.Parent = part
	local trail = Instance.new("Trail")
	trail.Attachment0 = at0
	trail.Attachment1 = at1
	trail.Color = ColorSequence.new(color, color2 or color)
	trail.Transparency = seq(0.2, 1)
	trail.WidthScale = seq(1, 0.1)
	trail.Lifetime = life
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.FaceCamera = true
	trail.MinLength = 0.05
	trail.Parent = part
	return trail
end

local function addLight(
	parent: Instance,
	color: Color3,
	brightness: number,
	range: number,
	fadeAfter: number?
): PointLight
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = math.min(range, 60)
	light.Shadows = false
	light.Parent = parent
	if fadeAfter ~= nil then
		tween(light, 0.3, { Brightness = 0 }, nil, nil, fadeAfter)
	end
	return light
end

local function makeBeam(
	ctx: Ctx,
	a: Vector3,
	b: Vector3,
	c0: Color3,
	c1: Color3,
	w0: number,
	w1: number,
	texture: string?
): (Beam, Attachment, Attachment)
	local holder = anchor(ctx, CFrame.new(a))
	local at0 = Instance.new("Attachment")
	at0.Parent = holder
	at0.WorldPosition = a
	local at1 = Instance.new("Attachment")
	at1.Parent = holder
	at1.WorldPosition = b
	local beam = Instance.new("Beam")
	beam.Attachment0 = at0
	beam.Attachment1 = at1
	beam.Color = ColorSequence.new(c0, c1)
	beam.Width0 = w0
	beam.Width1 = w1
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Segments = 12
	beam.Transparency = NumberSequence.new(0.1)
	if texture ~= nil then
		beam.Texture = texture
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = 3 * ctx.s
		beam.TextureSpeed = 2
	end
	beam.Parent = holder
	return beam, at0, at1
end

local function fadeBeam(beam: Beam, from: number, time: number)
	task.spawn(function()
		animate(time, function(t)
			beam.Transparency = NumberSequence.new(from + (1 - from) * t)
		end)
	end)
end

-- Bola de luz que cresce e some.
local function flash(
	ctx: Ctx,
	pos: Vector3,
	color: Color3,
	d0: number,
	d1: number,
	time: number,
	alpha0: number?
): BasePart
	local ball = makePart(ctx, "Ball", Vector3.one * d0, color, CFrame.new(pos), alpha0 or 0.1)
	tween(ball, time, { Size = Vector3.one * d1, Transparency = 1 })
	return ball
end

-- Disco no chão que cresce e some (onda de choque).
local function shockwave(
	ctx: Ctx,
	pos: Vector3,
	color: Color3,
	d0: number,
	d1: number,
	time: number,
	alpha0: number?
): BasePart
	local h = 0.12 * ctx.s
	local disc = makePart(
		ctx,
		"Cylinder",
		Vector3.new(h, d0, d0),
		color,
		CFrame.new(pos) * FLAT,
		alpha0 or 0.2
	)
	tween(disc, time, { Size = Vector3.new(h, d1, d1), Transparency = 1 })
	return disc
end

-- Move por uma trajetória (reta ou em arco) chamando apply(cframe) a cada frame.
local function flyPath(
	a: Vector3,
	b: Vector3,
	duration: number,
	o: FlyOpts?,
	apply: (CFrame, number, number) -> ()
)
	local opts: FlyOpts = o or {}
	local height = opts.height or 0
	local look = safeLook(a, b).Rotation
	local prev = a
	animate(duration, function(t, el)
		local e = t
		if opts.ease == "in" then
			e = easeIn(t)
		elseif opts.ease == "out" then
			e = easeOut(t)
		end
		local pos = arcPoint(a, b, height, e)
		local cf: CFrame
		if opts.face then
			if (pos - prev).Magnitude > 1e-4 then
				look = CFrame.lookAt(pos, pos + (pos - prev)).Rotation
			end
			cf = look + pos
		else
			cf = CFrame.new(pos)
		end
		local spin = opts.spin
		if spin ~= nil then
			cf *= CFrame.Angles(spin.X * el, spin.Y * el, spin.Z * el)
		end
		if opts.offset ~= nil then
			cf *= opts.offset
		end
		prev = pos
		apply(cf, t, el)
	end)
end

local function fly(part: BasePart, a: Vector3, b: Vector3, duration: number, o: FlyOpts?)
	flyPath(a, b, duration, o, function(cf)
		part.CFrame = cf
	end)
end

-- Efeitos ---------------------------------------------------------------------------------------

local FX: { [string]: (Ctx) -> () } = {}

-- Normal --------------------------------------------------------------------------------------

-- Bote: um "fantasma" creme do corpo salta até o alvo; anel de poeira branca no impacto.
FX.normal_trombada = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local cream = rgb(245, 240, 222)
	local fwd = basis(a, b)
	local ghost = makePart(ctx, "Sphere", Vector3.new(2.4, 2, 2.4) * s, cream, CFrame.new(a), 0.5)
	addTrail(ghost, cream, 1.4 * s, 0.25)
	fly(ghost, a, b - fwd * 1.3 * s, 0.3, { height = 1.4 * s, ease = "in" })
	tween(ghost, 0.3, { Size = Vector3.new(3.2, 1.1, 3.2) * s, Transparency = 1 })
	local g = groundOf(ctx, b)
	shockwave(ctx, g, WHITE, 1.2 * s, 7 * s, 0.55, 0.25)
	burst(ctx, g, rgb(235, 228, 210), 20, {
		texture = TEX_SMOKE,
		size = 1.2 * s,
		sizeEnd = 2.6 * s,
		speed = 9 * s,
		spread = 85,
		life = 0.6,
		drag = 4,
		light = 0,
		alpha = 0.3,
	})
	flash(ctx, b - fwd * 0.8 * s, WHITE, 0.8 * s, 2.6 * s, 0.2)
end

-- Onda de choque em anel creme crescendo no alvo + estrelinhas girando sobre a cabeça.
FX.normal_pancada = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local cream = rgb(255, 244, 214)
	local face = safeLook(b, a).Rotation + b
	local outer = makeSet(ctx, 14, "Block", cream)
	local inner = makeSet(ctx, 12, "Block", WHITE)
	flash(ctx, b, cream, 1 * s, 3.6 * s, 0.25)
	shockwave(ctx, groundOf(ctx, b), cream, 1 * s, 7.5 * s, 0.6, 0.3)
	burst(ctx, b, rgb(255, 230, 140), 14, { size = 0.6 * s, speed = 10 * s, life = 0.5 })
	local gold = rgb(255, 225, 110)
	local stars: { { BasePart } } = {}
	for i = 1, 5 do
		local p1 = makePart(ctx, "Block", Vector3.new(0.12, 0.42, 0.42) * s, gold, CFrame.new(b))
		local p2 = makePart(ctx, "Block", Vector3.new(0.1, 0.42, 0.42) * s, gold, CFrame.new(b))
		stars[i] = { p1, p2 }
	end
	animate(1.0, function(t, el)
		local r = (0.6 + 4.6 * easeOut(t)) * s
		placeArc(outer, face, r, (0.35 * (1 - t) + 0.06) * s)
		placeArc(inner, face, r * 0.68, (0.22 * (1 - t) + 0.05) * s)
		setT(outer, 0.05 + 0.95 * t)
		setT(inner, 0.35 + 0.65 * t)
		local fade = window(t, 0.6, 1)
		for i, star in stars do
			local ang = el * 5 + i * TAU / 5
			local bob = math.sin(el * 9 + i) * 0.12
			local pos = b + Vector3.new(math.cos(ang) * 1.3, 1.9 + bob, math.sin(ang) * 1.3) * s
			local cf = CFrame.new(pos) * CFrame.Angles(0, el * 7 + i, 0)
			star[1].CFrame = cf
			star[2].CFrame = cf * CFrame.Angles(math.pi / 4, 0, 0)
			setT(star, fade)
		end
	end)
end

-- Anéis sonoros finos saindo do atacante, crescendo até o alvo; poeira cinza descendo nele.
FX.normal_grito = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local col = rgb(240, 236, 222)
	local rot = safeLook(a, b).Rotation
	local rings = {}
	for i = 1, 3 do
		rings[i] = makeSet(ctx, 10, "Block", col)
	end
	animate(1.1, function(t)
		for i, ring in rings do
			local lt = window(t, (i - 1) * 0.16, (i - 1) * 0.16 + 0.62)
			local pos = a:Lerp(b, lt * 0.95)
			placeArc(ring, rot + pos, (0.5 + 1.7 * lt) * s, 0.09 * s)
			setT(ring, if lt <= 0 or lt >= 1 then 1 else 0.1 + 0.8 * lt)
		end
	end)
	burst(ctx, b + UP * 1.6 * s, rgb(150, 150, 170), 12, {
		size = 0.5 * s,
		speed = 2 * s,
		gravity = -9 * s,
		life = 0.6,
		box = 2 * s,
	})
end

-- Fogo ----------------------------------------------------------------------------------------

-- 3 brasas laranja quicando em dois arcos até o alvo, faíscas no fim.
FX.fogo_fagulha = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local _, side = basis(a, b)
	for i = 1, 3 do
		task.delay((i - 1) * 0.12, function()
			local off = side * (i - 2) * 0.6 * s
			local start, finish = a + off, b + off * 0.3
			local ember =
				makePart(ctx, "Ball", Vector3.one * 0.55 * s, rgb(255, 140, 40), CFrame.new(start))
			local fire = makeEmitter(ember, rgb(255, 210, 90), {
				texture = TEX_FIRE,
				size = 0.7 * s,
				speed = 0.5,
				life = 0.25,
				rate = 40,
				color2 = rgb(255, 70, 20),
			})
			addLight(ember, rgb(255, 150, 60), 2, 6 * s)
			animate(0.6, function(t)
				local h = if t < 0.5
					then math.sin(t / 0.5 * math.pi) * 2.2 * s
					else math.sin((t - 0.5) / 0.5 * math.pi) * 1.1 * s
				ember.CFrame = CFrame.new(start:Lerp(finish, t) + UP * h)
			end)
			fire.Enabled = false
			ember.Transparency = 1
			burst(ctx, finish, rgb(255, 190, 70), 10, {
				size = 0.35 * s,
				speed = 8 * s,
				gravity = -20 * s,
				life = 0.4,
			})
		end)
	end
	task.wait(1)
end

-- Jato de chamas contínuo: feixe com textura de fogo + núcleo + partículas, fogo no alvo.
FX.fogo_jato = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local dist = (b - a).Magnitude
	local core =
		makePart(ctx, "Cylinder", Vector3.one * 0.1, rgb(255, 225, 130), CFrame.new(a), 0.2)
	local beam, _, at1 =
		makeBeam(ctx, a, a, rgb(255, 210, 90), rgb(255, 90, 20), 0.8 * s, 2.2 * s, TEX_FIRE)
	beam.TextureSpeed = 4
	local nozzle = anchor(ctx, safeLook(a, b))
	local jet = makeEmitter(nozzle, rgb(255, 180, 60), {
		texture = TEX_FIRE,
		size = 1 * s,
		sizeEnd = 2.6 * s,
		speed = dist / 0.35,
		life = 0.35,
		spread = 7,
		rate = 70,
		dir = Enum.NormalId.Front,
		color2 = rgb(255, 50, 20),
	})
	local hit = anchor(ctx, CFrame.new(b), Vector3.one * 1.6 * s)
	local blaze = makeEmitter(hit, rgb(255, 200, 70), {
		texture = TEX_FIRE,
		size = 1.6 * s,
		sizeEnd = 0.4 * s,
		speed = 3 * s,
		life = 0.5,
		gravity = 8 * s,
		rate = 0,
		color2 = rgb(255, 60, 20),
	})
	addLight(hit, rgb(255, 140, 50), 6, 16 * s, 1.0)
	animate(1.0, function(t, el)
		local reach = easeOut(window(t, 0, 0.2))
		local tip = a:Lerp(b, reach)
		at1.WorldPosition = tip
		placeCyl(core, a, tip, (0.45 + 0.12 * math.sin(el * 50)) * s)
		if reach >= 1 then
			blaze.Rate = 45
		end
	end)
	jet.Enabled = false
	blaze.Enabled = false
	fadeBeam(beam, 0.1, 0.25)
	tween(core, 0.25, { Transparency = 1 })
end

-- 3 chamas azul-violeta girando em volta do alvo e subindo.
FX.fogo_brasas = function(ctx: Ctx)
	local b, s = ctx.to, ctx.s
	local flames = {}
	for i = 1, 3 do
		local p =
			makePart(ctx, "Ball", Vector3.one * 0.5 * s, rgb(150, 120, 255), CFrame.new(b), 0.1)
		makeEmitter(p, rgb(110, 150, 255), {
			texture = TEX_FIRE,
			rate = 45,
			size = 1.1 * s,
			sizeEnd = 0.2 * s,
			speed = 1.2 * s,
			life = 0.45,
			spread = 15,
			gravity = 5 * s,
			color2 = rgb(200, 80, 255),
		})
		flames[i] = p
	end
	local glow = anchor(ctx, CFrame.new(b))
	addLight(glow, rgb(150, 110, 255), 4, 12 * s, 1.1)
	animate(1.3, function(t, el)
		for i, p in flames do
			local ang = el * 5 + (i - 1) * TAU / 3
			local r = (2.0 - 0.5 * t) * s
			local y = (-0.4 + 0.9 * t + 0.25 * math.sin(el * 6 + i)) * s
			p.CFrame = CFrame.new(b + Vector3.new(math.cos(ang) * r, y, math.sin(ang) * r))
		end
	end)
	for _, p in flames do
		p.Transparency = 1
		local e = p:FindFirstChildOfClass("ParticleEmitter")
		if e ~= nil then
			e.Enabled = false
		end
	end
	burst(ctx, b, rgb(140, 120, 255), 16, {
		texture = TEX_FIRE,
		size = 1.2 * s,
		speed = 5 * s,
		life = 0.4,
		color2 = rgb(210, 90, 255),
	})
end

-- Água ----------------------------------------------------------------------------------------

-- Filete de água fino com bolhas correndo dentro; respingo no alvo.
FX.agua_esguicho = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local _, side, up = basis(a, b)
	local beam, _, at1 =
		makeBeam(ctx, a, a, rgb(90, 170, 255), rgb(180, 225, 255), 0.4 * s, 0.55 * s)
	beam.Transparency = NumberSequence.new(0.25)
	local bubbles = {}
	for i = 1, 7 do
		local d = rand(0.25, 0.5) * s
		bubbles[i] = makePart(
			ctx,
			"Ball",
			Vector3.one * d,
			rgb(200, 235, 255),
			CFrame.new(a),
			1,
			Enum.Material.Glass
		)
	end
	local splashed = false
	animate(0.9, function(t, el)
		local reach = window(t, 0, 0.15)
		at1.WorldPosition = a:Lerp(b, reach)
		for i, bubble in bubbles do
			local u = (el * 1.8 + i / 7) % 1
			if u > reach or t > 0.85 then
				bubble.Transparency = 1
			else
				bubble.Transparency = 0.45
				local wob = side * math.sin(u * 14 + i) * 0.25 * s
					+ up * math.cos(u * 11 + i) * 0.2 * s
				bubble.CFrame = CFrame.new(a:Lerp(b, u) + wob)
			end
		end
		if reach >= 1 and not splashed then
			splashed = true
			burst(ctx, b, rgb(140, 200, 255), 18, {
				size = 0.45 * s,
				speed = 10 * s,
				spread = 60,
				gravity = -30 * s,
				life = 0.6,
			})
			burst(
				ctx,
				b,
				WHITE,
				8,
				{ texture = TEX_SMOKE, size = 0.8 * s, speed = 3 * s, life = 0.4 }
			)
		end
	end)
	fadeBeam(beam, 0.25, 0.2)
end

-- Coluna grossa de água com duas espirais girando em volta; respingo grande.
FX.agua_mare = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local dist = (b - a).Magnitude
	local _, side, up = basis(a, b)
	local core = makePart(ctx, "Cylinder", Vector3.one * 0.1, rgb(60, 140, 255), CFrame.new(a), 0.3)
	local beam, _, at1 =
		makeBeam(ctx, a, a, rgb(150, 210, 255), rgb(90, 160, 255), 2.4 * s, 2.8 * s, TEX_SMOKE)
	beam.Transparency = NumberSequence.new(0.5)
	beam.TextureSpeed = 5
	local n = 10
	local strands = {
		makeSet(ctx, n, "Block", rgb(205, 240, 255)),
		makeSet(ctx, n, "Block", rgb(205, 240, 255)),
	}
	local splashed = false
	animate(1.1, function(t, el)
		local reach = window(t, 0, 0.2)
		local tip = a:Lerp(b, reach)
		at1.WorldPosition = tip
		local fade = window(t, 0.8, 1)
		placeCyl(core, a, tip, 1.3 * s * (1 - 0.5 * fade))
		core.Transparency = 0.3 + 0.7 * fade
		for k, strand in strands do
			local pts = {}
			for j = 0, n do
				local u = j / n * reach
				local phi = u * dist * 0.9 / s - el * 14 + (k - 1) * math.pi
				local r = 0.95 * s
				pts[j + 1] = a:Lerp(b, u) + (side * math.cos(phi) + up * math.sin(phi)) * r
			end
			drawPath(strand, pts, 0.22 * s)
			setT(strand, 0.1 + 0.9 * fade)
		end
		if reach >= 1 and not splashed then
			splashed = true
			shockwave(ctx, groundOf(ctx, b), rgb(110, 180, 255), 2 * s, 9 * s, 0.6, 0.3)
			flash(ctx, b, rgb(170, 220, 255), 2 * s, 5 * s, 0.35, 0.3)
			burst(ctx, b, rgb(120, 190, 255), 30, {
				size = 0.7 * s,
				speed = 16 * s,
				spread = 70,
				gravity = -35 * s,
				life = 0.8,
			})
			burst(ctx, b, WHITE, 12, {
				texture = TEX_SMOKE,
				size = 1.5 * s,
				sizeEnd = 3 * s,
				speed = 5 * s,
				life = 0.6,
				alpha = 0.3,
			})
		end
	end)
	fadeBeam(beam, 0.5, 0.2)
end

-- (Em si mesmo) Bolha transparente azul que aparece em volta do atacante e pulsa.
FX.agua_bolha = function(ctx: Ctx)
	local a, s = ctx.from, ctx.s
	local shell = makePart(
		ctx,
		"Ball",
		Vector3.one * 0.2,
		rgb(120, 190, 255),
		CFrame.new(a),
		0.6,
		Enum.Material.Glass
	)
	local sheen = makePart(
		ctx,
		"Ball",
		Vector3.one * 0.2,
		rgb(130, 210, 255),
		CFrame.new(a),
		0,
		Enum.Material.ForceField
	)
	local shine = makePart(ctx, "Sphere", Vector3.one * 0.1, WHITE, CFrame.new(a), 0.3)
	local rising = makeEmitter(shell, rgb(190, 230, 255), {
		size = 0.3 * s,
		speed = 2 * s,
		gravity = 3 * s,
		life = 0.8,
		rate = 14,
	})
	addLight(shell, rgb(120, 190, 255), 2, 10 * s, 1.1)
	animate(1.35, function(t, el)
		local grow = backOut(window(t, 0, 0.25))
		local pulse = 1 + 0.06 * math.sin(el * 14) * window(t, 0.25, 0.35)
		local d = 3.6 * s * grow * pulse
		local fade = window(t, 0.8, 1)
		shell.Size = Vector3.one * d
		sheen.Size = Vector3.one * d * 1.02
		shell.Transparency = 0.6 + 0.4 * fade
		sheen.Transparency = fade
		shine.Size = Vector3.new(0.35, 0.6, 0.2) * d / 3.6
		shine.CFrame = CFrame.new(a + Vector3.new(-0.28, 0.3, 0) * d) * CFrame.Angles(0, 0, -0.6)
		shine.Transparency = 0.3 + 0.7 * fade
	end)
	rising.Enabled = false
end

-- Planta --------------------------------------------------------------------------------------

-- Cipó de cilindros encadeados que se estica ondulando, chicoteia o alvo e recolhe.
FX.planta_laco = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local _, side = basis(a, b)
	local n = 9
	local segs = makeSet(ctx, n, "Cylinder", rgb(70, 160, 60), Enum.Material.SmoothPlastic)
	local joints = makeSet(ctx, n + 1, "Ball", rgb(50, 125, 45), Enum.Material.SmoothPlastic)
	local leaves = makeSet(ctx, 3, "Sphere", rgb(130, 220, 90))
	local cracked = false
	animate(1.0, function(t, el)
		local ext: number
		if t < 0.35 then
			ext = easeOut(t / 0.35)
		elseif t < 0.6 then
			ext = 1
		else
			ext = 1 - easeIn(window(t, 0.6, 1))
		end
		local tip = a:Lerp(b, ext)
		local amp = (if t < 0.35 then 1.3 else 0.5) * s
		local pts = {}
		for i = 0, n do
			local u = i / n
			local bend = math.sin(u * math.pi)
			local off = side * math.sin(u * TAU - el * 14) * amp * bend + UP * bend * 0.9 * s * ext
			pts[i + 1] = a:Lerp(tip, u) + off
		end
		for i, seg in segs do
			placeCyl(seg, pts[i], pts[i + 1], (0.34 - 0.14 * i / n) * s)
			seg.Transparency = if ext < 0.02 then 1 else 0
		end
		for i, joint in joints do
			joint.Size = Vector3.one * (0.38 - 0.16 * (i - 1) / n) * s
			joint.CFrame = CFrame.new(pts[i])
			joint.Transparency = if ext < 0.02 then 1 else 0
		end
		for k, leaf in leaves do
			local p = pts[k * 3] or tip
			leaf.Size = Vector3.new(0.15, 0.4, 0.8) * s
			leaf.CFrame = CFrame.new(p)
				* CFrame.Angles(el * 3 + k, k * 1.3, 0.8)
				* CFrame.new(0, 0, 0.4 * s)
			leaf.Transparency = if ext < 0.02 then 1 else 0
		end
		if t >= 0.35 and not cracked then
			cracked = true
			flash(ctx, b, rgb(220, 255, 200), 0.6 * s, 2.4 * s, 0.2)
			burst(ctx, b, rgb(120, 220, 90), 16, {
				size = 0.5 * s,
				speed = 9 * s,
				gravity = -12 * s,
				life = 0.5,
				color2 = rgb(200, 255, 120),
			})
		end
	end)
	setT(segs, 1)
	setT(joints, 1)
	setT(leaves, 1)
end

-- Ciclone de pétalas rosas e folhas verdes girando em espiral até o alvo.
FX.planta_petalas = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local _, side, up = basis(a, b)
	local palette = { rgb(255, 150, 200), rgb(120, 220, 100), rgb(255, 205, 230) }
	local petals = {}
	local phases = {}
	local radii = {}
	for i = 1, 18 do
		petals[i] = makePart(
			ctx,
			"Sphere",
			Vector3.new(0.12, 0.4, 0.85) * s,
			palette[i % 3 + 1],
			CFrame.new(a),
			1
		)
		phases[i] = rand(0, TAU)
		radii[i] = rand(0.8, 1.7) * s
	end
	animate(1.25, function(t, el)
		for i, petal in petals do
			local d = (i - 1) * 0.025
			local lt = window(t, d, d + 0.75)
			if lt <= 0 or lt >= 1 then
				petal.Transparency = 1
			else
				local ang = phases[i] + lt * 4 * math.pi + el * 2
				local r = radii[i] * (1 - 0.6 * lt) + 0.3 * s
				local pos = a:Lerp(b, lt) + (side * math.cos(ang) + up * math.sin(ang)) * r
				petal.CFrame = CFrame.new(pos) * CFrame.Angles(el * 7 + i, el * 5, i)
				petal.Transparency = 0.05
			end
		end
	end)
	burst(ctx, b, rgb(255, 170, 210), 18, {
		size = 0.5 * s,
		speed = 7 * s,
		life = 0.5,
		color2 = rgb(140, 230, 110),
	})
end

-- Nuvem de esporos amarelo-esverdeados caindo devagar sobre o alvo.
FX.planta_esporos = function(ctx: Ctx)
	local b, s = ctx.to, ctx.s
	local top = b + UP * 3.2 * s
	local puffs = {}
	for i = 1, 4 do
		local ang = i * TAU / 4
		local pos = top + Vector3.new(math.cos(ang) * 1.1, rand(-0.2, 0.3), math.sin(ang) * 1.1) * s
		puffs[i] = makePart(
			ctx,
			"Ball",
			Vector3.one * 0.5 * s,
			rgb(205, 225, 110),
			CFrame.new(pos),
			0.5,
			Enum.Material.SmoothPlastic
		)
		tween(puffs[i], 0.35, { Size = Vector3.one * rand(1.8, 2.4) * s }, Enum.EasingStyle.Back)
	end
	local cloud = anchor(ctx, CFrame.new(top), Vector3.new(3.6, 0.5, 3.6) * s)
	local spores = makeEmitter(cloud, rgb(230, 245, 100), {
		size = 0.35 * s,
		sizeEnd = 0.2 * s,
		speed = 0.8 * s,
		gravity = -4 * s,
		life = 1.1,
		rate = 70,
		drag = 1,
		color2 = rgb(150, 215, 80),
	})
	local haze = makeEmitter(cloud, rgb(200, 230, 120), {
		texture = TEX_SMOKE,
		size = 2.2 * s,
		sizeEnd = 3.2 * s,
		alpha = 0.55,
		speed = 0.5 * s,
		gravity = -1.5 * s,
		life = 1,
		rate = 12,
		light = 0.3,
	})
	task.wait(0.85)
	spores.Enabled = false
	haze.Enabled = false
	fadeAll(puffs, 0.4)
	task.wait(0.4)
end

-- Elétrico ------------------------------------------------------------------------------------

-- Raio pequeno em zigue-zague (segmentos neon amarelos com núcleo branco) que pisca.
FX.eletrico_faisca = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local n = 8
	local glow = makeSet(ctx, n, "Block", rgb(255, 225, 60))
	local core = makeSet(ctx, n, "Block", rgb(255, 255, 220))
	local hit = anchor(ctx, CFrame.new(b))
	addLight(hit, rgb(255, 230, 90), 5, 12 * s, 0.45)
	for flicker = 1, 4 do
		local pts = zigzag(a, b, n, 0.7 * s)
		drawPath(glow, pts, 0.3 * s)
		drawPath(core, pts, 0.1 * s)
		setT(glow, 0.35)
		setT(core, 0)
		if flicker == 1 then
			burst(ctx, b, rgb(255, 240, 120), 14, { size = 0.4 * s, speed = 12 * s, life = 0.35 })
		end
		task.wait(0.06)
		setT(glow, 1)
		setT(core, 1)
		task.wait(0.03)
	end
	flash(ctx, b, rgb(255, 245, 150), 0.6 * s, 2.2 * s, 0.2)
end

-- Raio grande caindo de uma nuvem escura no céu sobre o alvo + clarão e onda no chão.
FX.eletrico_trovoada = function(ctx: Ctx)
	local b, s = ctx.to, ctx.s
	local top = b + UP * 22 * s + Vector3.new(rand(-2, 2), 0, rand(-2, 2)) * s
	local clouds = {}
	for i = 1, 3 do
		local pos = top + Vector3.new((i - 2) * 2.2, rand(-0.3, 0.3), rand(-0.8, 0.8)) * s
		clouds[i] = makePart(
			ctx,
			"Sphere",
			Vector3.one * 0.5,
			rgb(70, 70, 88),
			CFrame.new(pos),
			0.15,
			Enum.Material.SmoothPlastic
		)
		tween(clouds[i], 0.25, { Size = Vector3.new(4, 2.2, 3.2) * s })
	end
	task.wait(0.25)
	local n = 12
	local glow = makeSet(ctx, n, "Block", rgb(255, 225, 60))
	local core = makeSet(ctx, n, "Block", WHITE)
	local branchA = makeSet(ctx, 3, "Block", rgb(255, 235, 110))
	local branchB = makeSet(ctx, 3, "Block", rgb(255, 235, 110))
	local hit = anchor(ctx, CFrame.new(b))
	addLight(hit, rgb(255, 240, 160), 10, 30 * s, 0.5)
	flash(ctx, b, WHITE, 1.5 * s, 8 * s, 0.35, 0)
	shockwave(ctx, groundOf(ctx, b), rgb(255, 230, 90), 1.5 * s, 9 * s, 0.5, 0.15)
	burst(ctx, b, rgb(255, 240, 120), 24, { size = 0.5 * s, speed = 16 * s, life = 0.45 })
	for _ = 1, 4 do
		local pts = zigzag(top, b, n, 1.6 * s)
		drawPath(glow, pts, 0.8 * s)
		drawPath(core, pts, 0.3 * s)
		local _, side = basis(top, b)
		local function branch(parts: { BasePart }, from: Vector3)
			local dest = from + side * rand(-4, 4) * s - UP * rand(3, 5) * s
			drawPath(parts, zigzag(from, dest, 3, 0.6 * s), 0.2 * s)
		end
		branch(branchA, pts[4])
		branch(branchB, pts[8])
		setT(glow, 0.4)
		setT(core, 0)
		setT(branchA, 0.2)
		setT(branchB, 0.2)
		task.wait(0.07)
		setT(glow, 1)
		setT(core, 1)
		setT(branchA, 1)
		setT(branchB, 1)
		task.wait(0.04)
	end
	fadeAll(clouds, 0.4)
	task.wait(0.4)
end

-- Anel elétrico amarelo serrilhado que se expande no chão em volta do alvo.
FX.eletrico_campo = function(ctx: Ctx)
	local b, s = ctx.to, ctx.s
	local g = groundOf(ctx, b) + UP * 0.15 * s
	local outer = makeSet(ctx, 16, "Block", rgb(255, 225, 60))
	local inner = makeSet(ctx, 12, "Block", rgb(255, 255, 210))
	local center = anchor(ctx, CFrame.new(g))
	addLight(center, rgb(255, 230, 90), 4, 14 * s, 0.9)
	local nextSpark = 0
	animate(1.15, function(t, el)
		local r = (0.6 + 3.4 * easeOut(t)) * s
		local spin = CFrame.new(g) * CFrame.Angles(0, el * 3, 0) * HORIZ
		placeArc(outer, spin, r, 0.16 * s, nil, nil, 0.3 * s)
		placeArc(inner, spin, r * 0.75, 0.09 * s, nil, nil, 0.2 * s)
		local fade = window(t, 0.65, 1)
		local flick = if math.floor(el * 30) % 2 == 0 then 0 else 0.35
		setT(outer, math.min(1, flick + fade))
		setT(inner, math.min(1, 0.3 + flick + fade))
		if el >= nextSpark and t < 0.8 then
			nextSpark = el + 0.12
			local ang = rand(0, TAU)
			local pos = g + Vector3.new(math.cos(ang) * r, 0, math.sin(ang) * r)
			burst(ctx, pos, rgb(255, 240, 120), 5, { size = 0.3 * s, speed = 6 * s, life = 0.25 })
		end
	end)
end

-- Gelo ----------------------------------------------------------------------------------------

-- 3 lascas de gelo (cunhas azul-claras) voando retas até o alvo, uma atrás da outra.
FX.gelo_estilhaco = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local _, side, up = basis(a, b)
	for i = 1, 3 do
		task.delay((i - 1) * 0.1, function()
			local off = side * (i - 2) * 0.7 * s + up * (if i == 2 then 0.5 else 0) * s
			local shard = makePart(
				ctx,
				"Wedge",
				Vector3.new(0.3, 0.55, 1.7) * s,
				rgb(185, 240, 255),
				safeLook(a + off, b),
				0.15,
				Enum.Material.Glass
			)
			addTrail(shard, rgb(220, 248, 255), 0.4 * s, 0.18)
			fly(
				shard,
				a + off,
				b + off * 0.3,
				0.32,
				{ face = true, offset = CFrame.Angles(0, 0, 0.5) }
			)
			shard.Transparency = 1
			burst(ctx, b + off * 0.3, rgb(220, 245, 255), 8, {
				size = 0.35 * s,
				speed = 6 * s,
				gravity = -10 * s,
				life = 0.4,
			})
		end)
	end
	task.wait(0.8)
end

-- Feixe azul-claro brilhante + cristais de gelo brotando do chão em volta do alvo.
FX.gelo_feixe = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local core = makePart(ctx, "Cylinder", Vector3.one * 0.1, rgb(215, 248, 255), CFrame.new(a), 0)
	local beam, _, at1 =
		makeBeam(ctx, a, a, rgb(130, 220, 255), rgb(200, 245, 255), 1.6 * s, 1.9 * s, TEX_SPARK)
	beam.Transparency = NumberSequence.new(0.35)
	local hit = anchor(ctx, CFrame.new(b))
	addLight(hit, rgb(160, 230, 255), 6, 16 * s, 1.1)
	local g = groundOf(ctx, b)
	local crystals = {}
	local specs = {}
	for i = 1, 7 do
		local th = i * TAU / 7 + rand(-0.2, 0.2)
		specs[i] = {
			th = th,
			r = rand(0.7, 1.6) * s,
			h = rand(1.4, 2.8) * s,
			tilt = math.rad(rand(20, 45)),
		}
		crystals[i] = makePart(
			ctx,
			"Block",
			Vector3.one * 0.1,
			rgb(175, 232, 255),
			CFrame.new(g),
			1,
			Enum.Material.Glass
		)
	end
	animate(1.2, function(t, el)
		local reach = easeOut(window(t, 0, 0.12))
		local tip = a:Lerp(b, reach)
		at1.WorldPosition = tip
		local beamFade = window(t, 0.6, 0.85)
		placeCyl(core, a, tip, (0.45 + 0.08 * math.sin(el * 40)) * s * (1 - beamFade))
		core.Transparency = beamFade
		local grow = backOut(window(t, 0.12, 0.38))
		local fade = window(t, 0.85, 1)
		for i, crystal in crystals do
			local spec = specs[i]
			local h = math.max(spec.h * grow, 0.05)
			local base = g + Vector3.new(math.cos(spec.th), 0, math.sin(spec.th)) * spec.r
			crystal.Size = Vector3.new(0.45 * s, h, 0.45 * s)
			crystal.CFrame = CFrame.new(base)
				* CFrame.Angles(0, -spec.th, 0)
				* CFrame.Angles(0, 0, -spec.tilt)
				* CFrame.new(0, h / 2, 0)
				* CFrame.Angles(0, math.pi / 4, 0)
			crystal.Transparency = if grow <= 0 then 1 else 0.2 + 0.8 * fade
		end
	end)
	beam.Enabled = false
	burst(ctx, g + UP * 0.5 * s, WHITE, 14, { size = 0.4 * s, speed = 5 * s, life = 0.4 })
end

-- Cone de névoa branca e flocos saindo do atacante; um bloco de gelo prende o alvo.
FX.gelo_sopro = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local dist = (b - a).Magnitude
	local nozzle = anchor(ctx, safeLook(a, b))
	local mist = makeEmitter(nozzle, rgb(235, 245, 255), {
		texture = TEX_SMOKE,
		size = 0.8 * s,
		sizeEnd = 3.2 * s,
		alpha = 0.35,
		speed = dist / 0.55,
		spread = 20,
		life = 0.55,
		rate = 60,
		dir = Enum.NormalId.Front,
		light = 0.4,
	})
	local flakes = makeEmitter(nozzle, WHITE, {
		size = 0.3 * s,
		sizeEnd = 0.15 * s,
		speed = dist / 0.5,
		spread = 25,
		life = 0.5,
		rate = 45,
		dir = Enum.NormalId.Front,
	})
	task.wait(0.45)
	local block = makePart(
		ctx,
		"Block",
		Vector3.one * 0.2,
		rgb(170, 225, 255),
		CFrame.new(b) * CFrame.Angles(0, rand(0, 1), 0),
		0.35,
		Enum.Material.Ice
	)
	local edge = makePart(ctx, "Block", Vector3.one * 0.2, rgb(220, 248, 255), block.CFrame, 0.85)
	tween(block, 0.22, { Size = Vector3.one * 3.3 * s }, Enum.EasingStyle.Back)
	tween(edge, 0.22, { Size = Vector3.one * 3.45 * s }, Enum.EasingStyle.Back)
	burst(ctx, b, WHITE, 16, { size = 0.5 * s, speed = 8 * s, life = 0.4 })
	task.wait(0.35)
	mist.Enabled = false
	flakes.Enabled = false
	task.wait(0.5)
	tween(block, 0.3, { Transparency = 1 })
	tween(edge, 0.3, { Transparency = 1 })
	task.wait(0.3)
end

-- Lutador -------------------------------------------------------------------------------------

-- Punho arredondado com 4 nós dos dedos voa até o alvo; estalo em estrela de traços.
FX.lutador_soco = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local skin = rgb(230, 115, 85)
	local pieces: { Piece } = {}
	local function add(shape: string, size: Vector3, offset: CFrame, color: Color3)
		local part =
			makePart(ctx, shape, size * s, color, CFrame.new(a), 0, Enum.Material.SmoothPlastic)
		table.insert(pieces, { part = part, offset = offset })
	end
	add("Sphere", Vector3.new(1.3, 1.1, 1.5), CFrame.new(), skin)
	for k = 1, 4 do
		add(
			"Ball",
			Vector3.one * 0.38,
			CFrame.new((k - 2.5) * 0.3 * s, 0.25 * s, -0.68 * s),
			rgb(245, 140, 105)
		)
	end
	add("Cylinder", Vector3.new(0.5, 0.9, 0.9), CFrame.new(0, 0, 0.8 * s) * CYL, rgb(255, 230, 120))
	addTrail(pieces[1].part, rgb(255, 200, 150), 1 * s, 0.15)
	local fwd = basis(a, b)
	flyPath(a, b - fwd * 0.9 * s, 0.3, { face = true, ease = "in" }, function(cf)
		moveGroup(pieces, cf)
	end)
	fadeAll(groupParts(pieces), 0.15)
	local face = safeLook(b, a).Rotation + (b - fwd * 0.8 * s)
	local rays = makeSet(ctx, 8, "Block", rgb(255, 245, 170))
	flash(ctx, b - fwd * 0.6 * s, WHITE, 0.8 * s, 3 * s, 0.18)
	animate(0.35, function(t)
		local r0 = (0.6 + 1.2 * t) * s
		local r1 = r0 + (1.1 * (1 - t) + 0.2) * s
		for i, ray in rays do
			local ang = i * TAU / 8 + 0.2
			local dir = Vector3.new(math.cos(ang), math.sin(ang), 0)
			place(ray, face:PointToWorldSpace(dir * r0), face:PointToWorldSpace(dir * r1), 0.16 * s)
			ray.Transparency = t
		end
	end)
	burst(ctx, b, rgb(255, 160, 110), 10, { size = 0.4 * s, speed = 9 * s, life = 0.35 })
end

-- Rodamoinho: dois anéis laranja inclinados girando no alvo, depois impacto.
FX.lutador_chute = function(ctx: Ctx)
	local b, s = ctx.to, ctx.s
	local ringA = makeSet(ctx, 12, "Block", rgb(255, 140, 40))
	local ringB = makeSet(ctx, 12, "Block", rgb(255, 205, 100))
	local hitDone = false
	animate(1.0, function(t, el)
		local closing = easeIn(window(t, 0, 0.45))
		local opening = easeOut(window(t, 0.5, 1))
		local r = (2.8 - 1.4 * closing + 2.2 * opening) * s
		local cfA = CFrame.new(b)
			* CFrame.Angles(0, el * 14, 0)
			* CFrame.Angles(math.pi / 2 + 0.35, 0, 0)
		local cfB = CFrame.new(b)
			* CFrame.Angles(0, -el * 11, 0)
			* CFrame.Angles(math.pi / 2 - 0.45, 0, 0)
		placeArc(ringA, cfA, r, 0.26 * s, 0, TAU * 0.8)
		placeArc(ringB, cfB, r * 0.85, 0.2 * s, 0, TAU * 0.8)
		setT(ringA, 0.1 + 0.9 * opening)
		setT(ringB, 0.25 + 0.75 * opening)
		if t >= 0.48 and not hitDone then
			hitDone = true
			flash(ctx, b, rgb(255, 200, 110), 1 * s, 4 * s, 0.25)
			shockwave(ctx, groundOf(ctx, b), rgb(255, 150, 60), 1.5 * s, 7 * s, 0.45)
			burst(ctx, b, rgb(255, 170, 70), 22, { size = 0.5 * s, speed = 14 * s, life = 0.45 })
		end
	end)
end

-- (Em si mesmo) Aura vermelha subindo do atacante: disco no chão, partículas e traços.
FX.lutador_zen = function(ctx: Ctx)
	local a, s = ctx.from, ctx.s
	local red = rgb(235, 60, 50)
	local g = groundOf(ctx, a)
	local disc = makePart(
		ctx,
		"Cylinder",
		Vector3.new(0.1 * s, 3 * s, 3 * s),
		red,
		CFrame.new(g) * FLAT,
		0.5
	)
	local base = anchor(ctx, CFrame.new(g), Vector3.new(2.6, 0.3, 2.6) * s)
	local sparks = makeEmitter(base, red, {
		size = 0.45 * s,
		speed = 6 * s,
		spread = 8,
		life = 0.8,
		rate = 50,
		color2 = rgb(255, 170, 120),
	})
	local smoke = makeEmitter(base, rgb(220, 50, 40), {
		texture = TEX_SMOKE,
		size = 1.5 * s,
		sizeEnd = 2.5 * s,
		alpha = 0.6,
		speed = 4 * s,
		spread = 5,
		life = 0.8,
		rate = 12,
	})
	addLight(base, red, 4, 12 * s, 1.0)
	local streaks = makeSet(ctx, 6, "Block", rgb(255, 90, 70))
	animate(1.25, function(t, el)
		disc.Size = Vector3.new(
			0.1 * s,
			(3 + 0.4 * math.sin(el * 10)) * s,
			(3 + 0.4 * math.sin(el * 10)) * s
		)
		disc.Transparency = 0.5 + 0.5 * window(t, 0.75, 1)
		for i, streak in streaks do
			local u = (el * 1.6 + i / 6) % 1
			local ang = i * TAU / 6
			local p = g + Vector3.new(math.cos(ang) * 1.4 * s, u * 4.5 * s, math.sin(ang) * 1.4 * s)
			streak.Size = Vector3.new(0.12, 1.3, 0.12) * s
			streak.CFrame = CFrame.new(p)
			streak.Transparency = math.max(u, window(t, 0.75, 1))
		end
	end)
	sparks.Enabled = false
	smoke.Enabled = false
end

-- Veneno --------------------------------------------------------------------------------------

-- Bolha roxa em arco até o alvo; chiado de fumaça e respingos ao acertar.
FX.veneno_gota = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local drop = makePart(ctx, "Ball", Vector3.one * 0.9 * s, rgb(175, 70, 225), CFrame.new(a), 0.2)
	local inner =
		makePart(ctx, "Ball", Vector3.one * 0.45 * s, rgb(230, 160, 255), CFrame.new(a), 0.1)
	addTrail(drop, rgb(160, 70, 210), 0.5 * s, 0.25)
	flyPath(a, b, 0.5, { height = 3 * s }, function(cf)
		drop.CFrame = cf
		inner.CFrame = cf * CFrame.new(-0.15 * s, 0.18 * s, 0)
	end)
	drop.Transparency = 1
	inner.Transparency = 1
	local fwd = basis(a, b)
	local splat = makePart(
		ctx,
		"Sphere",
		Vector3.new(0.6, 0.6, 0.2) * s,
		rgb(150, 60, 200),
		safeLook(b - fwd * 0.9 * s, a),
		0.2
	)
	tween(splat, 0.3, { Size = Vector3.new(2.4, 2.1, 0.25) * s })
	tween(splat, 0.4, { Transparency = 1 }, nil, nil, 0.4)
	burst(ctx, b, rgb(150, 115, 170), 16, {
		texture = TEX_SMOKE,
		size = 0.8 * s,
		sizeEnd = 2 * s,
		speed = 3 * s,
		spread = 40,
		gravity = 3 * s,
		life = 0.8,
		alpha = 0.3,
		light = 0,
	})
	burst(
		ctx,
		b,
		rgb(190, 90, 240),
		10,
		{ size = 0.35 * s, speed = 7 * s, gravity = -20 * s, life = 0.5 }
	)
	task.wait(0.8)
end

-- Muro de lodo roxo (bolhas ondulando) que avança pelo chão até o alvo e desaba.
FX.veneno_lama = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local fwd = flatDir(a, b)
	local side = fwd:Cross(UP).Unit
	local g0, g1 = groundOf(ctx, a) + fwd * 1.2 * s, groundOf(ctx, b)
	local blobs = makeSet(ctx, 7, "Sphere", rgb(130, 55, 175), Enum.Material.SmoothPlastic)
	local caps = makeSet(ctx, 7, "Ball", rgb(200, 120, 240))
	local front = anchor(ctx, CFrame.new(g0), Vector3.new(3, 0.5, 0.5) * s)
	local bubbles = makeEmitter(front, rgb(190, 100, 230), {
		size = 0.4 * s,
		speed = 4 * s,
		spread = 25,
		gravity = -8 * s,
		life = 0.5,
		rate = 30,
	})
	local nextPuddle = 0
	animate(0.75, function(t, el)
		local pos = g0:Lerp(g1, t)
		front.CFrame = CFrame.new(pos)
		local rise = easeOut(window(t, 0, 0.2))
		for i, blob in blobs do
			local x = (i - 4) * 0.5 * s
			local h = (1.4 + 0.5 * math.sin(el * 12 + i * 1.3))
				* s
				* rise
				* (1 - 0.3 * math.abs(i - 4) / 3)
			blob.Size = Vector3.new(0.9 * s, math.max(h, 0.1), 1.1 * s)
			blob.CFrame =
				CFrame.lookAt(pos + side * x + UP * h * 0.4, pos + side * x + UP * h * 0.4 + fwd)
			blob.Transparency = 0.1
			caps[i].Size = Vector3.one * 0.35 * s
			caps[i].CFrame = CFrame.new(pos + side * x + UP * h * 0.85)
			caps[i].Transparency = 0.2
		end
		if el >= nextPuddle and t < 0.9 then
			nextPuddle = el + 0.15
			local puddle = makePart(
				ctx,
				"Cylinder",
				Vector3.new(0.08 * s, 2.4 * s, 2.4 * s),
				rgb(110, 45, 150),
				CFrame.new(pos + UP * 0.04 * s) * FLAT,
				0.3,
				Enum.Material.SmoothPlastic
			)
			tween(puddle, 0.6, { Transparency = 1, Size = Vector3.new(0.08, 1, 1) * s })
		end
	end)
	bubbles.Enabled = false
	for _, blob in blobs do
		tween(blob, 0.3, { Size = blob.Size * Vector3.new(1.6, 0.3, 1.6), Transparency = 1 })
	end
	fadeAll(caps, 0.2)
	burst(
		ctx,
		b,
		rgb(170, 80, 220),
		22,
		{ size = 0.5 * s, speed = 12 * s, gravity = -25 * s, life = 0.6 }
	)
	task.wait(0.3)
end

-- Nuvem roxa densa de fumaça cobrindo o alvo, com bolotas de névoa inchando.
FX.veneno_nevoa = function(ctx: Ctx)
	local b, s = ctx.to, ctx.s
	local holder = anchor(ctx, CFrame.new(b), Vector3.one * 3 * s)
	local fog = makeEmitter(holder, rgb(140, 60, 180), {
		texture = TEX_SMOKE,
		size = 2 * s,
		sizeEnd = 4 * s,
		alpha = 0.3,
		speed = 1 * s,
		life = 1,
		rate = 40,
		light = 0,
		color2 = rgb(80, 35, 110),
	})
	local motes = makeEmitter(
		holder,
		rgb(200, 120, 255),
		{ size = 0.3 * s, speed = 1.5 * s, life = 0.8, rate = 20 }
	)
	local blobs = {}
	for i = 1, 5 do
		local off = Vector3.new(rand(-1.5, 1.5), rand(-0.6, 1.2), rand(-1.5, 1.5)) * s
		blobs[i] = makePart(
			ctx,
			"Ball",
			Vector3.one * 0.5 * s,
			rgb(150, 70, 190),
			CFrame.new(b + off),
			0.5,
			Enum.Material.SmoothPlastic
		)
		tween(blobs[i], 0.9, {
			Size = Vector3.one * rand(2.2, 3) * s,
			CFrame = CFrame.new(b + off * 1.3 + UP * 0.4 * s),
		}, Enum.EasingStyle.Sine)
	end
	task.wait(0.9)
	fog.Enabled = false
	motes.Enabled = false
	fadeAll(blobs, 0.4)
	task.wait(0.4)
end

-- Terra ---------------------------------------------------------------------------------------

-- Bola de lama marrom em arco que espirra pedaços ao acertar.
FX.terra_lama = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local mud = rgb(115, 75, 40)
	local ball = makePart(
		ctx,
		"Sphere",
		Vector3.new(1, 0.85, 0.95) * s,
		mud,
		CFrame.new(a),
		0,
		Enum.Material.Mud
	)
	fly(ball, a, b, 0.55, { height = 3 * s, spin = Vector3.new(6, 3, 0) })
	ball.Transparency = 1
	local fwd = basis(a, b)
	local splat = makePart(
		ctx,
		"Sphere",
		Vector3.new(0.5, 0.5, 0.2) * s,
		rgb(95, 60, 30),
		safeLook(b - fwd * 0.9 * s, a),
		0
	)
	tween(splat, 0.2, { Size = Vector3.new(2.2, 1.9, 0.3) * s })
	tween(splat, 0.4, { Transparency = 1 }, nil, nil, 0.5)
	local chunks = makeSet(ctx, 8, "Ball", mud, Enum.Material.Mud)
	local vels = {}
	for i = 1, 8 do
		vels[i] = Vector3.new(rand(-7, 7), rand(4, 10), rand(-7, 7)) * s - fwd * 3 * s
		chunks[i].Size = Vector3.one * rand(0.25, 0.45) * s
	end
	burst(ctx, b, rgb(140, 100, 60), 8, {
		texture = TEX_SMOKE,
		size = 0.8 * s,
		sizeEnd = 1.6 * s,
		speed = 3 * s,
		life = 0.5,
		light = 0,
		alpha = 0.4,
	})
	animate(0.6, function(t, el)
		for i, chunk in chunks do
			local p = b + vels[i] * el + Vector3.new(0, -30 * s * el * el / 2, 0)
			chunk.CFrame = CFrame.new(p)
			chunk.Transparency = window(t, 0.6, 1)
		end
	end)
end

-- Rachaduras escuras correndo pelo chão até o alvo, abrindo em ramos + poeira.
FX.terra_tremor = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local fwd = flatDir(a, b)
	local side = fwd:Cross(UP).Unit
	local g0 = groundOf(ctx, a) + fwd * 1 * s + UP * 0.05 * s
	local g1 = groundOf(ctx, b) + UP * 0.05 * s
	local n = 12
	local pts = { g0 }
	for i = 1, n - 1 do
		table.insert(pts, g0:Lerp(g1, i / n) + side * rand(-0.7, 0.7) * s)
	end
	table.insert(pts, g1)
	local dark = rgb(50, 35, 25)
	local cracks = makeSet(ctx, n, "Block", dark, Enum.Material.Slate)
	local front = anchor(ctx, CFrame.new(g0), Vector3.new(1, 0.3, 1) * s)
	local dust = makeEmitter(front, rgb(185, 155, 115), {
		texture = TEX_SMOKE,
		size = 1 * s,
		sizeEnd = 2.4 * s,
		alpha = 0.3,
		speed = 3 * s,
		spread = 30,
		gravity = 2 * s,
		life = 0.6,
		rate = 40,
		light = 0,
	})
	animate(0.5, function(t)
		local shown = t * n
		for i, crack in cracks do
			local k = math.clamp(shown - (i - 1), 0, 1)
			if k <= 0 then
				crack.Transparency = 1
			else
				local p0 = pts[i]
				placeFlat(crack, p0, p0:Lerp(pts[i + 1], k), 0.32 * s, 0.1 * s)
				crack.Transparency = 0
			end
		end
		local idx = math.clamp(math.floor(shown) + 1, 1, n)
		front.CFrame = CFrame.new(pts[idx])
	end)
	dust.Enabled = false
	local branches = makeSet(ctx, 8, "Block", dark, Enum.Material.Slate)
	for k = 1, 4 do
		local ang = k * TAU / 4 + rand(-0.4, 0.4)
		local mid = g1 + Vector3.new(math.cos(ang), 0, math.sin(ang)) * 1.2 * s
		local tip = mid + Vector3.new(math.cos(ang + 0.5), 0, math.sin(ang + 0.5)) * 1.2 * s
		placeFlat(branches[k * 2 - 1], g1, mid, 0.28 * s, 0.1 * s)
		placeFlat(branches[k * 2], mid, tip, 0.2 * s, 0.1 * s)
	end
	setT(branches, 0)
	shockwave(ctx, g1, rgb(170, 130, 80), 1.5 * s, 7 * s, 0.5, 0.3)
	burst(ctx, g1, rgb(190, 160, 120), 20, {
		texture = TEX_SMOKE,
		size = 1.4 * s,
		sizeEnd = 3 * s,
		alpha = 0.3,
		speed = 6 * s,
		spread = 60,
		life = 0.7,
		light = 0,
	})
	burst(
		ctx,
		g1,
		rgb(120, 90, 60),
		10,
		{ size = 0.4 * s, speed = 9 * s, gravity = -25 * s, life = 0.5, light = 0 }
	)
	task.wait(0.4)
	fadeAll(cracks, 0.4)
	fadeAll(branches, 0.4)
	task.wait(0.4)
end

-- Nuvem de poeira bege subindo em volta do alvo, com redemoinhos baixos.
FX.terra_poeira = function(ctx: Ctx)
	local b, s = ctx.to, ctx.s
	local g = groundOf(ctx, b)
	local base = anchor(ctx, CFrame.new(g), Vector3.new(3.2, 0.3, 3.2) * s)
	local dust = makeEmitter(base, rgb(215, 195, 150), {
		texture = TEX_SMOKE,
		size = 1.5 * s,
		sizeEnd = 3.5 * s,
		alpha = 0.3,
		speed = 4 * s,
		spread = 30,
		life = 1,
		rate = 50,
		light = 0,
	})
	local grit = makeEmitter(base, rgb(170, 140, 100), {
		size = 0.25 * s,
		speed = 6 * s,
		spread = 35,
		gravity = -6 * s,
		life = 0.7,
		rate = 30,
		light = 0,
	})
	local swirls = makeSet(ctx, 3, "Ball", rgb(220, 200, 160), Enum.Material.SmoothPlastic)
	animate(1.15, function(t, el)
		for i, swirl in swirls do
			local ang = el * 6 + i * TAU / 3
			local r = (1.8 - 0.5 * t) * s
			swirl.Size = Vector3.one * (0.8 + 1.4 * t) * s
			swirl.CFrame =
				CFrame.new(g + Vector3.new(math.cos(ang) * r, (0.3 + 2 * t) * s, math.sin(ang) * r))
			swirl.Transparency = 0.45 + 0.55 * window(t, 0.6, 1)
		end
		if t > 0.75 then
			dust.Enabled = false
			grit.Enabled = false
		end
	end)
end

-- Voador --------------------------------------------------------------------------------------

-- Várias penas brancas flutuando e girando até o alvo.
FX.voador_penas = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local _, side, up = basis(a, b)
	local feathers = {}
	local phase = {}
	local lift = {}
	for i = 1, 7 do
		feathers[i] = makePart(
			ctx,
			"Sphere",
			Vector3.new(0.1, 0.42, 1.3) * s,
			rgb(250, 250, 255),
			CFrame.new(a),
			1,
			Enum.Material.SmoothPlastic
		)
		addTrail(feathers[i], rgb(235, 240, 255), 0.2 * s, 0.15)
		phase[i] = rand(0, TAU)
		lift[i] = rand(-0.8, 0.8) * s
	end
	local puffed = false
	animate(1.05, function(t, el)
		for i, feather in feathers do
			local d = (i - 1) * 0.05
			local lt = window(t, d, d + 0.65)
			if lt <= 0 or lt >= 1 then
				feather.Transparency = 1
			else
				local pos = a:Lerp(b, lt)
					+ side * math.sin(lt * TAU + phase[i]) * 0.8 * s
					+ up * (lift[i] + math.sin(lt * math.pi) * 1.2 * s)
				feather.CFrame = safeLook(pos, b) * CFrame.Angles(0, 0, math.sin(el * 15 + i) * 0.8)
				feather.Transparency = 0
			end
		end
		if t > 0.6 and not puffed then
			puffed = true
			burst(ctx, b, WHITE, 12, { size = 0.5 * s, speed = 6 * s, life = 0.4 })
		end
	end)
end

-- Tornado de anéis empilhados (arcos de vento) girando no alvo.
FX.voador_ciclone = function(ctx: Ctx)
	local b, s = ctx.to, ctx.s
	local g = groundOf(ctx, b)
	local rings = {}
	for k = 1, 5 do
		local tint = if k % 2 == 0 then rgb(210, 225, 255) else rgb(245, 248, 255)
		rings[k] = makeSet(ctx, 7, "Block", tint)
	end
	local base = anchor(ctx, CFrame.new(g), Vector3.new(2, 0.3, 2) * s)
	local dust = makeEmitter(base, rgb(220, 230, 255), {
		texture = TEX_SMOKE,
		size = 0.8 * s,
		sizeEnd = 1.8 * s,
		alpha = 0.5,
		speed = 5 * s,
		spread = 20,
		life = 0.6,
		rate = 25,
		rot = 300,
	})
	animate(1.25, function(t, el)
		local grow = backOut(window(t, 0, 0.2))
		local fade = window(t, 0.75, 1)
		for k, ring in rings do
			local y = (k - 0.5) * 0.95 * s * grow
			local r = (0.6 + 0.5 * k) * s * grow + 0.05
			local sway = Vector3.new(math.sin(el * 5 + k) * 0.25, 0, math.cos(el * 4 + k) * 0.25)
				* s
			local cf = CFrame.new(g + UP * y + sway)
				* CFrame.Angles(0, el * (11 + k * 2), 0)
				* HORIZ
			placeArc(ring, cf, r, 0.14 * s, 0, TAU * 0.8)
			setT(ring, 0.3 + 0.7 * fade)
		end
	end)
	dust.Enabled = false
end

-- (Em si mesmo) Linhas de vento (rastros brancos) passando em curva pelo atacante.
FX.voador_vento = function(ctx: Ctx)
	local a, s = ctx.from, ctx.s
	local fwd = flatDir(a, ctx.to)
	local side = fwd:Cross(UP).Unit
	local streaks = {}
	local heights = {}
	for i = 1, 6 do
		streaks[i] =
			makePart(ctx, "Block", Vector3.one * 0.1, WHITE, CFrame.new(a - fwd * 4 * s), 1)
		addTrail(streaks[i], WHITE, 0.22 * s, 0.25, rgb(200, 220, 255))
		heights[i] = rand(-0.9, 1.2) * s
	end
	burst(ctx, groundOf(ctx, a), rgb(220, 230, 255), 10, {
		texture = TEX_SMOKE,
		size = 0.8 * s,
		sizeEnd = 1.6 * s,
		alpha = 0.5,
		speed = 5 * s,
		spread = 80,
		life = 0.5,
	})
	animate(1.15, function(t)
		for i, streak in streaks do
			local d = (i - 1) * 0.08
			local lt = window(t, d, d + 0.45)
			local sign = if i % 2 == 0 then 1 else -1
			local along = (-4 + 8 * lt) * s
			local out = (1.2 + 0.9 * math.sin(lt * math.pi)) * s * sign
			local y = heights[i] + math.sin(lt * TAU + i) * 0.4 * s
			streak.CFrame = CFrame.new(a + fwd * along + side * out + UP * y)
			local trail = streak:FindFirstChildOfClass("Trail")
			if trail ~= nil then
				trail.Enabled = lt > 0 and lt < 1
			end
		end
	end)
end

-- Psíquico ------------------------------------------------------------------------------------

-- Três anéis rosa girando que viajam do atacante ao alvo, cada um com um pulso de luz.
FX.psiquico_pulso = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local rot = safeLook(a, b).Rotation
	local tints = { rgb(255, 110, 190), rgb(255, 160, 220), rgb(230, 90, 200) }
	local rings = {}
	local arrived = {}
	for i = 1, 3 do
		rings[i] = makeSet(ctx, 10, "Block", tints[i])
		arrived[i] = false
	end
	animate(0.95, function(t, el)
		for i, ring in rings do
			local d = (i - 1) * 0.15
			local lt = window(t, d, d + 0.5)
			local r = (0.9 + 0.15 * math.sin(el * 20 + i)) * s
			placeArc(ring, rot * CFrame.Angles(0, 0, el * 6 + i) + a:Lerp(b, lt), r, 0.18 * s)
			setT(ring, if lt <= 0 or lt >= 1 then 1 else 0.05)
			if lt >= 1 and not arrived[i] then
				arrived[i] = true
				flash(ctx, b, tints[i], 0.8 * s, 3 * s, 0.25, 0.2)
			end
		end
	end)
	burst(ctx, b, rgb(255, 150, 210), 12, { size = 0.4 * s, speed = 6 * s, life = 0.4 })
end

-- Feixe ondulado multicor: três beams (rosa/roxo/azul) curvando em ondas até o alvo.
FX.psiquico_onda = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local dist = (b - a).Magnitude
	local fwd, side, up = basis(a, b)
	local colors = { rgb(255, 110, 190), rgb(170, 90, 255), rgb(90, 170, 255) }
	local beams = {}
	local ends = {}
	for k = 1, 3 do
		local th = (k - 1) * TAU / 3
		local axis = side * math.cos(th) + up * math.sin(th)
		local beam, at0, at1 = makeBeam(ctx, a, a, colors[k], colors[(k % 3) + 1], 0.5 * s, 0.7 * s)
		beam.Segments = 24
		at0.WorldCFrame = CFrame.fromMatrix(a, axis, fwd)
		at1.WorldCFrame = CFrame.fromMatrix(a, axis, fwd)
		beams[k] = beam
		ends[k] = at1
	end
	local hit = anchor(ctx, CFrame.new(b))
	addLight(hit, rgb(220, 120, 255), 4, 12 * s, 0.9)
	local amp = math.min(dist * 0.25, 3 * s)
	local hitDone = false
	animate(1.0, function(t, el)
		local reach = window(t, 0, 0.15)
		for k, beam in beams do
			local phase = el * 14 + k * 2.1
			ends[k].WorldPosition = a:Lerp(b, reach)
			beam.CurveSize0 = amp * math.sin(phase)
			beam.CurveSize1 = amp * math.cos(phase)
			local w = (0.5 + 0.2 * math.sin(el * 25 + k)) * s
			beam.Width0 = w
			beam.Width1 = w * 1.3
			beam.Transparency = NumberSequence.new(0.1 + 0.9 * window(t, 0.8, 1))
		end
		if reach >= 1 and not hitDone then
			hitDone = true
			for k = 1, 3 do
				burst(ctx, b, colors[k], 8, { size = 0.45 * s, speed = 8 * s, life = 0.5 })
			end
			flash(ctx, b, rgb(240, 180, 255), 1 * s, 3.5 * s, 0.3, 0.3)
		end
	end)
end

-- (Em si mesmo) Painel hexagonal rosa translúcido na frente do atacante.
FX.psiquico_barreira = function(ctx: Ctx)
	local a, s = ctx.from, ctx.s
	local fwd = flatDir(a, ctx.to)
	local center = a + fwd * 1.9 * s
	local cf = CFrame.lookAt(center, center + fwd)
	local edges = makeSet(ctx, 6, "Block", rgb(255, 120, 200))
	local fills = makeSet(ctx, 3, "Block", rgb(255, 160, 215), Enum.Material.Glass)
	local holder = anchor(ctx, cf, Vector3.new(2.5, 2.5, 0.1) * s)
	local shimmer = makeEmitter(
		holder,
		rgb(255, 190, 230),
		{ size = 0.3 * s, speed = 0.5, life = 0.6, rate = 25 }
	)
	addLight(holder, rgb(255, 130, 200), 3, 10 * s, 1.1)
	animate(1.35, function(t, el)
		local R = 2.3 * s * backOut(window(t, 0, 0.25)) + 0.01
		local fade = window(t, 0.8, 1)
		local verts = {}
		for i = 0, 5 do
			local th = i * math.pi / 3
			verts[i + 1] = cf:PointToWorldSpace(Vector3.new(math.cos(th) * R, math.sin(th) * R, 0))
		end
		for i, edge in edges do
			place(edge, verts[i], verts[i % 6 + 1], 0.16 * s)
			edge.Transparency = fade
		end
		local pulse = 0.08 * math.sin(el * 12)
		for i, fill in fills do
			fill.Size = Vector3.new(R, R * math.sqrt(3), 0.05 * s)
			fill.CFrame = cf * CFrame.Angles(0, 0, (i - 1) * math.pi / 3)
			fill.Transparency = math.min(1, 0.78 + pulse + 0.22 * fade)
		end
	end)
	shimmer.Enabled = false
end

-- Inseto --------------------------------------------------------------------------------------

-- Agulha verde-limão fina voando reta e rápida; anelzinho no ponto da picada.
FX.inseto_picada = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local fwd = basis(a, b)
	local needle = makePart(
		ctx,
		"Cylinder",
		Vector3.new(1.8, 0.1, 0.1) * s,
		rgb(195, 255, 60),
		safeLook(a, b) * CYL
	)
	addTrail(needle, rgb(210, 255, 120), 0.12 * s, 0.12)
	fly(needle, a, b - fwd * 0.6 * s, 0.22, { face = true, offset = CYL })
	needle.Transparency = 1
	local ring = makeSet(ctx, 8, "Block", rgb(200, 255, 90))
	local face = safeLook(b, a).Rotation + (b - fwd * 0.7 * s)
	burst(ctx, b, rgb(220, 255, 120), 8, { size = 0.3 * s, speed = 7 * s, life = 0.3 })
	animate(0.3, function(t)
		placeArc(ring, face, (0.3 + 1.2 * t) * s, 0.08 * s)
		setT(ring, t)
	end)
end

-- Enxame de insetinhos (pontos escuros e verdes) voando em nuvem e rodeando o alvo.
FX.inseto_enxame = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local bugs = {}
	local params = {}
	for i = 1, 18 do
		local tint = if i % 3 == 0 then rgb(170, 210, 60) else rgb(45, 55, 25)
		bugs[i] = makePart(
			ctx,
			"Ball",
			Vector3.one * 0.22 * s,
			tint,
			CFrame.new(a),
			0,
			Enum.Material.SmoothPlastic
		)
		params[i] = { w = rand(6, 11), phi = rand(0, TAU), r = rand(0.5, 1.3) * s }
	end
	animate(1.15, function(t, el)
		local travel = easeOut(window(t, 0, 0.6))
		local center = arcPoint(a, b, 1.6 * s, travel)
		local tight = 1 - 0.4 * window(t, 0.6, 0.85)
		local disperse = window(t, 0.85, 1)
		for i, bug in bugs do
			local p = params[i]
			local r = p.r * tight * (1 + 2 * disperse)
			local off = Vector3.new(
				math.cos(el * p.w + p.phi) * r,
				math.sin(el * p.w * 1.3 + p.phi) * r * 0.6,
				math.sin(el * p.w + p.phi) * r
			)
			local jitter = Vector3.new(rand(-1, 1), rand(-1, 1), rand(-1, 1)) * 0.06 * s
			bug.CFrame = CFrame.new(center + off + jitter)
			bug.Transparency = disperse
		end
	end)
end

-- Teia branca (fios radiais + anéis poligonais) que se abre na frente do alvo.
FX.inseto_teia = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local fwd = basis(a, b)
	local silk = rgb(245, 245, 245)
	local glob = makePart(ctx, "Ball", Vector3.one * 0.4 * s, silk, CFrame.new(a))
	local thread = makePart(ctx, "Block", Vector3.one * 0.05, silk, CFrame.new(a), 0.3)
	flyPath(a, b - fwd * 1 * s, 0.25, { height = 0.6 * s }, function(cf)
		glob.CFrame = cf
		place(thread, a, cf.Position, 0.05 * s)
	end)
	glob.Transparency = 1
	tween(thread, 0.2, { Transparency = 1 })
	local center = b - fwd * 1 * s
	local cf = CFrame.lookAt(center, center + fwd)
	local radial = makeSet(ctx, 6, "Block", silk)
	local ring1 = makeSet(ctx, 6, "Block", silk)
	local ring2 = makeSet(ctx, 6, "Block", silk)
	local function vert(i: number, r: number): Vector3
		local th = i * math.pi / 3 + 0.3
		return cf:PointToWorldSpace(Vector3.new(math.cos(th) * r, math.sin(th) * r - (r * 0.05), 0))
	end
	animate(1.05, function(t)
		local R = 2.4 * s * backOut(window(t, 0, 0.22)) + 0.01
		local fade = window(t, 0.75, 1)
		for i = 1, 6 do
			place(radial[i], center, vert(i, R), 0.07 * s)
			place(ring1[i], vert(i, R * 0.42), vert(i + 1, R * 0.42), 0.06 * s)
			place(ring2[i], vert(i, R * 0.82), vert(i + 1, R * 0.82), 0.06 * s)
		end
		setT(radial, 0.05 + 0.95 * fade)
		setT(ring1, 0.1 + 0.9 * fade)
		setT(ring2, 0.1 + 0.9 * fade)
	end)
end

-- Pedra ---------------------------------------------------------------------------------------

-- Uma pedra irregular (dois blocos cinza) girando em arco até o alvo; poeira e cacos.
FX.pedra_pedrada = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local grey = rgb(130, 125, 118)
	local pieces: { Piece } = {
		{
			part = makePart(
				ctx,
				"Block",
				Vector3.new(1.1, 0.9, 1) * s,
				grey,
				CFrame.new(a),
				0,
				Enum.Material.Slate
			),
			offset = CFrame.new(),
		},
		{
			part = makePart(
				ctx,
				"Block",
				Vector3.new(0.8, 0.75, 0.7) * s,
				rgb(110, 105, 100),
				CFrame.new(a),
				0,
				Enum.Material.Slate
			),
			offset = CFrame.new(0.25 * s, 0.2 * s, -0.1 * s) * CFrame.Angles(0.6, 0.4, 0.9),
		},
	}
	flyPath(a, b, 0.55, { height = 3.5 * s, spin = Vector3.new(7, 4, 2) }, function(cf)
		moveGroup(pieces, cf)
	end)
	setT(groupParts(pieces), 1)
	burst(ctx, b, rgb(150, 145, 135), 14, {
		texture = TEX_SMOKE,
		size = 1 * s,
		sizeEnd = 2.2 * s,
		alpha = 0.3,
		speed = 5 * s,
		life = 0.6,
		light = 0,
	})
	local chips = makeSet(ctx, 4, "Block", grey, Enum.Material.Slate)
	local vels = {}
	for i, chip in chips do
		chip.Size = Vector3.one * rand(0.25, 0.4) * s
		chip.Transparency = 0
		vels[i] = Vector3.new(rand(-6, 6), rand(5, 9), rand(-6, 6)) * s
	end
	animate(0.6, function(t, el)
		for i, chip in chips do
			chip.CFrame = CFrame.new(b + vels[i] * el - UP * 15 * s * el * el)
				* CFrame.Angles(el * 9, el * 6, 0)
			chip.Transparency = window(t, 0.6, 1)
		end
	end)
end

-- Várias pedras caindo do alto sobre o alvo (com sombra antes), poeira ao bater.
FX.pedra_desabamento = function(ctx: Ctx)
	local b, s = ctx.to, ctx.s
	local g = groundOf(ctx, b)
	for i = 1, 6 do
		task.delay((i - 1) * 0.1, function()
			local off = Vector3.new(rand(-1.6, 1.6), 0, rand(-1.6, 1.6)) * s
			local size = rand(0.9, 1.6) * s
			local landing = g + off + UP * size * 0.5
			local shadow = makePart(
				ctx,
				"Cylinder",
				Vector3.new(0.05, 0.4, 0.4) * s,
				rgb(30, 25, 20),
				CFrame.new(g + off + UP * 0.03 * s) * FLAT,
				0.5,
				Enum.Material.SmoothPlastic
			)
			tween(shadow, 0.4, { Size = Vector3.new(0.05 * s, size * 1.3, size * 1.3) })
			local rock = makePart(
				ctx,
				"Block",
				Vector3.new(size, size * 0.85, size * 0.95),
				rgb(rand(115, 150), rand(108, 135), rand(95, 120)),
				CFrame.new(landing + UP * 18 * s)
					* CFrame.Angles(rand(0, 3), rand(0, 3), rand(0, 3)),
				0,
				Enum.Material.Slate
			)
			local top = landing + UP * 18 * s
			local rot = rock.CFrame.Rotation
			animate(0.4, function(t, el)
				rock.CFrame = CFrame.new(top:Lerp(landing, easeIn(t)))
					* rot
					* CFrame.Angles(el * 4, 0, el * 3)
			end)
			burst(ctx, landing, rgb(165, 150, 130), 8, {
				texture = TEX_SMOKE,
				size = 0.9 * s,
				sizeEnd = 2 * s,
				alpha = 0.3,
				speed = 5 * s,
				spread = 70,
				life = 0.5,
				light = 0,
			})
			shadow.Transparency = 1
			tween(rock, 0.35, { Transparency = 1, Size = rock.Size * 0.6 }, nil, nil, 0.25)
		end)
	end
	task.wait(1)
	shockwave(ctx, g, rgb(150, 135, 110), 2 * s, 7 * s, 0.4, 0.4)
end

-- (Em si mesmo) Placas de pedra brotando do chão em volta do atacante.
FX.pedra_casca = function(ctx: Ctx)
	local a, s = ctx.from, ctx.s
	local g = groundOf(ctx, a)
	local slabs = makeSet(ctx, 6, "Block", rgb(140, 125, 105), Enum.Material.Slate)
	local h = 2.4 * s
	burst(ctx, g, rgb(170, 150, 120), 14, {
		texture = TEX_SMOKE,
		size = 1 * s,
		sizeEnd = 2.2 * s,
		alpha = 0.35,
		speed = 6 * s,
		spread = 80,
		life = 0.5,
		light = 0,
	})
	animate(1.3, function(t)
		local rise = backOut(window(t, 0, 0.3))
		local sink = easeIn(window(t, 0.8, 1))
		for i, slab in slabs do
			local th = i * TAU / 6
			slab.Size = Vector3.new(0.35 * s, h, 1.5 * s)
			slab.CFrame = CFrame.new(g)
				* CFrame.Angles(0, -th, 0)
				* CFrame.new(1.7 * s, 0, 0)
				* CFrame.Angles(0, 0, math.rad(18))
				* CFrame.new(0, h / 2 - h * (1 - rise) - h * sink, 0)
			slab.Transparency = if rise <= 0 then 1 else 0.6 * sink
		end
	end)
end

-- Fantasma ------------------------------------------------------------------------------------

-- Mão roxa translúcida (palma + dedos) flutuando ondulante até o alvo.
FX.fantasma_toque = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local fwd, side = basis(a, b)
	local tint = rgb(175, 125, 235)
	local pieces: { Piece } = {}
	local function add(size: Vector3, offset: CFrame)
		local part = makePart(ctx, "Sphere", size * s, tint, CFrame.new(a), 0.45)
		table.insert(pieces, { part = part, offset = offset })
	end
	add(Vector3.new(1.1, 1.3, 0.4), CFrame.new())
	for k = 1, 4 do
		add(Vector3.new(0.22, 0.75, 0.22), CFrame.new((k - 2.5) * 0.26 * s, 0.85 * s, 0))
	end
	add(Vector3.new(0.22, 0.6, 0.22), CFrame.new(0.62 * s, 0.05 * s, 0) * CFrame.Angles(0, 0, -0.7))
	local wisps = makeEmitter(pieces[1].part, rgb(160, 110, 220), {
		texture = TEX_SMOKE,
		size = 0.6 * s,
		sizeEnd = 1.2 * s,
		alpha = 0.5,
		speed = 0.6 * s,
		life = 0.5,
		rate = 20,
	})
	local stop = b - fwd * 1 * s
	animate(0.9, function(t, el)
		local e = 0.5 - math.cos(t * math.pi) / 2
		local pos = a:Lerp(stop, e)
			+ UP * math.sin(el * 7) * 0.35 * s
			+ side * math.sin(el * 4) * 0.4 * s
		local cf = CFrame.fromMatrix(pos, side, UP) * CFrame.Angles(0, 0, math.sin(el * 6) * 0.2)
		moveGroup(pieces, cf)
		setT(groupParts(pieces), 0.45 + 0.55 * window(t, 0.8, 1))
	end)
	wisps.Enabled = false
	burst(ctx, b, rgb(170, 120, 240), 14, { size = 0.5 * s, speed = 5 * s, life = 0.5 })
	flash(ctx, b, rgb(150, 100, 220), 0.8 * s, 3 * s, 0.3, 0.5)
end

-- Esfera roxo-escura com luas girando, viaja e explode numa casca de energia.
FX.fantasma_orbe = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local core = makePart(ctx, "Ball", Vector3.one * 1.2 * s, rgb(60, 20, 95), CFrame.new(a))
	local shell = makePart(
		ctx,
		"Ball",
		Vector3.one * 2 * s,
		rgb(140, 90, 210),
		CFrame.new(a),
		0,
		Enum.Material.ForceField
	)
	local moons = makeSet(ctx, 4, "Ball", rgb(190, 150, 255))
	local swirl = makeEmitter(core, rgb(150, 100, 230), {
		size = 0.35 * s,
		speed = 1.5 * s,
		life = 0.4,
		rate = 30,
		rot = 400,
	})
	addLight(core, rgb(140, 80, 220), 3, 10 * s)
	flyPath(a, b, 0.65, { height = 1 * s }, function(cf, _, el)
		core.CFrame = cf
		shell.CFrame = cf
		for i, moon in moons do
			local ang = el * 9 + i * TAU / 4
			moon.Size = Vector3.one * 0.25 * s
			moon.CFrame = cf
				* CFrame.Angles(i * 0.7, 0, 0)
				* CFrame.new(math.cos(ang) * 1.3 * s, 0, math.sin(ang) * 1.3 * s)
			moon.Transparency = 0
		end
	end)
	swirl.Enabled = false
	setT(moons, 1)
	core.Transparency = 1
	tween(shell, 0.4, { Size = Vector3.one * 7 * s, Transparency = 1 })
	flash(ctx, b, rgb(90, 40, 140), 1.5 * s, 5 * s, 0.35, 0)
	burst(ctx, b, rgb(80, 40, 110), 14, {
		texture = TEX_SMOKE,
		size = 1.4 * s,
		sizeEnd = 2.8 * s,
		alpha = 0.3,
		speed = 7 * s,
		life = 0.6,
		light = 0,
	})
	burst(ctx, b, rgb(190, 140, 255), 20, { size = 0.45 * s, speed = 12 * s, life = 0.5 })
	task.wait(0.5)
end

-- (Em si mesmo) Névoa verde-espectral espiralando para dentro do atacante; "+" de cura.
FX.fantasma_ecto = function(ctx: Ctx)
	local a, s = ctx.from, ctx.s
	local green = rgb(120, 255, 170)
	local wisps = {}
	local params = {}
	for i = 1, 10 do
		wisps[i] = makePart(ctx, "Ball", Vector3.one * 0.35 * s, green, CFrame.new(a), 1)
		addTrail(wisps[i], green, 0.3 * s, 0.3, rgb(80, 200, 150))
		params[i] = { phi = i * TAU / 10, y = rand(-1, 2.5) * s }
	end
	animate(0.95, function(t)
		for i, wisp in wisps do
			local d = (i - 1) * 0.03
			local lt = easeIn(window(t, d, d + 0.7))
			local p = params[i]
			local ang = p.phi + lt * 3 * math.pi
			local r = 4 * s * (1 - lt)
			wisp.CFrame =
				CFrame.new(a + Vector3.new(math.cos(ang) * r, p.y * (1 - lt), math.sin(ang) * r))
			wisp.Transparency = if lt >= 1 then 1 else 0.3
		end
	end)
	flash(ctx, a, green, 2.4 * s, 4 * s, 0.4, 0.5)
	burst(
		ctx,
		a,
		green,
		16,
		{ size = 0.4 * s, speed = 4 * s, gravity = 4 * s, life = 0.6, box = 2 * s }
	)
	local plusH = makePart(
		ctx,
		"Block",
		Vector3.new(0.9, 0.25, 0.25) * s,
		green,
		CFrame.new(a + UP * 1.8 * s)
	)
	local plusV = makePart(
		ctx,
		"Block",
		Vector3.new(0.25, 0.9, 0.25) * s,
		green,
		CFrame.new(a + UP * 1.8 * s)
	)
	for _, p in { plusH, plusV } do
		tween(p, 0.6, { CFrame = p.CFrame + UP * 1.4 * s, Transparency = 1 })
	end
	task.wait(0.6)
end

-- Dragão --------------------------------------------------------------------------------------

-- 3 riscos de garra neon roxos rasgando na frente do alvo, em sequência.
FX.dragao_arranhao = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local fwd, side = basis(a, b)
	local center = b - fwd * 0.9 * s
	local cf = CFrame.fromMatrix(center, side, UP)
	local glow = makeSet(ctx, 3, "Block", rgb(170, 80, 255))
	local core = makeSet(ctx, 3, "Block", rgb(235, 215, 255))
	animate(0.7, function(t)
		local fade = window(t, 0.45, 1)
		for k = 1, 3 do
			local d = (k - 1) * 0.07
			local grow = easeOut(window(t, d, d + 0.16))
			local p0 = cf:PointToWorldSpace(Vector3.new(-1.1 + 0.6 * (k - 1), 1.3, 0) * s)
			local p1 = cf:PointToWorldSpace(Vector3.new(0.3 + 0.6 * (k - 1), -1.3, 0) * s)
			local tip = p0:Lerp(p1, grow)
			place(glow[k], p0, tip, 0.22 * s * (1 - 0.6 * fade))
			place(core[k], p0, tip, 0.08 * s)
			glow[k].Transparency = if grow <= 0 then 1 else 0.3 + 0.7 * fade
			core[k].Transparency = if grow <= 0 then 1 else fade
		end
	end)
	burst(ctx, center, rgb(190, 120, 255), 12, { size = 0.35 * s, speed = 8 * s, life = 0.35 })
end

-- Cone de chama azul-violeta (beam que abre) do atacante até o alvo.
FX.dragao_sopro = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local dist = (b - a).Magnitude
	local outer, _, at1 =
		makeBeam(ctx, a, a, rgb(90, 110, 255), rgb(190, 80, 255), 0.5 * s, 4.2 * s, TEX_FIRE)
	outer.TextureSpeed = 3
	outer.Transparency = NumberSequence.new(0.2)
	local inner, _, at1b =
		makeBeam(ctx, a, a, rgb(220, 225, 255), rgb(150, 120, 255), 0.25 * s, 2 * s, TEX_FIRE)
	inner.TextureSpeed = 4.5
	local nozzle = anchor(ctx, safeLook(a, b))
	local flames = makeEmitter(nozzle, rgb(120, 130, 255), {
		texture = TEX_FIRE,
		size = 1 * s,
		sizeEnd = 3.2 * s,
		speed = dist / 0.4,
		spread = 20,
		life = 0.4,
		rate = 70,
		dir = Enum.NormalId.Front,
		color2 = rgb(200, 80, 255),
	})
	local hit = anchor(ctx, CFrame.new(b), Vector3.one * 2 * s)
	local engulf = makeEmitter(hit, rgb(140, 110, 255), {
		texture = TEX_FIRE,
		size = 2 * s,
		sizeEnd = 0.5 * s,
		speed = 3 * s,
		life = 0.5,
		gravity = 8 * s,
		rate = 0,
		color2 = rgb(210, 90, 255),
	})
	addLight(hit, rgb(140, 100, 255), 6, 16 * s, 1.0)
	animate(1.05, function(t)
		local reach = easeOut(window(t, 0, 0.22))
		at1.WorldPosition = a:Lerp(b, reach)
		at1b.WorldPosition = a:Lerp(b, reach)
		if reach >= 1 then
			engulf.Rate = 40
		end
	end)
	flames.Enabled = false
	engulf.Enabled = false
	fadeBeam(outer, 0.2, 0.25)
	fadeBeam(inner, 0.1, 0.2)
end

-- (Em si mesmo) Espiral de escamas brilhantes (roxas e douradas) subindo em volta do atacante.
FX.dragao_danca = function(ctx: Ctx)
	local a, s = ctx.from, ctx.s
	local g = groundOf(ctx, a)
	local scales = {}
	for i = 1, 14 do
		local tint = if i % 2 == 0 then rgb(255, 215, 120) else rgb(150, 100, 255)
		scales[i] =
			makePart(ctx, "Block", Vector3.new(0.08, 0.48, 0.48) * s, tint, CFrame.new(g), 1)
	end
	local base = anchor(ctx, CFrame.new(g), Vector3.new(2.5, 0.2, 2.5) * s)
	local shimmer = makeEmitter(base, rgb(180, 140, 255), {
		size = 0.35 * s,
		speed = 5 * s,
		spread = 10,
		life = 0.8,
		rate = 20,
		color2 = rgb(255, 220, 140),
	})
	addLight(base, rgb(150, 110, 255), 3, 12 * s, 1.0)
	animate(1.3, function(t, el)
		for i, scale in scales do
			local d = (i - 1) * 0.035
			local lt = window(t, d, d + 0.7)
			local ang = i * TAU / 7 + lt * 4 * math.pi
			local r = (1.8 - 0.4 * lt) * s
			local pos = g + Vector3.new(math.cos(ang) * r, lt * 5 * s, math.sin(ang) * r)
			scale.CFrame = CFrame.new(pos)
				* CFrame.Angles(0, -ang, 0)
				* CFrame.Angles(math.pi / 4 + el * 3, 0, 0)
			scale.Transparency = if lt <= 0 or lt >= 1 then 1 else 0.6 * window(lt, 0.7, 1)
		end
	end)
	shimmer.Enabled = false
end

-- Sombrio -------------------------------------------------------------------------------------

-- Duas fileiras de dentes (pares de cunhas) fechando no alvo como uma mordida.
FX.sombrio_dentada = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local toward = flatDir(b, a)
	local w, h, th = 0.3 * s, 0.9 * s, 0.22 * s
	local teeth: { { up: boolean, frame: CFrame, a: BasePart, b: BasePart } } = {}
	for row = 1, 2 do
		local isUpper = row == 1
		for j = 1, 5 do
			local deg = -55 + 27.5 * (j - 1) + (if isUpper then 13.75 else 0)
			local dir = CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(toward)
			local p = b + dir * 1.5 * s
			local frame = CFrame.fromMatrix(p, dir, UP)
			local tint = rgb(240, 236, 245)
			local wa = makePart(ctx, "Wedge", Vector3.new(th, h, w), tint, frame, 1)
			local wb = makePart(ctx, "Wedge", Vector3.new(th, h, w), tint, frame, 1)
			table.insert(teeth, { up = isUpper, frame = frame, a = wa, b = wb })
		end
	end
	local bitten = false
	animate(0.95, function(t)
		local close = easeIn(window(t, 0.1, 0.32))
		local ofs = (2.3 - 1.95 * close) * s
		local fade = window(t, 0.7, 1)
		for _, tooth in teeth do
			local T = if tooth.up
				then tooth.frame * CFrame.new(0, ofs, 0) * CFrame.Angles(0, 0, math.pi)
				else tooth.frame * CFrame.new(0, -ofs, 0)
			tooth.a.CFrame = T * CFrame.new(0, 0, -w / 2)
			tooth.b.CFrame = T * CFrame.new(0, 0, w / 2) * CFrame.Angles(0, math.pi, 0)
			tooth.a.Transparency = math.max(1 - window(t, 0, 0.1), fade)
			tooth.b.Transparency = tooth.a.Transparency
		end
		if close >= 1 and not bitten then
			bitten = true
			burst(ctx, b, rgb(55, 35, 75), 14, {
				texture = TEX_SMOKE,
				size = 1.2 * s,
				sizeEnd = 2.4 * s,
				alpha = 0.3,
				speed = 4 * s,
				life = 0.5,
				light = 0,
			})
			burst(ctx, b, rgb(170, 120, 220), 8, { size = 0.35 * s, speed = 8 * s, life = 0.3 })
		end
	end)
end

-- Lâmina escura em meia-lua (arco afinando nas pontas) voando até o alvo e cortando.
FX.sombrio_rasgo = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local fwd, side = basis(a, b)
	local n = 9
	local blade = makeSet(ctx, n, "Block", rgb(55, 25, 85))
	local edge = makeSet(ctx, n, "Block", rgb(170, 100, 240))
	local R = 1.7 * s
	local function shape(center: Vector3, roll: number)
		local cf = CFrame.fromMatrix(center - fwd * R * 0.6, side, fwd) * CFrame.Angles(0, roll, 0)
		placeArc(blade, cf, R, 0.3 * s, math.rad(15), math.rad(165))
		placeArc(edge, cf, R * 1.08, 0.1 * s, math.rad(20), math.rad(160))
		for i = 1, n do
			local taper = 0.3 + 0.7 * math.sin(math.pi * (i - 0.5) / n)
			local bs = blade[i].Size
			blade[i].Size = Vector3.new(bs.X * taper, bs.Y * taper, bs.Z)
		end
	end
	setT(blade, 0)
	setT(edge, 0.1)
	animate(0.45, function(t)
		shape(a:Lerp(b, easeIn(t)), 0.45)
	end)
	setT(blade, 1)
	setT(edge, 1)
	local cut = makePart(ctx, "Block", Vector3.one * 0.1, rgb(140, 70, 210), CFrame.new(b))
	local p0 = b - fwd * 0.8 * s + side * 2 * s + UP * 1.6 * s
	local p1 = b - fwd * 0.8 * s - side * 2 * s - UP * 1.6 * s
	burst(ctx, b, rgb(45, 25, 60), 12, {
		texture = TEX_SMOKE,
		size = 1 * s,
		sizeEnd = 2.2 * s,
		alpha = 0.3,
		speed = 4 * s,
		life = 0.5,
		light = 0,
	})
	burst(ctx, b, rgb(180, 110, 255), 14, { size = 0.4 * s, speed = 10 * s, life = 0.4 })
	animate(0.45, function(t)
		place(cut, p0, p0:Lerp(p1, easeOut(window(t, 0, 0.3))), 0.2 * s * (1 - t) + 0.02)
		cut.Transparency = window(t, 0.4, 1)
	end)
end

-- Risadinha: símbolos escuros ("x" e "!") girando sobre a cabeça do alvo.
FX.sombrio_provocacao = function(ctx: Ctx)
	local b, s = ctx.to, ctx.s
	local dark = rgb(70, 40, 95)
	local symbols: { { Piece } } = {}
	for i = 1, 6 do
		local pieces: { Piece } = {}
		if i % 2 == 1 then
			for k = 0, 1 do
				table.insert(pieces, {
					part = makePart(
						ctx,
						"Block",
						Vector3.new(0.14, 0.7, 0.14) * s,
						dark,
						CFrame.new(b),
						1
					),
					offset = CFrame.Angles(0, 0, (if k == 0 then 1 else -1) * math.pi / 4),
				})
			end
		else
			table.insert(pieces, {
				part = makePart(
					ctx,
					"Block",
					Vector3.new(0.16, 0.55, 0.16) * s,
					dark,
					CFrame.new(b),
					1
				),
				offset = CFrame.new(0, 0.15 * s, 0),
			})
			table.insert(pieces, {
				part = makePart(ctx, "Ball", Vector3.one * 0.2 * s, dark, CFrame.new(b), 1),
				offset = CFrame.new(0, -0.3 * s, 0),
			})
		end
		symbols[i] = pieces
	end
	local holder = anchor(ctx, CFrame.new(b + UP * 1.5 * s), Vector3.new(2, 0.5, 2) * s)
	local wisps = makeEmitter(holder, rgb(60, 35, 80), {
		texture = TEX_SMOKE,
		size = 0.8 * s,
		sizeEnd = 1.6 * s,
		alpha = 0.4,
		speed = 1.5 * s,
		spread = 20,
		life = 0.7,
		rate = 15,
		light = 0,
	})
	animate(1.3, function(t, el)
		local appear = backOut(window(t, 0, 0.2))
		local fade = window(t, 0.8, 1)
		for i, pieces in symbols do
			local ang = el * 4 + i * TAU / 6
			local r = 1.5 * s * appear
			local bob = math.sin(el * 10 + i * 1.7) * 0.2 * s
			local pos = b + Vector3.new(math.cos(ang) * r, 2.2 * s + bob, math.sin(ang) * r)
			local cf = CFrame.new(pos) * CFrame.Angles(0, el * 8 + i, math.sin(el * 12 + i) * 0.3)
			moveGroup(pieces, cf)
			setT(groupParts(pieces), math.max(fade, 1 - window(t, 0, 0.1)))
		end
	end)
	wisps.Enabled = false
end

-- Metal ---------------------------------------------------------------------------------------

-- Bloco prateado que avança acelerando e solta faíscas laranja no impacto.
FX.metal_martelada = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local fwd = basis(a, b)
	local block = makePart(
		ctx,
		"Block",
		Vector3.one * 1.6 * s,
		rgb(195, 200, 215),
		safeLook(a, b),
		0,
		Enum.Material.DiamondPlate
	)
	block.Reflectance = 0.3
	addTrail(block, rgb(230, 235, 245), 1.2 * s, 0.15)
	local stop = b - fwd * 1.4 * s
	fly(block, a, stop, 0.3, { face = true, ease = "in", height = 0.6 * s })
	burst(ctx, b - fwd * 0.6 * s, rgb(255, 210, 120), 30, {
		size = 0.25 * s,
		speed = 16 * s,
		gravity = -40 * s,
		life = 0.5,
		color2 = rgb(255, 140, 40),
		spread = 70,
	})
	flash(ctx, b - fwd * 0.6 * s, WHITE, 0.8 * s, 3 * s, 0.2)
	tween(block, 0.35, { CFrame = block.CFrame - fwd * 1 * s, Transparency = 1 })
	task.wait(0.4)
end

-- Carga branca, depois feixe prateado ofuscante que afina + clarão branco no alvo.
FX.metal_disparo = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local charge = makePart(ctx, "Ball", Vector3.one * 0.2 * s, WHITE, CFrame.new(a), 0)
	tween(charge, 0.2, { Size = Vector3.one * 1.6 * s })
	task.wait(0.2)
	local core = makePart(ctx, "Cylinder", Vector3.one * 0.1, rgb(240, 244, 255), CFrame.new(a), 0)
	local outer =
		makePart(ctx, "Cylinder", Vector3.one * 0.1, rgb(185, 195, 215), CFrame.new(a), 0.6)
	local hit = anchor(ctx, CFrame.new(b))
	addLight(hit, WHITE, 12, 30 * s, 0.6)
	flash(ctx, b, WHITE, 1.5 * s, 7 * s, 0.4, 0)
	flash(ctx, a, WHITE, 1.2 * s, 3 * s, 0.25, 0)
	tween(charge, 0.2, { Transparency = 1 })
	burst(ctx, b, rgb(220, 230, 255), 18, { size = 0.4 * s, speed = 14 * s, life = 0.4 })
	animate(0.75, function(t, el)
		local thin = 1 - 0.75 * t
		local flick = 1 + 0.15 * math.sin(el * 70)
		placeCyl(core, a, b, 0.9 * s * thin * flick)
		placeCyl(outer, a, b, 1.7 * s * thin)
		core.Transparency = window(t, 0.7, 1)
		outer.Transparency = 0.6 + 0.4 * window(t, 0.5, 1)
	end)
end

-- (Em si mesmo) Placas metálicas que voam de longe e encaixam em volta do atacante.
FX.metal_blindagem = function(ctx: Ctx)
	local a, s = ctx.from, ctx.s
	local plates = makeSet(ctx, 6, "Block", rgb(205, 210, 222), Enum.Material.Metal)
	for _, plate in plates do
		plate.Reflectance = 0.45
	end
	local snapped = false
	animate(1.4, function(t)
		local inward = backOut(window(t, 0, 0.35))
		local fade = window(t, 0.8, 1)
		local r = (5 - 3.4 * inward) * s
		for i, plate in plates do
			local th = i * TAU / 6 + (1 - inward) * 2
			local y = (if i % 2 == 0 then 0.45 else -0.35) * s
			plate.Size = Vector3.new(0.2, 1.5, 1.3) * s
			plate.CFrame = CFrame.new(a + UP * y) * CFrame.Angles(0, -th, 0) * CFrame.new(r, 0, 0)
			plate.Transparency = math.max(fade, 1 - window(t, 0, 0.08))
		end
		if t >= 0.35 and not snapped then
			snapped = true
			flash(ctx, a, rgb(235, 240, 255), 2.5 * s, 4.5 * s, 0.25, 0.5)
			burst(ctx, a, WHITE, 18, { size = 0.5 * s, speed = 4 * s, life = 0.4, box = 3 * s })
		end
	end)
end

-- Fada ----------------------------------------------------------------------------------------

-- Rajada de purpurina: muitas partículas rosa brilhantes do atacante até o alvo.
FX.fada_purpurina = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local dist = (b - a).Magnitude
	local beam =
		makeBeam(ctx, a, b, rgb(255, 170, 225), rgb(255, 220, 240), 1.2 * s, 1.6 * s, TEX_SPARK)
	beam.Transparency = NumberSequence.new(0.7)
	beam.TextureSpeed = 3
	local nozzle = anchor(ctx, safeLook(a, b))
	local glitter = makeEmitter(nozzle, rgb(255, 140, 210), {
		size = 0.5 * s,
		speed = dist / 0.5,
		spread = 12,
		life = 0.55,
		rate = 120,
		dir = Enum.NormalId.Front,
		rot = 300,
		color2 = WHITE,
	})
	local big = makeEmitter(nozzle, rgb(255, 200, 235), {
		size = 1 * s,
		speed = dist / 0.55,
		spread = 8,
		life = 0.55,
		rate = 20,
		dir = Enum.NormalId.Front,
	})
	task.wait(0.35)
	burst(
		ctx,
		b,
		rgb(255, 160, 220),
		26,
		{ size = 0.5 * s, speed = 8 * s, life = 0.5, color2 = WHITE }
	)
	task.wait(0.3)
	glitter.Enabled = false
	big.Enabled = false
	fadeBeam(beam, 0.7, 0.3)
	task.wait(0.4)
end

-- Estrela rosa (núcleo + 5 pontas) caindo do céu com rastro, explodindo no alvo.
FX.fada_cometa = function(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local fwd = flatDir(a, b)
	local side = fwd:Cross(UP).Unit
	local pink = rgb(255, 120, 200)
	local pieces: { Piece } = {
		{
			part = makePart(ctx, "Ball", Vector3.one * 0.8 * s, rgb(255, 215, 240), CFrame.new(b)),
			offset = CFrame.new(),
		},
	}
	for k = 0, 4 do
		local ang = math.pi / 2 + k * TAU / 5
		table.insert(pieces, {
			part = makePart(ctx, "Sphere", Vector3.new(1.2, 0.34, 0.22) * s, pink, CFrame.new(b)),
			offset = CFrame.Angles(0, 0, ang) * CFrame.new(0.6 * s, 0, 0),
		})
	end
	addTrail(pieces[1].part, pink, 1.2 * s, 0.4, rgb(255, 230, 245))
	local dust = makeEmitter(
		pieces[1].part,
		rgb(255, 180, 230),
		{ size = 0.5 * s, speed = 1, life = 0.5, rate = 50 }
	)
	addLight(pieces[1].part, pink, 4, 12 * s)
	local top = b + UP * 20 * s - fwd * 6 * s
	animate(0.6, function(t, el)
		local pos = top:Lerp(b, easeIn(t))
		moveGroup(pieces, CFrame.fromMatrix(pos, side, UP) * CFrame.Angles(0, 0, el * 8))
	end)
	dust.Enabled = false
	setT(groupParts(pieces), 1)
	flash(ctx, b, rgb(255, 190, 230), 1.2 * s, 5 * s, 0.35, 0)
	shockwave(ctx, groundOf(ctx, b), pink, 1.5 * s, 8 * s, 0.5, 0.2)
	burst(
		ctx,
		b,
		rgb(255, 150, 215),
		30,
		{ size = 0.55 * s, speed = 14 * s, life = 0.55, color2 = WHITE }
	)
	task.wait(0.55)
end

-- (Em si mesmo) Gotinhas rosa brilhantes caindo sobre o atacante e virando brilho.
FX.fada_orvalho = function(ctx: Ctx)
	local a, s = ctx.from, ctx.s
	local headTop = a + UP * 0.9 * s
	local glow = anchor(ctx, CFrame.new(a))
	addLight(glow, rgb(255, 160, 220), 3, 12 * s, 1.0)
	for i = 1, 10 do
		task.delay((i - 1) * 0.06, function()
			local off = Vector3.new(rand(-1.2, 1.2), 0, rand(-1.2, 1.2)) * s
			local start = headTop + off + UP * rand(4.5, 6.5) * s
			local finish = headTop + off * 0.5
			local drop = makePart(
				ctx,
				"Sphere",
				Vector3.new(0.3, 0.48, 0.3) * s,
				rgb(255, 170, 225),
				CFrame.new(start),
				0.1
			)
			animate(0.35, function(t)
				drop.CFrame = CFrame.new(start:Lerp(finish, easeIn(t)))
			end)
			drop.Transparency = 1
			burst(
				ctx,
				finish,
				rgb(255, 200, 235),
				5,
				{ size = 0.35 * s, speed = 3 * s, life = 0.35 }
			)
		end)
	end
	task.wait(0.9)
	flash(ctx, a, rgb(255, 180, 230), 2.4 * s, 3.8 * s, 0.4, 0.55)
	task.wait(0.4)
end

-- Genérico: bola na cor do elemento com rastro.
local function genericFx(ctx: Ctx)
	local a, b, s = ctx.from, ctx.to, ctx.s
	local ball = makePart(ctx, "Ball", Vector3.one * 0.9 * s, ctx.color, CFrame.new(a))
	addTrail(ball, ctx.color, 0.6 * s, 0.2)
	fly(ball, a, b, 0.45, { height = 1.2 * s })
	ball.Transparency = 1
	flash(ctx, b, ctx.color, 0.8 * s, 3 * s, 0.25)
	burst(ctx, b, ctx.color, 12, { size = 0.4 * s, speed = 8 * s, life = 0.4 })
end

-- API -------------------------------------------------------------------------------------------

local function defaultParent(): Instance
	local existing = Workspace:FindFirstChild("SkillFx")
	if existing ~= nil then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "SkillFx"
	folder.Parent = Workspace
	return folder
end

local function colorFor(fxId: string?, elementId: string?): Color3
	if elementId ~= nil and ELEMENT_COLORS[elementId] ~= nil then
		return ELEMENT_COLORS[elementId]
	end
	if fxId ~= nil then
		local prefix = string.match(fxId, "^(%a+)_")
		local element = if prefix ~= nil then PREFIX_ELEMENT[prefix] else nil
		if element ~= nil then
			return ELEMENT_COLORS[element]
		end
	end
	return WHITE
end

local function newCtx(
	name: string,
	fromPos: Vector3,
	toPos: Vector3,
	color: Color3,
	scale: number?,
	parent: Instance?
): Ctx
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent or defaultParent()
	Debris:AddItem(folder, LIFETIME)
	return {
		folder = folder,
		from = fromPos,
		to = toPos,
		s = math.max(scale or 1, 0.1),
		color = color,
	}
end

local function run(name: string, fn: (Ctx) -> (), ctx: Ctx)
	task.spawn(function()
		local ok, err = pcall(fn, ctx)
		if not ok then
			warn(("[SkillFx] %s: %s"):format(name, tostring(err)))
		end
	end)
end

function SkillFx.has(fxId: string): boolean
	return FX[fxId] ~= nil
end

function SkillFx.play(
	fxId: string,
	fromPos: Vector3,
	toPos: Vector3,
	options: { elementId: string?, scale: number?, parent: Instance? }?
)
	local opts = options or {}
	local color = colorFor(fxId, opts.elementId)
	local ctx = newCtx("Fx_" .. tostring(fxId), fromPos, toPos, color, opts.scale, opts.parent)
	run(fxId, FX[fxId] or genericFx, ctx)
end

function SkillFx.impact(
	position: Vector3,
	multiplier: number,
	options: { elementId: string?, scale: number? }?
)
	local opts = options or {}
	local ctx = newCtx("Impact", position, position, colorFor(nil, opts.elementId), opts.scale, nil)
	local s = ctx.s
	run("impact", function(c: Ctx)
		if multiplier >= 2 then
			flash(c, position, rgb(255, 240, 130), 0.8 * s, 4.2 * s, 0.3, 0)
			flash(c, position, c.color, 0.6 * s, 2.8 * s, 0.25, 0.3)
			burst(c, position, rgb(255, 235, 120), 26, {
				size = 0.5 * s,
				speed = 18 * s,
				life = 0.45,
				color2 = WHITE,
			})
			burst(c, position, c.color, 10, { size = 0.4 * s, speed = 10 * s, life = 0.4 })
			local holder = anchor(c, CFrame.new(position))
			addLight(holder, rgb(255, 230, 120), 6, 14 * s, 0.15)
		elseif multiplier > 0.5 then
			flash(c, position, c.color, 0.5 * s, 2.4 * s, 0.22, 0.15)
			burst(
				c,
				position,
				c.color,
				12,
				{ size = 0.4 * s, speed = 10 * s, life = 0.35, color2 = WHITE }
			)
		elseif multiplier > 0 then
			burst(c, position, rgb(170, 170, 175), 7, {
				texture = TEX_SMOKE,
				size = 0.7 * s,
				sizeEnd = 1.3 * s,
				alpha = 0.4,
				speed = 2.5 * s,
				life = 0.4,
				light = 0,
			})
			flash(c, position, rgb(190, 190, 195), 0.4 * s, 1.2 * s, 0.2, 0.5)
		else
			burst(c, position, rgb(160, 160, 165), 3, {
				texture = TEX_SMOKE,
				size = 0.5 * s,
				sizeEnd = 0.9 * s,
				alpha = 0.5,
				speed = 1.5 * s,
				life = 0.35,
				light = 0,
			})
		end
	end, ctx)
end

return SkillFx
