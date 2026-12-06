-- Rodada 15: bateria de bugs. Cada teste trava um bug real achado na rodada
-- (docs/RELATORIO-BUGS.md tem o número, a causa e como reproduzir).

local GunRules = require("../src/shared/GunRules")
local RareHunt = require("../src/shared/RareHunt")
local Drops = require("../src/shared/Drops")
local ProfileData = require("../src/shared/ProfileData")
local Migrations = require("../src/shared/Migrations")
local Passes = require("../src/shared/Passes")
local Storage = require("../src/shared/Storage")
local Breeding = require("../src/shared/Breeding")
local Trade = require("../src/shared/Trade")
local Capture = require("../src/shared/Capture")
local PlayerLevel = require("../src/shared/PlayerLevel")
local PushGate = require("../src/server/Services/PushGate")

local function slime(uid: string): any
	return {
		uid = uid,
		slimeId = "slime_normal_01",
		mutations = {},
		obtainedAt = 1,
		inFlask = true,
		stars = 0,
		auraId = "",
	}
end

local function load(config: any, data: any): any
	Migrations.run(data, config, 0)
	ProfileData.sanitize(data, config, Passes.teamSize(data, config))
	return data
end

return function(test, eq, close, config)
	-- BUG-01 (alta): clicar no painel da luta/Bolsa/HUD com a pistola equipada
	-- disparava a pistola (começava luta ou aspiração).
	test("bug01 clique em cima da interface não atira", function()
		eq(GunRules.pointerBlocked({}), false, "nada sob o ponteiro: atira")
		eq(
			GunRules.pointerBlocked({ { visible = true, transparency = 0.1 } }),
			true,
			"painel com fundo bloqueia"
		)
		eq(
			GunRules.pointerBlocked({ { visible = true, transparency = 1, interactive = true } }),
			true,
			"botão transparente bloqueia"
		)
		eq(
			GunRules.pointerBlocked({ { visible = true, transparency = 1 } }),
			false,
			"moldura invisível (tela cheia) não bloqueia"
		)
		eq(
			GunRules.pointerBlocked({ { visible = true, transparency = 0, passThrough = true } }),
			false,
			"barra da aspiração não bloqueia"
		)
		eq(
			GunRules.pointerBlocked({ { visible = false, transparency = 0 } }),
			false,
			"escondido não bloqueia"
		)
	end)

	-- BUG-02 (média): vencer o MESMO raro de novo (fugir/perder e lutar outra
	-- vez) pagava a vitória inteira de novo e contava no anti-azar.
	test("bug02 raro paga a vitória uma vez por jogador", function()
		local wild: any = {}
		eq(RareHunt.firstWin(wild, 1), true, "1ª vitória da Ana paga")
		eq(RareHunt.firstWin(wild, 1), false, "2ª vitória da Ana não paga")
		eq(RareHunt.firstWin(wild, 1), false, "nem a 3ª")
		eq(RareHunt.firstWin(wild, 2), true, "1ª vitória da Bia paga")
		eq(RareHunt.firstWin(nil, 1), true, "sem selvagem (segurança)")
	end)

	-- BUG-03 (média): spam de remotes fazia o servidor montar o estado completo
	-- do jogador a cada pedido (inclusive quando o limite recusava).
	test("bug03 envio do estado: no máximo 1 a cada intervalo, última mensagem", function()
		local gate = PushGate.new(0.15)
		local decision, _, text = gate:request("p", 10, "a")
		eq(decision, "now", "1º sai na hora")
		eq(text, "a", "com a mensagem")
		local d2, delay = gate:request("p", 10.01, "b")
		eq(d2, "schedule", "2º agenda")
		close(delay, 0.14, 1e-9, "espera o resto do intervalo")
		for i = 1, 500 do
			eq((gate:request("p", 10.02, `spam {i}`)), "merged", "spam junta")
		end
		eq(gate:flush("p", 10.15), "spam 500", "sai 1 envio com a última mensagem")
		eq((gate:request("q", 10.02)), "now", "outro jogador não espera")
		local d3 = gate:request("p", 10.2, nil)
		eq(d3, "schedule", "dentro do intervalo do envio agendado")
		gate:forget("p")
		eq((gate:request("p", 10.21)), "now", "esquecido ao sair")
	end)

	-- BUG-04 (média): drop de slime sem pity (Estrelúcia, chefe de Natal) com
	-- laboratório e Depósito cheios sumia, e o texto dizia "continua na fila".
	test("bug04 drop de slime com tudo cheio: fila da pity ou vira moedas", function()
		local pity = {}
		local byId = {}
		for _, encounter in config.Encounters do
			for _, entry in encounter.drops or {} do
				if entry.kind == "slime" then
					byId[entry.id] = entry
					local outcome = Drops.whenFull(entry, pity)
					if type(entry.pityGroup) == "string" and type(entry.pityAt) == "number" then
						eq(outcome, "queued", `{entry.id} volta na fila`)
						eq(pity[entry.pityGroup], entry.pityAt - 1, `{entry.id} pity armada`)
					else
						eq(outcome, "coins", `{entry.id} vira moedas`)
					end
				end
			end
		end
		eq(byId.natal_boss_estrelucia ~= nil, true, "Estrelúcia existe")
		eq(Drops.whenFull(byId.natal_boss_estrelucia, {}), "coins", "Estrelúcia vira moedas")
		eq(Drops.whenFull(byId.caverna_exclusivo, nil), "coins", "dropPity estragado não quebra")
	end)

	-- BUG-05 (baixa): valores estragados no save quebravam coleta da incubadora,
	-- troca, vagas por nível, pity de captura e o saldo (inf/texto virava 0).
	test("bug05 sanitize conserta números e contadores estragados", function()
		local data = load(config, {
			dataVersion = Migrations.CURRENT,
			inventory = { slime("a"), slime("b") },
			maxSlots = "30",
			levelSlots = 0 / 0,
			xp = -math.huge,
			coins = "1500",
			capturePity = { Lendario_super = 0 / 0, Raro = -4 },
			hatchPity = "x",
			dropPity = 3,
			rareHunt = { Lendario = 0 / 0 },
		})
		eq(data.maxSlots, 30, "maxSlots em texto vira número")
		eq(data.levelSlots, 0, "levelSlots NaN vira 0")
		eq(data.xp, 0, "xp -inf vira 0")
		eq(data.coins, 1500, "moedas em texto valem")
		eq(data.capturePity.Lendario_super, 0, "pity NaN vira 0")
		eq(data.capturePity.Raro, 0, "pity negativa vira 0")
		eq(type(data.hatchPity), "table", "hatchPity tabela")
		eq(data.hatchPity.Lendario, 0, "hatchPity com as raridades")
		eq(type(data.dropPity), "table", "dropPity tabela")
		data.incubator = { readyAt = 0, child = slime("kid") }
		eq(pcall(Breeding.collect, data, config, 10), true, "Breeding.collect não quebra")
		eq(pcall(Trade.capacityDeny, data, 1, 0), true, "Trade.capacityDeny não quebra")
		eq(
			Storage.syncLevelSlots(data, config, 100) >= 0,
			true,
			"vagas por nível voltam a funcionar"
		)
		local _, nextPity = Capture.attempt(0, function()
			return 0.99
		end, data.capturePity.Lendario_super, 35)
		eq(nextPity, 1, "pity volta a contar")
		PlayerLevel.add(data, config, 100)
		eq(data.xp, 100, "xp volta a subir")
		local nan = load(config, { dataVersion = Migrations.CURRENT, maxSlots = 0 / 0 })
		eq(nan.maxSlots, 25, "maxSlots NaN não vira laboratório infinito")
		local rich = load(config, { dataVersion = Migrations.CURRENT, coins = math.huge })
		eq(rich.coins, 2 ^ 53 - 1, "moedas infinitas viram o teto, não 0")
	end)

	-- BUG-06 (baixa): versão salva em texto ("5") rodava todas as migrações de
	-- novo (o passo v5 apaga os tempos de espera dos pais).
	test("bug06 dataVersion em texto não roda migração de novo", function()
		local data = { dataVersion = tostring(Migrations.CURRENT), inventory = { slime("a") } }
		data.inventory[1].breedReadyAt = 999
		Migrations.run(data, config, 0)
		eq(data.inventory[1].breedReadyAt, 999, "breedReadyAt mantido")
		eq(Migrations.versionOf({ dataVersion = 0 / 0 }), 1, "NaN = v1")
	end)

	-- BUG-07 (média): o contador do anti-azar zerava no nascimento do raro; se o
	-- dono saía sem capturar, o garantido se perdia.
	test("bug07 dono sai sem capturar: anti-azar volta ao valor de antes", function()
		local data: any = {}
		local limit = config.Hunting.wildRare.antiAzar.Lendario
		for _ = 1, limit do
			RareHunt.onDefeat(data, config)
		end
		local before = RareHunt.reset(data, "Lendario")
		eq(before, limit, "reset devolve o valor de antes")
		eq(RareHunt.state(data).Lendario, 0, "zerou no nascimento")
		RareHunt.onDefeat(data, config)
		RareHunt.restore(data, "Lendario", before)
		eq(RareHunt.state(data).Lendario, limit, "voltou: o próximo é garantido")
		eq(RareHunt.onDefeat(data, config), "Lendario", "garantido de novo")
		RareHunt.restore(data, "Lendario", 0 / 0)
		RareHunt.restore(data, "Lendario", -5)
		eq(RareHunt.state(data).Lendario, limit, "valor ruim não mexe")
		RareHunt.restore(data, "Lendario", 3)
		eq(RareHunt.state(data).Lendario, limit, "nunca baixa o atual")
	end)

	-- BUG-14 (baixa): a busca do Depósito usava string.lower, que não mexe em
	-- letra acentuada: "LENDÁRIO" não achava "lendário".
	test("bug14 busca sem acento e sem maiúscula", function()
		local Locale = require("../src/shared/Locale")
		eq(Locale.searchKey("LENDÁRIO Mítico"), "lendario mitico", "dobra acento")
		eq(Locale.searchKey("Ação ÇÃO"), "acao cao", "ç e til")
		local text = Locale.searchKey("Gotícula Água Lendário")
		eq(string.find(text, Locale.searchKey("LENDARIO"), 1, true) ~= nil, true, "acha")
		eq(string.find(text, Locale.searchKey("água"), 1, true) ~= nil, true, "acha com acento")
	end)
end
