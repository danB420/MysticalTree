# Contracts between systems (2026-12-23 full-loop build)

Goal: a finished game loop with two places, the Enchanted Forest and the Home Tree hub:
explore → fight → Soul Seed → Home Tree → bank → hatch → team fights beside you → feed/level → gold → chests/forge → stronger weapons → Rune Bear, Ancient Guardian.

Design authority: `/mnt/project-files/MysticalTreeReworked/Roblox_Creature_RPG_Claude_Package/` (Game_Design_Bible.md first).

## Rules for everybody
- `--!strict`, tabs, StyLua clean. Check with `mtcheck <files>` (type check + format). The baseline noise about frozen tables ("Cannot add indexer", "read ...") is known; add no real errors.
- One server Script, one LocalScript. A server system is `src/server/Systems/<Name>.luau` (or folder with init.luau) with optional `init()` (register remotes/Sync sections/listeners, no yielding) and `start()` (runs in its own thread). A client controller is `src/client/Controllers/<Name>.luau`, same shape. They load automatically. No circular requires.
- Edit ONLY files you own (listed in your task). Need a change elsewhere? Put it in your final report as an exact request.
- Never run git. The lead commits.
- Server decides every outcome: validate remote arguments (types, NaN, length), ownership, funds, reach (`Stations.near`). One synchronous step per transaction (no yield between check and write). NO anti-cheat that touches movement (dan's rule).
- Balance numbers live in `shared/Config` / `shared/Content`, never inline.
- Don't use ProximityPrompt (they never show here), InputAction/ContextActionService (they froze movement), or ForgeGUI.
- Neon blooms white at night: prefer SmoothPlastic + dim PointLight. Grey surfaces: use MeshPart.TextureID, not SurfaceAppearance.
- StreamingEnabled is on: client code must survive parts arriving late or leaving.
- Player has no abilities of their own: a weapon = basic attack (LMB) + ONE signature (E). Dash and sprint exist already.
- UI text is plain, short and in-world. No unfinished features, no "coming soon", no developer notes in player-facing text.

## Server services
- `PlayerData.get(player)`: live profile table (schema in Systems/PlayerData TEMPLATE; saved automatically). New fields: ask the lead unless you own them (progress.* and plot.* already exist).
- `Sync.register(section, fn(player) -> table)`, `Sync.push(player)`: snapshot to that client (client side: `State.current[section]`, `State.Changed`).
- `Wallet.get/add/spend(player, "gold"|"rubies", n)`; section `wallet {gold, rubies}`.
- `Rewards.give(player, {gold,rubies,xp,food={id=n},chests={id=n},weapon=id,seeds={speciesId}}, reason, onceKey?)`; client gets GameEvent `reward`.
- `Bus.fire(name, player, ...)` / `Bus.on(name, fn)`: event list in Systems/Bus.luau. Fire yours; quests listen.
- `Stations.near(player, panel)`, `Stations.inHub(player)`; positions in `Config/Hub`.
- `Net.on(remote, validate, handler)`, `Net.fireClient/fireAll`. Rate limit: 5/s, burst 10 per remote.
- `Character.getAlive/damage/inCombat/markCombat/addDamageHook`, `Creatures.query/alongRay/applyDamage/applyStatus/Defeated`.
- `CreatureStats.derive(record)`: real stats of an owned creature.

## Remotes (client → server: `Net.fire(remote, action, arg1, arg2)`)
| Remote | Actions |
| --- | --- |
| HomeAction | existing: bank, withdraw(id), attach("seed\|slot"), open(slot), crack(slot), equip(id), unequip(id) |
| CreatureAction | feed(id, foodCount), feedAll(id), rename(id, text), favorite(id), release(id) |
| EconomyAction | buy(itemId, qty), openChest(chestId), travel(placeId) |
| ForgeAction | upgrade(weaponId) |
| PlotAction | station(id), unstation(id), collect(), visitors("open"/"closed"), theme(themeId), goHome() |
| QuestAction | accept(questId), claim(questId), track(questId), talk(npcId), skipTutorial(), respec(), rebirth() |
| PartyAction | invite(userId), accept(userId), decline(userId), leave(), kick(userId), lead(userId) |
| BossAction | enter(), leave() |
| WorldAction | gather(nodeId), openWorldChest(chestId), enterCave(), leaveCave() |

Server → client: `GameEvent` with `{t = ...}`:
`reward {reward, reason}` · `toast {text, color?}` · `announce {title, text, kind = "event"|"boss"|"discovery"|"mythic", seconds}` · `chest {chestId, weaponId, rarity, isNew, stars, dupes}` · `forged {weaponId, stars}` · `fed {id, level, gained}` · `quest {id, state}` · `discovered {id, name, xp, gold}` · `boss {phase = "start"|"phase"|"end", ...}` · `income {gold}` · `party {kind, from}` · `cave {inside}`.
Combat visuals stay on `CombatEvent`, seeds on `SeedEvent`.

## Snapshot sections
`player` (Progression) · `seeds` (Seeds; `creatures[] = {id,s,r,m,l,x,g,st,t,n,f}`, `team`) · `wallet` · `bag` {food, chests} (Economy) · `weapons` {[id] = {stars, dupes}} (Economy/Forge) · `plot` {index, stationed, pending, rate, cap, visitors, theme} · `quests` {active[], ready[], tracked, daily[], tutorial} · `world` {discovered, eventMultiplier, eventEnds} · `party` {leader, members[]} · `companions` {list = {id, hp, maxHp, down, cd}} (Companions; pushed at most 2/s) .

## Client
- `UiKit`: all UI (window, button, card, bar, text, icon, scroll...). Palette: night-bark brown/ink, aged gold, parchment, moss, a little violet. Fonts Fondamento (titles) + Merriweather. `UiKit.window(name, title, size, onOpen)`; one window open at a time. A new ScreenGui name must be in UiScale's list (Windows, QuestHud, PartyHud, BossHud, TeamHud, TutorialHud are).
- Layout is designed for 800 px height; must work with mouse, touch and gamepad (Activated, not MouseButton1Click; selectable buttons).
- `Menus.registerPanel(panel, function(stationPart) ... end)`: open your window when the player presses F at a station.
- `Menus.addInteractSource(fn)`: other "[F] ..." hints. `Menus.toast(text, color, seconds)`.
- `Fx.sound(key, pos?, pitch?)`, `Fx.sparks`, `Fx.motes`, `Fx.groundRing`, `Fx.shake`, `Fx.hitStop`.
- HUD zones (800 px design): top-left level/gold/quest tracker · top-centre seeds, boss bar under it · top-right party, dock buttons · bottom-centre health, abilities, team portraits left of the abilities · centre-bottom interact hint.

## World contracts
- World = workspace.World {HomeTreeHub, EnchantedForest}. Forest: wedge +X ±45°, r 300..1060, walkable terrain, water level 0. Hub: Config/Hub. polar(r, deg) = (cos·r, 0, sin·r).
- Tags: `Station` (Panel, Prompt, Label, Reach), `Plot` (Index; the pad part), `FoodNode` (a Model/part with apples; attr NodeId), `ToxicMushroom` (attr NodeId), `WorldChest` (attr ChestId), `Discovery` (invisible part, attr PlaceId), `CaveEntrance`, `CaveExit`, `BossGate`, `StrandAnchor` (attr Slot 1..5; where the Soul Strands hang from).
- If the tagged thing is missing, the system makes a plain stand-in, so logic never depends on art.
- Places: boss gate at polar(930,5); Rune Bear den at polar(765,-30); lake polar(655,1) radius 112, cave entrance on its bed at polar(690,-3); cave interior built far below at (655, -400, 0); boss arenas at (4000 + 600·i, 0, -4000), i = 0..5.
- Models: ServerStorage.Creatures.<modelName> (RuneBear, AncientGuardian will arrive), ServerStorage.HubKit.<name>, ReplicatedStorage.Assets.Weapons.<weaponId or type> (grip at the pivot, blade/shaft +Y).
- Tree leaves never collide; only trunks do.

## Ids
Species: ef_star_deer, ef_gigantic_rabbit, ef_witch_frog, ef_golden_barn_owl, ef_foxcat, ef_mutated_tail_squirrel, ef_prancy, ef_rune_bear (elite). Boss: boss_ancient_guardian. Food: GoldenApple. Chests: chest_standard, chest_guardian (boss), chest_secret1. Weapons: w_<name>.
Places (discovery): ef_lotus_lake, ef_willowmere, ef_guardians_grove (subregions), ef_hidden_cave, ef_waterfall, ef_bear_den. Events: x5_hatchery, wild_surge. NPC: guide.

## Weapon roster (ids fixed; stats and signatures in Content/Weapons)
| Class | Common | Uncommon | Rare | Epic | Legendary | Mythic | Secret |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Warrior | w_sword_starter | w_axe_mossbite | w_dagger_thornfang | w_greatsword_rootcleaver | w_mace_stagsong | w_sword_dawnheart | w_greatsword_worldbough |
| Mage | w_wand_starter | w_staff_dewlight | w_wand_sporecaller | w_staff_moonwell | w_warstaff_emberroot | w_wand_starfall | w_staff_firstlight |
| Ranger | w_bow_starter | w_crossbow_briar | w_bow_willowsong | w_greatbow_oakheart | w_crossbow_hornet | w_bow_moonthread | w_greatbow_skyroot |
| Summoner | w_skull_starter | w_skull_mosscrown | w_skull_foxfire | w_skull_antlered | w_skull_owlking | w_skull_rootmother | w_skull_worldbeast |
Weapon record: `data.weapons[id] = {w, stars 1..5, dupes, t}`. Duplicates needed: 1→2: 1, 2→3: 2, 3→4: 4, 4→5: 6 (then used up). `Weapons.grant(player, id)` adds a copy.

## Cross-system APIs (owner implements exactly this)
- Creatures (encounters): `Creatures.spawnCustom(def, position, {respawn: boolean?, allowed: ((Player) -> boolean)?, hpScale: number?}) -> Agent?`; `Creatures.despawn(agent)`; `Creatures.addAttackHook(fn(agent, atk, target: Player?, center: Vector3, radius: number))` fires when an enemy attack resolves (companions take their share there); `agent.contributors: {[Player]: number}` damage dealt; `Creatures.applyDamage(agent, amount, attacker, fromCompanion: boolean?)`; `Creatures.Defeated:Fire(agent, killer)`.
- Combat: `Combat.getMark(player)`, `Combat.rallyBonus(player)`, `Combat.lastTarget(player) -> Agent?` (creature this player hit in the last 6 s); fires Bus "strike"(player, position, radius) for every attack area incl. projectile impact points.
- Companions: `Companions.activeCount(player)`, `Companions.heal(player, fraction)`.
- Party: `Party.membersOf(player) -> {Player}` (always includes the player), `Party.sameParty(a, b)`.
- Seeds: `Seeds.setEventMultiplier(m)`, `Seeds.gift(player, speciesId, at)`.
- Progression: `Progression.addXp(player, amount)`, `Progression.isDev()`.
- Economy: `Economy.rollChest(chestId, class) -> weaponId` pure odds in Logic/ChestOdds.
- Plots: `Plots.indexOf(player) -> number?`, `Plots.centreOf(player) -> Vector3?`.
