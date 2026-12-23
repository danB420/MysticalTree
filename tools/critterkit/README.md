# Critter kit: skinned low-poly creatures (test model: Foxcat)
- `foxcat.py` model, skeleton, paint; `foxcat_clips.py` animation; `ckit.py` / `rig.py` helpers (IK, springs, baking).
- Setup: `uv venv --python 3.11 /tmp/bl && uv pip install --python /tmp/bl/bin/python bpy==4.5.4 pillow scipy`
- Build: `TEX=2048 /tmp/bl/bin/python build.py foxcat` writes /tmp/critter/foxcat.json + .png. `check.py foxcat` tests foot planting.
- Pictures: bundle `viewer.js` with esbuild (three@0.170) to /tmp/critter/viewer.bundle.js, then `shot.cjs`.
- `page/`: viewer page (published as an artifact). Needs foxcat.json/.png beside it (copies in project files, CritterKit/page).

State 2026-12-23: Foxcat waits for dan's verdict. Clips are cut the way the game's states run (Windup / Strike / Recover, lengths from
Species.luau) and steps advance by distance (`STRIDE`), as in shared/Anim. Known: up to 0.19 stud slip at touchdown in `run`.
Next: skinned FBX for Roblox; a clip source in CreatureAnimator beside CreatureRig (same attributes State/Attack/Move/PhaseSeconds);
then the other five creatures.
