--!strict
-- The Heart of the Home Tree (dan 2026-12-24): touch it once a day, light runs through the roots of the whole tree, and it
-- gives one of three blessings for a while. PROVISIONAL values.

local Heart = {}

Heart.At = Vector3.new(38, 10, 0) -- where it hangs: the hollow under the tree
Heart.Reach = 19 -- flat studs; its roots spread 15 wide
Heart.Height = 16
Heart.ReachSlack = 5 -- latency allowance on the server
Heart.Seconds = 1800 -- how long a blessing lasts, on the clock

export type Blessing = {
	title: string,
	text: string, -- shown when it is given
	short: string, -- on the HUD
	icon: string,
	color: Color3,
	weight: number,
	xp: number, -- multipliers, 1 = nothing
	gold: number,
	luck: number, -- on the odds of every hatch tier above Common
}

Heart.Blessings = table.freeze({
	luck = table.freeze({
		title = "Blessing of the Seed",
		text = "Rare hatches are half again as likely for 30 minutes.",
		short = "+50% rare hatches",
		icon = "seed",
		color = Color3.fromRGB(190, 170, 255),
		weight = 1,
		xp = 1,
		gold = 1,
		luck = 1.5,
	}),
	gold = table.freeze({
		title = "Blessing of the Harvest",
		text = "You earn 25% more gold for 30 minutes.",
		short = "+25% gold",
		icon = "gold",
		color = Color3.fromRGB(240, 206, 124),
		weight = 1,
		xp = 1,
		gold = 1.25,
		luck = 1,
	}),
	xp = table.freeze({
		title = "Blessing of the Sap",
		text = "You earn 25% more XP for 30 minutes.",
		short = "+25% XP",
		icon = "xp",
		color = Color3.fromRGB(130, 226, 200),
		weight = 1,
		xp = 1.25,
		gold = 1,
		luck = 1,
	}),
}) :: { [string]: Blessing }
Heart.Order = table.freeze({ "luck", "gold", "xp" })

return table.freeze(Heart)
