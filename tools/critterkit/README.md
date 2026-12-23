# Critter kit: the skinned low-poly creatures
All six (Foxcat, Giant Rabbit, Star Deer, Golden Owl, Mutated Squirrel, Frog Warlock) are made here and are in the game.
- `<name>.py` model, skeleton, paint; `<name>_clips.py` animation; shared: `ckit.py` (shapes, unwrap, paint), `parts.py` (eyes, ears,
  paws), `rig.py` (IK, springs, baking), `quad.py` (posing for four-legged ones).
- Setup: `uv venv --python 3.11 /tmp/bl && uv pip install --python /tmp/bl/bin/python bpy==4.5.4 pillow scipy`
- Build: `TEX=2048 python build.py frog` writes /tmp/critter/frog.json + .png. Checks: `check.py` (planted feet, below ground),
  `smooth.py` (sudden turns). Pictures: bundle `viewer.js` with esbuild (three@0.170) to /tmp/critter/viewer.bundle.js, then `shot.cjs`.
- To the game: `export.py frog` (skinned FBX), `clips.py frog WitchFrog` (src/shared/Anim/Clips/WitchFrog.luau). Upload FBX (Model)
  and png (Image), put the ids in tools/worldgen/Critters.luau, install (tools/install), run `DevTools.Critters.build("WitchFrog")`.
- In the game: Anim/ClipRig plays the clips, Anim/ClipSets says which clip belongs to which attack. Attack clips are cut the way the
  server's states run (Windup / Strike / Recover, lengths from Species.luau): when an attack's times change, change its clip too.
- Axes: kit +X right, +Y forward, +Z up; a bone in Roblox = (-x, y, -z), so height is -Z of the Root bone's Transform.
- `page/`: viewer page with all six (json and png are not in git; copies in the project files, CritterKit/page).
