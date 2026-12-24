--!strict
-- Every quest as data: the Main Story of the Enchanted Forest, its biome quests and the daily templates.
-- The engine is Systems/Quests (rules in Logic/QuestLogic); Elder Rowan's spoken text is in Content/Dialogue.
--
-- Objective kinds
--   counted while the quest is active: kill (target species), claim, bank, attach, hatch (target species), feed,
--     gather, chest, forge, income (amount of gold), ritual, talk (target npc), visit (target spot), boss (target)
--   read from the player's current state: level, team, creatureLevel, station, discover (target place)
--   lifetime = true: deeds from before the quest started count too (bosses, elites)
-- guide: where the fireflies lead ("station:x", "place:x", "creature:x", "food", "strand", "bridge", "boss").

local Features = require(script.Parent.Parent.Config.Features)

export type Category = "main" | "biome" | "daily"
export type ObjectiveKind =
	"kill"
	| "claim"
	| "bank"
	| "attach"
	| "hatch"
	| "feed"
	| "gather"
	| "chest"
	| "forge"
	| "income"
	| "ritual"
	| "talk"
	| "visit"
	| "boss"
	| "level"
	| "team"
	| "creatureLevel"
	| "station"
	| "discover"
export type Objective = {
	kind: ObjectiveKind,
	target: string?,
	count: number,
	text: string,
	guide: string?,
	lifetime: boolean?,
}
export type QuestDef = {
	id: string,
	category: Category,
	title: string,
	story: string, -- the journal entry
	objectives: { Objective },
	rewards: { [string]: any }, -- Systems/Rewards table
	requires: string?, -- quest that has to be done first
	minLevel: number?,
	turnIn: string?, -- npc who has to hear it (story quests); nil = claimed from the journal
	order: number,
}

local MAIN: { QuestDef } = {
	{
		id = "ms_quiet_tree",
		category = "main",
		order = 1,
		title = "The Quiet Tree",
		story = "The leaves of the Mother Tree have stopped singing. An old voice near the eastern path may know why.",
		objectives = {
			{
				kind = "talk",
				target = "guide",
				count = 1,
				text = "Speak with Elder Rowan",
				guide = "station:guide",
			},
		},
		rewards = { xp = 25, gold = 20 },
		turnIn = "guide",
	},
	{
		id = "ms_first_steps",
		category = "main",
		order = 2,
		title = "Beyond the Bridge",
		story = "The creatures of the forest have grown restless without the World Beast. When one falls, its soul "
			.. "curls up into a seed. Carry one home before the forest claims it back.",
		objectives = {
			{ kind = "kill", count = 1, text = "Defeat a forest creature", guide = "creature:any" },
			{
				kind = "bank",
				count = 1,
				text = "Place a Soul Seed in the Seed Vault",
				guide = "station:vault",
			},
		},
		rewards = { xp = 60, gold = 30, food = { GoldenApple = 2 } },
		requires = "ms_quiet_tree",
		turnIn = "guide",
	},
	{
		id = "ms_heartbeat",
		category = "main",
		order = 3,
		title = "A Second Heartbeat",
		story = "The Soul Strands hang from the Mother Tree's oldest root. What sleeps there wakes as a friend.",
		objectives = {
			{ kind = "hatch", count = 1, text = "Hatch a seed on a Soul Strand", guide = "strand" },
			{ kind = "team", count = 1, text = "Add a companion to your team" },
		},
		rewards = { xp = 100, gold = 50, food = { GoldenApple = 3 } },
		requires = "ms_first_steps",
		turnIn = "guide",
	},
	{
		id = "ms_side_by_side",
		category = "main",
		order = 4,
		title = "Side by Side",
		story = "The Beast Master never fought alone, and never let a friend go hungry. Both are worth learning.",
		objectives = {
			{
				kind = "kill",
				count = 6,
				text = "Defeat creatures with your companion",
				guide = "creature:any",
			},
			{ kind = "gather", count = 4, text = "Gather Golden Apples", guide = "food" },
			{ kind = "feed", count = 3, text = "Feed Golden Apples to a companion" },
		},
		rewards = { xp = 150, gold = 80 },
		requires = "ms_heartbeat",
		turnIn = "guide",
	},
	{
		id = "ms_lake",
		category = "main",
		order = 5,
		title = "The Lake That Remembers",
		story = "On warm evenings the Beast Master sat among the willows and watched the lotus open. "
			.. "If anything remembers that last evening, it is the water.",
		objectives = {
			{
				kind = "discover",
				target = "ef_lotus_lake",
				count = 1,
				text = "Find Lotus Lake",
				guide = "place:ef_lotus_lake",
			},
			{
				kind = "discover",
				target = "ef_willowmere",
				count = 1,
				text = "Find Willowmere, south of the lake",
				guide = "place:ef_willowmere",
			},
		},
		rewards = { xp = 200, gold = 100, food = { GoldenApple = 5 } },
		requires = "ms_side_by_side",
		turnIn = "guide",
	},
	{
		id = "ms_tracks",
		category = "main",
		order = 6,
		title = "Tracks in the Moss",
		story = "One pair of boots left Willowmere, heading east. Foxcats have been worrying the trail ever since; "
			.. "they are drawn to anything that smells of the Beast Master.",
		objectives = {
			{
				kind = "kill",
				target = "ef_foxcat",
				count = 3,
				text = "Defeat Foxcats on the trail",
				guide = "creature:ef_foxcat",
			},
			{ kind = "level", count = 5, text = "Reach level 5" },
		},
		rewards = { xp = 260, gold = 130 },
		requires = "ms_lake",
		turnIn = "guide",
	},
	{
		id = "ms_rune_bear",
		category = "main",
		order = 7,
		title = "The Bear Who Wears a Rune",
		story = "The trail ends at a den. Its keeper carries the Beast Master's mark upon its fur, and lets no one near.",
		objectives = {
			{
				kind = "discover",
				target = "ef_bear_den",
				count = 1,
				text = "Find the den at the end of the trail",
				guide = "place:ef_bear_den",
			},
			{
				kind = "kill",
				target = "ef_rune_bear",
				count = 1,
				text = "Best the Rune Bear",
				guide = "place:ef_bear_den",
				lifetime = true,
			},
		},
		rewards = { xp = 380, gold = 200, chests = { chest_standard = 1 } },
		requires = "ms_tracks",
		turnIn = "guide",
	},
	{
		id = "ms_overgrown",
		category = "main",
		order = 8,
		title = "What Sorrow Grew",
		story = if Features.Boss
			then "The rune was a warning: do not wake the grove. An Ancient Guardian stands there, wrapped in thorns "
				.. "that never grew before the Beast Master left. Prepare well before you face it."
			else "The rune was a promise: look after her for me. The Beast Master's trail ends in the oldest grove of "
				.. "the forest. Go there strong, with a friend beside you, and let the old trees see who keeps it now.",
		objectives = {
			{
				kind = "discover",
				target = "ef_guardians_grove",
				count = 1,
				text = if Features.Boss
					then "Find the Guardian's Grove in the far east"
					else "Find the Old Grove in the far east",
				guide = "place:ef_guardians_grove",
			},
			{ kind = "creatureLevel", count = 5, text = "Raise a companion to level 5" },
			{ kind = "level", count = 8, text = "Reach level 8" },
		},
		rewards = { xp = 450, gold = 250, food = { GoldenApple = 10 } },
		requires = "ms_rune_bear",
		turnIn = "guide",
	},
	{
		id = "ms_guardian",
		category = "main",
		order = 9,
		title = "The Ancient Guardian",
		story = "It is not evil. It is grieving, and the Sky Beast's shadow has taken root in that grief. "
			.. "Break the thorns, and let the Guardian breathe again.",
		objectives = {
			{
				kind = "boss",
				target = "boss_ancient_guardian",
				count = 1,
				text = "Free the Ancient Guardian",
				guide = "boss",
				lifetime = true,
			},
		},
		rewards = { xp = 700, gold = 400, chests = { chest_guardian = 1 } },
		requires = "ms_overgrown",
		turnIn = "guide",
	},
	{
		id = "ms_stirring",
		category = "main",
		order = 10,
		title = "A Stirring in the Roots",
		story = (if Features.Boss then "When the thorns fell" else "When you left the grove")
			.. ", every leaf of the Mother Tree turned at once. Stand beneath the Soul Strands, "
			.. "lay a hand on the old root, and listen.",
		objectives = {
			{
				kind = "visit",
				target = "mother_root",
				count = 1,
				text = "Listen beneath the Soul Strands",
				guide = "strand",
			},
		},
		rewards = { xp = 500, gold = 500, rubies = 10, seeds = { "ef_golden_barn_owl" } },
		requires = if Features.Boss then "ms_guardian" else "ms_overgrown",
		turnIn = "guide",
	},
}

local BIOME: { QuestDef } = {
	{
		id = "bq_meadow",
		category = "biome",
		order = 1,
		title = "Stars in the Meadow",
		story = "Star Deer graze where the light falls softest, and the Gigantic Rabbits have decided that every "
			.. "clover in the realm is theirs. Restore a little peace to the meadow.",
		objectives = {
			{
				kind = "kill",
				target = "ef_star_deer",
				count = 5,
				text = "Defeat Star Deer",
				guide = "creature:ef_star_deer",
			},
			{
				kind = "kill",
				target = "ef_gigantic_rabbit",
				count = 3,
				text = "Defeat Gigantic Rabbits",
				guide = "creature:ef_gigantic_rabbit",
			},
		},
		rewards = { xp = 180, gold = 100 },
		requires = "ms_heartbeat",
	},
	{
		id = "bq_apples",
		category = "biome",
		order = 2,
		title = "Sweeter Than Sunlight",
		story = "Golden Apples hold a drop of the Mother Tree's own warmth. No creature of the forest can resist one, "
			.. "and none grows strong without them.",
		objectives = {
			{ kind = "gather", count = 15, text = "Gather Golden Apples", guide = "food" },
			{ kind = "feed", count = 12, text = "Feed Golden Apples to your creatures" },
		},
		rewards = { xp = 160, gold = 90, food = { GoldenApple = 8 } },
		requires = "ms_heartbeat",
		minLevel = 2,
	},
	{
		id = "bq_frogs",
		category = "biome",
		order = 3,
		title = "Bog Business",
		story = "The Witch Frogs are brewing again. The fish have complained, the lotus have complained, "
			.. "and the smell needs no translation.",
		objectives = {
			{
				kind = "kill",
				target = "ef_witch_frog",
				count = 6,
				text = "Defeat Witch Frogs by the water",
				guide = "creature:ef_witch_frog",
			},
		},
		rewards = { xp = 170, gold = 100 },
		requires = "ms_heartbeat",
		minLevel = 3,
	},
	{
		id = "bq_thieves",
		category = "biome",
		order = 4,
		title = "Thieves of the Undergrowth",
		story = "Foxcats steal eggs. Mutated-Tail Squirrels steal from the Foxcats. Somewhere beneath the roots "
			.. "lies a very large and very disputed pile of acorns.",
		objectives = {
			{
				kind = "kill",
				target = "ef_foxcat",
				count = 4,
				text = "Defeat Foxcats",
				guide = "creature:ef_foxcat",
			},
			{
				kind = "kill",
				target = "ef_mutated_tail_squirrel",
				count = 5,
				text = "Defeat Mutated-Tail Squirrels",
				guide = "creature:ef_mutated_tail_squirrel",
			},
		},
		rewards = { xp = 220, gold = 130 },
		requires = "ms_side_by_side",
		minLevel = 4,
	},
	{
		id = "bq_dance",
		category = "biome",
		order = 5,
		title = "The Dance on the Water",
		story = "At night the fairies dance over Lotus Lake. Where they open a circle of light on the shore, they are "
			.. "asking for company. Stand in the circles until they trust you.",
		objectives = {
			{
				kind = "ritual",
				count = 1,
				text = "Win the fairies' trust at night",
				guide = "place:ef_lotus_lake",
			},
		},
		rewards = { xp = 300, gold = 150 },
		requires = "ms_lake",
	},
	{
		id = "bq_rare_light",
		category = "biome",
		order = 6,
		title = "Hard to Catch",
		story = "Two creatures are gone before most people see them: the Fimble Feet, which runs with the wind, and the "
			.. "Golden Barn Owl, which hardly ever leaves the treetops. Be quick.",
		objectives = {
			{
				kind = "kill",
				target = "ef_prancy",
				count = 2,
				text = "Defeat Fimble Feet",
				guide = "creature:ef_prancy",
			},
			{
				kind = "kill",
				target = "ef_golden_barn_owl",
				count = 1,
				text = "Defeat a Golden Barn Owl",
				guide = "creature:ef_golden_barn_owl",
			},
		},
		rewards = { xp = 340, gold = 200, food = { GoldenApple = 10 } },
		requires = "ms_lake",
		minLevel = 6,
	},
	{
		id = "bq_hollow",
		category = "biome",
		order = 7,
		title = "Light From Below",
		story = "On clear nights Lotus Lake shines brighter than the moon above it. So the light must come from "
			.. "underneath. Swim toward the eastern end, where the bed is dark, and dive deep. It only shows to those who come close.",
		objectives = {
			{
				kind = "discover",
				target = "ef_hidden_cave",
				count = 1,
				text = "Find what glows beneath the lake",
			},
		},
		rewards = { xp = 350, gold = 200 },
		requires = "ms_lake",
		minLevel = 5,
	},
	{
		id = "bq_bear",
		category = "biome",
		order = 8,
		title = "The Den Keeper's Respect",
		story = "The Rune Bear bows its head to those who return. It does not hold a grudge. It is hoping, I think, "
			.. "that one day the footsteps will be the ones it waits for.",
		objectives = {
			{
				kind = "kill",
				target = "ef_rune_bear",
				count = 3,
				text = "Best the Rune Bear again",
				guide = "place:ef_bear_den",
			},
		},
		rewards = { xp = 500, gold = 350, chests = { chest_standard = 1 } },
		requires = "ms_rune_bear",
		minLevel = 8,
	},
}

-- Daily templates: Events.DailyCount of them are drawn for each UTC day among those the player can do.
local DAILY: { QuestDef } = {
	{
		id = "dq_roam",
		category = "daily",
		order = 1,
		title = "A Morning Walk",
		story = "The forest sleeps better when somebody walks its paths.",
		objectives = {
			{ kind = "kill", count = 10, text = "Defeat forest creatures", guide = "creature:any" },
		},
		rewards = { xp = 150, gold = 80 },
	},
	{
		id = "dq_deer",
		category = "daily",
		order = 2,
		title = "Counting Stars",
		story = "Too many stars in one meadow make for a restless night.",
		objectives = {
			{
				kind = "kill",
				target = "ef_star_deer",
				count = 4,
				text = "Defeat Star Deer",
				guide = "creature:ef_star_deer",
			},
		},
		rewards = { xp = 140, gold = 80 },
	},
	{
		id = "dq_frogs",
		category = "daily",
		order = 3,
		title = "Lid on the Cauldron",
		story = "Something green is bubbling at the lakeside again.",
		objectives = {
			{
				kind = "kill",
				target = "ef_witch_frog",
				count = 4,
				text = "Defeat Witch Frogs",
				guide = "creature:ef_witch_frog",
			},
		},
		rewards = { xp = 130, gold = 80 },
	},
	{
		id = "dq_undergrowth",
		category = "daily",
		order = 4,
		title = "Rustling in the Ferns",
		story = "The squirrels are loud today, which means they are up to something.",
		objectives = {
			{
				kind = "kill",
				target = "ef_mutated_tail_squirrel",
				count = 3,
				text = "Defeat Mutated-Tail Squirrels",
				guide = "creature:ef_mutated_tail_squirrel",
			},
		},
		rewards = { xp = 130, gold = 80 },
		minLevel = 3,
	},
	{
		id = "dq_rabbits",
		category = "daily",
		order = 5,
		title = "Clover Dispute",
		story = "The rabbits have moved the border of their clover patch. Again.",
		objectives = {
			{
				kind = "kill",
				target = "ef_gigantic_rabbit",
				count = 3,
				text = "Defeat Gigantic Rabbits",
				guide = "creature:ef_gigantic_rabbit",
			},
		},
		rewards = { xp = 170, gold = 90 },
		minLevel = 4,
	},
	{
		id = "dq_seeds",
		category = "daily",
		order = 6,
		title = "Souls Brought Home",
		story = "Every seed in the Vault is one more voice the Mother Tree can hear.",
		objectives = {
			{
				kind = "bank",
				count = 4,
				text = "Place Soul Seeds in the Seed Vault",
				guide = "station:vault",
			},
		},
		rewards = { xp = 150, gold = 90 },
	},
	{
		id = "dq_hatch",
		category = "daily",
		order = 7,
		title = "New Voices",
		story = "The Soul Strands hum when they have company.",
		objectives = {
			{ kind = "hatch", count = 2, text = "Hatch Soul Seeds", guide = "strand" },
		},
		rewards = { xp = 150, gold = 80, food = { GoldenApple = 3 } },
	},
	{
		id = "dq_harvest",
		category = "daily",
		order = 8,
		title = "Basket of Gold",
		story = "The apples are heavy on the branch, and the branch would like a rest.",
		objectives = {
			{ kind = "gather", count = 10, text = "Gather Golden Apples", guide = "food" },
		},
		rewards = { xp = 110, gold = 70, food = { GoldenApple = 5 } },
	},
	{
		id = "dq_feast",
		category = "daily",
		order = 9,
		title = "A Feast for Friends",
		story = "A companion with a full belly fights twice as proudly.",
		objectives = {
			{ kind = "feed", count = 10, text = "Feed Golden Apples to your creatures" },
		},
		rewards = { xp = 130, gold = 90 },
		requires = "ms_heartbeat",
	},
	{
		id = "dq_chest",
		category = "daily",
		order = 10,
		title = "Lock and Key",
		story = "The market has new chests, and the market is terribly curious what is inside.",
		objectives = {
			{ kind = "chest", count = 1, text = "Open a weapon chest", guide = "station:shop" },
		},
		rewards = { xp = 150, gold = 100 },
		minLevel = 6,
	},
	{
		id = "dq_grove",
		category = "daily",
		order = 11,
		title = "Tending the Grove",
		story = "The creatures of your grove find small golden things and leave them where you will see them.",
		objectives = {
			{ kind = "income", count = 60, text = "Collect gold from your grove" },
		},
		rewards = { xp = 140, gold = 60, food = { GoldenApple = 4 } },
		requires = "ms_side_by_side",
		minLevel = 5,
	},
}

local function without(list: { QuestDef }, id: string)
	for i, q in list do
		if q.id == id then
			table.remove(list, i)
			return
		end
	end
end
if not Features.Boss then
	without(MAIN, "ms_guardian")
end
if not Features.Cave then
	without(BIOME, "bq_hollow")
end

local Quests = {}
Quests.Main = MAIN
Quests.Biome = BIOME
Quests.Daily = DAILY

Quests.ById = {} :: { [string]: QuestDef }
for _, list in { MAIN, BIOME, DAILY } do
	for _, q in list do
		Quests.ById[q.id] = q
	end
end

return table.freeze(Quests)
