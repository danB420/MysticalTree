"""The Heart of the Home Tree (dan 2026-12-24): a living heart held by roots in the hollow under the tree, and everything
that grows round it: hanging roots, roots with conduits down the walls, vines, ferns, moss, mushrooms.
Uses the root maker and colour baking of tools/cavekit/cave.py. Axes: x, -z, y of Roblox, 0 = the foot of the tree model.
heart.py build -> $HUBART/Heart.fbx + tools/worldgen/HeartData.luau ; heart.py shot <view>   (tree: HubKit/HomeTree.fbx)"""
import os, sys, math, json
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.environ.get('HUBART', '/tmp/hubart'); os.makedirs(OUT, exist_ok=True)
sys.path.insert(0, HERE + '/../cavekit'); os.environ.setdefault('CAVE_OUT', OUT)
CMD = sys.argv[1:]; sys.argv = sys.argv[:1]
import bpy, numpy as np, cave
from cave import A, unit, smooth, noise, tube, add, root
from mathutils import Vector
from mathutils.bvhtree import BVHTree
SRC = '/mnt/project-files/MysticalTreeReworked/HubKit/'
FLOOR, MID = 2., A(38, 0, 0)                 # height of the ground, middle of the hollow
r = np.random.default_rng(24)
LINES = []                                   # (name, middle of every ring) of the tree's conduits

def tree():
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.fbx(filepath=SRC + 'HomeTree.fbx'); V = []; F = []; n = 0
    for o in list(bpy.data.objects):
        if o.name.startswith('Bark_'):
            o.data.calc_loop_triangles(); v = np.array([o.matrix_world @ p.co for p in o.data.vertices]); f = np.array([t.vertices for t in o.data.loop_triangles]); V.append(v); F.append(f + n); n += len(v)
    for o in sorted(bpy.data.objects, key=lambda o: o.name):       # the tree's conduits: rings of four, one line after the other
        if o.name[:5] != 'Vein0': continue
        v = np.array([o.matrix_world @ p.co for p in o.data.vertices]); l = np.arange(len(v))
        for a, b in sorted(sorted(e.vertices) for e in o.data.edges): l[l == l[b]] = l[a]
        LINES.extend((o.name, v[l == k].reshape(-1, 4, 3).mean(1)) for k in np.unique(l))
    return BVHTree.FromPolygons(np.vstack(V).tolist(), np.vstack(F).tolist())
def ray(p, d, far=120):
    h = TREE.ray_cast(Vector(p), Vector(unit(A(*d))), far); return (None, None) if h[0] is None else (A(*h[0]), A(*h[1]))
def polar(a, d, z=0): return MID + A(math.cos(a) * d, math.sin(a) * d, z)

def hair(P, seed):
    """a thin root, light enough to hang by the hundred"""
    add('Twigs%d' % (1 + seed % 2), *tube(cave.spline(P, 3), 5, .1, .05, seed))
def cage():
    """five roots rise from the ground, close round the heart, and climb together into the wood above"""
    for i in range(5):
        cave.ROOTS[0] = 'E_Roots%d' % (1 + i % 2); a0 = -.6 + (i + .5) * math.pi / 2.5 + r.uniform(-.08, .08); big = 1.1 if i % 2 else .88; P = []
        for d, z, turn, f in ((15, .4, -.55, .2), (11.5, 2.6, -.36, .75), (8., 4.0, -.16, 1.), (5., 5.2, 0, 1.), (3.6, 7.4, .2, .95), (6.3, 11.5, .5, .74), (6.6, 15.5, .72, .7), (4.4, 21.5, 1.0, .8), (2.2, 25, 1.35, .9), (2.6, 31, 1.8, 1.)):
            P.append((*polar(a0 + turn, d, z), big * f))
        for d, turn in ((5, 2.05), (9, 2.2)):
            q = polar(a0 + turn, d, 14); h, _ = ray(q, (0, 0, 1)); z = h[2] if h is not None else 40; P.append((q[0], q[1], (z - 3 if d == 5 else z + 1.2), big * 1.1))
        S = root(P, 700 + i * 11, 3, i % 2 == 0 or i == 3, True)
        for j in range(3):                      # fine roots that let go of the strand
            q = S[int(len(S) * r.uniform(.45, .85))]; d = unit(A(q[0] - MID[0], q[1] - MID[1], 0) + A(*r.normal(0, .4, 2), 0)); L = r.uniform(2.5, 5)
            hair([(*q[:3], .3), (*(q[:3] + d * L * .5 - A(0, 0, .3)), .22), (*(q[:3] + d * L * .8 - A(0, 0, L * .7)), .12), (*(q[:3] + d * L * .85 - A(0, 0, L * 1.5)), .04)], 800 + i * 9 + j)
def heart():
    """a faceted living bulb with two shoulders; three meshes, so that the beat can run through it"""
    import bmesh
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1); V = np.array([v.co for v in bm.verts]); F = np.array([[v.index for v in f.verts] for f in bm.faces]); bm.free()
    z = V[:, 2]; w = 1.02 - .30 * smooth(.2, -1, z) + .10 * smooth(0, .8, z); P = V * A(1, .82, 1) * w[:, None]; P[:, 2] = np.where(z < 0, z * 1.42, z * 1.0)
    P[:, 2] += .26 * np.exp(-((np.abs(P[:, 0]) - .5) / .3) ** 2) * smooth(.2, .9, z) - .20 * np.exp(-(P[:, 0] / .22) ** 2) * smooth(.3, 1, z); P[:, 0] += .16 * smooth(0, -1.4, P[:, 2])
    P = P * (1 + .07 * noise(P, 1.1, 1))[:, None] * 4.7; me = bpy.data.meshes.new('h'); me.from_pydata(P.tolist(), [], F.tolist()); o = bpy.data.objects.new('h', me); bpy.context.collection.objects.link(o); m = o.modifiers.new('d', 'DECIMATE'); m.ratio = .4
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh(); P = np.array([v.co for v in e.vertices]); F = np.array([t.vertices for t in e.polygons]); bpy.data.objects.remove(o)
    t = math.radians(18); P = P @ np.array([[math.cos(t), 0, math.sin(t)], [0, 1, 0], [-math.sin(t), 0, math.cos(t)]]) + MID + A(0, 0, 13.2); c = P[F].mean(1); g = np.digitize(c[:, 2] + 2.2 * noise(c, 7, 2), [10.2, 15.2])
    for k in range(3): T = P[F[g == k]]; add('Worm_Heart%d' % (k + 1), T.reshape(-1, 3), np.arange(len(T) * 3).reshape(-1, 3))
    for i in range(7):                          # vessels: thin roots that hold on to it
        a = i * .9 + r.uniform(-.2, .2); s = A(*MID) + A(0, 0, 13.2); Q = []; bv = BVHTree.FromPolygons(P.tolist(), F.tolist())
        for h, tw in ((-5.8, 0), (-3.8, .12), (-1.3, .3), (1.5, .42), (3.8, .7)):
            d = A(math.cos(a + tw), math.sin(a + tw), 0); q = bv.ray_cast(Vector(s + A(0, 0, h) + d * 12), Vector(-d))[0]
            if q is not None: Q.append((*(A(*q) + d * .08), .34 - .045 * len(Q)))
        if len(Q) > 2: Q[0] = (Q[0][0], Q[0][1], Q[0][2] - 1.6, .42); hair(Q, 860 + i)
def walls():
    """roots with conduits grow down the walls of the hollow"""
    n = 0
    for i, deg in enumerate((38, 62, 100, 128, 152, 208, 232, 262, 300, 322)):
        a = math.radians(deg); aim = A(math.cos(a), math.sin(a), 0); s = A(-aim[1], aim[0], 0) * (1 if i % 2 else -1); P = []; ro = r.uniform(.75, 1.25)
        top, _ = ray(polar(a, 14, 12), (0, 0, 1))
        if top is None: continue
        P.append((*(top + A(0, 0, 1)), ro)); q = polar(a, 21, 12) ; h, _ = ray(q, (0, 0, 1))
        if h is not None: P.append((*(h - A(0, 0, ro * .5)), ro))
        for z, f in ((26, .95), (19, .9), (12, .85), (6, .8), (FLOOR + .8, .8)):
            h, _ = ray(A(MID[0], MID[1], z), aim * 30 + s * (26 - z) * .28)
            if h is None or np.hypot(*(h - MID)[:2]) > 42 or (len(P) > 2 and np.linalg.norm(h - A(*P[-1][:3])) > 13): break
            P.append((*(h - aim * ro * .45), ro * f))
        if len(P) < 7: continue
        l = A(*P[-1][:3])
        for d, b, f in ((3, 2.2, .5), (6, 5.4, .2)): q = l - aim * d + s * b; P.append((q[0], q[1], FLOOR + .1 - .5 * (f < .3), ro * f))
        cave.ROOTS[0] = 'E_WallRoots'; root(P, 1200 + i * 7, 3, i % 3 != 1, True); n += 1
    print('wall roots', n)
def sheaths():
    """the tree's own conduits cross the hollow as bare lines: give each a root that carries it, with a lip on both sides"""
    n = 0
    for name, rings in LINES:
        w = [np.hypot(q[0] - 38, q[1]) < 46 and q[2] < 48 and open_(*q) for q in rings]
        if sum(w) < 2: continue
        i, j = max(0, w.index(True) - 1), min(len(w), len(w) - w[::-1].index(True) + 1); B, L1, L2 = [], [], []; R = rings[i:j]
        t = np.linspace(0, len(R) - 1, (len(R) - 1) * 4 + 1); S = np.array([[np.interp(k, range(len(R)), R[:, a]) for a in range(3)] for k in t]); T = unit(np.gradient(S, axis=0)); back = []
        for q, u in zip(S, T): h = TREE.find_nearest(Vector(q))[0]; d = A(*h) - q; d = d - u * d.dot(u); back.append(d / max(np.linalg.norm(d), .3))
        back = np.array(back)
        for _ in range(6): back[1:-1] = .5 * back[1:-1] + .25 * (back[:-2] + back[2:])
        for k, (q, u, d) in enumerate(zip(S, T, back)):
            d = unit(d); s = np.cross(u, d); f = (1 + .16 * math.sin(k * .7 + n * 2)) * (.3 + .7 * float(smooth(0, 5, len(S) - 1 - k))) * (.3 + .7 * float(smooth(0, 5, k)) if S[0][2] > 4 else 1); B.append((*(q + d * 1.2), 1.35 * f)); L1.append((*(q + d * .3 + s * .95), .66 * f)); L2.append((*(q + d * .3 - s * .95), .7 * (2 - f)))
        for k, (P, sides) in enumerate(((B, 8), (L1, 5), (L2, 5))): add('E_WallRoots2', *tube(P, sides, .12, .05, 1500 + n * 3 + k))
        n += 1
    print('sheaths', n)
def hanging():
    """hair roots and vines under every ceiling, never lower than 13 over the ground"""
    n = 0; vines = []
    for _ in range(2600):
        if n >= 120: break
        x, y = r.uniform(-100, 112), r.uniform(-105, 105); d = math.hypot(x - 38, y)
        if d < 7 or (r.random() > .35 and d > 34) or not open_(x, y): continue
        h, nn = ray((x, y, 8), (0, 0, 1))
        if h is None or not 17 < h[2] < 62 or nn[2] > -.8: continue       # on a steep wall the start looks cut off
        n += 1; room = h[2] - FLOOR - 13; L = min(room, r.uniform(3, 15))
        if n % 5 == 0 and room > 7 and all(math.hypot(x - v[0], y + v[2]) > 7 for v in vines): vines.append([round(x, 1), round(float(h[2]) + .5, 1), round(-y, 1), int(r.integers(1, 4)), int(r.integers(0, 360)), round(float(min(room / 50, r.uniform(.2, .42))), 2)]); continue
        w = min(.42, .1 + L * .03); hair([(x - nn[0] * 2, y - nn[1] * 2, h[2] + 2.5, w * 2.6), (x, y, h[2] + .1, w * 2.2), (x + nn[0] * .3, y + nn[1] * .3, h[2] - 1.1, w * 1.5), (x + r.normal(0, .8), y + r.normal(0, .8), h[2] - L * .35, w), (x + r.normal(0, 1.4), y + r.normal(0, 1.4), h[2] - L * .75, w * .6), (x + r.normal(0, 1.8), y + r.normal(0, 1.8), h[2] - L, .04)], 2000 + n)
    return vines
def edge(x, y, z=4.):                           # how far the nearest wood is, on the level
    return min((np.hypot(*(h - A(x, y, z))[:2]) if h is not None else 99) for h in (ray((x, y, z), (math.cos(k), math.sin(k), 0), 40)[0] for k in np.arange(12) * math.pi / 6))
def open_(x, y, z=5.):                          # in the air, not inside the wood: the first thing straight up is a ceiling
    h, n = ray((x, y, z), (0, 0, 1)); f, m = ray((x, y, z), (0, 0, -1), 4.5)
    return (h is None or n[2] < 0) and f is None
def plants():
    """[kind, x, height, z, turn, size] and shelf mushrooms [kind, x, y, z, nx, ny, nz, size]"""
    out = []; shelf = []; took = [(38, 0, 12.5)]
    def ok(x, y, rad):
        if abs(x - 92) < 9 and abs(y) < 27 or math.hypot(x - 113, y + 34) < 15 or (x > 60 and abs(y) < 8): return False
        return all(math.hypot(x - t[0], y - t[1]) > t[2] + rad for t in took)
    KIT = {'Fern': (3.4, .6, 1.15), 'FernBig': (5.5, .5, .85), 'Clover': (3.6, .5, .9), 'MossPatch': (5, .5, 1.), 'GrassTuft': (2.6, .6, 1), 'Pebbles': (3, .5, .8), 'FlowersBells': (2, .6, 1), 'FlowersWhite': (3, .5, .8), 'MossRockB': (3.2, .4, .8), 'MossRockA': (4.6, .35, .6), 'MossMound': (7, .3, .5), 'Mush': (2.2, .5, 1.3), 'MushSprout': (1.2, .6, 1.), 'Sapling': (2.6, .5, .8)}
    THEME = [('Fern', 'FernBig', 'Fern', 'Clover'), ('Mush', 'MushSprout', 'MossPatch', 'Fern'), ('MossRockB', 'MossPatch', 'Pebbles', 'Fern'), ('FlowersBells', 'Fern', 'GrassTuft', 'FlowersWhite'), ('MossMound', 'Mush', 'MushSprout', 'Fern'), ('MossRockA', 'FernBig', 'FlowersBells', 'MossPatch')]
    groups = 0
    for _ in range(14000):
        if groups >= 135: break
        x, y = r.uniform(-112, 112), r.uniform(-112, 112)
        if math.hypot(x, y) > 116 or (math.hypot(x - 38, y) > 40 and r.random() > .45) or not open_(x, y): continue
        e = edge(x, y)
        if not 1.6 < e < (12 if math.hypot(x - 38, y) < 34 and r.random() < .5 else 6.5) or not ok(x, y, 4.2): continue
        up, _ = ray((x, y, 5), (0, 0, 1)); dark = up is not None
        th = THEME[int(r.integers(0, 6))] if dark else THEME[int(r.choice([0, 3, 5]))]; hue = r.choice(['Cyan', 'Teal', 'Cyan', 'Teal', 'Amber', 'Violet'], p=[.3, .3, .1, .1, .12, .08]); shape = r.choice(['MushBell', 'MushParasol', 'MushTrumpet', 'MushPuff']); groups += 1; put = []
        for j in range(int(r.integers(4, 8))):
            k = th[0] if j == 0 else th[int(r.integers(0, 4))]; rad, lo, hi = KIT[k]; s = r.uniform(lo, hi) * (1 if j else 1.1); rad *= s; a = r.uniform(0, 6.28); d = 0 if j == 0 else 1.6 + 1.5 * math.sqrt(j) * r.uniform(.8, 1.3); u, v = x + d * math.cos(a), y + d * math.sin(a)
            if not open_(u, v) or edge(u, v) < min(rad * .55, 2.) or not ok(u, v, rad * .6) or any(math.hypot(u - q[0], v - q[1]) < (rad + q[2]) * .55 for q in put): continue
            put.append((u, v, rad)); name = shape + hue if k == 'Mush' else k + hue if k == 'MushSprout' else k; sink = {'MossRockA': .9, 'MossRockB': .7, 'MossMound': 1.1}.get(k, .08); out.append([str(name), round(u, 1), round(FLOOR - sink * s, 2), round(-v, 1), int(r.integers(0, 360)), round(float(s), 2)])
        took.append((x, y, 4.2))
    for _ in range(1500):                       # brackets on the wood, in ladders
        if len(shelf) >= 46: break
        x, y = r.uniform(-95, 95), r.uniform(-95, 95)
        if not open_(x, y) or (math.hypot(x - 38, y) > 40 and r.random() > .4): continue
        a = r.uniform(0, 6.28); z = r.uniform(5, 11); hue = r.choice(['Cyan', 'Teal', 'Amber'], p=[.4, .4, .2])
        for j in range(int(r.integers(2, 5))):
            h, n = ray((x, y, z), (math.cos(a), math.sin(a), 0), 26)
            if h is not None and abs(n[2]) < .5 and all(np.linalg.norm(h - A(q[1], -q[3], q[2])) > 2.2 for q in shelf): m = unit(A(n[0], n[1], 0)); shelf.append(['MushShelf' + str(hue), *(round(float(t), 2) for t in (h[0], h[2], -h[1], m[0], 0, -m[1])), round(float(r.uniform(.5, 1.) * (1.25 if j == 0 else .8)), 2)])
            a += r.uniform(-.1, .1); z += r.uniform(1.5, 3)
    print('groups', groups, 'plants', len(out), 'shelves', len(shelf)); return out, shelf
def write(d):
    def v(x): return '{' + ','.join(v(i) for i in x) + '}' if isinstance(x, (list, tuple)) else json.dumps(x) if isinstance(x, str) else f'{x:g}'
    s = '--!strict\n-- Written by tools/hubkit/heart.py: what grows in the hollow under the Home Tree (axes of the tree model).\n-- stylua: ignore\nreturn {\n' + ''.join(f'\t{k} = {{\n' + ''.join('\t\t' + ', '.join(v(i) for i in l[a:a + 6]) + ',\n' for a in range(0, len(l), 6)) + '\t},\n' for k, l in d.items()) + '} :: { [string]: { any } }\n'
    open(HERE + '/../worldgen/HeartData.luau', 'w').write(s)
def build():
    global TREE
    TREE = tree(); vines = hanging(); cage(); heart(); walls(); sheaths(); green, shelf = plants(); write(dict(vines=vines, plants=green, shelves=shelf))
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    cave.LIT = A(110, 0, 34); obs = cave.objects(cave.bake())
    for n, o in (('RefO', (0, 0, 0)), ('RefX', (40, 0, 0)), ('RefY', (0, 40, 0))): me = bpy.data.meshes.new(n); me.from_pydata([(A(*o) + A(*v) * .2).tolist() for v in ((1, 1, 1), (1, -1, -1), (-1, 1, -1), (-1, -1, 1))], [], [(0, 1, 2), (0, 3, 1), (0, 2, 3), (1, 3, 2)]); me.uv_layers.new(name='UVMap'); m = bpy.data.objects.new(n, me); bpy.context.collection.objects.link(m); obs.append(m)
    bpy.ops.wm.save_as_mainfile(filepath=OUT + '/heart.blend'); bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in obs]; bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.export_scene.fbx(filepath=OUT + '/Heart.fbx', use_selection=True, path_mode='STRIP', mesh_smooth_type='FACE', colors_type='SRGB', prioritize_active_color=True, add_leaf_bones=False, axis_forward='-Z', axis_up='Y')
VIEW = {'front': ((78, 0, 8), (38, 0, 14)), 'near': ((56, -12, 7), (38, 0, 13)), 'up': ((48, 8, 4), (36, 0, 30)), 'back': ((14, 4, 7), (40, 0, 13))}
def shot(view):
    """a quick look with the tree round it; the real light is Roblox's"""
    bpy.ops.wm.open_mainfile(filepath=OUT + '/heart.blend'); bpy.ops.import_scene.fbx(filepath=SRC + 'HomeTree.fbx'); s = bpy.context.scene
    def mat(n, c=None, e=0):
        m = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = 1
        if c is None: a = m.node_tree.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Col'; x = m.node_tree.nodes.new('ShaderNodeVectorMath'); x.operation = 'SCALE'; x.inputs['Scale'].default_value = .3; m.node_tree.links.new(a.outputs[0], x.inputs[0]); m.node_tree.links.new(x.outputs[0], b.inputs['Base Color'])
        else: b.inputs['Base Color'].default_value = (*c, 1); b.inputs['Emission Color'].default_value = (*c, 1); b.inputs['Emission Strength'].default_value = e
        return m
    bark, wood, vein, core = mat('v'), mat('w', (.10, .05, .035)), mat('g', (.03, .45, .5), 2), [mat('c%d' % i, c, 1.2) for i, c in enumerate(((.02, .42, .36), (.05, .5, .6), (.3, .36, .8)))]
    for o in list(bpy.data.objects):
        if o.type != 'MESH': continue
        if o.name.startswith(('Clump', 'Vine', 'Moss')) and not o.name.startswith('Vein'): bpy.data.objects.remove(o); continue
        o.data.materials.clear(); o.data.materials.append(core[int(o.name[-1]) - 1] if 'Heart' in o.name else vein if 'Vein' in o.name else wood if o.name.startswith('Bark') else bark)
    for p, e, c in (((60, 0, 24), 9000, (1, .95, .85)), ((38, 14, 12), 2500, (.5, 1, 1)), ((38, -14, 12), 2500, (.5, 1, 1))): l = bpy.data.lights.new('l', 'POINT'); l.energy = e; l.color = c; l.shadow_soft_size = 2; o = bpy.data.objects.new('l', l); o.location = p; bpy.context.collection.objects.link(o)
    s.world = bpy.data.worlds.new('w'); s.world.use_nodes = True; s.world.node_tree.nodes['Background'].inputs[0].default_value = (.5, .6, .7, 1); s.world.node_tree.nodes['Background'].inputs[1].default_value = .5
    c = bpy.data.cameras.new('c'); c.lens = 20; o = bpy.data.objects.new('c', c); bpy.context.collection.objects.link(o); p, t = (Vector(q) for q in VIEW[view]); o.location = p; o.rotation_euler = (t - p).to_track_quat('-Z', 'Y').to_euler(); s.camera = o
    s.render.engine = 'CYCLES'; s.cycles.samples = 24; s.cycles.use_denoising = True; s.cycles.max_bounces = 2; s.render.resolution_x, s.render.resolution_y = 960, 600; s.render.filepath = f'{OUT}/heart_{view}.png'; bpy.ops.render.render(write_still=True)
if CMD[:1] == ['build']: build()
if CMD[:1] == ['shot']: shot(CMD[1])
