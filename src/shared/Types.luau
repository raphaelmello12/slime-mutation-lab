--!strict

-- Formato salvo no DataStore. Mantenha arrays sem buracos
-- (use table.insert / table.remove; nunca `lista[i] = nil`).

export type SlimeInstance = {
	uid: string,
	slimeId: string,
	mutations: { string },
	level: number,
	obtainedAt: number,
	auraId: string,
	inFlask: boolean,
}

export type PlayerData = {
	coins: number,
	coinRemainder: number,
	inventory: { SlimeInstance },
	maxSlots: number,
	unlockedZones: { string },
	lastSeen: number,
	stats: {
		hatches: number,
	},
	gunLevel: number,
	charges: { [string]: number },
	capturePity: { [string]: number },
	hatchPity: { [string]: number },
	dropPity: { [string]: number },
	eggTokens: { [string]: number },
	catalysts: { [string]: number },
	cosmetics: { string },
	shelfSlots: number,
	shelf: { string },
}

local Types = {}

return Types
