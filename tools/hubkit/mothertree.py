"""The Mother Tree. mothertree.py geo|bake|crown|veins|pack   (each stage saves into $HUBART/out)
Blender: +X = front (Roblox +X), Blender y = -Roblox z. Plots stand at 30, 90, .. 330 deg, r 128..172: roots stay short there."""
from hublib import *
import pickle
SEED = 20261223
def P(r, a, z, R): return [r * math.cos(a), r * math.sin(a), z, R]
def axis(z):                                    # slow lean and sway, so the silhouette is never a column
    t = z / 230; return np.array([-9 * math.sin(t * 2.6) - 10 * t * t, 13 * math.sin(t * 2.1 + .4) - 5])
def girth(z): return 24 + 31 * math.exp(-z / 34) + 11 * math.exp(-z / 110) + 13 * smooth(150, 235, z)
def bough(k):
    a, R, ze, z0, r, lift, cr = BOUGHS[k]; a = rad(a); d = np.array([math.cos(a), math.sin(a), 0]); s = np.array([-d[1], d[0], 0]); ax = np.array([*axis(z0), 0]); e = d * R + U * ze
    b0 = ax + d * girth(z0) * .15 + U * (z0 - 40); b1 = ax + d * girth(z0) * .66 + U * z0; bow = (1 if k % 2 else -1) * (.09 + .02 * (k % 3)) * R
    q = lambda t: b1 + (e - b1) * t + U * (lift * math.sin(t * math.pi) + (t ** 1.6 - t) * (ze - z0) * .5) + s * bow * math.sin(t * math.pi * 1.35)
    return d, s, b0, q, lambda t: lerp(r * 1.42, 3.0, t ** .72)
def plot_near(deg): return min(abs((deg - p + 180) % 360 - 180) for p in (30, 90, 150, 210, 270, 330))
# boughs: angle, reach, height of the end, height where they leave, radius, lift, crown radius there
BOUGHS = [(-28, 158, 292, 186, 11.5, 16, 56), (33, 146, 330, 204, 11, 12, 54), (82, 184, 268, 158, 13.5, 24, 60), (128, 138, 338, 206, 11, 10, 54),
          (172, 172, 296, 178, 12.5, 18, 60), (220, 142, 334, 204, 10.5, 10, 52), (272, 196, 250, 146, 14.5, 26, 62), (312, 118, 352, 212, 10, 8, 50), (15, 62, 398, 222, 11, 0, 56), (190, 70, 392, 220, 11, 0, 58)]
ANCH_Y = [16, 8, 0, -8, -16]                      # slots 1..5 at Roblox z = -16 .. 16
def strands():
    rng = np.random.default_rng(SEED); S = []; info = []
    add = lambda pts, tag, step=2.: (S.append(spline(pts, step)), info.append(tag))
    # heart of the trunk; the hollow is carved out of it later
    add([[*axis(z), z, girth(z) * lerp(.77, .74, z / 240) * (1 - .55 * smooth(222, 256, z))] for z in np.linspace(-3, 256, 15)], 'core', 3.)
    n = 15
    for i in range(n):                          # great strands: root -> winding column -> bough
        u = i / (n - 1); a0 = rad(lerp(31, 329, u)) + rng.normal(0, .03); deg = math.degrees(a0); big = i % 3 != 1
        near = plot_near(deg); reach = (124 if near > 17 else 106) * rng.uniform(.93, 1.0) * (1 if big else .86); rr = (11.5 if big else 8.2) * rng.uniform(.9, 1.12); bend = rng.normal(0, .16)
        pts = []
        for d, z, q in ((reach, -5, 1.6), (reach * .93, .5, 3.0), (reach * .83, 5.0, 5.0), (reach * .72, 11, 6.8), (reach * .61, 20, 8.6)): t = d / reach; pts.append(P(d, a0 + bend * (t - .5) * 1.6 + rng.normal(0, .025), z * rng.uniform(.85, 1.15) if z > 1 else z, q * rr / 10.5))
        tw = .36 + .05 * math.sin(i * 2.1); a1 = 2 * math.pi * i / n + rad(14)
        for z in (42, 66, 92, 120, 148, 176):
            t = smooth(20, 110, z); a = lerp(a0, a1, t) + tw * 2 * math.pi * (z - 30) / 200; ax = axis(z); w = girth(z) * (1.0 + .10 * math.sin(i * 1.7 + z * .03)); pts.append([ax[0] + w * math.cos(a), ax[1] + w * math.sin(a), z, rr * lerp(1.08, .72, (z - 30) / 190)])
        k = min(range(len(BOUGHS)), key=lambda k: abs((math.degrees(a) + 16 - BOUGHS[k][0] + 180) % 360 - 180) + (60 if BOUGHS[k][3] < 172 or BOUGHS[k][1] < 90 else 0)); d, s, _, q, rb = bough(k); w0 = 1.9 * i      # runs out along the nearest bough
        for t in (.10, .26, .44, .62): w = w0 + t * 5; pts.append([*(q(t) + (s * math.cos(w) + U * math.sin(w)) * rb(t) * .72), rr * lerp(.72, .22, t / .62)])
        add(pts, 'great')
    for i in range(9):                          # younger strands that cross the others the other way
        a0 = rad(lerp(40, 330, i / 8.)) + rng.normal(0, .08); rr = rng.uniform(3.4, 5.4); near = plot_near(math.degrees(a0)); reach = (104 if near > 14 else 92) * rng.uniform(.8, 1); z1 = rng.uniform(120, 215)
        pts = [P(reach, a0 + .12, -3, .9), P(reach * .88, a0 + .05, 1.6, 2.0), P(reach * .74, a0, 9, 3.2), P(65, a0 - .03, 24, rr * .95)]
        for z in np.linspace(46, z1, 6): a = a0 - .95 * (z - 30) / 100; ax = axis(z); w = girth(z) * 1.05 + rr * 1.35; pts.append([ax[0] + w * math.cos(a), ax[1] + w * math.sin(a), z, rr * lerp(1, .55, z / z1)])
        ax = axis(z1 + 16); w = girth(z1 + 16) * .8; pts.append([ax[0] + w * math.cos(a - .15), ax[1] + w * math.sin(a - .15), z1 + 16, rr * .4]); add(pts, 'cross')
    for i in range(17):                         # small feet between the great roots
        a0 = rad(lerp(27, 333, (i + .5) / 17.)) + rng.normal(0, .05); reach = rng.uniform(72, 98); r = rng.uniform(2.6, 4.4); b = rng.normal(0, .14)
        add([P(reach, a0 + b, -3, .7), P(reach * .9, a0 + b * .7, .9, r * .5), P(reach * .8, a0 + b * .3, 4.4, r * .8), P(61, a0, 15, r * 1.1), P(48, a0, 34, r)], 'foot')
    # the great root over the front, three strands wound round each other, grown out of the trunk on both sides
    path = np.array([[99, 47, -5, 2.6], [96.5, 38, 2.5, 4.6], [94, 32.5, 11, 5.2], [92, 27.5, 20.5, 4.9], [91.5, 18, 28.4, 4.3], [92, 6, 31.2, 4.0], [92.5, -7, 31.0, 4.0], [92, -18, 27.8, 4.3], [92, -26.5, 19.5, 4.9], [93.5, -32, 10, 5.1], [95, -39, 2, 4.4], [97, -48, -5, 2.4]], float)
    for j in range(3): add([[p[0] + p[3] * .62 * math.cos(j * 2.094 + i * .75), p[1] + p[3] * .30 * math.sin(j * 2.094 + i * .75), p[2] + p[3] * .62 * math.sin(j * 2.094 + i * .75) * (1 if p[2] > 0 else 0), p[3] * .74] for i, p in enumerate(path)], 'arch', 1.5)
    for sg, k in ((1, 1.), (-1, .92)):          # flying roots: trunk -> arch
        add([[4, sg * 14, 128, 5.0], [24, sg * 27, 104, 6.4], [44, sg * 35, 79, 6.8], [62, sg * 35, 57, 6.0], [78, sg * 30, 41 * k, 5.2], [89, sg * 25, 29 * k, 4.4], [94, sg * 27, 18, 3.6], [99, sg * 33, 7, 2.8], [105, sg * 38, -4, 1.4]], 'arch', 1.5)
        add([[95, sg * 34, 9, 2.6], [101, sg * 40, 4.0, 2.4], [108, sg * 43, 1.2, 1.8], [116, sg * 45, -2.5, .8]], 'arch', 1.5)
    ends = []
    for a, R, ze, z0, r, lift, cr in BOUGHS:    # boughs: S-curves with their own forks
        k = len([1 for x in ends if x[2] == 'end']); d, s, b0, q, rb = bough(k)
        add([[*b0, rb(0) * .9], [*q(0), rb(0) * 1.12]] + [[*q(t), rb(t)] for t in (.12, .28, .46, .64, .82, 1.)], 'bough'); ends.append((q(1.), cr, 'end'))
        for t, sg, L in ((.42, 1, .50), (.58, -1, .46), (.76, 1, .3)):
            if R < 90 and t > .7: continue
            p = q(t); L *= max(R, 110); f = p + (d * .62 + s * sg * .85) * L + U * L * rng.uniform(.42, .75); m = (p + f) / 2 + U * L * .02 - s * sg * L * .10
            add([[*q(t - .10), rb(t - .1) * .8], [*p, rb(t) * .8], [*m, rb(t) * .52], [*f, 2.0]], 'fork'); ends.append((f, cr * (.74 if t < .7 else .6), 'fork'))
            g = m + (d * .9 - s * sg * .4) * L * .34 + U * L * .30; add([[*(p + m) / 2, 3.2], [*m, 3.0], [*g, 1.2]], 'twig')
    return S, info, ends
def geo():
    fresh(); S, info, ends = strands(); pickle.dump((S, info, ends), open(OUT + '/mt_strands.pkl', 'wb'))
    import bmesh                                 # the hollow: a tall teardrop, leaning a little
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1)
    for v in bm.verts:
        x, y, z = v.co; k = 1 - .38 * max(0, z) ** 1.3; v.co = (57 + x * 27, y * 15.5 * k * (1 + .07 * math.sin(z * 5)) + 1.5 * z + 1, 15 + z * (31 if z > 0 else 22))
    me = bpy.data.meshes.new('cut'); bm.to_mesh(me); cut = bpy.data.objects.new('cut', me); bpy.context.collection.objects.link(cut)
    hi, lo, fld = organic('MT', S, 62000, voxel=1.0, fs=2.3, cut=[cut], floor=-1.5, thin=(150, .42)); print('hi', len(hi.data.vertices), 'lo', tris(lo), lo.dimensions, flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT + '/mt_geo.blend')
PARTS = ['RootsFront', 'RootsWest', 'RootsEast', 'RootsBack', 'TrunkMid', 'Boughs']
def region(c):
    ax = axis(c[2]); r = math.hypot(c[0] - ax[0], c[1] - ax[1]); a = math.degrees(math.atan2(c[1], c[0]))
    if c[2] > 176 or (c[2] > 128 and r > girth(c[2]) * 1.34): return 'Boughs'
    if c[2] > 66 and not (c[0] > 36 and abs(c[1]) < 48 and c[2] < 82 and r > girth(c[2]) * 1.2): return 'TrunkMid'
    return 'RootsFront' if abs(a) < 45 else 'RootsBack' if abs(a) > 135 else 'RootsEast' if a < 0 else 'RootsWest'      # west = Roblox -Z side of the front view
def bake(tex=1024):
    """painted bark, one 1024 texture per part"""
    bpy.ops.wm.open_mainfile(filepath=OUT + '/mt_geo.blend'); fresh_scene(); S, info, ends = pickle.load(open(OUT + '/mt_strands.pkl', 'rb')); fld = Field(S); hi = bpy.data.objects['MT_hi']; parts = split(bpy.data.objects['MT'], region)
    for o in parts: o.hide_render = True
    for o in parts:
        o.hide_render = False; unwrap([o], .0025, 66); c, m = bake_organic(hi, o, fld, tex, fs=2.3, ext=1.6, ao=17, samples=20, moss=1.0, H=150)
        c = dilate(c, m); path = f'{OUT}/MotherTree_{o.name}.png'; save_png(c, path); o.data.materials.clear(); o.data.materials.append(img_mat(o.name, bpy.data.images.load(path))); o.hide_render = True; print(o.name, tris(o), round(m.mean(), 2), flush=True)
    for o in parts: o.hide_render = False
    bpy.data.objects.remove(hi); bpy.ops.wm.save_as_mainfile(filepath=OUT + '/mt_bark.blend')
def fresh_scene(): sc = bpy.context.scene; sc.render.threads_mode = 'FIXED'; sc.render.threads = 4; sc.world = sc.world or bpy.data.worlds.new('w')
def veins():
    """tools/forestkit/veins3d.py on a sixth of the size, so the ridges and cores are cut exactly like those of the forest"""
    k = 6.; bpy.ops.wm.open_mainfile(filepath=OUT + '/mt_geo.blend'); o = bpy.data.objects['MT']; bpy.data.objects.remove(bpy.data.objects['MT_hi']); o.data.transform(__import__('mathutils').Matrix.Scale(1 / k, 4)); o.data.materials.clear(); o.name = 'MotherTree'; bpy.ops.wm.save_as_mainfile(filepath=OUT + '/MotherTree.blend')
    import veins3d as V; V.KIT = OUT + '/'; V.CFG['MotherTree'] = (13, .165, .030, 1.0, .14, 15000); V.halo = lambda *a: None; V.run('MotherTree')
def lump(k, c, r, hz, cell, light, n, size):
    """a leaf mass: lumpy faceted core in the greens of its own leaves, with big leaves laid over it"""
    import bmesh
    c = np.array(c, float); R = np.array([r, r, hz]); rng = k.rng; bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1); V = []
    for v in bm.verts:
        q = np.array(v.co); q = q * (1 + .20 * noise((q * 1.6 + c * .05)[None])[0]); q[2] = q[2] * (.42 if q[2] < 0 else 1); V.append(c + q * R * .86)
    for f in bm.faces:
        i = [v.index for v in f.verts]; A, B, C = [V[j] for j in i]; nm = np.cross(B - A, C - A); nm /= np.linalg.norm(nm) + 1e-9; col = int(np.clip(1.0 + 1.5 * nm[2] + light * 2 + rng.normal(0, .35), 0, 3)); k.poly([A, B, C], [(0, 1, 2)], cell, col, uvs=[(-.32, .16), (.32, .2), (.05, .62)], normals=[nm * .8 + U * .35] * 3)
    bm.free(); ga = 2.39996; ph = rng.random() * 6.28
    for i in range(n):
        z = 1 - (i + .5) / n * 1.62; a = i * ga + ph + rng.normal(0, .15); w = math.sqrt(max(0, 1 - z * z)); q = np.array([w * math.cos(a), w * math.sin(a), z if z > 0 else z * .5]); nm = q / R; nm /= np.linalg.norm(nm); o = np.array([math.cos(a), math.sin(a), 0.])
        t = o * (.35 + .75 * max(z, 0)) - U * (.25 + 1.0 * w * (1 - max(z, 0) * .6)); t -= nm * t.dot(nm) * (.72 if z > -.2 else .25); t += rng.normal(0, .18, 3); sz = size * rng.uniform(.75, 1.25)
        p = c + q * R * rng.uniform(.88, 1.02) - t / np.linalg.norm(t) * sz * .38; tone = .46 + .44 * max(z, -.8) + light + rng.normal(0, .14); sn = nm * .75 + U * .45; k.leaf(p, t, nm + U * .45 + rng.normal(0, .15, 3), sz, cell, int(np.clip(tone * 3.4, 0, 3)), sn / np.linalg.norm(sn))
def surface():
    from mathutils.bvhtree import BVHTree
    V, F = [], []
    for o in [o for o in bpy.data.objects if o.name in PARTS]: b = len(V); V += [tuple(v.co) for v in o.data.vertices]; F += [tuple(b + i for i in q.vertices) for q in o.data.polygons]
    return BVHTree.FromPolygons(V, F)
def crown():
    """leaves, vines, moss, small lights, the hollow's heart, strand anchors"""
    import json
    glow_atlas(); bpy.ops.wm.open_mainfile(filepath=OUT + '/mt_bark.blend'); fresh_scene(); S, info, ends = pickle.load(open(OUT + '/mt_strands.pkl', 'rb')); rng = np.random.default_rng(5); bvh = surface(); im = leaf_img()
    masses = [(np.array(p) + U * 6, r, kind) for p, r, kind in ends] + [(np.array(p, float), r, 'top') for p, r in (((-6, 4, 430), 60), ((52, -40, 404), 48), ((-66, 44, 402), 50), ((-20, -78, 384), 46), ((30, 84, 372), 46))]
    kits = {}; G = Glow(); under = []
    for i, (c, r, kind) in enumerate(masses):
        a = math.degrees(math.atan2(c[1], c[0])) % 360; key = 'CrownTop' if c[2] > 388 else f'Crown{int(((a + 20) % 360) // 60) + 1}'; k = kits.setdefault(key, Kit(200 + len(kits))); hi_ = smooth(270, 430, c[2]); v = noise(np.array([c * .011]))[0]
        cell = 'oak' if v + hi_ * .5 > .42 else 'ancient' if v > -.22 else 'ash'; m = 7 if r > 48 else 5 if r > 38 else 4; light = -.10 + .20 * hi_
        lump(k, c + U * r * .10, r * .70, r * .46, cell, light + .05, int(r * .8), 17)
        for j in range(m): b = 6.283 * j / m + rng.uniform(0, .5); d = r * rng.uniform(.55, .74); q = r * rng.uniform(.36, .48); lump(k, c + [math.cos(b) * d, math.sin(b) * d, r * rng.uniform(-.16, .12)], q, q * .66, cell, light + rng.normal(0, .04), int(q * 1.15), 15)
        under.append((c, r))
    vk = Kit(301); lens = []
    for i in range(74):                         # dangling vines, longer near the trunk
        c, r = under[i % len(under)]; a = rng.random() * 6.28; d = r * rng.uniform(.3, .95); o = np.array([math.cos(a), math.sin(a), 0.]); p = c + o * d - U * r * .12; R = math.hypot(p[0], p[1]); L = min(rng.uniform(35, 125) * (1.15 if R < 110 else .8), p[2] - 70)
        if p[2] > 385: continue
        n = int(L / 5.); w = rng.uniform(.03, .06); ph = rng.random() * 6; sd = np.array([-o[1], o[0], 0])
        path = [p + o * 3 * math.sin(j * .22 + ph) + sd * 2 * math.sin(j * .31 + ph) - U * j * 5. for j in range(n)]
        for j, q in enumerate(path):
            t = j / n; e = sd if j % 2 else -sd; vk.slim(q, e * .85 - U + rng.normal(0, .25, 3), o + rng.normal(0, .25, 3), 7.4 * (1 - .45 * t) * rng.uniform(.85, 1.2), 'ivy' if i % 3 else 'willow', int(np.clip(.8 + t * 1.8 + rng.normal(0, .5), 0, 3)), o * .7 + U * .5, w=.34)
            if j: vk.slim(path[j - 1], q - path[j - 1], o, 5.4, 'stem', 0, o, w=.05)
        if i % 2 == 0: G.bud(path[-1] - U * 3.4, 1.15, 4.2, 'pale' if i % 4 else 'warm')
    def climb(p, d, L, side, r, leaf, seed):    # a vine that keeps to the bark
        pts = []; p = np.array(p, float); d = np.array(d, float); s_ = 0
        while s_ < L:
            loc, nm, _, _ = bvh.find_nearest(Vector(p)); q = np.array(loc); nm = np.array(nm)
            if pts and np.linalg.norm(q - p) > 9: break
            pts.append((q, nm)); d = d * .8 + U * .3 + np.cross(nm, U) * side * (.10 + .22 * math.sin(s_ * .045 + seed)); d -= nm * d.dot(nm); d /= np.linalg.norm(d) + 1e-6; p = q + d * 3.2; s_ += 3.2
        T_ = np.array([[*(q + nm * r * .55), r * (1 - .7 * i / len(pts))] for i, (q, nm) in enumerate(pts)]); v, f = tube(T_, 5); vk.poly(v, f[:-2], 'soil', 0, uvs=[((i % 5) * .2 - .4, (i // 5 % 6) / 6) for i in range(len(v))])
        for i, (q, nm) in enumerate(pts):
            for _ in range(2 if i % 3 else 3):
                b = rng.normal(0, 1.0); sd = np.cross(nm, U); vk.leaf(q + nm * r * 1.2 + sd * rng.normal(0, 2.2), sd * b - U * .8 + rng.normal(0, .3, 3), nm + rng.normal(0, .25, 3), leaf * rng.uniform(.7, 1.3), 'ivy' if seed % 2 else 'moss', int(np.clip(1.6 + rng.normal(0, .8), 0, 3)), nm * .7 + U * .45)
    for i, (a, R, L, sd) in enumerate(((52, 74, 190, 1), (-48, 72, 165, -1), (100, 80, 210, -1), (150, 74, 150, 1), (205, 78, 230, 1), (250, 74, 170, -1), (292, 78, 200, 1), (20, 60, 120, 1))): climb([R * math.cos(rad(a)), R * math.sin(rad(a)), 13 if i < 7 else 60], [-math.cos(rad(a)), -math.sin(rad(a)), .8], L, sd, 1.15, 6.2, i)
    # moss and ivy over the front root; short fringe between the strands
    s_ = S[info.index('arch')]; anchors = []
    for q in s_[::2]:
        if q[2] < 3: continue
        for _ in range(3):
            b = rng.normal(0, .8); d = np.array([math.sin(b), rng.normal(0, .2), math.cos(b)]); loc, nm, _, _ = bvh.find_nearest(Vector(np.array([92.5 if q[2] > 20 else q[0], q[1], q[2]]) + d * 9)); vk.leaf(np.array(loc) + np.array(nm) * .3, np.array([math.sin(b) * .8, rng.normal(0, .5), -.45]), np.array(nm), 3.2 * rng.uniform(.7, 1.3), 'moss' if rng.random() < .6 else 'ivy', int(np.clip(1.7 + math.cos(b) + rng.normal(0, .5), 0, 3)), np.array(nm) * .6 + U * .5)
    under_ = lambda x, y: (lambda h: h[0].z if h[0] else None)(bvh.ray_cast(Vector((x, y, 6)), Vector((0, 0, 1)), 60))
    for i, y in enumerate(ANCH_Y):
        x, z = max(((x, under_(x, y)) for x in np.arange(90, 95.1, .5) if under_(x, y)), key=lambda q: -abs(q[0] - 92.5)); anchors.append(dict(slot=i + 1, x=round(float(x), 2), y=round(float(z), 2), z=round(float(-y), 2)))
    for y in np.arange(-24, 24.5, 2.1):
        if min(abs(y - q) for q in ANCH_Y) < 2.2 : continue
        z = under_(92.5, y)
        if z: vk.strand((92.5 + rng.normal(0, 1.2), y, z + .8), rng.uniform(3, 8.5), np.array([rng.choice([-1., 1.]), 0, 0]), 'ivy', size=1.9, step=1.25)
    # the heart: a bowl of light that lines the back of the hollow
    N, M = 20, 7; V = [(31.5, 1.2, 17)]; UV = [(.5, .5)]
    for j in range(1, M + 1):
        t = j / M
        for i in range(N): b = 6.283 * i / N; cz, cy = math.sin(b), math.cos(b); zz = 17 + cz * t * (24 if cz > 0 else 17); yy = 1.2 + cy * t * 12.5 * (1 - .30 * max(0, cz) * t) + 1.2 * cz; V.append((31.5 + 21 * t ** 2.4, yy, zz)); UV.append((.5 + cy * t * .49, .5 + cz * t * .49))
    F = [(0, 1 + i, 1 + (i + 1) % N) for i in range(N)] + [(1 + (j - 1) * N + i, 1 + j * N + i, 1 + j * N + (i + 1) % N, 1 + (j - 1) * N + (i + 1) % N) for j in range(1, M) for i in range(N)]
    H = Glow(); H.poly(V, F, 'heart', uvs=UV); out = [H.build('Heart'), G.build('CrownLights'), vk.build('Vines', im)] + [k.build(n, im) for n, k in kits.items()]
    json.dump(anchors, open(OUT + '/anchors.json', 'w')); print(anchors); [print(o.name, tris(o), [round(v) for v in o.dimensions], flush=True) for o in out]; bpy.ops.wm.save_as_mainfile(filepath=OUT + '/mt_all.blend')
if __name__ == '__main__':
    for w in sys.argv[1:]: globals()[w]()
