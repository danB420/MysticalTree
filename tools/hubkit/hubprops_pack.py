"""All props -> HubProps.fbx + HubProps_Atlas.png + tools/worldgen/HubPropsData.luau. Every part's place and size are written down in
Roblox axes, so nothing depends on how Studio centres the file; RefO/RefX/RefY tell scale and turn (as in propkit)."""
from hubprops_core import *
import json, shutil
DEST = '/mnt/project-files/MysticalTreeReworked/HubKit/'
LUA = os.path.join(HERE, '..', 'worldgen', 'HubPropsData.luau')
n_ = lambda v: f'{round(float(v), 3) + 0.0:g}'
v3 = lambda p: f'Vector3.new({n_(p[0])}, {n_(p[2])}, {n_(-p[1])})'          # Blender -> Roblox
s3 = lambda p: f'Vector3.new({n_(p[0])}, {n_(p[2])}, {n_(p[1])})'
rgb = lambda h: f'Color3.fromRGB({int(h[0:2], 16)}, {int(h[2:4], 16)}, {int(h[4:6], 16)})'
def pack(names):
    fresh(); objs = []; rows = []; total = 0
    for i, n in enumerate(names):
        off = A(40 + i * 90, 0, 0); meta = json.load(open(f'{OUT}/{n}.json')); parts = []
        with bpy.data.libraries.load(f'{OUT}/{n}.blend') as (a, b): b.objects = [o for o in a.objects if o in meta['parts']]
        for o in b.objects:
            bpy.context.collection.objects.link(o); apply_mod(o, 'TRIANGULATE'); co = coords(o.data); lo, hi = co.min(0), co.max(0); kind = o.name.split('_')[1]; tx = {'Wood': 'bark', 'Leaf': 'leaf'}.get(kind, 'atlas'); o.data.transform(__import__('mathutils').Matrix.Translation(off)); o.data.materials.clear()
            parts.append(f'\t\t\t{{ mesh = "{o.name}", name = "{kind}", texture = "{tx}"{", glow = true" if kind == "Glow" else ""}{", water = true" if kind == "Water" else ""}, at = {v3((lo + hi) / 2)}, size = {s3(hi - lo)}{", joint = " + v3(meta["joints"][kind]) if kind in meta.get("joints", {}) else ""}{", weldTo = " + chr(34) + meta["parent"][o.name].split("_")[1] + chr(34) if o.name in meta.get("parent", {}) else ""} }},\n'); objs.append(o); total += tris(o)
        col = ''.join('\t\t\t{ shape = "Box", size = %s, cframe = CFrame.new(%s, %s, %s)%s },\n' % (s3(c['s']), n_(c['c'][0]), n_(c['c'][2]), n_(-c['c'][1]), (f' * CFrame.Angles({n_(rad(c["pitch"]))}, {n_(rad(c["yaw"]))}, 0)' if c['yaw'] or c['pitch'] else '')) if c['k'] == 'box' else '\t\t\t{ shape = "Cylinder", radius = %s, height = %s, at = %s },\n' % (n_(c['r']), n_(c['h']), v3(c['c'])) for c in meta['col'])
        li = ''.join(f'\t\t\t{{ at = {v3(l["p"])}, color = {rgb(l["col"])}, range = {n_(l["range"])}, brightness = {n_(l["bright"])} }},\n' for l in meta['lights']); sp = ''.join(f'\t\t\t{k} = {v3(p)},\n' for k, p in meta['spots'].items())
        rows.append(f'\t{n} = {{\n\t\tparts = {{\n{"".join(parts)}\t\t}},\n\t\tcollision = {{\n{col}\t\t}},\n\t\tlights = {{\n{li}\t\t}},\n\t\tspots = {{\n{sp}\t\t}},\n' + (f'\t\tsign = Vector2.new({n_(meta["sign"][0])}, {n_(meta["sign"][1])}),\n' if 'sign' in meta else '') + '\t},\n')
    objs += pk.ref_marks(); pk.export(DEST + 'HubProps.fbx', objs); shutil.copy(AT.path, DEST + 'HubProps_Atlas.png')
    s = open(LUA).read() if os.path.exists(LUA) else open(HERE + '/hubprops_template.luau').read(); a, b = s.index('--#DATA'), s.index('--#END'); open(LUA, 'w').write(s[:a] + '--#DATA\nHubProps.Props = {\n' + ''.join(rows) + '} :: { [string]: Prop }\n' + s[b:]); os.system(f'stylua {LUA}'); print('PACK', len(objs), 'meshes', total, 'tris', os.path.getsize(DEST + 'HubProps.fbx'))
