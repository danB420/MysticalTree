"""What players touch on the Home Tree: the bark itself, cut into pieces of about 20 studs, each a closed shell 2.6 thick.
Roblox makes a precise collision from every piece (Hub.solids); the paths and plots keep their smooth boxes (HomeTreeData).
Before (2026-12-23) only upright panels stood round the roots, so their tops were open and players fell inside.
Reads HubKit/HomeTree.fbx, writes $HUBART/HomeTreeSolid.fbx.   Blender axes: x, -z, y of Roblox."""
import bpy, bmesh, os, numpy as np
from scipy.ndimage import map_coordinates
SRC = '/mnt/project-files/MysticalTreeReworked/HubKit/'; OUT = os.environ.get('HUBART', '/tmp/hubart'); os.makedirs(OUT, exist_ok=True)
CELL, THICK, TOP, KEEP = 20., 2.6, 86., .34
r = np.load(SRC + 'src/raw.npz'); D = r['D'].astype(np.float32); lo = r['lo']; v = float(r['v'])
field = lambda p: map_coordinates(D, ((p * np.array([1, -1, 1]) - lo) / v).T, order=1, mode='nearest')      # negative inside the wood
bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=SRC + 'HomeTree.fbx')
bark = [o for o in bpy.data.objects if o.name.startswith(('Bark_Root', 'Bark_Trunk', 'Bark_Limb'))]
bm = bmesh.new()
for o in bark: me = o.data.copy(); me.transform(o.matrix_world); bm.from_mesh(me)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.02)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().z > TOP or f.calc_center_median().z < -4], context='FACES')
me = bpy.data.meshes.new('b'); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new('b', me); bpy.context.collection.objects.link(o)
m = o.modifiers.new('d', 'DECIMATE'); m.ratio = KEEP; m.use_collapse_triangulate = True
me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(o)
V = np.array([p.co for p in me.vertices]); F = np.array([p.vertices for p in me.polygons]); N = np.array([p.normal for p in me.vertices])
T = V[F]; c = T.mean(1); n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); l = np.linalg.norm(n, axis=1); n /= np.maximum(l, 1e-9)[:, None]
out = field(c + n * 1.5) > -1.2; print('bark', len(F), 'open to the air', out.sum(), 'area', round(l[out].sum() / 2))
F, c, n = F[out], c[out], n[out]
key = np.floor((c + [7, 7, 3]) / CELL).astype(int); face = np.argmax(np.abs(n) * [1, 1, 1.15], 1) * 2 + (np.take_along_axis(n, np.argmax(np.abs(n) * [1, 1, 1.15], 1)[:, None], 1)[:, 0] > 0)
ids = np.unique(np.c_[key], axis=0, return_inverse=True)[1].ravel(); obs = [o for o in bpy.data.objects]; count = []
for k in range(ids.max() + 1):
    # connected parts of one cell are pieces of their own: a bridge across a gap would close it
    fs = F[ids == k]; parent = {}
    def root(a):
        while parent.setdefault(a, a) != a: a = parent[a]
        return a
    for f in fs: parent[root(f[1])] = root(f[0]); parent[root(f[2])] = root(f[0])
    g = np.array([root(f[0]) for f in fs])
    for q in np.unique(g):
        G = fs[g == q]
        if len(G) < 2: continue
        used, inv = np.unique(G, return_inverse=True); G = inv.reshape(G.shape); P = V[used]; Q = P - N[used] * THICK; h = len(used)
        e = {}
        for f in G:
            for i in range(3): e[(f[i], f[(i + 1) % 3])] = 1
        rim = [(a, b) for a, b in e if (b, a) not in e]
        faces = [tuple(f) for f in G] + [tuple(f[::-1] + h) for f in G] + [t for a, b in rim for t in ((b, a, a + h), (b, a + h, b + h))]
        name = f'S{len(count):03d}'; me = bpy.data.meshes.new(name); me.from_pydata(np.vstack([P, Q]).tolist(), [], [tuple(map(int, f)) for f in faces]); me.uv_layers.new(name='UVMap')
        ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob); obs.append(ob); count.append(len(faces))
for n_, a_ in (('RefO', (0, 0, 0)), ('RefX', (40, 0, 0)), ('RefY', (0, 40, 0))):      # the axes, for Studio
    me = bpy.data.meshes.new(n_); me.from_pydata([(np.array(a_) + np.array(q) * .2).tolist() for q in ((1, 1, 1), (1, -1, -1), (-1, 1, -1), (-1, -1, 1))], [], [(0, 1, 2), (0, 3, 1), (0, 2, 3), (1, 3, 2)]); me.uv_layers.new(name='UVMap'); ob = bpy.data.objects.new(n_, me); bpy.context.collection.objects.link(ob); obs.append(ob)
print('pieces', len(count), 'triangles', sum(count), 'largest', max(count))
bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active = obs[0]
bpy.ops.export_scene.fbx(filepath=OUT + '/HomeTreeSolid.fbx', use_selection=True, path_mode='STRIP', mesh_smooth_type='FACE', add_leaf_bones=False, axis_forward='-Z', axis_up='Y')
