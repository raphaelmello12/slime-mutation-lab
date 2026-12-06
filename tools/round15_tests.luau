-- Rodada 15: correções pendentes da rodada 14 (A2, A3, B1) e a bateria de
-- testes de bugs (casos limite, exploits, concorrência e fluxos completos).

local Capture = require("../src/shared/Capture")
local StarterOdds = require("./starter_odds")

return function(test, eq, _close, config)
	-- A2: o inicial de Água vencia 32% das lutas sozinho na Clareira e o de
	-- Elétrico 18%. Com a ajuda leve até a 3ª captura, todo inicial vence >= 60%.
	test("r15 A2 todo inicial vence >= 60% sozinho na Clareira até a 3ª captura", function()
		local rules = config.Tutorial.firstCapture
		eq(rules.assistUntilCaptures >= 3, true, "ajuda até a 3ª captura")
		for _, choice in config.Tutorial.choices do
			for captures = 0, rules.assistUntilCaptures - 1 do
				local rate = StarterOdds.winRate(config, choice.slimeId, captures, 60)
				eq(rate >= 0.6, true, `{choice.elementId} com {captures} captura(s): {rate}`)
			end
		end
	end)

	test("r15 A2 ajuda: forte na 1ª, leve na 2ª e 3ª, some depois; valores ruins", function()
		local rules = config.Tutorial.firstCapture
		local first = Capture.beginnerAssist(config, "Comum", 0)
		local later = Capture.beginnerAssist(config, "Comum", 1)
		eq(first ~= nil and later ~= nil, true, "ajuda na 1ª e na 2ª")
		eq(later.hpScale > first.hpScale, true, "a 2ª é mais leve")
		eq(
			Capture.beginnerAssist(config, "Comum", rules.assistUntilCaptures - 1) ~= nil,
			true,
			"3ª"
		)
		eq(Capture.beginnerAssist(config, "Comum", rules.assistUntilCaptures), nil, "some")
		eq(Capture.beginnerAssist(config, "Raro", 1), nil, "Raro sem ajuda")
		eq(Capture.beginnerAssist(config, "Lendario", 0), nil, "raro selvagem sem ajuda")
		-- Contador estragado no perfil (NaN) não pode dar ajuda eterna nem quebrar.
		eq(Capture.beginnerAssist(config, "Comum", 0 / 0) ~= nil, true, "NaN = perfil novo")
		eq(Capture.beginnerAssist(config, "Comum", math.huge), nil, "infinito sem ajuda")
		-- A 1ª captura garantida continua só na 1ª.
		eq(Capture.firstGuaranteed(config, "Comum", true, 1), false, "garantia só na 1ª")
	end)
end
