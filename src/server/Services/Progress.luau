--!strict

-- Rodada 6: barramento de eventos de progresso do jogador.
-- Os serviços de jogo chamam `Progress.record(player, kind, info)` depois que a
-- ação foi aplicada no perfil. Missões, insígnias, analytics e rankings escutam.
--
-- Tipos usados:
--   "capture"     { slimeId, rarityId, auraId, superRare, elementId }
--   "hatch"       { slimeId, rarityId }
--   "fusion"      { slimeId, stars }
--   "mutation"    { slimeId, mutant }          (ovo coletado da incubadora)
--   "battle_win"  { kind = "wild" | "boss" | "trainer", encounterId }
--   "trainer_win" { trainerId, first }
--   "trade"       {}
--   "train"       { stat, gained, mode }
--   "coins_earned"{ amount, source }
--   "coins_spent" { amount, sink }
--   "login"       { streak }
--   "tutorial"    { step }
--   "dex"         { count }
--   "xp"          { amount, source }   (rodada 16: XP já somado ao perfil)
--   "level_up"    { level, from }

local Progress = {}

export type Listener = (player: Player, kind: string, info: any) -> ()

local listeners: { Listener } = {}

function Progress.listen(listener: Listener)
	table.insert(listeners, listener)
end

function Progress.record(player: Player, kind: string, info: any?)
	local payload = if type(info) == "table" then info else {}
	for _, listener in listeners do
		-- Um ouvinte com erro não pode travar a ação do jogador nem os outros.
		local ok, err = pcall(listener, player, kind, payload)
		if not ok then
			warn(`[Slime Mutation Lab] Progress "{kind}": {tostring(err)}`)
		end
	end
end

return Progress
