--!strict

-- Rodada 6: insígnias de marco (Badges do Roblox). `badgeId` 0 = placeholder: o
-- jogo grava o marco no perfil (data.badges) e mostra no painel Perfil, mas não
-- chama o BadgeService. Crie as insígnias no Creator Hub e troque os ids.
-- As insígnias dos treinadores ficam em Config/Trainers (badgeId de cada um).

local Badges = {
	{ id = "primeira_captura", displayName = "Primeira Captura", badgeId = 0 },
	{ id = "primeira_choca", displayName = "Primeiro Ovo", badgeId = 0 },
	{ id = "primeira_fusao", displayName = "Primeira Fusão", badgeId = 0 },
	{ id = "primeiro_5_estrelas", displayName = "Primeiro 5 Estrelas", badgeId = 0 },
	{ id = "primeira_mutacao", displayName = "Primeira Mutação", badgeId = 0 },
	{ id = "primeiro_mutante", displayName = "Primeiro Mutante", badgeId = 0 },
	{ id = "primeira_troca", displayName = "Primeira Troca", badgeId = 0 },
	{ id = "primeira_aura", displayName = "Primeira Aura", badgeId = 0 },
	{ id = "primeiro_treino", displayName = "Primeiro Treino", badgeId = 0 },
	{ id = "iv_perfeito", displayName = "Potencial 100%", badgeId = 0 },
	{ id = "slimedex_elemento", displayName = "Elemento Completo", badgeId = 0 },
	{ id = "slimedex_completa", displayName = "Slimedex Completa", badgeId = 0 },
	{ id = "login_7", displayName = "Sete Dias Seguidos", badgeId = 0 },
	-- Rodada 7: evento de Natal (primeira captura de um slime de Natal).
	{ id = "natal_2026", displayName = "Natal na Vila Nevada", badgeId = 0 },
}

return Badges
