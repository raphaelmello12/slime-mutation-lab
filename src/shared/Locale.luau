--!strict

-- Textos da rodada 5 por chave (pt-BR é o idioma do jogo; en é a base para a
-- tradução). `Locale.t(chave, {nome = valor})` troca {nome} no texto.
-- Para traduzir de vez, exporte estas chaves para a Localization Table do
-- Creator Hub (ou troque `Locale.language`).

local Locale = {}

Locale.language = "pt"

local STRINGS: { [string]: { pt: string, en: string } } = {
	["menu.mutation"] = { pt = "Mutação", en = "Mutation" },
	["menu.trade"] = { pt = "Trocas", en = "Trades" },
	["menu.dex"] = { pt = "Slimedex", en = "Slimedex" },
	["panel.mutation"] = { pt = "Laboratório de Mutação", en = "Mutation Lab" },
	["panel.trade"] = { pt = "Trocas", en = "Trades" },
	["panel.dex"] = { pt = "Slimedex", en = "Slimedex" },
	["rename.button"] = { pt = "Nome", en = "Name" },
	["rename.title"] = { pt = "Apelido de {species}", en = "Nickname for {species}" },
	["rename.hint"] = {
		pt = "Até {max} letras. Os outros jogadores veem a versão filtrada. Deixe vazio para voltar ao nome da espécie.",
		en = "Up to {max} letters. Other players see the filtered version. Leave empty to use the species name.",
	},
	["rename.save"] = { pt = "Salvar", en = "Save" },
	["common.cancel"] = { pt = "Cancelar", en = "Cancel" },
	["flasks.collect"] = { pt = "Coletar {coins} moedas", en = "Collect {coins} coins" },
	["flasks.offline"] = {
		pt = "Seus frascos renderam {coins} moedas enquanto você estava fora!",
		en = "Your flasks made {coins} coins while you were away!",
	},
	["mutation.start"] = { pt = "Misturar ({cost} moedas)", en = "Mix ({cost} coins)" },
	["mutation.collect"] = { pt = "Coletar slime", en = "Collect slime" },
	["mutation.skip"] = { pt = "Pular com Robux", en = "Skip with Robux" },
	["mutation.useSkip"] = { pt = "Usar pulo guardado ({n})", en = "Use saved skip ({n})" },
	["trade.request"] = { pt = "Pedir troca", en = "Request trade" },
	["trade.accept"] = { pt = "Aceitar", en = "Accept" },
	["trade.decline"] = { pt = "Recusar", en = "Decline" },
	["trade.confirm"] = { pt = "Aceitar troca", en = "Accept trade" },
	["trade.unconfirm"] = { pt = "Desfazer aceite", en = "Undo accept" },
	["trade.cancel"] = { pt = "Cancelar troca", en = "Cancel trade" },
	["trade.rules"] = {
		pt = "Só moedas, slimes e materiais de chefe. Nunca Robux. Taxa de {fee}% das moedas some da economia. Slimes novos ficam {hours}h travados.",
		en = "Coins, slimes and boss materials only. Never Robux. A {fee}% coin fee is burned. New slimes are locked for {hours}h.",
	},
	["event.now"] = { pt = "EVENTO: {name} · {time}", en = "EVENT: {name} · {time}" },
	["event.next"] = {
		pt = "Próximo evento: {name} em {time}",
		en = "Next event: {name} in {time}",
	},

	-- Rodada 6 ---------------------------------------------------------------
	["menu.lab"] = { pt = "Laboratório", en = "Lab" },
	["menu.fusion"] = { pt = "Fusão ★", en = "Fusion ★" },
	["menu.eggs"] = { pt = "Ovos", en = "Eggs" },
	["menu.shop"] = { pt = "Loja", en = "Shop" },
	["menu.charges"] = { pt = "💰 Cargas", en = "💰 Charges" },
	["menu.atelier"] = { pt = "Ateliê", en = "Atelier" },
	["menu.zones"] = { pt = "Zonas", en = "Zones" },
	["menu.training"] = { pt = "Treino", en = "Training" },
	["menu.missions"] = { pt = "Missões", en = "Quests" },
	["menu.profile"] = { pt = "Perfil", en = "Profile" },
	["menu.ranking"] = { pt = "Rankings", en = "Rankings" },
	["menu.settings"] = { pt = "Opções", en = "Settings" },
	["panel.lab"] = { pt = "Laboratório", en = "Laboratory" },
	["panel.fusion"] = { pt = "Fusão de Estrelas", en = "Star Fusion" },
	["panel.eggs"] = { pt = "Ovos", en = "Eggs" },
	-- Rodada 8.
	["menu.storage"] = { pt = "Armazém", en = "Storage" },
	["panel.storage"] = { pt = "Armazém de Slimes", en = "Slime Storage" },
	["panel.sell"] = { pt = "Comprador de Slimes", en = "Slime Buyer" },
	["panel.reroll"] = { pt = "Reroll de Elemento", en = "Element Reroll" },
	-- Rodada 10.
	["panel.farm"] = { pt = "Estação de Farm", en = "Farm Station" },
	["panel.upgrades"] = { pt = "Melhorias do Laboratório", en = "Lab Upgrades" },
	["menu.upgrades"] = { pt = "Melhorias", en = "Upgrades" },
	["invite.button"] = { pt = "👥 Convidar", en = "👥 Invite" },
	["settings.notifications"] = { pt = "Avisos fora do jogo", en = "Out-of-game notifications" },
	["settings.notificationsHint"] = {
		pt = "Mutação pronta e Ovo de Chefe de volta (no máximo 1 aviso por dia; precisa permitir no Roblox).",
		en = "Mutation ready and Boss Egg back (at most 1 per day; must be allowed in Roblox).",
	},
	["settings.reduceFx"] = { pt = "Reduzir efeitos", en = "Reduce effects" },
	["hatch.skip"] = { pt = "Pular", en = "Skip" },
	["hatch.new"] = { pt = "NOVO!", en = "NEW!" },
	["eggs.odds"] = { pt = "Chances", en = "Odds" },
	["bag.equipBest"] = { pt = "Equipar Melhores", en = "Equip Best" },
	["bag.deleteMode"] = { pt = "Modo Excluir", en = "Delete Mode" },
	["panel.shop"] = { pt = "Loja", en = "Shop" },
	["panel.charges"] = { pt = "Mercado de Cargas (moedas)", en = "Charge Market (coins)" },
	["panel.atelier"] = { pt = "Ateliê", en = "Atelier" },
	["panel.zones"] = { pt = "Zonas e chances", en = "Zones and odds" },
	["panel.training"] = { pt = "Estação de Treino", en = "Training Station" },
	["panel.missions"] = { pt = "Missões e recompensas", en = "Quests and rewards" },
	["panel.profile"] = { pt = "Perfil", en = "Profile" },
	["panel.ranking"] = { pt = "Rankings", en = "Rankings" },
	["panel.settings"] = { pt = "Configurações", en = "Settings" },
	["common.close"] = { pt = "Fechar", en = "Close" },
	["loading.title"] = { pt = "Slime Mutation Lab", en = "Slime Mutation Lab" },
	["loading.body"] = { pt = "Preparando o laboratório...", en = "Preparing the lab..." },
	["loading.slow"] = {
		pt = "Ainda carregando seus dados. Se demorar, saia e entre de novo.",
		en = "Still loading your data. If it takes too long, rejoin.",
	},
	["iv.grade"] = { pt = "Nota", en = "Grade" },
	["iv.title"] = { pt = "Potencial (média {avg}%)", en = "Potential (average {avg}%)" },
	["iv.button"] = { pt = "IV", en = "IV" },
	["iv.fusionKeeps"] = {
		pt = "A fusão mantém o MAIOR IV de cada atributo entre os dois slimes.",
		en = "Fusion keeps the HIGHEST IV of each stat between both slimes.",
	},
	["iv.inherit"] = {
		pt = "O filhote herda os IVs dos pais (um dos dois em cada atributo, com pequena variação) e pode passar de 90%.",
		en = "The baby inherits the parents' IVs (one of them per stat, with a small variation) and can go above 90%.",
	},
	["training.rules"] = {
		pt = "Treine 1 atributo por vez. Moedas: +{gain}% por sessão, custo sobe com o IV, recarga e limite diário (00:00 UTC). Treino Turbo: +{turbo}% na hora. Ambos só até {cap}%; acima disso, só captura ou Incubadora de Mutação. IV 100% = +{bonus}% no atributo.",
		en = "Train 1 stat at a time. Coins: +{gain}% per session, cost grows with the IV, cooldown and daily limit (00:00 UTC). Turbo Training: +{turbo}% instantly. Both only up to {cap}%; above that, only capture or the Mutation Incubator. IV 100% = +{bonus}% on the stat.",
	},
	["training.status"] = {
		pt = "Sessões com moedas hoje: {left}/{total} · Treinos Turbo guardados: {credits}",
		en = "Coin sessions left today: {left}/{total} · Saved Turbo Trainings: {credits}",
	},
	["training.cooldown"] = { pt = "recarga {time}", en = "cooldown {time}" },
	["training.empty"] = { pt = "Você ainda não tem slimes.", en = "You don't have slimes yet." },
	["training.pick"] = { pt = "Escolha o slime", en = "Pick a slime" },
	["training.capped"] = {
		pt = "Já está em {cap}% ou mais. Acima disso, só captura ou herança na Incubadora de Mutação.",
		en = "Already at {cap}% or more. Above that, only capture or Mutation Incubator inheritance.",
	},
	["training.coins"] = { pt = "Treinar +{gain}% ({cost})", en = "Train +{gain}% ({cost})" },
	["training.turbo"] = {
		pt = "Turbo +{gain}% ({robux} Robux)",
		en = "Turbo +{gain}% ({robux} Robux)",
	},
	["training.turboCredit"] = {
		pt = "Turbo +{gain}% (guardado: {n})",
		en = "Turbo +{gain}% (saved: {n})",
	},
	["missions.daily"] = { pt = "Diárias · renova em {time}", en = "Daily · resets in {time}" },
	["missions.weekly"] = { pt = "Semanais · renova em {time}", en = "Weekly · resets in {time}" },
	["missions.reward"] = { pt = "Prêmio: {reward}", en = "Reward: {reward}" },
	["missions.claim"] = { pt = "Resgatar", en = "Claim" },
	["missions.claimed"] = { pt = "Resgatado", en = "Claimed" },
	["missions.reroll"] = { pt = "Trocar ({cost})", en = "Reroll ({cost})" },
	["missions.rerollFree"] = { pt = "Trocar (grátis)", en = "Reroll (free)" },
	["login.title"] = {
		pt = "Login diário · dia {day} de 7",
		en = "Daily login · day {day} of 7",
	},
	["login.day"] = { pt = "Dia {n}", en = "Day {n}" },
	["login.note"] = {
		pt = "Entre todo dia (00:00 UTC) para avançar. Perdeu um dia, volta para o Dia 1.",
		en = "Log in every day (00:00 UTC) to advance. Miss a day and it goes back to Day 1.",
	},
	["codes.title"] = { pt = "Código promocional", en = "Promo code" },
	["codes.placeholder"] = { pt = "Digite o código", en = "Type the code" },
	["codes.redeem"] = { pt = "Resgatar", en = "Redeem" },
	["group.title"] = { pt = "Grupo do jogo", en = "Game group" },
	["group.body"] = {
		pt = "Entre no grupo e ganhe {reward}, mais +{luck}% de sorte enquanto for membro.",
		en = "Join the group and get {reward}, plus +{luck}% luck while you're a member.",
	},
	["group.claim"] = { pt = "Já entrei: resgatar", en = "I joined: claim" },
	["profile.titles"] = { pt = "Título ativo: {title}", en = "Active title: {title}" },
	["profile.noTitles"] = {
		pt = "Complete elementos da Slimedex para ganhar títulos.",
		en = "Complete Slimedex elements to earn titles.",
	},
	["profile.trainers"] = { pt = "Treinadores de Elemento", en = "Element Trainers" },
	["profile.trainersHint"] = {
		pt = "Um treinador por bioma, perto da entrada. Vença na ordem para ganhar as insígnias.",
		en = "One trainer per biome, near the entrance. Beat them in order to earn the badges.",
	},
	["profile.badgeWon"] = { pt = "{badge} conquistada", en = "{badge} earned" },
	["profile.locked"] = {
		pt = "Vença o treinador anterior primeiro",
		en = "Beat the previous trainer first",
	},
	["profile.open"] = { pt = "Pronto para desafiar", en = "Ready to challenge" },
	["profile.team"] = { pt = "Time: {team}", en = "Team: {team}" },
	["profile.prize"] = { pt = "Prêmio: {reward}", en = "Reward: {reward}" },
	["profile.rematch"] = { pt = "Revanche em {time}", en = "Rematch in {time}" },
	["profile.badges"] = { pt = "Conquistas ({n}/{total})", en = "Achievements ({n}/{total})" },
	["ranking.hint"] = {
		pt = "Atualiza a cada poucos minutos. Placares também ficam na frente do laboratório.",
		en = "Updates every few minutes. Boards also stand in front of the lab.",
	},
	["ranking.empty"] = { pt = "Ainda sem dados.", en = "No data yet." },
	-- Rodada 16: semanais, novos globais e prêmio semanal.
	["ranking.tab.weekly"] = { pt = "Semanal", en = "Weekly" },
	["ranking.tab.global"] = { pt = "Global", en = "All-time" },
	["ranking.resetIn"] = { pt = "Reinicia em {time}", en = "Resets in {time}" },
	["ranking.weeklyHint"] = {
		pt = "Zera toda segunda às 00:00 UTC: todo mundo começa do zero. O top 3 de cada ranking ganha um título e uma borda na semana seguinte (só visual).",
		en = "Resets every Monday at 00:00 UTC: everyone starts from zero. The top 3 of each ranking get a title and a border for the next week (visual only).",
	},
	["ranking.you"] = { pt = "Você: {value}", en = "You: {value}" },
	["ranking.prizeActive"] = {
		pt = "Seu prêmio desta semana: {title}",
		en = "Your prize this week: {title}",
	},
	["ranking.podiums"] = { pt = "Pódios semanais: {n}", en = "Weekly podiums: {n}" },
	["ranking.prizeGranted"] = {
		pt = 'Parabéns! {place} lugar em {board} na semana passada. Título "{title}" até domingo.',
		en = 'Congrats! #{place} in {board} last week. Title "{title}" until Sunday.',
	},
	-- Rodada 17: nomes das colunas da lista de jogadores (leaderstats) e rodapés
	-- do placar físico. O Roblox traduz no cliente quando o texto da tela é
	-- IGUAL ao Source desta tabela (AutoLocalize).
	["stat.level"] = { pt = "Nível", en = "Level" },
	["stat.captures"] = { pt = "Capturas", en = "Catches" },
	["board.footer.global"] = { pt = "Vida inteira", en = "All-time" },
	["board.footer.power"] = {
		pt = "Melhor slime de cada jogador",
		en = "Each player's best slime",
	},
	["ranking.board.colecao"] = { pt = "Maior Coleção", en = "Biggest Collection" },
	["ranking.board.estrelas"] = { pt = "Total de Estrelas", en = "Total Stars" },
	["ranking.board.auras"] = { pt = "Capturas com Aura", en = "Aura Catches" },
	["ranking.board.nivel"] = { pt = "Maior Nível", en = "Highest Level" },
	["ranking.board.capturas"] = { pt = "Total de Capturas", en = "Total Catches" },
	["ranking.board.raros"] = { pt = "Lendários e Míticos", en = "Legendaries and Mythics" },
	["ranking.board.poder"] = { pt = "Slime Mais Poderoso", en = "Strongest Slime" },
	["ranking.board.capturas_semana"] = { pt = "Capturas da Semana", en = "Catches this Week" },
	["ranking.board.xp_semana"] = { pt = "XP da Semana", en = "XP this Week" },
	["ranking.board.raros_semana"] = { pt = "Raros da Semana", en = "Rares this Week" },
	["ranking.unit.colecao"] = { pt = "espécies", en = "species" },
	["ranking.unit.estrelas"] = { pt = "★", en = "★" },
	["ranking.unit.auras"] = { pt = "auras", en = "auras" },
	["ranking.unit.nivel"] = { pt = "nv", en = "lv" },
	["ranking.unit.capturas"] = { pt = "capturas", en = "catches" },
	["ranking.unit.raros"] = { pt = "raros", en = "rares" },
	["ranking.unit.poder"] = { pt = "poder", en = "power" },
	["ranking.unit.capturas_semana"] = { pt = "capturas", en = "catches" },
	["ranking.unit.xp_semana"] = { pt = "XP", en = "XP" },
	["ranking.unit.raros_semana"] = { pt = "raros", en = "rares" },
	["ranking.prize.capturas_semana"] = {
		pt = "🎯 Caçador da Semana",
		en = "🎯 Hunter of the Week",
	},
	["ranking.prize.xp_semana"] = { pt = "📈 Estrela da Semana", en = "📈 Star of the Week" },
	["ranking.prize.raros_semana"] = { pt = "💎 Lenda da Semana", en = "💎 Legend of the Week" },
	["settings.on"] = { pt = "ligado", en = "on" },
	["settings.off"] = { pt = "desligado", en = "off" },
	["settings.sound"] = { pt = "Efeitos sonoros", en = "Sound effects" },
	["settings.music"] = { pt = "Música", en = "Music" },
	["settings.low"] = { pt = "Gráficos leves", en = "Low graphics" },
	["settings.lowHint"] = {
		pt = "Desliga sombras, partículas e pós-efeitos. Bom para celulares mais simples.",
		en = "Turns off shadows, particles and post effects. Good for simpler phones.",
	},
	["settings.language"] = { pt = "Idioma", en = "Language" },
	["dex.rewards"] = { pt = "Recompensas da Slimedex", en = "Slimedex rewards" },
	["dex.claim"] = { pt = "Resgatar", en = "Claim" },
	["dex.bestGrade"] = { pt = "melhor nota {grade}", en = "best grade {grade}" },
	["shop.passes"] = { pt = "Gamepasses (permanentes)", en = "Gamepasses (permanent)" },
	["shop.owned"] = { pt = "Já é seu", en = "Owned" },
	["shop.buy"] = { pt = "Comprar ({robux} Robux)", en = "Buy ({robux} Robux)" },
	["shop.simulate"] = { pt = "Simular (Studio)", en = "Simulate (Studio)" },
	["shop.serverLuck"] = {
		pt = "Sorte do Servidor ativa: x2 por {time} (presente de {name})",
		en = "Server Luck active: x2 for {time} (gift from {name})",
	},
	-- Rodada 7: nível do jogador.
	["level.short"] = { pt = "Nv", en = "Lv" },
	["level.max"] = { pt = "Nível máximo!", en = "Max level!" },
	["level.up"] = { pt = "NÍVEL {level}!", en = "LEVEL {level}!" },
	["level.locked"] = { pt = "🔒 Nv {level}", en = "🔒 Lv {level}" },
	["level.lockedHint"] = {
		pt = "Acompanha você, mas só luta a partir do nível {level}.",
		en = "Follows you, but only battles from level {level}.",
	},
	["level.need"] = { pt = "Nv {level} para lutar", en = "Lv {level} to battle" },
	["level.zoneLocked"] = { pt = "Libera no nível {level}", en = "Unlocks at level {level}" },
	["level.chargeLocked"] = { pt = "Libera no nível {level}", en = "Unlocks at level {level}" },
	-- Rodada 7: mapa maior (viagem rápida e corrida).
	["travel.title"] = { pt = "Pontos de viagem", en = "Travel points" },
	["travel.go"] = { pt = "Viajar", en = "Travel" },
	["travel.locked"] = {
		pt = "Descubra este ponto para liberar",
		en = "Discover this point to unlock",
	},
	["travel.discovered"] = {
		pt = "Ponto de viagem descoberto: {name}!",
		en = "Travel point discovered: {name}!",
	},
	["sprint.button"] = { pt = "Correr", en = "Sprint" },
	["menu.travel"] = { pt = "Viagem", en = "Travel" },
	-- Rodada 7: evento de Natal.
	["menu.natal"] = { pt = "🎄 Natal", en = "🎄 Christmas" },
	["panel.natal"] = { pt = "Natal na Vila Nevada", en = "Christmas in Snowy Village" },
	["natal.summary"] = {
		pt = "Hoje: {earned}/{cap} Flocos de luta e captura (missões e calendário não contam). O evento acaba em {left}.",
		en = "Today: {earned}/{cap} Flakes from battles and captures (missions and calendar don't count). Event ends in {left}.",
	},
	["natal.nevasca"] = {
		pt = "❄ Nevasca agora: Flocos em dobro!",
		en = "❄ Blizzard now: double Flakes!",
	},
	["natal.howto"] = {
		pt = "Entre pelo portal decorado perto da praça. Lute e capture na Vila Nevada para ganhar Flocos.",
		en = "Enter through the decorated portal near the plaza. Battle and capture in Snowy Village to earn Flakes.",
	},
	["natal.advent"] = { pt = "Calendário do Advento", en = "Advent Calendar" },
	["natal.adventLocked"] = {
		pt = "Esse presente ainda não chegou.",
		en = "This gift hasn't arrived yet.",
	},
	["natal.adventHint"] = {
		pt = "Um presente por dia até 25/12 (o do dia 25 é especial). Dia perdido pode ser recuperado com Flocos.",
		en = "One gift per day until Dec 25 (the 25th is special). Missed days can be recovered with Flakes.",
	},
	["natal.shop"] = { pt = "Loja de Natal", en = "Christmas Shop" },
	["natal.buy"] = { pt = "Comprar", en = "Buy" },
	["natal.owned"] = { pt = "Já tem", en = "Owned" },
	["natal.missions"] = { pt = "Missões de Natal (hoje)", en = "Christmas Missions (today)" },
	["natal.claim"] = { pt = "Resgatar", en = "Claim" },
	["natal.passFair"] = {
		pt = "Opcional: todos os slimes de Natal saem jogando, sem Robux.",
		en = "Optional: every Christmas slime can be earned by playing, no Robux needed.",
	},
	["natal.passOwned"] = {
		pt = "Você tem o Passe de Natal ✓",
		en = "You own the Christmas Pass ✓",
	},
	["natal.off"] = {
		pt = "Nenhum evento acontecendo agora.",
		en = "No event running right now.",
	},
	["natal.flocos"] = { pt = "Flocos", en = "Flakes" },

	-- Rodada 10 (parte 1/2): loja, captura, tutorial.
	["shop.tab.destaques"] = { pt = "Destaques", en = "Featured" },
	["shop.tab.ovos"] = { pt = "Ovos", en = "Eggs" },
	["shop.tab.passes"] = { pt = "Passes", en = "Passes" },
	["shop.tab.cosmeticos"] = { pt = "Cosméticos", en = "Cosmetics" },
	["shop.tab.aceleradores"] = { pt = "Aceleradores", en = "Boosters" },
	["shop.tab.moedas"] = { pt = "Cargas (moedas)", en = "Charges (coins)" },
	["shop.badge.valor"] = { pt = "Melhor valor", en = "Best value" },
	["shop.badge.entrada"] = { pt = "Entrada", en = "Starter" },
	["shop.badge.unico"] = { pt = "1x por conta", en = "Once per account" },
	["shop.badge.permanente"] = { pt = "Permanente", en = "Permanent" },
	["shop.confirm"] = { pt = "Comprar", en = "Buy" },
	["shop.confirmProduct"] = { pt = "Comprar {name}?", en = "Buy {name}?" },
	["shop.confirmPass"] = { pt = "Comprar o passe {name}?", en = "Buy the {name} pass?" },
	["shop.odds"] = { pt = "Chances", en = "Odds" },
	["shop.preview"] = { pt = "Prévia", en = "Preview" },
	["shop.empty"] = { pt = "Nada por aqui agora.", en = "Nothing here right now." },
	["shop.notForSale"] = {
		pt = "Esse item ainda não está à venda. Volte em breve!",
		en = "This item isn't for sale yet. Come back soon!",
	},
	["shop.fair"] = {
		pt = "Tudo da loja também se consegue jogando: Robux só economiza tempo. Moedas não se compram com Robux. Itens aleatórios mostram as Chances antes da compra. Aura e cosméticos são só visuais.",
		en = "Everything in the shop can also be earned by playing: Robux only saves time. Coins can't be bought with Robux. Random items show their Odds before purchase. Auras and cosmetics are visual only.",
	},
	["capture.success"] = { pt = "Capturado!", en = "Captured!" },
	["capture.superRare"] = { pt = "SUPER RARO capturado!", en = "SUPER RARE captured!" },
	["capture.escaped"] = { pt = "Escapou!", en = "It escaped!" },
	["capture.fled"] = { pt = "Fugiu!", en = "It fled!" },
	["capture.skip"] = { pt = "Pular ⏭", en = "Skip ⏭" },
	["capture.iv"] = { pt = "IV {avg}% · nota {grade}", en = "IV {avg}% · grade {grade}" },
}

function Locale.t(key: string, args: { [string]: any }?): string
	local entry = STRINGS[key]
	local text = if entry == nil then key else (entry :: any)[Locale.language] or entry.pt
	if args ~= nil then
		text = string.gsub(text, "{(%w+)}", function(name: string): string
			local value = args[name]
			return if value ~= nil then tostring(value) else "{" .. name .. "}"
		end)
	end
	return text
end

-- Idioma pelo LocaleId do Roblox ("pt-br" → pt; qualquer outro → en).
function Locale.fromLocaleId(localeId: string?): string
	if type(localeId) == "string" and string.sub(string.lower(localeId), 1, 2) == "pt" then
		return "pt"
	end
	return "en"
end

-- Linhas para uma LocalizationTable (Source em pt-BR, tradução en).
-- Formato de LocalizationTable:SetEntries.
function Locale.entries(): { any }
	local rows = {}
	for key, entry in STRINGS do
		table.insert(rows, {
			Key = key,
			Source = entry.pt,
			Context = "",
			Example = "",
			Values = { ["pt-br"] = entry.pt, en = entry.en },
		})
	end
	table.sort(rows, function(a, b)
		return a.Key < b.Key
	end)
	return rows
end

-- Todas as chaves (o teste confere que toda chave tem pt e en).
function Locale.keys(): { [string]: { pt: string, en: string } }
	return STRINGS
end

-- Rodada 8: textos do Ateliê 2.0 e nomes do catálogo (arquivo separado).
do
	local ok, className = pcall(function()
		return script.ClassName
	end)
	local extra = if ok and className == "ModuleScript"
		then require(script.Parent.LocaleCosmetics) :: any
		else (require :: any)("./LocaleCosmetics")
	for key, entry in extra do
		STRINGS[key] = entry
	end
end

-- Rodada 15: chave de busca sem acento e sem maiúscula. string.lower não mexe
-- em letra acentuada ("LENDÁRIO" virava "lendÁrio"), e a busca do Depósito
-- não achava "lendário" digitado em maiúsculas (nem "lendario" sem acento).
local FOLD: { [string]: string } = {
	["á"] = "a",
	["à"] = "a",
	["â"] = "a",
	["ã"] = "a",
	["ä"] = "a",
	["Á"] = "a",
	["À"] = "a",
	["Â"] = "a",
	["Ã"] = "a",
	["Ä"] = "a",
	["é"] = "e",
	["ê"] = "e",
	["è"] = "e",
	["É"] = "e",
	["Ê"] = "e",
	["È"] = "e",
	["í"] = "i",
	["î"] = "i",
	["Í"] = "i",
	["Î"] = "i",
	["ó"] = "o",
	["ô"] = "o",
	["õ"] = "o",
	["ö"] = "o",
	["Ó"] = "o",
	["Ô"] = "o",
	["Õ"] = "o",
	["Ö"] = "o",
	["ú"] = "u",
	["ü"] = "u",
	["Ú"] = "u",
	["Ü"] = "u",
	["ç"] = "c",
	["Ç"] = "c",
	["ñ"] = "n",
	["Ñ"] = "n",
}

function Locale.searchKey(text: string): string
	local out = {}
	for _, code in utf8.codes(text) do
		local char = utf8.char(code)
		table.insert(out, FOLD[char] or string.lower(char))
	end
	return table.concat(out)
end

return Locale
