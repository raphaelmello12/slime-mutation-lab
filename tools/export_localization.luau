-- Exporta as chaves do Locale para CSV (formato de Localization Table do Creator Hub).
-- `lune run tools/export_localization` → localization/slime_lab.csv

local fs = require("@lune/fs")

local Locale = require("../src/shared/Locale")

local function cell(text: string): string
	return '"' .. string.gsub(text, '"', '""') .. '"'
end

local lines = { "Key,Source,Context,Example,pt-br,en" }
for _, row in Locale.entries() do
	table.insert(
		lines,
		table.concat({
			cell(row.Key),
			cell(row.Source),
			cell(""),
			cell(""),
			cell(row.Values["pt-br"]),
			cell(row.Values.en),
		}, ",")
	)
end
if not fs.isDir("localization") then
	fs.writeDir("localization")
end
fs.writeFile("localization/slime_lab.csv", table.concat(lines, "\n") .. "\n")
print(`{#lines - 1} chaves exportadas para localization/slime_lab.csv`)
