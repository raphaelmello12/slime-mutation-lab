--!strict

-- Rodada 12: Pistola de Vácuo como centro da caça. Puro (Lune).
-- Números em Config/Gun. O servidor usa estas funções para validar o que o
-- cliente pede (começar a luta de longe, começar/concluir a aspiração).

local GunRules = {}

GunRules.TRACKS = { "range", "aspire" }

local function upgrades(data: any): { [string]: number }
	if type(data.gunUpgrades) ~= "table" then
		data.gunUpgrades = {}
	end
	return data.gunUpgrades
end

function GunRules.level(data: any, track: string): number
	local value = (if type(data.gunUpgrades) == "table" then data.gunUpgrades[track] else nil)
	if type(value) ~= "number" or value ~= value or value < 0 then
		return 0
	end
	return math.floor(value)
end

-- Alcance (studs) para começar a luta e para aspirar.
function GunRules.range(config: any, data: any): number
	local rules = config.Gun.range
	local level = math.min(GunRules.level(data, "range"), rules.maxLevel)
	return rules.base + rules.perLevel * level
end

-- Segundos segurando para aspirar.
function GunRules.aspireSeconds(config: any, data: any): number
	local rules = config.Gun.aspire
	local level = math.min(GunRules.level(data, "aspire"), rules.maxLevel)
	return math.max(rules.minSeconds, rules.baseSeconds - rules.perLevel * level)
end

-- Custo da próxima melhoria de `track` a partir de `current` (nil = no máximo).
function GunRules.upgradeCost(config: any, track: string, current: number): number?
	local rules = config.Gun[track]
	if type(rules) ~= "table" or current >= rules.maxLevel then
		return nil
	end
	return math.floor(rules.baseCost * rules.growth ^ current + 0.5)
end

function GunRules.upgradeLevelNeeded(config: any, track: string, current: number): number
	local rules = config.Gun[track]
	return rules.minLevel + current * rules.levelStep
end

-- Códigos: "bad_track", "max", "level", "coins".
function GunRules.upgradeDeny(data: any, config: any, track: any, playerLevel: number): string?
	if type(track) ~= "string" or table.find(GunRules.TRACKS, track) == nil then
		return "bad_track"
	end
	local current = GunRules.level(data, track)
	local cost = GunRules.upgradeCost(config, track, current)
	if cost == nil then
		return "max"
	end
	if playerLevel < GunRules.upgradeLevelNeeded(config, track, current) then
		return "level"
	end
	if (tonumber(data.coins) or 0) < cost then
		return "coins"
	end
	return nil
end

-- Compra (chame depois de upgradeDeny == nil). Devolve o custo.
function GunRules.buyUpgrade(data: any, config: any, track: string): number
	local current = GunRules.level(data, track)
	local cost = GunRules.upgradeCost(config, track, current) :: number
	data.coins -= cost
	upgrades(data)[track] = current + 1
	return cost
end

-- Começar a luta com a pistola. `input`:
--   distance (studs do jogador ao selvagem), range, busy (já em luta com
--   alguém), alive (modelo ainda no mundo), fighting (o jogador já está em luta).
-- Códigos: "gone", "busy", "fighting", "far".
function GunRules.fightDeny(config: any, input: any): string?
	if input.alive ~= true then
		return "gone"
	end
	if input.busy == true then
		return "busy"
	end
	if input.fighting == true then
		return "fighting"
	end
	local distance = tonumber(input.distance)
	if distance == nil or distance ~= distance then
		return "far"
	end
	if distance > (tonumber(input.range) or 0) + (config.Gun.rangeTolerance or 0) then
		return "far"
	end
	return nil
end

-- Começar a aspirar. `input`:
--   hasSession, kind ("wild"...), sameTarget (a luta é deste jogador com ESTE
--   selvagem), stunned, stunnedLeft (s), distance, range, chargeOwned,
--   chargeKnown (a carga existe no Config), throwsLeft, space (captura cabe
--   no laboratório ou Depósito).
-- Rodada 13: o nível da carga (PlayerLevel.chargeLevels) trava só a COMPRA com
-- moedas. Carga que o jogador TEM (Robux, missão, código, chefe, evento) sempre
-- pode ser usada. Antes, Super (nv 12) e Mestra (nv 25) ganhas cedo ficavam
-- presas no pente com "ainda não libera no seu nível".
-- Códigos: "no_fight", "not_wild", "not_yours", "not_stunned", "woke",
--   "far", "bad_charge", "no_charge", "no_throws", "no_space".
function GunRules.aspireStartDeny(config: any, input: any): string?
	if input.hasSession ~= true then
		return "no_fight"
	end
	if input.kind ~= "wild" then
		return "not_wild"
	end
	if input.sameTarget ~= true then
		return "not_yours"
	end
	if input.stunned ~= true then
		return "not_stunned"
	end
	if (tonumber(input.stunnedLeft) or 0) <= 0 then
		return "woke"
	end
	local distance = tonumber(input.distance)
	if
		distance == nil
		or distance ~= distance
		or distance > (tonumber(input.range) or 0) + (config.Gun.rangeTolerance or 0)
	then
		return "far"
	end
	if input.chargeKnown ~= true then
		return "bad_charge"
	end
	if (tonumber(input.chargeOwned) or 0) <= 0 then
		return "no_charge"
	end
	if (tonumber(input.throwsLeft) or 0) <= 0 then
		return "no_throws"
	end
	if input.space ~= true then
		return "no_space"
	end
	return nil
end

-- Concluir a aspiração: o servidor mede o tempo segurando (não confia no cliente).
-- Códigos: "not_started", "too_soon", "timeout".
function GunRules.aspireFinishDeny(
	config: any,
	startedAt: number?,
	now: number,
	seconds: number
): string?
	if type(startedAt) ~= "number" then
		return "not_started"
	end
	local held = now - startedAt
	if held < seconds - (config.Gun.aspireTolerance or 0) then
		return "too_soon"
	end
	if held > seconds + (config.Gun.aspireTimeout or 8) then
		return "timeout"
	end
	return nil
end

-- Tecla 1..N → id da carga (na ordem de Config.Charges).
function GunRules.chargeForKey(config: any, index: any): string?
	if type(index) ~= "number" then
		return nil
	end
	local charge = config.Charges[math.floor(index)]
	return if charge ~= nil then charge.id else nil
end

-- Cor do feixe de cada carga (RGB).
GunRules.CHARGE_COLORS = {
	carga_basica = { 110, 220, 255 },
	carga_boa = { 120, 255, 140 },
	carga_super = { 255, 210, 80 },
	carga_mestra = { 220, 120, 255 },
}

function GunRules.chargeColor(chargeId: string): { number }
	return GunRules.CHARGE_COLORS[chargeId] or { 126, 255, 170 }
end

-- Rodada 15 (bateria de bugs): o clique/toque com a pistola não pode atirar
-- quando cai em cima da interface. O Tool.Activated dispara mesmo em painéis
-- que não são botões (Frame/TextLabel com Active = false), e o tiro começava
-- uma luta ou a aspiração ao clicar no painel da luta, na Bolsa etc.
-- `entries` = objetos de interface sob o ponteiro, já resumidos pelo cliente:
-- { visible, transparency (fundo, 0..1), interactive (botão/caixa de texto),
-- passThrough (ex.: a barra de progresso da aspiração) }.
function GunRules.pointerBlocked(entries: { any }): boolean
	for _, entry in entries do
		if entry.visible == true and entry.passThrough ~= true then
			if entry.interactive == true then
				return true
			end
			local transparency = tonumber(entry.transparency) or 1
			if transparency < 0.9 then
				return true
			end
		end
	end
	return false
end

return GunRules
