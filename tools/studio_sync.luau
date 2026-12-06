-- Rodada 10: aplica o repositório no Studio (modo Edit) sem o plugin do Rojo.
-- Pré-requisitos: `python tools/studio_manifest.py` e
-- `python -m http.server 8765 --bind 127.0.0.1` na pasta do projeto.
-- Só troca o Source que mudou; cria o que falta; não apaga nada.

local HttpService = game:GetService("HttpService")
local BASE = "http://127.0.0.1:8765/"

local manifest = HttpService:JSONDecode(HttpService:GetAsync(BASE .. ".studio_manifest.json"))
local created, updated, same = 0, 0, 0

local function ensure(path: { string }, className: string): Instance
	local node: Instance = game:GetService(path[1])
	for index = 2, #path do
		local name = path[index]
		local child = node:FindFirstChild(name)
		local wanted = if index == #path then className else nil
		if child == nil then
			child = Instance.new(wanted or "Folder")
			child.Name = name
			child.Parent = node
			created += 1
		elseif wanted ~= nil and child.ClassName ~= wanted then
			-- Classe mudou (pasta virou script ou vice-versa): recria e muda os filhos.
			local replacement = Instance.new(wanted)
			replacement.Name = name
			for _, grandChild in child:GetChildren() do
				grandChild.Parent = replacement
			end
			child:Destroy()
			replacement.Parent = node
			child = replacement
			created += 1
		end
		node = child :: Instance
	end
	return node
end

for _, entry in manifest do
	local instance = ensure(entry.path, entry.className)
	if entry.file ~= nil then
		local source = HttpService:GetAsync(BASE .. entry.file)
		if (instance :: any).Source ~= source then
			(instance :: any).Source = source
			updated += 1
		else
			same += 1
		end
	end
end

return `criados {created}, atualizados {updated}, iguais {same}`
