-- Rodada 9 (parte B): testes puros que faltavam. Propriedades (monotonia, tetos,
-- limites) em vez de números soltos, para pegar regressões de balanceamento.
-- Captura, IV, dano físico/elemental, nível/XP, ovos/pity, mutação (multiplicador
-- por estrela, 2–3 slimes, tetos 10% e 30%) e migração idempotente.

local Capture = require("../src/shared/Capture")
local Potential = require("../src/shared/Potential")
local Battle = require("../src/shared/Battle")
local PlayerLevel = require("../src/shared/PlayerLevel")
local HatchRoll = require("../src/shared/HatchRoll")
local EggRules = require("../src/shared/EggRules")
local Breeding = require("../src/shared/Breeding")
local Migrations = require("../src/shared/Migrations")
local RNG = require("../src/shared/RNG")

local function inputOf(rarityId: string, stars: number, extra: any?): any
	local result: any = {
		slimeId = "x",
		rarityId = rarityId,
		elementId = "Fogo",
		stars = stars,
		ivAverage = 0,
		hasAura = false,
	}
	for key, value in extra or {} do
		result[key] = value
	end
	return result
end

return function(test: any, eq: any, close: any, config: any)
	local rules = config.Combat.capture
	local gun = config.Gun

	test(
		"rodada 9b: captura sobe com menos HP, atordoado, pistola e sorte; nunca passa do teto",
		function()
			for _, rarity in config.Rarities do
				local base = Capture.baseFor(rarity, false, config.Hunting)
				local last = -1
				for step = 10, 0, -1 do
					local chance = Capture.chance(base, 1, step / 10, false, 1, 1, rules, gun)
					assert(chance >= last - 1e-12, `{rarity.id}: menos HP nunca baixa a chance`)
					last = chance
				end
				local stunned = Capture.chance(base, 1, 1, true, 1, 1, rules, gun)
				assert(stunned >= last - 1e-12, `{rarity.id}: atordoado >= HP 0`)
				local gun5 = Capture.chance(base, 1, 0.5, false, 1, 5, rules, gun)
				assert(
					gun5 >= Capture.chance(base, 1, 0.5, false, 1, 1, rules, gun),
					"pistola melhor ajuda"
				)
				local huge = Capture.chance(base, 50, 0, true, 50, 50, rules, gun)
				assert(huge <= (rules.chanceCap or 1) + 1e-12, "teto da chance")
				assert(Capture.chance(base, 1, 0.5, false, 1, 1, rules, gun) >= 0, "nunca negativa")
				-- Super raro é mais difícil (rodada 12: Lendário/Mítico têm base
				-- própria, abaixo da do Comum e no máximo 10%).
				local own = (config.Hunting.superRare.captureBase or {})[rarity.id]
				if own ~= nil then
					assert(
						own <= 0.1 and own < config.raritiesById.Comum.captureBase,
						"super raro com base própria baixa"
					)
				else
					assert(
						Capture.baseFor(rarity, true, config.Hunting) <= base + 1e-12,
						"super raro não fica mais fácil"
					)
				end
			end
		end
	)

	test("rodada 9b: pity da captura garante no limite e zera ao capturar", function()
		local never = function()
			return 0.999999
		end
		local pityAt = 5
		local count = 0
		for _ = 1, pityAt - 1 do
			local ok
			ok, count = Capture.attempt(0.01, never, count, pityAt)
			eq(ok, false, "antes do limite falha com dado ruim")
		end
		eq(Capture.displayed(0.01, count, pityAt), 1, "mostra 100% no arremesso garantido")
		local ok, after = Capture.attempt(0.01, never, count, pityAt)
		eq(ok, true, "garantido no limite")
		eq(after, 0, "pity zera")
		-- Charge premium não muda a chance (só a aura), salvo configuração.
		if rules.premiumAffectsChance ~= true then
			eq(Capture.chargeFactor({ premium = true, multiplier = 9 }, rules), 1, "premium = aura")
		end
	end)

	test("rodada 9b: IV sempre 0..100, 100 perfeito raro e piso da carga respeitado", function()
		local rng = RNG.makeStream(42)
		local perfect, total = 0, 0
		for _ = 1, 4000 do
			local ivs = Potential.roll(config, rng)
			for _, value in ivs do
				total += 1
				assert(
					value >= 0 and value <= 100 and value == math.floor(value),
					"IV inteiro 0..100"
				)
				if value == 100 then
					perfect += 1
				end
			end
		end
		local expected = ((config.Potential or {}).roll or {}).perfectChance or 0.003
		assert(perfect / total < expected * 3 + 0.002, `100 perfeito raro ({perfect}/{total})`)
		-- Piso: o miolo (fora dos 91+) nunca fica abaixo do piso pedido.
		local floored = RNG.makeStream(7)
		for _ = 1, 2000 do
			local value = Potential.rollOne(config, floored, 40)
			assert(value >= 40, `piso 40 respeitado ({value})`)
		end
		eq(Potential.clean({ hp = "x" }), nil, "IV lixo é recusado")
	end)

	test(
		"rodada 9b: dano físico/elemental (mínimo 1, imune 0, monotonia, STAB e eficácia)",
		function()
			local damage = config.Combat.damage
			eq(Battle.damage(10, 40, 50, 50, 1, 0, 1, damage), 0, "imune = 0")
			eq(Battle.damage(10, 0, 50, 50, 1, 1, 1, damage), 0, "sem poder = 0")
			assert(Battle.damage(1, 1, 1, 999, 1, 0.5, 0.85, damage) >= 1, "mínimo 1")
			local base = Battle.damage(20, 60, 80, 60, 1, 1, 1, damage)
			assert(Battle.damage(20, 60, 120, 60, 1, 1, 1, damage) > base, "mais ataque, mais dano")
			assert(
				Battle.damage(20, 60, 80, 120, 1, 1, 1, damage) < base,
				"mais defesa, menos dano"
			)
			assert(Battle.damage(40, 60, 80, 60, 1, 1, 1, damage) > base, "mais nível, mais dano")
			local super = Battle.damage(20, 60, 80, 60, 1, 2, 1, damage)
			assert(math.abs(super - base * 2) <= 2, "super eficaz ~2x")
			local stab = Battle.damage(20, 60, 80, 60, 1.5, 1, 1, damage)
			assert(math.abs(stab - base * 1.5) <= 2, "STAB ~1,5x")
			local weak = Battle.damage(20, 60, 80, 60, 1, 0.5, 1, damage)
			assert(weak < base, "pouco eficaz < neutro")
		end
	)

	test("rodada 9b: nível/XP (faixas exatas, teto, XP inválido não quebra)", function()
		local maxLevel = config.PlayerLevel.maxLevel
		for level = 2, maxLevel do
			local total = PlayerLevel.totalFor(config, level)
			eq(PlayerLevel.levelOf(config, total), level, `XP exato do nível {level}`)
			eq(PlayerLevel.levelOf(config, total - 1), level - 1, `1 XP antes do nível {level}`)
			assert(PlayerLevel.xpToNext(config, level - 1) > 0, "faixa positiva")
		end
		local data: any = { xp = 0 / 0 }
		PlayerLevel.add(data, config, 50)
		eq(data.xp, 50, "NaN vira 0 antes de somar")
		local capped: any = { xp = 0 }
		PlayerLevel.add(capped, config, 1e12)
		eq(PlayerLevel.of(capped, config), maxLevel, "teto de nível")
		eq(capped.xp, PlayerLevel.totalFor(config, maxLevel), "XP para no teto")
		-- Zona 2 libera num nível maior que a zona 1 e as zonas sobem em ordem.
		local last = 0
		for zone = 1, 6 do
			local need = PlayerLevel.zoneLevel(config, zone)
			assert(need >= last, "zonas em ordem")
			last = need
		end
	end)

	test("rodada 9b: pity dos ovos força a raridade mínima no limite (dado ruim)", function()
		local floors = EggRules.pityFloors(config)
		assert(#floors >= 3, "Épico, Lendário e Mítico têm pity")
		local prepared = EggRules.prepared(config, "chefe")
		assert(prepared ~= nil, "Ovo de Chefe preparado")
		local worst = function()
			return 0.999999
		end
		for _, floor in floors do
			local pity = { [floor.id] = floor.hatchPity - 1 }
			local result = HatchRoll.roll(prepared, {}, 1, worst, pity, floors)
			local order = config.raritiesById[result.rarityId].order
			assert(order >= floor.order, `{floor.id}: pity garantiu ({result.rarityId})`)
			eq((result.pity or {})[floor.id], 0, `{floor.id}: contador zera`)
		end
		-- Sem pity no limite e dado ruim, o contador só sobe.
		local result = HatchRoll.roll(prepared, {}, 1, worst, {}, floors)
		for _, floor in floors do
			if config.raritiesById[result.rarityId].order < floor.order then
				eq((result.pity or {})[floor.id], 1, `{floor.id}: soma 1`)
			end
		end
	end)

	test("rodada 9b: mutação (0,2+0,16×★, 2 ou 3 slimes, tetos 10% e 30%)", function()
		for stars = 0, 5 do
			close(Breeding.starMult(config, stars), 0.2 + 0.16 * stars, 1e-9, `{stars}★`)
		end
		eq(config.Breeding.minInputs, 2, "mínimo 2 slimes")
		eq(config.Breeding.maxInputs, 3, "máximo 3 slimes")
		eq(Breeding.deny({ inventory = {}, coins = 0 }, config, { "a" }, 0), "count", "1 slime")
		eq(
			Breeding.deny({ inventory = {}, coins = 0 }, config, { "a", "b", "c", "d" }, 0),
			"count",
			"4 slimes"
		)
		-- Tetos em todas as combinações (raridade × estrelas × bônus).
		local maxMythic, maxLegend = 0, 0
		for _, rarity in config.Rarities do
			for stars = 0, 5 do
				for _, extra in { {}, { ivAverage = 100, hasAura = true } } do
					for _, count in { 2, 3 } do
						local inputs = {}
						for index = 1, count do
							inputs[index] = inputOf(rarity.id, stars, extra)
						end
						local odds = Breeding.rarityOdds(config, inputs)
						maxMythic = math.max(maxMythic, odds.Mitico or 0)
						if rarity.id ~= "Lendario" and rarity.id ~= "Mitico" then
							maxLegend = math.max(maxLegend, odds.Lendario or 0)
						end
					end
				end
			end
		end
		-- Mítico+Mítico já é Mítico (100%); o teto vale para quem ainda não é.
		local capMythic, capLegend = 0, 0
		for _, rarity in config.Rarities do
			if rarity.id ~= "Mitico" then
				local odds = Breeding.rarityOdds(config, {
					inputOf(rarity.id, 5, { ivAverage = 100, hasAura = true }),
					inputOf(rarity.id, 5, { ivAverage = 100, hasAura = true }),
					inputOf(rarity.id, 5, { ivAverage = 100, hasAura = true }),
				})
				capMythic = math.max(capMythic, odds.Mitico or 0)
				if rarity.id ~= "Lendario" then
					capLegend = math.max(capLegend, odds.Lendario or 0)
				end
			end
		end
		assert(capMythic <= 0.10 + 1e-9, `teto Mítico 10% ({capMythic})`)
		assert(capLegend <= 0.30 + 1e-9, `teto Lendário 30% ({capLegend})`)
		assert(maxLegend <= 0.30 + 1e-9, "teto Lendário em todas as combinações")
		-- 2 slimes = 60% do de 3, em todas as raridades.
		for _, id in { "Comum", "Incomum", "Raro", "Epico", "Lendario" } do
			local three =
				Breeding.rarityOdds(config, { inputOf(id, 3), inputOf(id, 3), inputOf(id, 3) })
			local two = Breeding.rarityOdds(config, { inputOf(id, 3), inputOf(id, 3) })
			close(two.Mitico, three.Mitico * 0.6, 1e-9, `{id}: 2 slimes = 60%`)
		end
	end)

	test("rodada 9b: migração é idempotente e save do futuro não é mexido", function()
		local old: any = { dataVersion = 1, coins = 10, inventory = {} }
		local first = Migrations.run(old, config, 0)
		assert(#first > 0, "save antigo migra")
		eq(old.dataVersion, Migrations.CURRENT, "chega na versão atual")
		local second = Migrations.run(old, config, 0)
		eq(#second, 0, "rodar de novo não muda nada")
		local future: any = { dataVersion = Migrations.CURRENT + 1, coins = 5 }
		eq(Migrations.isFromFuture(future), true, "detecta save do futuro")
		eq(#Migrations.run(future, config, 0), 0, "não migra save do futuro")
		eq(future.dataVersion, Migrations.CURRENT + 1, "versão preservada")
	end)
end
