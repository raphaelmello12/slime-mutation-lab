-- Uso: lune run tools/simulate_hatches -- [chocas] [seed]
-- Padrão: 200000 chocas, seed 2.

local Odds = require("./odds")

local function argument(index: number): string?
	local ok, process = pcall(require, "@lune/process")
	if not ok or type(process) ~= "table" then
		return nil
	end
	local args = process.args
	if type(args) ~= "table" then
		return nil
	end
	local value = args[index]
	if type(value) ~= "string" or value == "" then
		return nil
	end
	return value
end

local hatches = tonumber(argument(1)) or 200000
local seed = tonumber(argument(2)) or 2
local report = Odds.simulate(hatches, seed)
print(table.concat(report.lines, "\n"))
if not report.ok then
	error("A distribuição observada ficou fora da tolerância.")
end
