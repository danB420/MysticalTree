"""Home Tree, second half: leaf clumps, hanging vines, kit files, world data, pictures (see hometree.py)."""
from hometree import *
from mothertree import lump
import kit as K0
R2 = lambda p: [round(float(v), 2) for v in (p[0], p[2], p[1])]              # design (x, z, y) -> Roblox x, y, z
def leaves():
    fresh(); im = leaf_img(); im.name = 'LeafAtlas.png'
    def clump(name, seed, r, hz, subs, cells, n):
        k = K0.Kit(seed); rng = np.random.default_rng(seed); lump(k, (0, 0, hz * .10), r, hz, cells[0], -.02, int(n * 1.0), 15)
        for j, (a, d, q, z, c) in enumerate(subs): lump(k, (math.cos(rad(a)) * d, math.sin(rad(a)) * d, z), q, q * .60, cells[c], rng.normal(-.02, .05), int(n * q / r * 1.05), 14)
        return k.build(name, im)
    # broad pad, long shelf, high dome, small tuft; origin = where the branch ends
    A = clump('Clump1', 41, 33, 21, [(10, 27, 20, -3, 0), (68, 30, 17, 3, 1), (124, 27, 21, -5, 0), (182, 31, 18, 1, 1), (238, 27, 20, -4, 0), (300, 30, 18, 2, 1)], ('ancient', 'broad'), 74)
    Bb = clump('Clump2', 42, 27, 15, [(5, 32, 21, -2, 0), (40, 28, 13, 4, 1), (100, 19, 15, -4, 1), (178, 34, 20, -1, 0), (150, 27, 13, 5, 1), (262, 20, 16, -3, 0)], ('broad', 'ancient'), 66)
    C = clump('Clump3', 43, 30, 27, [(30, 22, 20, -7, 1), (110, 23, 18, -5, 0), (195, 22, 20, -8, 1), (280, 24, 18, -4, 0), (60, 10, 19, 17, 1)], ('ancient', 'oak'), 74)
    D = clump('Clump4', 44, 21, 14, [(20, 17, 13, -2, 1), (140, 18, 14, -3, 0), (255, 17, 13, 0, 1)], ('broad', 'ancient'), 50)
    rng = np.random.default_rng(8)
    def vine(name, strands, L, size, cell, dense=4.4):
        k = K0.Kit(300 + len(name) + L); 
        for s in range(strands):
            a = 6.283 * s / max(1, strands) + .4; o0 = np.array([math.cos(a), math.sin(a), 0]) * (0 if strands == 1 else rng.uniform(1.5, 7)); ln = L * (1 if s == 0 else rng.uniform(.45, .92)); n = int(ln / dense); ph = rng.uniform(0, 6)
            pt = lambda t: o0 + np.array([math.sin(t * .11 + ph) - math.sin(ph), math.cos(t * .09 + ph) - math.cos(ph), 0]) * 1.5 - U * t
            for j in range(n):
                p, q = pt(j * dense), pt((j + 1) * dense); o = np.array([math.cos(j * 2.4 + ph), math.sin(j * 2.4 + ph), 0]); k.slim(p, q - p, o, dense * 1.05, 'stem', 0, o, w=.045); k.slim(p, q - p, np.cross(o, U), dense * 1.05, 'stem', 0, o, w=.045); f = 1 - .5 * j / n
                for b in (0, 1): e = o * (1 if b else -1); k.leaf(p - U * dense * .5 * b, e * .75 - U * .75 + rng.normal(0, .15, 3), e * .5 + U * .6, size * f * rng.uniform(.85, 1.15), cell, int(np.clip(1.1 + 1.4 * j / n + rng.normal(0, .5), 0, 3)), e * .6 + U * .5)
        return k.build(name, im)
    V = [vine('Vine1', 1, 58, 5.6, 'ancient'), vine('Vine2', 3, 40, 5.0, 'moss'), vine('Vine3', 5, 46, 3.6, 'willow', 3.4)]
    # Soul Strand: the vine a seed is carried to (31 studs, thicker, ends in a cup of leaves)
    for o in [A, Bb, C, D] + V: print(o.name, tris(o), [round(v) for v in o.dimensions])
    bpy.ops.wm.save_as_mainfile(filepath=OUT + '/ht_leaves.blend')

def instances():
    """where clumps and vines go: rows mesh, origin (design axes), yaw in degrees, scale"""
    Sh = H.Shape(); rng = np.random.default_rng(17); out = []; tips = sorted(Sh.tips, key=lambda t: -t[1]); got = []
    for (p, s, i) in tips + [(np.array([0, 4, 250.]), 1.2, 20), (np.array([-26, -30, 300.]), 1.05, 21), (np.array([24, 34, 318.]), 1.05, 22), (np.array([-8, 6, 372.]), 1.15, 23), (np.array([-60, 30, 262.]), .9, 24), (np.array([52, -46, 268.]), .9, 25)]:
        s = s * rng.uniform(1.02, 1.26); r = 46 * s
        if any(np.linalg.norm((p - q) * (1, 1, 1.5)) < (r + w) * .52 for q, w in got): continue
        got.append((p, r)); low = p[2] < 215; m = ('Clump1', 'Clump2', 'Clump1', 'Clump2')[len(got) % 4] if low else ('Clump1', 'Clump3', 'Clump3')[len(got) % 3]
        if s < .92: m = 'Clump4'; s *= 1.45
        a = math.degrees(math.atan2(p[1], p[0])); out.append((m, p + [0, 0, 5 * s], (a if m == 'Clump2' else 0) + 90 * int(rng.integers(0, 4)) * (m != 'Clump2') + rng.uniform(-25, 25), round(s, 3)))
    cl = list(out)
    for (m, p, yaw, s) in cl:                    # vines under the leaves, more of them low down
        for _ in range(3 if p[2] < 235 else 1 if rng.random() < .6 else 0):
            a = rng.uniform(0, 6.283); d = 36 * s * rng.uniform(.45, .95); q = p + [math.cos(a) * d, math.sin(a) * d, -9 * s]; k = ('Vine1', 'Vine1', 'Vine2', 'Vine3')[int(rng.integers(0, 4))]; f = rng.uniform(1.0, 1.6)
            if q[2] - 60 * f < 74: f = max(.5, (q[2] - 74) / 60)
            out.append((k, q, rng.uniform(0, 360), round(f, 3)))
    for li, S in enumerate(Sh.limbs):            # and from the great limbs themselves
        if S[0, 3] < 11 or S[0, 2] > 110: continue
        for t in (.36, .55): b = S[int(len(S) * t)]; out.append((('Vine2', 'Vine3')[li % 2], b[:3] - [0, 0, b[3] * .8], rng.uniform(0, 360), round(rng.uniform(.6, .9), 3)))
    for w, hw in H.SHELF:                        # short ones over the rims of ledges and plots
        for t in (.3, .62): q = w[int(len(w) * t)]; o = q[:2] / np.hypot(*q[:2]); out.append((('Vine2', 'Vine1')[t > .5], np.array([*(q[:2] + o * hw * .9), q[2] - .6]), rng.uniform(0, 360), round(rng.uniform(.26, .42), 3)))
    for i, a in ((1, 60), (1, 130), (3, 190), (3, 235), (4, 225), (4, 262), (2, 175)): pc = H.PC[i]; out.append(('Vine2', np.array([*(pc[:2] + H.xz(a, 25.5)), pc[2] - 1.]), a, round(min(.42, (pc[2] - 9) / 40), 3)))
    return out

# ---------------------------------------------------------------- collision
def collision():
    from skimage.measure import find_contours, approximate_polygon
    r = np.load(W + '/raw.npz'); D = r['D'].astype(np.float32); lo = r['lo']; v = float(r['v']); Sh = H.Shape(); col = []
    from scipy.ndimage import map_coordinates
    at = lambda p: map_coordinates(D, ((np.asarray(p, float) - lo) / v).T, order=1, mode='nearest')
    for i, c in enumerate(H.PC): col.append(dict(k='Cyl', p=c - [0, 0, 2], s=(4, 50, 50), n='Plot'))            # height, diameters; axis up
    def block(p, x, y, size, n): col.append(dict(k='Box', p=p, x=x, y=y, s=size, n=n))                        # x = right, y = up vectors
    for w, hw in zip(H.WAYS, H.HALF):
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(w, axis=0), axis=1))]; ok = np.ones(len(w), bool); n = int(L[-1] / 4.5); k = np.unique(np.searchsorted(L, np.linspace(0, L[-1], n + 1)).clip(0, len(w) - 1))
        for a, b in zip(w[k[:-1]], w[k[1:]]):
            if any(np.hypot(*(q[:2] - c[:2])) < 17 for c in H.PC for q in ((a + b) / 2,)): continue
            f = (b - a) / np.linalg.norm(b - a); right = np.cross(f, [0, 0, 1.]); right /= np.linalg.norm(right); up = np.cross(right, f); block((a + b) / 2 - up * 1.5, right, up, (hw * 2 + 1.4, 3, np.linalg.norm(b - a) + 2.2), 'Way')
    pts = np.vstack([w[::2] for w in H.WAYS] + [np.c_[c[0] + 22 * np.cos(t), c[1] + 22 * np.sin(t), np.full(24, c[2])] for c in H.PC for t in [np.linspace(0, 6.28, 24)]]); H0 = 6.
    for layer in range(0, 13):
        y0 = layer * H0; ym = y0 + 3; sl = D[:, :, int(round((ym - lo[2]) / v))]
        for c in find_contours(sl, 0):
            c = c * v + lo[:2]; 
            if len(c) < 8 or np.linalg.norm(np.diff(c, axis=0), axis=1).sum() < 9: continue
            c = approximate_polygon(c, 1.1)
            for a, b in zip(c[:-1], c[1:]):
                n = max(1, int(np.ceil(np.linalg.norm(b - a) / 16)))
                for i in range(n):
                    p, q = a + (b - a) * i / n, a + (b - a) * (i + 1) / n; m = (p + q) / 2; l = np.linalg.norm(q - p)
                    if l < .8: continue
                    near = ym < 13 and np.hypot(*m) < 205
                    if not near: e = np.hypot(*(pts[:, :2] - m).T); near = ((e < 14) & (pts[:, 2] < ym + 3) & (pts[:, 2] > ym - 14)).any()
                    if not near: continue
                    d = (q - p) / l; nrm = np.array([-d[1], d[0]]); s = at([[*(m + nrm * 1.6), ym], [*(m - nrm * 1.6), ym]]); nrm = nrm if s[0] < s[1] else -nrm             # nrm points into the wood
                    ys = np.arange(y0 - 1, y0 + H0 + 1.01, .5); T = np.array([[at([[*(p + (q - p) * t + nrm * 1.3), h] for h in ys])] for t in (.12, .5, .88)])[:, 0]; good = (T < .35).all(0); j = int((ym - ys[0]) / .5)
                    if not good[j]: continue
                    u = j
                    while u + 1 < len(ys) and good[u + 1]: u += 1
                    g = j
                    while g > 0 and good[g - 1]: g -= 1
                    y1, y2 = ys[g], ys[u]; mm = m + nrm * 1.2
                    # never above ground that is walked on
                    for t in (0., .5, 1.):
                        x = (p + (q - p) * t + nrm * .8).astype(np.float32)
                        for c_ in H.PC:
                            if np.hypot(*(x - c_[:2])) < 23.8 and c_[2] - 10 < y2 and y1 < c_[2] + 9: y2 = min(y2, c_[2] - .6) if y1 < c_[2] else y1
                        for w, hw in zip(H.WAYS, H.HALF):
                            for h in (y1, y2): i_, lat, top = Sh.near(np.array([[*x, h]], np.float32), w, hw + .9); y2 = min(y2, float(top[0]) - .6) if len(top) and top[0] - 12 < y2 and y1 < top[0] + 9 else y2
                    if y2 - y1 < 1.2: continue
                    block(np.array([*mm, (y1 + y2) / 2]), np.array([nrm[0], nrm[1], 0]), np.array([0, 0, 1.]), (2.4, y2 - y1, l + .8), 'Wall')
    return col
def solve(col):
    """arrays for ray tests against the boxes"""
    C = [c for c in col]; P = np.array([c['p'] for c in C]); return C, P
def top_of(col, p, start, down=30):
    """height of the first collision surface under (p, start); None if nothing"""
    best = -1e9; o = np.array([p[0], p[1], start])
    for c in col:
        d = o - c['p']
        if abs(d[0]) > 40 or abs(d[1]) > 40: continue
        if c['k'] == 'Cyl':
            t = c['p'][2] + c['s'][0] / 2
            if np.hypot(d[0], d[1]) < c['s'][1] / 2 and t <= start: best = max(best, t)
            continue
        x, y = c['x'], c['y']; z = np.cross(x, y); R = np.stack([x, y, z]); lo_, ld = R @ d, R @ np.array([0, 0, -1.]); h = np.array(c['s']) / 2; ld = np.where(np.abs(ld) < 1e-9, 1e-9, ld); t1, t2 = (-h - lo_) / ld, (h - lo_) / ld; tn, tf = np.minimum(t1, t2).max(), np.maximum(t1, t2).min()
        if tn < tf and tf > 0 and tn > 0: best = max(best, start - tn)
    return best
def check(col):
    from mathutils.bvhtree import BVHTree
    r = np.load(W + '/tree_mesh.npz'); P, F = r['P'], r['F']; bvh = BVHTree.FromPolygons([tuple(p) for p in P], [tuple(f) for f in F]); err, head, step, blocked = [], [], [], 0; prev = None
    S = []
    for w, hw in zip(H.WAYS, H.HALF):
        for i in range(2, len(w) - 2, 3): d = w[i + 1, :2] - w[i - 1, :2]; d /= np.linalg.norm(d); S += [(w[i, :2] + np.array([-d[1], d[0]]) * k * hw * .8, w[i, 2], k) for k in (-1, 0, 1)]
    for c in H.PC: S += [(c[:2] + H.xz(a, q), c[2], 9) for a in range(0, 360, 24) for q in (6, 14, 21)]
    for (x, y, k) in S:
        o = Vector((*x, y + 4)); hit = bvh.ray_cast(o, Vector((0, 0, -1)))[0]; up = bvh.ray_cast(o, Vector((0, 0, 1)))[0]; t = top_of(col, x, y + 4); h = 99 if up is None else up.z - y; head.append(h)
        if hit is None: continue
        err.append((abs(t - hit.z), k, y, t - hit.z)); blocked += t > y + 1.2
    e = np.array([v[0] for v in err]); print('samples', len(S), 'walk error p50/p95/max', np.round(np.percentile(e, [50, 95, 100]), 2), 'over .6:', (e > .6).sum(), 'headroom min', round(min(head), 1), 'under 9:', sum(h < 9 for h in head), 'blocked', blocked); return err, head, S

def data():
    col = collision(); print('collision', len(col), {n: sum(c['n'] == n for c in col) for n in ('Plot', 'Way', 'Wall')}); check(col); Sh = H.Shape(); inst = instances(); f = lambda v: f'{round(float(v), 2):g}'; rv = lambda p: ', '.join(f(v) for v in (p[0], p[2], p[1]))
    J = dict(plots=[], ways=[], anchors=[], instances=[], collision=[], lights=[], mushrooms=[], flowers=[], meshes={}, veinColors=VCOL); used = [w[len(w) // 2] for w in H.WAYS]
    for i, c in enumerate(H.PC): J['plots'].append(dict(index=i + 1, at=R2(c), angle=H.PLOTS[i][0], radius=22))
    J['ways'] = [[R2(p) for p in w[::4]] + [R2(w[-1])] for w in H.WAYS]; J['anchors'] = []
    for i, z in enumerate((-20, -10, 0, 10, 20)):      # underside of the brow
        h = np.arange(8, 60, .25); d = Sh.at(np.c_[np.full(len(h), 92.), np.full(len(h), float(z)), h]); k = np.nonzero(d < 0)[0]; J['anchors'].append(dict(slot=i + 1, at=[92, round(float(h[k[0]]) + .6, 2) if len(k) else 34, z]))
    J['instances'] = [dict(mesh=m, at=R2(p), yaw=round(float(y) % 360, 1), scale=s) for m, p, y, s in inst]
    for c in col:
        if c['k'] == 'Cyl': J['collision'].append(dict(kind='Cylinder', name=c['n'], at=R2(c['p']), size=list(c['s'])))
        else: J['collision'].append(dict(kind='Block', name=c['n'], at=[round(float(v), 2) for v in (c['p'][0], c['p'][2], c['p'][1])], right=[round(float(v), 4) for v in (c['x'][0], c['x'][2], c['x'][1])], up=[round(float(v), 4) for v in (c['y'][0], c['y'][2], c['y'][1])], size=[round(float(v), 2) for v in c['s']]))
    J['lights'] = [dict(at=[38, 14, 0], range=60, brightness=1.1, color=[96, 214, 214], name='Heart'), dict(at=[80, 20, 0], range=34, brightness=.6, color=[120, 206, 230], name='Hatchery')] + [dict(at=[a[0], a[1] + 7, a[2]], range=26, brightness=.45, color=[130, 190, 240], name=f'Plot{i + 1}') for i, a in enumerate(R2(c) for c in H.PC)]
    rng = np.random.default_rng(3); W_ = np.vstack([w for w in H.WAYS])
    def free(p, d): return np.hypot(*(W_[:, :2] - p[:2]).T)[np.abs(W_[:, 2] - p[2]) < 6].min(initial=99) > d
    for i, c in enumerate(H.PC):                 # on the rims of the plots, clear of the ways
        for a in rng.permutation(np.arange(0, 360, 20)):
            p = np.array([*(c[:2] + H.xz(a, 23.4)), c[2]]); d = Sh.at(np.array([p + [0, 0, 1.5]]))[0]; under = Sh.at(np.array([p - [0, 0, 1.2]]))[0]
            if d > .6 and under < 0 and free(p, 10): (J['mushrooms'] if len([1 for m in J['mushrooms'] if m['plot'] == i + 1]) < 2 else J['flowers']).append(dict(at=R2(p), plot=i + 1))
    for w, hw in H.SHELF:
        for t in (.25, .5, .75): q = w[int(len(w) * t)]; J['mushrooms' if t == .5 else 'flowers'].append(dict(at=R2(q), plot=0))
    J['flowers'] = J['flowers'][:44]; J['meshes'] = json.load(open(W + '/meshes.json')); json.dump(J, open(DST + 'HomeTree.json', 'w'), indent=0)
    def lua(v, ind=1):
        if isinstance(v, dict): return '{ ' + ', '.join(f'{k} = {lua(x)}' for k, x in v.items()) + ' }'
        if isinstance(v, (list, tuple)): return '{ ' + ', '.join(lua(x) for x in v) + ' }'
        return json.dumps(v) if isinstance(v, str) else f'{v:g}' if isinstance(v, float) else str(v)
    keys = ['plots', 'ways', 'anchors', 'meshes', 'veinColors', 'instances', 'lights', 'mushrooms', 'flowers', 'collision']; L = ['--!strict', '-- Made by tools/hubkit/hometree.py data; do not edit by hand. Studs, Roblox axes, origin = tree centre on the ground.', '-- meshes: size and centre of each mesh in HomeTree.fbx. instances: `at` is the mesh ORIGIN, yaw turns about +Y.', '-- collision: Block = CFrame.fromMatrix(at, right, up), size X, Y, Z; Cylinder = upright, size = height, diameter, diameter.', '-- stylua: ignore', 'local Data: { [string]: any } = {']
    for k in keys:
        v = J[k]; it = v.items() if isinstance(v, dict) else enumerate(v); L.append(f'\t{k} = {{'); L += [f'\t\t{a} = {lua(x)},' if isinstance(v, dict) else f'\t\t{lua(x)},' for a, x in it]; L.append('\t},')
    L += ['}', '', 'return Data', '']; open(os.path.join(HERE, '..', 'worldgen', 'HomeTreeData.luau'), 'w').write('\n'.join(L)); print({k: len(J[k]) for k in keys}, [a['at'][1] for a in J['anchors']])

def load():
    obs = []
    for f in ('ht_bark', 'ht_veins', 'ht_leaves'):
        with bpy.data.libraries.load(f'{OUT}/{f}.blend') as (a, b): b.objects = [o for o in a.objects if (f != 'ht_veins' or o.startswith('Vein'))]
        for o in b.objects: bpy.context.collection.objects.link(o); obs.append(o)
    for i in bpy.data.images:                                                     # the blends may carry older pictures
        if 'BarkTile_Color' in i.name: i.filepath = FK.replace('pass6', 'pass7') + 'BarkTile_Color.png'; i.reload()
        if i.name.startswith('LeafAtlas'): i.unpack(method='REMOVE') if i.packed_file else None; i.filepath = W + '/LeafAtlas.png'; i.reload()
    return {o.name.split('.')[0]: o for o in obs}
def pack():
    fresh(); O = load(); out = {}; m = []
    for n, (x, y, z) in dict(RefO=(0, 0, 0), RefX=(100, 0, 0), RefZ=(0, 0, 100)).items(): bpy.ops.mesh.primitive_cube_add(size=1, location=(x, -z, y)); o = bpy.context.object; o.name = n; m.append(o); bpy.ops.object.transform_apply(location=True)
    for n, o in O.items():
        V = coords(o.data); lo, hi = V.min(0), V.max(0); c, s = (lo + hi) / 2, hi - lo; out[n] = dict(size=[round(float(v), 3) for v in (s[0], s[2], s[1])], center=[round(float(v), 3) for v in (c[0], c[2], -c[1])], tris=tris(o)); m.append(o); print(n, out[n])
    json.dump(out, open(W + '/meshes.json', 'w')); [o.data.materials.clear() for o in m]
    for o in m: o.data.name = o.name
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in m]
    bpy.ops.export_scene.fbx(filepath=DST + 'HomeTree.fbx', use_selection=True, path_mode='STRIP', mesh_smooth_type='FACE', colors_type='SRGB', prioritize_active_color=True, add_leaf_bones=False, axis_forward='-Z', axis_up='Y')
    import shutil; shutil.copy(OUT + '/HomeTree_Moss.png', DST + 'HomeTree_Moss.png'); print('total', sum(v['tris'] for v in out.values()), os.path.getsize(DST + 'HomeTree.fbx'))

def shots():
    from shot import shot, setup, plain, dummy
    fresh(); O = load(); night = 'night' in sys.argv; only = [a for a in sys.argv[2:] if a.isdigit()]; big = 'big' in sys.argv; col = bpy.context.collection
    for (m, p, yaw, s) in instances(): o = bpy.data.objects.new(m + '_i', O[m].data); o.location = B(p); o.rotation_euler = (0, 0, rad(-yaw)); o.scale = (s,) * 3; col.objects.link(o)
    for n in O:
        if n.startswith(('Clump', 'Vine')): O[n].hide_render = True; O[n].hide_viewport = True
    setup((1600, 900) if big else (960, 540), sky=(.10, .12, .34) if night else (.62, .50, .78), sun=1.1 if night else 3.0, sunrot=(48, 12, 60), suncol=(.55, .62, 1.) if night else (1., .80, .68), amb=.55 if night else .85, samples=24 if big else 10)
    w = bpy.context.scene.world; nt = w.node_tree; bg = nt.nodes['Background'] if 'Background' in nt.nodes else [n for n in nt.nodes if n.type == 'BACKGROUND'][0]; tc = nt.nodes.new('ShaderNodeTexCoord'); sp = nt.nodes.new('ShaderNodeSeparateXYZ'); rp = nt.nodes.new('ShaderNodeValToRGB'); nt.links.new(tc.outputs['Generated'], sp.inputs[0]); nt.links.new(sp.outputs[2], rp.inputs[0]); nt.links.new(rp.outputs[0], bg.inputs[0])
    e = rp.color_ramp.elements; e[0].position = .0; e[1].position = .55; e[0].color = (.16, .16, .42, 1) if night else (.86, .50, .66, 1); e[1].color = (.03, .04, .17, 1) if night else (.34, .27, .66, 1)
    m = bpy.data.materials.get('HomeVein'); m.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value = 2.4 if night else .75
    n = 130; X = np.linspace(-700, 700, n); gx, gy = np.meshgrid(X, X, indexing='ij'); rr = np.hypot(gx, gy); gz = 3.2 * noise(np.c_[gx.ravel() * .02, gy.ravel() * .02, np.zeros(n * n)]).reshape(n, n) * smooth(125, 200, rr) - 7 * np.exp(-((rr - 263) / 11) ** 2) - .15; V = np.c_[gx.ravel(), gy.ravel(), gz.ravel()]; F = [(i * n + j, i * n + n + j, i * n + n + j + 1, i * n + j + 1) for i in range(n - 1) for j in range(n - 1)]
    g = mesh_obj('Ground', V, F); g.data.materials.append(plain('g', (.055, .115, .045))); bpy.ops.mesh.primitive_circle_add(vertices=90, radius=285, fill_type='NGON', location=(0, 0, -3)); bpy.context.object.data.materials.append(plain('w', (.10, .35, .60)))
    kd = '/mnt/project-files/MysticalTreeReworked/ForestKit/'; rng = np.random.default_rng(5); src = {}
    for f in ('BroadA', 'BroadB', 'WillowA', 'MushroomsSmall', 'Mushrooms', 'MossRockA', 'FlowersViolet', 'Fern', 'RootArchA'):
        b4 = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=kd + f + '.glb'); src[f] = [o for o in bpy.data.objects if o not in b4 and o.type == 'MESH']; [setattr(o, 'hide_render', True) for o in src[f]]
    def put(f, x, y, z, s, a):
        for o in src[f]: c = bpy.data.objects.new('k', o.data); c.matrix_world = __import__('mathutils').Matrix.Translation((x, y, z)) @ __import__('mathutils').Matrix.Rotation(a, 4, 'Z') @ __import__('mathutils').Matrix.Scale(s, 4) @ o.matrix_world; col.objects.link(c)
    for i in range(150):
        a = rng.uniform(0, 360); R = rng.uniform(290, 560) if i % 3 else rng.uniform(198, 240)
        if a < 38 or a > 316 or (R < 270 and 215 < a) or (R < 420 and 95 < a < 118): continue
        put(('BroadA', 'BroadB', 'WillowA')[i % 3], R * math.cos(rad(a)), R * math.sin(rad(a)), -1, rng.uniform(1.0, 1.7), rng.uniform(0, 6))
    for i in range(150): a, R = rng.uniform(0, 360), rng.uniform(150, 246); put(('MossRockA', 'FlowersViolet', 'Fern', 'MushroomsSmall', 'Fern')[i % 5], R * math.cos(rad(a)), R * math.sin(rad(a)), 0, rng.uniform(.9, 1.9), rng.uniform(0, 6))
    J = json.load(open(DST + 'HomeTree.json')) if os.path.exists(DST + 'HomeTree.json') else dict(mushrooms=[], flowers=[], lights=[])
    for q in J['mushrooms']: x, y, z = q['at']; put('MushroomsSmall', x, -z, y - .2, 1.7, rng.uniform(0, 6))
    for q in J['flowers']: x, y, z = q['at']; put('FlowersViolet', x, -z, y - .2, 1.2, rng.uniform(0, 6))
    for q in J['lights']: l = bpy.data.lights.new('l', 'POINT'); l.energy = q['brightness'] * q['range'] ** 2 * (26 if night else 7); l.color = [v / 255 for v in q['color']]; l.shadow_soft_size = 4; o = bpy.data.objects.new('l', l); x, y, z = q['at']; o.location = (x, -z, y); col.objects.link(o)
    for x, z, y in ((150, 6, 0), (112, -10, 0), (*H.PC[0][:2], 9), (*H.PC[4][:2], 60), (*H.PC[2][:2], 34), (*H.PC[5][:2], 13), (*H.PC[3][:2], 47), (*H.PC[1][:2], 21)): dummy((x, -z, y))
    # floating haze: distance fades into the sky colour
    S = [((372, 60, 9), (0, -6, 128), 20), ((208, -52, 15), (30, -8, 44), 21), ((170, -262, 104), (24, -52, 36), 23), ((330, -90, 14), (0, 0, 108), 20), ((-205, -168, 92), (-34, -26, 44), 22), ((196, 0, 6), (0, 0, 52), 19)]
    for i, (a, b, l) in enumerate(S):
        if only and str(i + 1) not in only: continue
        shot(f'{W}/s{i + 1}{"n" if night else ""}.jpg', a, b, l)
