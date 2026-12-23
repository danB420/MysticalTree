--!strict
-- What Elder Rowan says, the first-hour guidance lines and the short notes for level milestones. Text only.
-- {attack} {signature} {interact} {bag} {dash} become the player's own controls (keyboard, gamepad or touch).

local Features = require(script.Parent.Parent.Config.Features)

local Dialogue = {}

Dialogue.GuideName = "Elder Rowan"
Dialogue.GuideTitle = "Keeper of the Mother Tree"

export type StoryTalk = {
	intro: { string }, -- when the quest begins
	waiting: string, -- while it is under way
	done: { string }, -- when it is handed in
}

Dialogue.Story = {
	ms_quiet_tree = {
		intro = { "Come closer, traveller. The roots will not bite." },
		waiting = "Come closer, traveller.",
		done = {
			"Ah. You walked in softly, and still the leaves turned to look at you. They have not done that in a long while.",
			"This is the Mother Tree. Every river, every root and every beating heart in the realm is tied to her. "
				.. "Two friends kept that bond in balance: the Beast Master, and the World Beast.",
			"Then, one morning, the Beast Master was gone. No farewell. No footprints. The World Beast waited by the "
				.. "water for many days. And then she lay down, and slept, and nothing has woken her since.",
			"Something in the high clouds has noticed. We call it the Sky Beast. "
				.. "While she sleeps, its shadow reaches a little further every evening.",
			"I am too old to chase shadows. But you... let us begin with something small. Something with a heartbeat.",
		},
	},
	ms_first_steps = {
		intro = {
			"Past the eastern bridge lies the Enchanted Forest. Its creatures were gentle once. Now they are frightened, "
				.. "and fright has teeth.",
			"When you best one, its soul folds itself into a seed. Bring that seed home to the Seed Vault. Do not linger: "
				.. "if you fall out there, every seed you carry is lost.",
		},
		waiting = "The bridge is just to the east. Best one creature, and bring its Soul Seed home to the Vault.",
		done = {
			"You carried a soul home in your own two hands. Do you feel how warm it is?",
			"The Beast Master used to say that a seed is only a creature deciding whether to trust you again.",
		},
	},
	ms_heartbeat = {
		intro = {
			"See the glowing strands beneath the great root? Hang your seed there, and give it a little time.",
			"When it glows, crack the shell with your own hands. The first face it sees should be yours.",
		},
		waiting = "Hang a seed on a Soul Strand, wait for the glow, then crack it open. Afterwards, let your new friend join your team.",
		done = {
			"Look at that. Two shadows at your feet instead of one.",
			"It will follow you, and fight whatever you fight. It cannot be lost, and it will not leave you. "
				.. "That is more than most of us can promise.",
		},
	},
	ms_side_by_side = {
		intro = {
			"A bond is like a path. It is only there because somebody keeps walking it. Go back to the forest together.",
			"And look for the trees with golden fruit. Creatures grow by being fed, not by being pushed.",
		},
		waiting = "Fight beside your companion, gather Golden Apples from the shining trees, and share a few of them.",
		done = {
			"You came back laughing. You may not have noticed. I did.",
			"I think you are ready to hear where the Beast Master was last seen.",
		},
	},
	ms_lake = {
		intro = {
			"There is a lake in the heart of the forest, full of lotus. On warm evenings the Beast Master sat in "
				.. "Willowmere, on the southern side, and watched the flowers open.",
			"I have not had the courage to go and look. Would you go for me?",
		},
		waiting = "Follow the forest path to Lotus Lake. Willowmere lies south of it, where the willows lean together.",
		done = {
			"A boot print in the clay, you say. Beneath the largest willow, pointing east. Only one, and deep, "
				.. "as if they stood there a long time before deciding.",
			"Then they were not taken. They walked. Oh, my friend... what were you walking toward?",
		},
	},
	ms_tracks = {
		intro = {
			"The Foxcats of the south woods follow anything that smells of the Beast Master. Where they gather, the trail runs.",
			"They will not share it politely. Grow a little stronger first, if you need to.",
		},
		waiting = "Follow the Foxcats through the southern woods, and do not hurry. Reaching level 5 will serve you well.",
		done = {
			"A scrap of green cloth, snagged on a thorn. I mended that cloak myself.",
			"But I never saw thorns like these. They are black at the root. And they are growing toward the light.",
		},
	},
	ms_rune_bear = {
		intro = {
			"The trail leads to a den in the south-east. An old bear lives there, with a rune shining on its fur.",
			"That rune is the Beast Master's own hand. It means: keep watch. "
				.. "The bear will test you before it trusts you. Bring your companions, and your apples.",
		},
		waiting = "Look for the den along the southern path. The Rune Bear strikes slowly, but it strikes hard. Watch its shoulders.",
		done = {
			"It bowed to you? Then hear what the rune says, now that you have seen it whole.",
			'"Do not wake the grove. I have gone to cut the shadow at its root. If I am late, look after her for me."',
			"That is all of it. That is every word they left us.",
		},
	},
	ms_overgrown = {
		intro = {
			"The grove lies at the far eastern edge. An Ancient Guardian has stood there since before my grandmother's "
				.. "grandmother. It was kind. Children used to hang flowers in its antlers.",
			"When the bond broke, the Sky Beast's shadow crept into its sorrow and grew. Go and see it. Only see it. "
				.. "Then make yourselves ready.",
		},
		waiting = "Find the Guardian's Grove in the far east, raise a companion to level 5, and reach level 8 yourself.",
		done = {
			"So it is true. Thorns through bark, and bark through stone. And still standing at its post.",
			"You could not look away either, could you? Good. Neither could they.",
		},
	},
	ms_guardian = {
		intro = {
			"The gate in the grove will open for you now, I think. It opens for those who come to help.",
			"It will fight you with everything it has. That is the shadow, not the Guardian. "
				.. "Watch the ground when it raises its arms, and strike when it is weary.",
			"Break the thorns. Bring it back to us.",
		},
		waiting = "The Guardian waits beyond the gate in the grove. Go with full bellies and sharp blades. Friends are welcome, too.",
		done = {
			"I heard it from here. A sound like a whole forest breathing out.",
			"It knelt, and the thorns fell off it like old leaves? Then it remembers itself. "
				.. "The first heart of the realm beats freely again, and you did that.",
		},
	},
	ms_stirring = {
		intro = {
			"Wait. Did you feel that, through the soles of your feet?",
			"Go to the Soul Strands. Lay your hand on the great root, close your eyes, and tell me what you hear.",
		},
		waiting = "Stand beneath the Soul Strands and listen to the root. I will be right here.",
		done = {
			"A heartbeat. Slow, and very deep, and not yours. ...Forgive me. The smoke from the forge gets in my eyes.",
			"She is dreaming again. The World Beast has not dreamed since the day she fell asleep. You gave her a reason to.",
			"The Beast Master is out there still. The Sky Beast still circles, and it knows your name now. "
				.. "Neither of those is tonight's worry.",
			"Tonight the forest is safe. The bear keeps watch, the lotus open, and the Mother Tree is humming. Listen. "
				.. "That old tune was always their favourite.",
			"Take this seed. It fell from the highest branch the moment she stirred. "
				.. "And stay a while, friend of the forest. You are home.",
		},
	},
} :: { [string]: StoryTalk }

if not Features.Boss then
	Dialogue.Story.ms_overgrown = {
		intro = {
			"The grove lies at the far eastern edge. The trees there are older than our Mother's youngest roots, and they "
				.. "gave the Beast Master their word long before they gave it to me.",
			"Go and stand among them. But go strong, and bring a friend you have raised yourself. "
				.. "Old trees do not trust empty hands.",
		},
		waiting = "Find the Old Grove in the far east, raise a companion to level 5, and reach level 8 yourself.",
		done = {
			"They let you in? Then the promise has passed to you. I wondered if I would live to see it.",
			"The Beast Master stood on that same moss, on the last morning. They could not look away either.",
		},
	}
end

-- After the story: a different line each visit.
Dialogue.Epilogue = {
	"Listen to that. Three notes she had not hummed in years.",
	"Somebody sent a flower down the river this morning. I put it by the window.",
	"The Foxcats have stopped following the trail. They sit at the bridge now. Waiting, like the rest of us, but hopeful.",
	"She turned over in her sleep last night. Every apple in the forest fell at once. You should have heard the rabbits.",
}

Dialogue.Greetings = {
	"Back in one piece. The roots told me before you reached the path.",
	"Sit, if you like. The tree does not mind.",
	"You smell of lotus and trouble. A good day, then?",
	"There you are. Your companions look proud of themselves.",
}

Dialogue.Offer = "There is something the forest could use your help with."
Dialogue.BiomeDone = "Well done. The forest noticed, and so did I."

Dialogue.Tips = {
	"Three seeds are all you can carry. A fourth will wait for you, but only until you fall. Come home often.",
	"A shell never tells you what is inside. The same Star Deer may hatch plain, or shining like the moon.",
	"Watch the ground before a creature strikes. It always shows you where. Dash through with {dash} and it will miss.",
	"Golden Apples are the only thing forest creatures grow on. The shining trees bear new fruit after a few minutes.",
	"Creatures that rest in your grove find gold while you are away. Give them a visit now and then.",
	"A second copy of a weapon is never wasted. The Rootfire Forge can fold it into the first.",
	"At night the fairies open circles on the lake shore. They ask for nothing but company.",
	"The swollen mushrooms burst when they are struck. You can stand well back. The Foxcats often do not.",
	"Friends may walk the forest with you. Everyone who helps in a fight is rewarded for it.",
	"Give your points some thought: Focus brings your signature back sooner, Defense softens every blow.",
	"From level 40 you may rethink your points for free, or even take up another craft.",
	"At level 40 a traveller may be reborn: young again, with everything they own, and luckier with gold for ever.",
}

-- First-hour guidance (Systems/Tutorial, Controllers/TutorialHud): one line at a time.
export type Step = {
	id: string,
	line: string,
	guide: string?, -- where the fireflies lead (Content/Quests)
	done: { string }, -- any of these lifetime counters going up completes the step
}
Dialogue.Tutorial = {
	{
		id = "meet",
		line = "Follow the fireflies to Elder Rowan, and press {interact} to speak.",
		guide = "station:guide",
		done = { "talk:guide" },
	},
	{
		id = "cross",
		line = "Cross the eastern bridge into the Enchanted Forest.",
		guide = "bridge",
		done = { "visit:forest" },
	},
	{
		id = "fight",
		line = "Defeat a creature. {attack} to strike, {signature} for your weapon's signature.",
		guide = "creature:any",
		done = { "kill" },
	},
	{
		id = "seed",
		line = "It left a Soul Seed behind. Walk over to it and pick it up.",
		done = { "claim" },
	},
	{
		id = "bank",
		line = "Carry the seed home to the Seed Vault. If you fall on the way, it is lost.",
		guide = "station:vault",
		done = { "bank", "attach" },
	},
	{
		id = "attach",
		line = "Take the seed to the Soul Strands and hang it on a free one.",
		guide = "strand",
		done = { "attach" },
	},
	{
		id = "hatch",
		line = "It is growing. When the seed glows, crack it open.",
		guide = "strand",
		done = { "hatch" },
	},
	{
		id = "equip",
		line = "Open your bag with {bag}, choose your new companion and add it to your team.",
		done = { "team" },
	},
	{
		id = "together",
		line = "Return to the forest. Strike a creature, and your companion joins the fight.",
		guide = "creature:any",
		done = { "killTogether" },
	},
	{
		id = "gather",
		line = "Find a tree with golden fruit and gather its apples.",
		guide = "food",
		done = { "gather" },
	},
	{
		id = "feed",
		line = "Open your bag with {bag}, choose your companion and feed it. Fed creatures grow stronger.",
		done = { "feed" },
	},
	{
		id = "chest",
		line = "Elder Rowan sent you a pouch of gold. Buy a weapon chest at the Mossy Market and open it.",
		guide = "station:shop",
		done = { "chest" },
	},
} :: { Step }
Dialogue.TutorialDone = "You know all you need. The forest is yours to explore."

-- One-time hints that appear when they first matter.
Dialogue.Hints = {
	forge = {
		id = "forge",
		line = "You own two of the same weapon. The Rootfire Forge can join them into a stronger one.",
		guide = "station:forge",
		done = { "forge" },
	},
} :: { [string]: Step }

-- Said once when a level is reached.
Dialogue.LevelNotes = {
	[5] = "A second companion can join your team now.",
	[12] = "A third companion can join your team now.",
	[22] = "A fourth companion can join your team now.",
	[35] = "A fifth companion can join your team now.",
	[40] = "You may now reset your points, change class, or be reborn. See your Stats.",
} :: { [number]: string }

return table.freeze(Dialogue)
