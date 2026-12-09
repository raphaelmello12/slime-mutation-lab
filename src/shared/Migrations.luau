--!strict

-- Migração de versão do save. Puro (roda no Lune). O DataService chama `run`
-- logo depois do Reconcile e antes do ProfileData.sanitize.
--
-- `dataVersion` NÃO fica no template do ProfileStore de propósito: o Reconcile
-- criaria o campo já com a versão nova em saves antigos e pularia as migrações.
-- Perfil sem o campo = versão 1 (rodadas 1 a 5).
--
-- Para mudar o formato do save: acrescente um passo no fim de STEPS e suba
-- CURRENT. Cada passo precisa ser idempotente (rodar duas vezes não estraga).

local function loadSibling(name: string): any
	local ok, className = pcall(function()
		return script.ClassName
	end)
	if ok and className == "ModuleScript" then
		return require(script.Parent[name])
	end
	return (require :: any)("./" .. name)
end

local Potential = loadSibling("Potential")
local PlayerLevel = loadSibling("PlayerLevel")
local Rankings = loadSibling("Rankings")
local HatchRoll = loadSibling("HatchRoll")

local Migrations = {}

type Step = { version: number, note: string, apply: (data: any, config: any, now: number) -> () }

local STEPS: { Step } = {
	{
		-- Rodada 6: todo slime ganha IV (estável pelo uid) nos 6 atributos.
		version = 2,
		note = "IV dos slimes",
		apply = function(data: any, config: any)
			for _, list in { data.inventory, data.quarantine } do
				if type(list) == "table" then
					for _, slime in list do
						if type(slime) == "table" and type(slime.uid) == "string" then
							if Potential.clean(slime.ivs) == nil then
								slime.ivs = Potential.rollFromUid(config, slime.uid)
							end
						end
					end
				end
			end
		end,
	},
	{
		-- Rodada 6: progresso de lançamento (missões, login, Slimedex, insígnias,
		-- treinadores, códigos, passes). Só cria o que falta.
		version = 3,
		note = "progresso da rodada 6",
		apply = function(data: any)
			for _, key in
				{
					"missions",
					"login",
					"dexRewards",
					"badges",
					"trainers",
					"redeemedCodes",
					"titles",
					"settings",
					"onceProducts",
					"lifetime",
				}
			do
				if type(data[key]) ~= "table" then
					data[key] = {}
				end
			end
		end,
	},
	{
		-- Rodada 7: sai o nível de slime (as estrelas fazem esse papel) e entra o
		-- nível do JOGADOR. Quem já venceu treinadores começa no nível de entrada
		-- da zona seguinte, para não perder acesso ao que já tinha.
		version = 4,
		note = "nível do jogador",
		apply = function(data: any, config: any)
			for _, list in { data.inventory, data.quarantine } do
				if type(list) == "table" then
					for _, slime in list do
						if type(slime) == "table" then
							slime.level = nil
						end
					end
				end
			end
			if type(data.xp) ~= "number" or data.xp ~= data.xp or data.xp < 0 then
				data.xp = 0
			end
			if config.PlayerLevel == nil then
				return
			end
			local beaten = 0
			for _, trainer in config.Trainers or {} do
				local entry = if type(data.trainers) == "table"
					then data.trainers[trainer.id]
					else nil
				if type(entry) == "table" and (entry.wins or 0) > 0 then
					beaten += 1
				end
			end
			if beaten > 0 then
				local levels = config.PlayerLevel.zoneLevels
				local level = levels[math.min(beaten + 1, #levels)]
				data.xp = math.max(data.xp, PlayerLevel.totalFor(config, level))
			end
		end,
	},
	{
		-- Rodada 8: ovos por tier e Laboratório de Mutação novo (entrada consumida).
		-- Uma incubação no formato antigo (pais presos, sem resultado sorteado) é
		-- cancelada: os pais já estão no inventário e o custo antigo volta.
		version = 5,
		note = "ovos por tier e mutação nova",
		apply = function(data: any)
			local OLD_COST = {
				Comum = 400,
				Incomum = 800,
				Raro = 2500,
				Epico = 6000,
				Lendario = 12000,
				Mitico = 30000,
			}
			local incubator = data.incubator
			if type(incubator) == "table" and type(incubator.child) ~= "table" then
				local refund = OLD_COST[incubator.rarityId] or 0
				data.coins = (if type(data.coins) == "number" then data.coins else 0) + refund
				data.incubator = nil
			end
			if type(data.inventory) == "table" then
				for _, slime in data.inventory do
					if type(slime) == "table" then
						slime.breedReadyAt = nil
					end
				end
			end
			for _, key in { "eggBag", "eggPity", "bossEggDay", "rerollLog" } do
				if type(data[key]) ~= "table" then
					data[key] = {}
				end
			end
		end,
	},
	{
		-- Rodada 16: rankings semanais e novos globais. Contadores da semana
		-- começam em 0 na semana atual; o prêmio semanal começa sem nada
		-- conferido; Lendários+Míticos capturados da vida inteira começam pela
		-- estimativa dos raros que o jogador tem (Rankings.estimateRareCaptures).
		version = 6,
		note = "rankings semanais",
		apply = function(data: any, config: any, now: number)
			if type(data.weekly) ~= "table" then
				data.weekly = nil
			end
			Rankings.cleanWeekly(data, now)
			Rankings.cleanPrize(data, config)
			if type(data.lifetime) ~= "table" then
				data.lifetime = {}
			end
			if tonumber(data.lifetime.rareCaptures) == nil then
				data.lifetime.rareCaptures = Rankings.estimateRareCaptures(data, config)
			end
		end,
	},
	{
		-- Rodada 17: pity de choca por ovo (P6). O contador único antigo vai
		-- inteiro para o ovo mais barato que pode sortear cada raridade
		-- (HatchRoll.migrateLegacy); o antigo fica zerado.
		version = 7,
		note = "pity de choca por ovo",
		apply = function(data: any, config: any)
			if config.Eggs == nil or config.Rarities == nil then
				return
			end
			HatchRoll.migrateLegacy(data, config)
		end,
	},
}

Migrations.CURRENT = STEPS[#STEPS].version

function Migrations.versionOf(data: any): number
	-- Rodada 15: versão salva como texto ("5") era lida como 1 e rodava todos os
	-- passos de novo (o v5 apaga os tempos de espera dos pais).
	local version = tonumber(data.dataVersion)
	return if version ~= nil and version >= 1 then math.floor(version) else 1
end

-- Roda os passos que faltam. Devolve as notas aplicadas (vazia = já atualizado).
-- Save de versão MAIOR que a do código (servidor antigo) não é mexido.
function Migrations.run(data: any, config: any, now: number?): { string }
	local applied: { string } = {}
	local version = Migrations.versionOf(data)
	if version > Migrations.CURRENT then
		return applied
	end
	for _, step in STEPS do
		if step.version > version then
			step.apply(data, config, now or 0)
			version = step.version
			data.dataVersion = version
			table.insert(applied, `v{step.version}: {step.note}`)
		end
	end
	data.dataVersion = math.max(Migrations.versionOf(data), version)
	return applied
end

-- Save escrito por um servidor mais novo: este servidor não deve gravar por cima.
function Migrations.isFromFuture(data: any): boolean
	return Migrations.versionOf(data) > Migrations.CURRENT
end

return Migrations
