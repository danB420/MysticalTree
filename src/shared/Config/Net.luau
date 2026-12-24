--!strict
-- Remote rate limits (token bucket). Not balance; security tuning.

local Net = {}

Net.DefaultRate = table.freeze({ PerSecond = 5, Burst = 10 })
-- Remotes a player may honestly use faster: cracking a seed is quick clicking, attacks come with every swing.
Net.Rates = table.freeze({
	HomeAction = table.freeze({ PerSecond = 9, Burst = 18 }),
	UseAbility = table.freeze({ PerSecond = 9, Burst = 18 }),
}) :: { [string]: { PerSecond: number, Burst: number } }
Net.ViolationsBeforeKick = 50
Net.ViolationsForgivenPerSecond = 1

return table.freeze(Net)
