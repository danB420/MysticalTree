#!/bin/bash
# builds everything into $PROP_OUT (default /tmp/propart/out) and writes the measured data into PropKit.luau
cd "$(dirname "$0")" || exit 1
P=${BPY_PYTHON:-/tmp/bpyenv-prop/bin/python}
$P weapons.py atlas && $P world.py atlas && $P weapons.py build && $P glb.py || exit 1
for w in props arena cave; do $P world.py build $w || exit 1; done
python3 embed.py && cd ../.. && stylua tools/worldgen/PropKit.luau
