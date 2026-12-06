--!strict

-- Rodada 16: imitação mínima de OrderedDataStore/DataStore na memória, para o
-- Studio com Mock (sem API de DataStore). Ranking local: só quem jogou neste
-- servidor, e some quando a sessão acaba. Puro (roda no Lune).
--
-- Mesma interface usada pelo LeaderboardService:
--   store:SetAsync(key, value)
--   store:GetAsync(key)
--   store:GetSortedAsync(ascending, pageSize):GetCurrentPage() → { { key, value } }

local MemoryOrderedStore = {}
MemoryOrderedStore.__index = MemoryOrderedStore

export type Store = typeof(setmetatable({} :: { values: { [string]: any } }, MemoryOrderedStore))

local registry: { [string]: Store } = {}

function MemoryOrderedStore.new(): Store
	return setmetatable({ values = {} }, MemoryOrderedStore)
end

-- Um store por nome (como o DataStoreService faz).
function MemoryOrderedStore.get(name: string): Store
	local existing = registry[name]
	if existing ~= nil then
		return existing
	end
	local store = MemoryOrderedStore.new()
	registry[name] = store
	return store
end

-- Só para testes: esquece todos os stores.
function MemoryOrderedStore.reset()
	table.clear(registry)
end

function MemoryOrderedStore.SetAsync(self: Store, key: string, value: any)
	self.values[tostring(key)] = value
end

function MemoryOrderedStore.GetAsync(self: Store, key: string): any
	return self.values[tostring(key)]
end

function MemoryOrderedStore.GetSortedAsync(self: Store, ascending: boolean, pageSize: number): any
	local rows = {}
	for key, value in self.values do
		if type(value) == "number" then
			table.insert(rows, { key = key, value = value })
		end
	end
	table.sort(rows, function(a, b)
		if a.value ~= b.value then
			if ascending then
				return a.value < b.value
			end
			return a.value > b.value
		end
		return a.key < b.key
	end)
	while #rows > pageSize do
		table.remove(rows)
	end
	return {
		GetCurrentPage = function(_self: any)
			return rows
		end,
	}
end

return MemoryOrderedStore
