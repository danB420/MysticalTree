# Home Tree hub: layout and rules (binding for art, world builder and code)

Owner's brief: message of 2026-12-23 09:08; picture `04_Art/References/Trees/HomeTreeReference1.png`. The tree itself is the
architecture: no decks, stairs, houses or balconies. Bark visible, moss on top faces, few accents, restrained glow.
Studs, Y up, origin = tree centre on the ground, angle 0 = +X (forest side), z = sin.

## Tree
- Height about 430, trunk radius about 58 at y 80 flaring to about 105 at the ground, crown radius 230-290 in separate, layered,
  irregular clumps with sky between them; six to eight huge twisting limbs, the lowest leaving the trunk at y 95-120.
- **Heart hollow** (angle 0): natural opening 40 wide, 34 high, chamber radius 34 behind it (centre x 38), ground level, soft
  turquoise light from raised root conduits inside. Side openings let you see through.
- **Hatchery**: five Soul Strands (vines) hang from the great bough/brow over the opening: StrandAnchor slots 1..5 at
  x 92, z -24 / -12 / 0 / 12 / 24, y about 30-36. Strand tips end at y 5.5. Ground below is free of roots.
- **Conduits**: thin raised root geometry (radius 0.35-0.9), turquoise and cyan low, lavender higher; slow pulse from the
  ground up; from the earth over some roots, up the trunk and into three limbs only.

## Plots (formed by the tree; usable flat radius 22, walkable; claim pad = tagged `Plot`, 34x1x34, top flush)
| Plot | Angle | Radius | y | Form |
| --- | --- | --- | --- | --- |
| 1 | 42 | 122 | 9 | broad root terrace |
| 2 | 97 | 118 | 21 | platform of intertwined roots |
| 3 | 152 | 96 | 34 | large hollow in the trunk, floor reaching out |
| 4 | 207 | 106 | 47 | ledge growing from the bark |
| 5 | 262 | 104 | 60 | saddle between two enormous low limbs |
| 6 | 318 | 122 | 13 | opening surrounded by thick curved growth |

Ways: one winding root path, 13-15 wide, slope under 20 degrees: ground (angle 22, r 150) -> 1 -> 2 -> 3 -> 4 -> 5, then a
descending root 5 -> 6 (under 32 degrees) and 6 -> ground (angle 338, r 150). Travel between plots is therefore a full loop.

## Ground
- Stations as in Config/Hub: vault polar(118,17), Rowan polar(168,9), forge polar(205,-52), market polar(205,52), Wayfinder
  polar(226,-9). Spawn polar(196,0) facing the tree. All natural forms: hollow stump market, root-and-stone hearth forge, bud vault.
- Terrain gently uneven (within 4 studs), mossy rocks, a small stream with two low cascades from polar(150,-110) to the ring river,
  root arches, woodland thick along r 190-245 except the front sector (-35..35 degrees), flowers in crevices, few glowing mushrooms,
  floating motes. Ring river r 248-278 separates hub and biomes; one grown root bridge at angle 0.
- Bark = the forest's tile rbxassetid://74376771935799 as TextureID, Fabric, corner colours (tools/forestkit/barkuv.py).
