# Critter kit: skinned low-poly creatures (test model: Foxcat)
- `foxcat.py` model, skeleton, paint; `foxcat_clips.py` animation; `ckit.py` / `rig.py` helpers (IK, springs, baking).
- Setup: `uv venv --python 3.11 /tmp/bl && uv pip install --python /tmp/bl/bin/python bpy==4.5.4 pillow scipy`
- Build: `TEX=2048 /tmp/bl/bin/python build.py foxcat` writes /tmp/critter/foxcat.json + .png. `check.py foxcat` tests foot planting.
- Pictures: bundle `viewer.js` with esbuild (three@0.170) to /tmp/critter/viewer.bundle.js, then `shot.cjs`.
- `page/`: viewer page, NOT yet opened in a browser. Needs foxcat.json/.png beside it (copies in project files, CritterKit/page).

Stopped 2026-12-23, usage saving. Left to do: test and publish the page, dan's verdict on the Foxcat, compare fixes (eyes rounder than
the sheet, ears narrow from the side, tail wraps to the other side when sitting), toe dips 0.26 in `death`, run touchdown slides 0.26.
Then: FBX with bones for Roblox, a client clip player that replaces CreatureMotion for this style, then the other five creatures.
