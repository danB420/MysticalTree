"""Hub props: shared builders. Blender Z up, front of every prop = +Y (Roblox -Z), origin on the ground, 1 unit = 1 stud.
wood()  spline tubes fused by a voxel remesh, cut down to facets, laid with the forest's tiled bark (forestkit/barkuv.py):
        v runs along the grain, colour / moss / shade are corner colours. TextureID = the forest's bark tile, Fabric.
rocks and all small things = propkit's builder (pk.B) with one painted atlas (HubProps_Atlas.png); leaves = the forest's leaf atlas."""
import os, sys
os.environ.setdefault('HUBART', '/tmp/hubart2'); os.environ.setdefault('PROP_OUT', '/tmp/hubart2/out')
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, '..', 'propkit')]
from hublib import *
import pk
from pk import A, unit, rot
from mathutils.bvhtree import BVHTree
W2 = os.environ['HUBART']; TILE, WIDTH = .543, 9.
MATS = {'rock': (('3a3942', '5b5a63', '85838a', 'b4b0b0'), 'stone'), 'rockw': (('403a38', '655d59', '8e857e', 'bab0a5'), 'stone'), 'rockd': (('1f1e26', '36343f', '52505c', '777480'), 'stone'),
        'moss': (('25331c', '3d5429', '5f7a37', '93a957'), 'leaf'), 'soil': (('2a1f19', '46352a', '664f3d', '87705a'), 'stone'), 'dark': (('0c0a0c', '161216', '231c1f', '35292a'), 'cloth'),
        'wood': (('33231a', '5a4030', '83624a', 'b18f6c'), 'wood'), 'cut': (('6b4a30', '94704c', 'bd9a6c', 'dfc496'), 'wood'), 'woven': (('4a341d', '75562f', 'a17e48', 'cdac70'), 'wood'), 'skin': (('4a3527', '775a42', 'a5845f', 'd0b189'), 'wood'),
        'apple': (('a85e12', 'dc9420', 'f8c63e', 'fff0a0'), 'gem'), 'gold': (('6b4416', 'a87428', 'dcae4a', 'ffe79a'), 'metal'), 'bronze': (('3c2a1c', '6e4c2e', 'a4784a', 'd4ab72'), 'metal'), 'iron': (('26272d', '43464f', '686c76', '979ca4'), 'metal'),
        'ember': (('a82c0a', 'e8661a', 'ffae3c', 'fff0a8'), 'gem'), 'emberd': (('4a130a', '8c2a10', 'c8501c', 'f08a38'), 'gem'), 'teal': (('167078', '35a5a8', '7adcd6', 'dcfff6'), 'gem'), 'lav': (('5a4a94', '8874c4', 'b8a4ea', 'efe4ff'), 'gem'),
        'cream': (('b08a50', 'dcbc7c', 'f6e2ae', 'fffbe2'), 'cloth'), 'petal': (('8a5478', 'bd7fa2', 'e3b0c8', 'fbe4ea'), 'leaf'), 'sepal': (('34522a', '527738', '7ba04e', 'b3ca72'), 'leaf'), 'leafy': (('1f3820', '34582c', '558040', '8bae5c'), 'leaf'),
        'cap': (('3a7d90', '67b3bd', 'a4dcd9', 'e4fbf2'), 'cloth'), 'capr': (('6e2a20', 'a3473a', 'cf7458', 'efb18c'), 'cloth'), 'stem': (('7d7264', 'a89d8a', 'cfc6b0', 'efe9d6'), 'cloth'), 'white': (('b8b0a4', 'd8d2c6', 'efebe2', 'ffffff'), 'cloth'),
        'robe': (('2c3a26', '47593a', '6c7f52', '9aab74'), 'cloth'), 'robeb': (('4a3a2a', '6d573f', '947b59', 'bda580'), 'cloth'), 'water': (('2f8fb0', '5cbccf', '9be3e4', 'effffb'), 'gem'), 'beard': (('7b8263', 'a2a785', 'c8cbaa', 'eceed4'), 'leaf'), 'eye': (('0e0b0a', '1c1512', '3a2a1e', '5a4330'), 'cloth')}
AT = pk.Atlas('HubProps_Atlas', MATS, n=6)
X, Y, Z = A(1, 0, 0), A(0, 1, 0), A(0, 0, 1)
def B(seed=1): return pk.B(AT, seed)

# ------------------------------------------------------------------ bark
def bark_image():
    i = bpy.data.images.get('BarkTile_Color.png'); return i or bpy.data.images.load(W2 + '/BarkTile_Color.png')
def bark_mat():
    m = bpy.data.materials.get('Bark')
    if m: return m
    m = img_mat('Bark', bark_image()); nt = m.node_tree; b = nt.nodes['Principled BSDF']; t = nt.nodes.active; a = nt.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Col'; x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1
    nt.links.new(t.outputs[0], x.inputs[6]); nt.links.new(a.outputs[0], x.inputs[7]); nt.links.new(x.outputs[2], b.inputs['Base Color']); return m
def wood(name, strands, tris_, voxel=.3, moss=.8, H=12., cut=(), extra=(), post=None, ao=4., floor=-1.2, pal=('33241a', '5d4430', '7e6044', 'a5835e'), seed=3, smoothit=2, step=.5, warm=0., lump=.10, mosscol=('33472a', '64843e')):
    """strands: lists of (x,y,z,r). extra: (V,F) closed solids. cut: objects to carve away. post(co)->co after fusing"""
    S = [spline(s, step) for s in strands]; V, F, off = [], [], 0
    for v, f in [tube(s, 10) for s in S] + list(extra): V.append(np.array(v)); F += [tuple(i + off for i in q) for q in f]; off += len(v)
    o = mesh_obj(name, np.vstack(V), F); apply_mod(o, 'REMESH', mode='VOXEL', voxel_size=voxel); apply_mod(o, 'SMOOTH', factor=.5, iterations=smoothit)
    for c in cut: apply_mod(o, 'BOOLEAN', operation='DIFFERENCE', object=c, solver='FLOAT')
    me = o.data; co = coords(me); no = coords(me, 'n'); co = co + no * (fbm(co, .55, seed) * lump * 2 + noise(co * [1.1, 1.1, .5]) * lump)[:, None]
    if post: co = post(co, no)
    me.vertices.foreach_set('co', co.ravel()); me.update(); me.calc_loop_triangles(); apply_mod(o, 'DECIMATE', ratio=min(1, tris_ / len(me.loop_triangles)), use_collapse_triangulate=True); me = o.data
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.delete(bm, geom=[q for q in bm.faces if max(v.co.z for v in q.verts) < floor], context='FACES'); bm.to_mesh(me); bm.free(); me.update()
    # grain UV
    V = coords(me); N = coords(me, 'n'); nf = len(me.polygons); F = np.array([q.vertices[:] for q in me.polygons]); fr = [frames(s) for s in S]; vv, reps = [], []
    for i, s in enumerate(S):
        k = max(1, round(2 * math.pi * np.percentile(s[:, 3], 70) / WIDTH)); reps.append(k); dl = np.r_[0, np.linalg.norm(np.diff(s[:, :3], axis=0), axis=1)]; vv.append(np.cumsum(dl * k / (2 * math.pi * np.maximum(s[:, 3], .55))) + .37 * i)
    C = V[F].mean(1); best = np.full(nf, 1e9); fid = np.zeros(nf, int); sec = np.full(len(V), 1e9); bv = np.full(len(V), 1e9)
    for i, s in enumerate(S):
        T = cKDTree(s[:, :3]); d, k = T.query(C); e = d - s[k, 3]; b = e < best; best[b] = e[b]; fid[b] = i; d, k = T.query(V); e = d - s[k, 3]; sec = np.where(e < bv, bv, np.minimum(sec, e)); bv = np.minimum(bv, e)
    uv = np.zeros((nf, 3, 2))
    for i, s in enumerate(S):
        w = np.where(fid == i)[0]
        if not len(w): continue
        q = V[F[w]].reshape(-1, 3); _, j = cKDTree(s[:, :3]).query(q); t, n_, b_ = fr[i]; rel = q - s[j, :3]; al = (rel * t[j]).sum(1); sl = np.gradient(vv[i]) / np.maximum(np.linalg.norm(np.gradient(s[:, :3], axis=0), axis=1), 1e-6)
        u = (np.arctan2((rel * b_[j]).sum(1), (rel * n_[j]).sum(1)) / 6.28318).reshape(-1, 3); u -= np.round(u - u[:, :1]); uv[w] = np.dstack([u * reps[i], (vv[i][j] + np.clip(al, -2, 2) * sl[j]).reshape(-1, 3)])
    # corner colours: painted tone, moss on what looks up, shade from rays
    rng = np.random.default_rng(seed); bvh = BVHTree.FromPolygons([tuple(v) for v in V] + [(-1e3, -1e3, -.05), (1e3, -1e3, -.05), (1e3, 1e3, -.05), (-1e3, 1e3, -.05)], [tuple(f) for f in F] + [(len(V), len(V) + 1, len(V) + 2, len(V) + 3)]); R = rng.normal(size=(22, 3)); R /= np.linalg.norm(R, axis=1)[:, None]; occ = np.zeros(len(V))
    for i, (p, n) in enumerate(zip(V, N)):
        w = np.where((R @ n)[:, None] < 0, -R, R) + n * .3; p0 = Vector(p + n * .12); h = [bvh.ray_cast(p0, Vector(d), ao) for d in w]; occ[i] = sum(1 - .6 * x[3] / ao for x in h if x[0] is not None) / len(R)
    deep, dark, base, light = [hexc(c) for c in pal]; mix = lambda c, t, w: c + (t - c) * np.clip(np.broadcast_to(w, len(c)), 0, 1)[:, None]; big, mid = fbm(V, .22, 5), fbm(V, .8, 9)
    c = np.broadcast_to(base, V.shape).copy(); c = mix(c, dark, smooth(0, .5, big) * .6); c = mix(c, light, smooth(.05, .5, -big) * .5 + smooth(.3, 1, N[:, 2]) * .25); c = mix(c, hexc('8a5a3c'), warm); c = mix(c, deep, (1 - smooth(0, .8, sec - bv)) * .35)
    m = smooth(.30, .72, N[:, 2] + .42 * mid + .3 * big) * moss + smooth(.1, .5, mid + big) * smooth(H * .3, 0, V[:, 2]) * .45 * moss; m = np.clip(m, 0, 1); g = hexc(mosscol[0]) + (hexc(mosscol[1]) - hexc(mosscol[0])) * smooth(-.4, .6, mid + .5 * N[:, 2])[:, None]; c = c + (g - c) * (m * .9)[:, None]
    c *= (hexc('5a5664') + (1 - hexc('5a5664')) * np.clip(1 - occ * 1.05, 0, 1)[:, None]); L = me.uv_layers.new(name='UVMap') if not me.uv_layers else me.uv_layers[0]; lp = np.array([q.loop_start for q in me.polygons]); fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); fn /= np.linalg.norm(fn, axis=1)[:, None] + 1e-9
    jit = 1 + rng.normal(0, .07, nf) + .10 * fn[:, 2]; out = np.empty((len(me.loops), 2)); lc = np.ones((len(me.loops), 4))
    for k in range(3): out[lp + k] = uv[:, k]; q = np.clip(c[F[:, k]] * jit[:, None] / TILE, 0, 1); lc[lp + k, :3] = np.where(q <= .04045, q / 12.92, ((q + .055) / 1.055) ** 2.4)
    L.data.foreach_set('uv', out.ravel()); at = me.color_attributes.new('Col', 'BYTE_COLOR', 'CORNER'); at.data.foreach_set('color', lc.ravel()); me.color_attributes.active_color = at; me.polygons.foreach_set('use_smooth', [False] * nf); me.materials.clear(); me.materials.append(bark_mat()); o.name = me.name = name
    return o
def solid(kind, c, s, seg=3):
    """closed lumps to fuse into wood()"""
    import bmesh
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=seg, radius=1) if kind == 'ball' else bmesh.ops.create_cube(bm, size=2); V = np.array([v.co for v in bm.verts]) * A(*s) + A(*c); F = [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free(); return V, F
def cutter(V, F): return mesh_obj('cut', V, F)
def pol(r, deg, z=0, *w): a = math.radians(deg); return [r * math.cos(a), r * math.sin(a), z, *w]
# ------------------------------------------------------------------ leaves
CROWN = ('oak', 'broad', 'ancient', 'hazel')
def lump(k, c, r, hz, cell='oak', light=0., n=40, size=2.6):
    """a leaf mass: lumpy core in the greens of its own leaves, big leaves laid over it"""
    import bmesh
    c = np.array(c, float); R = A(r, r, hz); rng = k.rng; bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1); V = [c + np.array(v.co) * (1 + .2 * noise((np.array(v.co) * 1.6 + c * .3)[None])[0]) * A(1, 1, .45 if v.co.z < 0 else 1) * R * .80 for v in bm.verts]
    for f in bm.faces: i = [v.index for v in f.verts]; P = [V[j] for j in i]; nm = np.cross(P[1] - P[0], P[2] - P[0]); nm /= np.linalg.norm(nm) + 1e-9; k.poly(P, [(0, 1, 2)], cell, int(np.clip(.9 + 1.4 * nm[2] + light * 2, 0, 3)), uvs=[(-.32, .16), (.32, .2), (.05, .62)], normals=[nm * .8 + U * .35] * 3)
    bm.free(); ph = rng.random() * 6.28
    for i in range(n):
        z = 1 - (i + .5) / n * 1.6; a = i * 2.39996 + ph + rng.normal(0, .15); w = math.sqrt(max(0, 1 - z * z)); q = A(w * math.cos(a), w * math.sin(a), z if z > 0 else z * .5); nm = q / R; nm /= np.linalg.norm(nm); o = A(math.cos(a), math.sin(a), 0)
        t = o * (.35 + .75 * max(z, 0)) - U * (.25 + 1.0 * w * (1 - max(z, 0) * .6)); t -= nm * t.dot(nm) * (.72 if z > -.2 else .25); t += rng.normal(0, .18, 3); sz = size * rng.uniform(.75, 1.25)
        p = c + q * R * rng.uniform(.88, 1.02) - t / np.linalg.norm(t) * sz * .38; tone = .48 + .44 * max(z, -.8) + light + rng.normal(0, .14); sn = nm * .75 + U * .45; k.leaf(p, t, nm + U * .45 + rng.normal(0, .15, 3), sz, cell, int(np.clip(tone * 3.4, 0, 3)), sn / np.linalg.norm(sn))
def tuft(k, p, n=5, size=1.1, cell='moss', up=Z, spread=.5):
    for i in range(n): a = i * 2.4 + k.rng.random(); o = A(math.cos(a), math.sin(a), 0); o = o - up * o.dot(up); k.leaf(np.array(p, float) + o * size * spread * .3, o + up * k.rng.uniform(.3, .9), up - o * .3, size * k.rng.uniform(.7, 1.2), cell, int(k.rng.integers(1, 4)), up)
def fern(k, p, n=7, L=2.2, cell='under'):
    for i in range(n):
        a = i * 6.283 / n + k.rng.normal(0, .2); o = A(math.cos(a), math.sin(a), 0); q = np.array(p, float); d = o * .7 + Z * .8; l = L * k.rng.uniform(.7, 1.1)
        for j in range(3): k.slim(q, d, Z - o * .3, l * .5, cell, min(3, j + 1), Z, w=.30); q = q + d / np.linalg.norm(d) * l * .36; d = d - Z * .55
def hang(k, p, L, cell='ivy', size=1.2):
    p = np.array(p, float); n = max(2, int(L / (size * .55))); ph = k.rng.random() * 6
    for i in range(n): a = ph + i * 2.6; o = A(math.cos(a), math.sin(a), 0); k.slim(p + A(math.sin(i * .5 + ph) * .15, math.cos(i * .4) * .15, -i * size * .55), o * .8 - Z, o + Z * .4, size * (1 - .35 * i / n), cell, int(np.clip(1 + i / n * 2, 0, 3)), o * .7 + Z * .5, w=.36)
def ivy(k, bvh, p, d, L, size=1.1, cell='ivy', step=.8, seed=0):
    """leaves that creep over a surface"""
    p = np.array(p, float); d = np.array(d, float); s = 0
    while s < L:
        h = bvh.find_nearest(Vector(p))
        if h[0] is None: break
        q, n = np.array(h[0]), np.array(h[1]); d = d + np.cross(n, Z) * .3 * math.sin(s * .9 + seed); d -= n * d.dot(n); d /= np.linalg.norm(d) + 1e-6
        for _ in range(2): sd = np.cross(n, d); b = k.rng.normal(0, .6); k.leaf(q + n * .12 + sd * b * size * .7, sd * b - Z * .7 + k.rng.normal(0, .2, 3), n + k.rng.normal(0, .2, 3), size * k.rng.uniform(.7, 1.25), cell, int(k.rng.integers(1, 4)), n * .7 + Z * .4)
        p = q + d * step; s += step
def bvh_of(o): return BVHTree.FromPolygons([tuple(v.co) for v in o.data.vertices], [tuple(q.vertices) for q in o.data.polygons])
# ------------------------------------------------------------------ small things
def rock(b, c, s, mat='rock', moss=.55, tone=0., R=None, n=20):
    """a boulder: hull of a few corners, moss on the faces that look up"""
    P = b.rng.normal(size=(n, 3)); P /= np.linalg.norm(P, axis=1)[:, None]; P = np.sign(P) * np.abs(P) ** .75; P *= b.rng.uniform(.82, 1.08, (n, 1)); P = P * A(*s) / 2
    if R is not None: P = P @ np.array(R).T
    b.hull(P + A(*c), mat, tone + b.rng.uniform(-.06, .06), hl=.12, angle=9, top=('moss', moss) if moss else None)
def apple(b, p, r=.42, leaf=True):
    p = np.array(p, float); b.lathe([(r * .30, -r * .85), (r * .82, -r * .45), (r * 1.0, r * .1), (r * .72, r * .68), (r * .18, r * .52)][1 if r < .4 else 0:], 5 if r < .4 else 6, 'apple', lambda i: [-.12, 0, .12, .22, .05][i], c=p, phase=b.rng.random(), cap0=True)
    if leaf: b.tube([[*(p + Z * r * .5), r * .09], [*(p + Z * r * 1.15 + X * r * .15), r * .06]], 3, 'wood'); b.leaf(p + Z * r * .95, X * .8 + Y * b.rng.uniform(-.6, .6) + Z * .3, Z, r * 1.0, 'leafy', two=False)
def shroom(b, p, h, r, cap='cap', lean=(0, 0), n=7, glow=False):
    p = np.array(p, float); t = p + A(lean[0], lean[1], h); m = (p + t) / 2 + A(*lean, 0) * -.15; b.tube([[*(p - Z * .2), r * .26], [*m, r * .17], [*t, r * .2]], 5, 'stem', lambda i: -.1 + .1 * i); o = b.layer
    if glow: b.layer = 'glow'
    b.lathe([(r * .25, -r * .02), (r, -r * .12), (r * .86, r * .22), (r * .45, r * .50), (0.001, r * .60)], n, cap, lambda i: [-.22, -.05, .1, .2, .25][i], c=t, phase=b.rng.random(), jit=.05); b.layer = o
def basket(b, c, r=1.0, h=.9, fill=True, n=8, mat='woven'):
    """a cup of woven rootlets, heaped with apples"""
    c = np.array(c, float); b.lathe([(r * .62, 0), (r * .92, h * .45), (r * 1.0, h), (r * .86, h), (r * .75, h * .62)], n, mat, lambda i: [-.12, 0, .12, .05, -.25][i], c=c, cap1=False); b.lathe([(r * .1, h * .60), (r * .78, h * .62)][::-1] if 0 else [(r * .78, h * .6), (r * .02, h * .66)], n, 'dark', c=c, cap0=False)
    for q in (.33, .72): b.lathe([(r * (.72 + .3 * q), h * q - .07), (r * (.79 + .3 * q), h * q), (r * (.72 + .3 * q), h * q + .07)], n, 'wood', .05, c=c, cap0=False, cap1=False)
    if fill:
        q = .34 * min(1.15, r + .05)
        for i in range(6): apple(b, c + A(*pol(r * .55, i * 60 + 10)[:2], h * .92 + b.rng.uniform(-.05, .08)), q, leaf=i % 2 == 0)
        apple(b, c + A(0, 0, h * 1.35), q)
def pod(b, c, r, h, mat='sepal', core=None, n=5, open_=.25, glow='cream'):
    """seed pod: pointed sepals closing over a soft light"""
    c = np.array(c, float); o = b.layer; b.layer = 'glow'; b.lathe([(r * .3, h * .08), (r * .80, h * .32), (r * .74, h * .60), (.001, h * .92)], 6, glow, lambda i: [-.2, 0, .15, .3][i], c=c); b.layer = o
    for i in range(n):
        a = i * 6.283 / n; d = A(math.cos(a), math.sin(a), 0); s = A(-d[1], d[0], 0); L = [(.0, .16, .55), (.95, .30, .62), (1.05, .55, .50), (.72 + open_, .82, .26), (.42 + open_ * 2, 1.02, .0)]
        P = [(c + d * r * q[0] + Z * h * q[1], q[2] * r * 1.05) for q in L]
        for j in range(4):
            (p, w), (q, v) = P[j], P[j + 1]; m0, m1 = p + d * r * .10, q + d * r * .10
            for sg in (1, -1):
                f = [m0, p + s * sg * w, q + s * sg * v, m1] if v else [m0, p + s * sg * w, q]; f = f if sg > 0 else f[::-1]; b.face(f, mat, -.1 + .09 * j + .05 * sg, Z); b.face(f[::-1], mat, -.15, Z, .3)
# ------------------------------------------------------------------ bookkeeping
def done(b, name, main='Rock', **k):
    r = b.finish('T', **k); m = {'T': f'{name}_{main}', 'T_Glow': f'{name}_Glow'}
    for o in r: o.name = o.data.name = m.get(o.name.split('.')[0], o.name.split('.')[0].replace('T_', name + '_'))
    return r
def leaves(k, name, suffix='Leaf'):
    if not k.V: return []
    o = k.build(f'{name}_{suffix}', leafimg()); return [o]
def leafimg(): i = bpy.data.images.get('LeafAtlas2.png'); return i or bpy.data.images.load(W2 + '/LeafAtlas2.png')
