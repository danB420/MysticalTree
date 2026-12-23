"""Home Tree colours after dan's material board (2026-12-23): the same faceted tile as the forest (forestkit/barkfacet.py)
with the auburn of its swatches, moss in olive. Shape, names and UVs stay. Reads the .blend files in HubKit/src/out and
writes the retinted ones to $HUBART/out; then run  hometree2.py pack  and  hometree2.py data."""
from hometree import *
SRC = '/mnt/project-files/MysticalTreeReworked/HubKit/src/out/'
BARK, MOSS = np.array([1.0, .925, 1.05]), np.array([1., .92, .74])
for f in ('ht_bark', 'ht_veins'):
    bpy.ops.wm.open_mainfile(filepath=SRC + f + '.blend')
    for o in bpy.data.objects:
        if o.type != 'MESH' or not (o.name.startswith(('Bark_', 'Moss_')) or o.name == 'VeinBark'): continue
        d = o.data.color_attributes['Col'].data; a = np.empty(len(d) * 4, np.float32); d.foreach_get('color_srgb', a); a = a.reshape(-1, 4); c = a[:, :3]
        if o.name.startswith('Moss_'): c *= MOSS
        else:
            g = np.clip((c[:, 1] / np.maximum(c[:, 0], .01) - .86) / .12, 0, 1)[:, None]                 # already mossy corners go olive instead of auburn
            c *= BARK * (1 - g) + np.array([1.02, .95, .84]) * g
            if o.name == 'VeinBark': c *= .92
            c *= np.repeat(np.random.default_rng(4).normal(1, .03, len(c) // 3), 3)[:, None]              # each facet a touch its own
        a[:, :3] = np.clip(c, 0, 1); d.foreach_set('color_srgb', a.ravel()); print(o.name, a[:, :3].mean(0).round(2) * TILE)
    bpy.ops.wm.save_as_mainfile(filepath=f'{OUT}/{f}.blend')
