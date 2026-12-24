--!strict
-- Pure helpers for weighted / percentage tables. Used by the server for rolls
-- and by Validate for startup checks. No Roblox services: unit-testable.

local Odds = {}

local EPSILON = 1e-6

export type Weights = { [string]: number }

-- Returns true when every weight is a finite number >= 0 and they sum to `expectedTotal`.
function Odds.check(weights: Weights, expectedTotal: number): (boolean, string?)
	local total = 0
	for key, weight in weights do
		if type(weight) ~= "number" or weight ~= weight or weight < 0 or weight == math.huge then
			return false, `invalid weight for {key}: {weight}`
		end
		total += weight
	end
	if math.abs(total - expectedTotal) > EPSILON then
		return false, `weights total {total}, expected {expectedTotal}`
	end
	return true, nil
end

-- Picks a key with probability proportional to its weight. `order` fixes iteration order so a
-- given random number always maps to the same result (reproducible tests and audits).
function Odds.roll(weights: Weights, order: { string }, rng: Random): string
	local total = 0
	for _, key in order do
		total += weights[key] or 0
	end
	local pick = rng:NextNumber() * total
	local running = 0
	for _, key in order do
		running += weights[key] or 0
		if pick < running then
			return key
		end
	end
	return order[#order]
end

-- The same table with every chance except `common` multiplied by `luck`; `common` gives up what the others gain.
function Odds.favour(weights: Weights, common: string, luck: number): Weights
	if luck == 1 then
		return weights
	end
	local out: Weights = {}
	local total, others = 0, 0
	for key, weight in weights do
		total += weight
		if key ~= common then
			others += weight
		end
	end
	local real = if others > 0 then math.min(luck, total / others) else 1 -- never more than everything
	for key, weight in weights do
		out[key] = if key == common then total - others * real else weight * real
	end
	return out
end

return table.freeze(Odds)
