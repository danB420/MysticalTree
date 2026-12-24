--!strict
-- Pure XP curve helpers.

local Curves = {}

export type Curve = { read Base: number, read Exponent: number }

function Curves.xpToNext(curve: Curve, level: number): number
	return math.floor(curve.Base * level ^ curve.Exponent + 0.5)
end

function Curves.totalXpToReach(curve: Curve, level: number): number
	local total = 0
	for l = 1, level - 1 do
		total += Curves.xpToNext(curve, l)
	end
	return total
end

return table.freeze(Curves)
