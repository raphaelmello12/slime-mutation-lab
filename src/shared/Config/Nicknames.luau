--!strict

-- Rodada 5: apelidos de slime. O texto SEMPRE passa pelo TextService no servidor
-- (FilterStringAsync + GetNonChatStringForBroadcastAsync) e só a versão filtrada
-- é salva e mostrada. Vazio = volta ao nome da espécie.

local Nicknames = {
	maxLength = 20,
	cooldownSeconds = 10,
}

return Nicknames
