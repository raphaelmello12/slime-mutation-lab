--!strict

local TypeChart = {}

function TypeChart.multiplier(
	chartConfig: any,
	attackerElementId: string,
	defenderElementId: string
): number
	local fallback = chartConfig.defaultMultiplier
	if type(fallback) ~= "number" then
		fallback = 1
	end
	local row = chartConfig.chart[attackerElementId]
	if type(row) ~= "table" then
		return fallback
	end
	local value = row[defenderElementId]
	if type(value) ~= "number" then
		return fallback
	end
	return value
end

return TypeChart
