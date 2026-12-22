"""Ancient tree generator (run with Blender's Python). 1 unit = 1 stud."""
import bpy, math, numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree
from mathutils import noise as mnoise

def lerp(a, b, t): return a + (b - a) * t
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def spline(pts, step=0.5):
    """Catmull-Rom through (x,y,z,r) control points."""
    p = np.array(pts, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        n = max(2, int(np.linalg.norm(p[i + 1, :3] - p[i, :3]) / step))
        for t in np.linspace(0, 1, n, endpoint=False):
            a, b, c, d = p[i - 1:i + 3]
            out.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-2])
    out = np.array(out); out[:, 3] = np.maximum(out[:, 3], .12)
    return out

def frames(P):
    T = np.gradient(P[:, :3], axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9
    n = np.cross(T[0], [0, 0, 1.]);
    if np.linalg.norm(n) < .1: n = np.cross(T[0], [1., 0, 0])
    n /= np.linalg.norm(n); N = [n]
    for t in T[1:]:
        n = n - t * n.dot(t); n /= np.linalg.norm(n); N.append(n)
    N = np.array(N); return T, N, np.cross(T, N)

def tube(P, sides=12):
    T, N, B = frames(P); a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    V = (P[:, None, :3] + P[:, None, 3:4] * (np.cos(a)[None, :, None] * N[:, None] + np.sin(a)[None, :, None] * B[:, None])).reshape(-1, 3)
    F = [(i * sides + j, i * sides + (j + 1) % sides, (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j) for i in range(len(P) - 1) for j in range(sides)]
    F += [tuple(range(sides))[::-1], tuple((len(P) - 1) * sides + j for j in range(sides))]
    return V, F

def mesh_obj(name, V, F):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in V], [], F); me.update()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); return o

def activate(o):
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active = o

def apply_mod(o, kind, **kw):
    activate(o); m = o.modifiers.new('m', kind)
    for k, v in kw.items(): setattr(m, k, v)
    bpy.ops.object.modifier_apply(modifier=m.name)

def coords(me, what='co'):
    if what == 'co': a = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', a)
    else: a = np.empty(len(me.vertices) * 3); me.vertex_normals.foreach_get('vector', a)
    return a.reshape(-1, 3)

def fbm(p, s, seed=0):
    return np.array([mnoise.fractal(Vector((x * s + seed, y * s - seed, z * s)), 1., 2., 3) for x, y, z in p])

def hexc(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])

BARK = ('3a281d', '5e4230', '8d6748', 'c09a70', 'a06e45')      # deep, dark, base, light, warm
def build_trunk(name, strands, tris, tex=1024, voxel=.17, moss=1.0, outdir='/tmp/bl/out', grooves=True):
    V, F, off = [], [], 0
    for s in strands:
        v, f = tube(s); V.append(v); F += [tuple(i + off for i in q) for q in f]; off += len(v)
    hi = mesh_obj(name + '_hi', np.vstack(V), F)
    apply_mod(hi, 'REMESH', mode='VOXEL', voxel_size=voxel)
    apply_mod(hi, 'SMOOTH', factor=.5, iterations=3)
    me = hi.data; co = coords(me); no = coords(me, 'n')
    # nearest strand sample -> (along, angle) space for bark grain
    S = np.vstack(strands); fr = [frames(s) for s in strands]
    N = np.vstack([f[1] for f in fr]); B = np.vstack([f[2] for f in fr])
    L = np.concatenate([np.r_[0, np.cumsum(np.linalg.norm(np.diff(s[:, :3], axis=0), axis=1))] + 37 * i for i, s in enumerate(strands)])
    sid = np.concatenate([np.full(len(s), i) for i, s in enumerate(strands)])
    idx = np.empty(len(co), int)
    second = np.empty(len(co))
    for a in range(0, len(co), 4000):
        d = np.linalg.norm(co[a:a + 4000, None] - S[None, :, :3], axis=2) - S[None, :, 3]
        k = d.argmin(1); idx[a:a + 4000] = k
        d2 = np.where(sid[None] == sid[k][:, None], 1e9, d); second[a:a + 4000] = d2.min(1) - d[np.arange(len(k)), k]
    rel = co - S[idx, :3]; r = S[idx, 3]; ang = np.arctan2((rel * B[idx]).sum(1), (rel * N[idx]).sum(1)); al = L[idx]
    wob = np.array([mnoise.noise(Vector((l * .16, math.cos(t) * 1.2, math.sin(t) * 1.2 + i))) for l, t, i in zip(al, ang, sid[idx])])
    k = np.clip(np.round(r * 3.2), 3, 11)
    ridge = np.abs(np.sin(ang * k / 2 + wob * 3.0 + al * .10))            # 0 in groove, 1 on ridge
    crack = np.array([mnoise.noise(Vector((l * .55, math.cos(t) * 2.2, math.sin(t) * 2.2 + i * 3))) for l, t, i in zip(al, ang, sid[idx])])
    groove = 1 - smooth(.0, .42, ridge); plate = smooth(.05, .0, np.abs(crack)) * .6
    dep = np.clip(groove + plate * .5, 0, 1)
    if grooves:
        co2 = co + no * (r * .11 * (.55 - dep))[:, None]
        me.vertices.foreach_set('co', co2.ravel()); me.update(); co = co2; no = coords(me, 'n')
    # ---- painted colour
    big = fbm(co, .13, 5); mid = fbm(co, .45, 9); fine = fbm(co, 1.3, 2)
    h = co[:, 2]; H = h.max()
    deep, dark, base, light, warm = [hexc(c) for c in BARK]
    c = base[None] * np.ones((len(co), 1))
    mixc = lambda c, t, w: c + (t[None] - c) * np.clip(w, 0, 1)[:, None]
    c = mixc(c, warm, smooth(-.1, .5, big) * .6)
    c = mixc(c, dark, smooth(.0, .5, -big) * .5)
    c = mixc(c, light, smooth(.72, .98, ridge) * (.45 + .5 * smooth(-.2, .4, mid)))
    c = mixc(c, dark, groove * .85); c = mixc(c, deep, smooth(.45, 1, groove) * .75 + plate * .45)
    crease = 1 - smooth(.0, .55, second); c = mixc(c, deep, crease * .75)
    c = mixc(c, light, smooth(.35, .95, no[:, 2]) * .30)
    c *= (1 + .10 * fine)[:, None]
    c *= lerp(.80, 1.08, smooth(0, H * .45, h))[:, None]
    # moss on top faces of roots / limbs and shaded base
    mm = smooth(.30, .75, no[:, 2] + .55 * mid + .25 * fine) * moss
    mm = np.clip(mm * (1 - .6 * smooth(H * .3, H * .9, h)) + smooth(.15, .5, big + .3 * mid) * smooth(9, 1, h) * .55 * moss, 0, 1)
    mg = hexc('42552f')[None] + (hexc('74854a') - hexc('42552f'))[None] * smooth(-.3, .5, fine + .5 * no[:, 2] - .4 * groove)[:, None]
    c = c + (mg - c) * (mm * .82)[:, None]
    at = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT')
    lin = np.where(c <= .04045, c / 12.92, ((np.clip(c, 0, 1) + .055) / 1.055) ** 2.4)
    at.data.foreach_set('color', np.c_[lin, np.ones(len(c))].ravel())
    # ---- low poly
    lo = hi.copy(); lo.data = hi.data.copy(); lo.name = name; bpy.context.collection.objects.link(lo)
    lo.data.color_attributes.remove(lo.data.color_attributes['Col'])
    lo.data.calc_loop_triangles()
    apply_mod(lo, 'SMOOTH', factor=.5, iterations=4)
    apply_mod(lo, 'DECIMATE', ratio=tris / len(lo.data.loop_triangles), use_collapse_triangulate=True)
    lo.data.polygons.foreach_set('use_smooth', [False] * len(lo.data.polygons))
    activate(lo); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(72), island_margin=.004); bpy.ops.object.mode_set(mode='OBJECT')
    bake(hi, lo, name, tex, outdir)
    bpy.data.objects.remove(hi)
    return lo

def img_mat(name, img, rough=.95):
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']
    t = nt.nodes.new('ShaderNodeTexImage'); t.image = img; nt.links.new(t.outputs[0], b.inputs['Base Color'])
    b.inputs['Roughness'].default_value = rough; b.inputs['Specular IOR Level'].default_value = .15
    nt.nodes.active = t; return m

def bake(hi, lo, name, tex, outdir):
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.use_denoising = False
    m = bpy.data.materials.new('hi'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    a = nt.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Col'; e = nt.nodes.new('ShaderNodeEmission'); o = nt.nodes.new('ShaderNodeOutputMaterial')
    nt.links.new(a.outputs[0], e.inputs[0]); nt.links.new(e.outputs[0], o.inputs[0]); hi.data.materials.clear(); hi.data.materials.append(m)
    res = {}
    for kind in ('EMIT', 'AO'):
        img = bpy.data.images.new(name + kind, tex, tex); lo.data.materials.clear(); lo.data.materials.append(img_mat(name + kind, img))
        activate(lo); hi.select_set(True)
        bpy.ops.object.bake(type=kind, use_selected_to_active=True, cage_extrusion=.5, max_ray_distance=1.4, margin=8)
        res[kind] = np.array(img.pixels[:]).reshape(tex, tex, 4)
    ao = res['AO'][..., :3].mean(-1, keepdims=True); ao = np.clip(ao, 0, 1) ** 1.1
    tint = np.array([.34, .30, .34]); mul = tint + (1 - tint) * ao       # shadows drift cool, not black
    px = res['EMIT'].copy(); px[..., :3] = np.clip(px[..., :3] * mul * 1.05, 0, 1); px[..., 3] = 1
    img = bpy.data.images.new(name + '_Color', tex, tex); img.pixels = px.ravel(); img.filepath_raw = f'{outdir}/{name}_Color.png'; img.file_format = 'PNG'; img.save(); img.pack()
    lo.data.materials.clear(); lo.data.materials.append(img_mat(name + '_Mat', img))

# ---------------------------------------------------------------- leaves
def leaf_outline():
    # half of a five lobed leaf, (across, along); mirrored. base at 0, tip at 1
    return [(.0, .0), (.54, .27), (.21, .42), (.32, .74), (.0, 1.0)]

def leaf_atlas(path, ramps, cell=256):
    """One row per tint ramp, 4 painted shade steps (dark inner -> sunlit)."""
    from PIL import Image, ImageDraw, ImageFilter
    n = len(ramps); W = cell * 4; im = Image.new('RGB', (W, cell * n))
    rng = np.random.default_rng(4)
    for j, ramp in enumerate(ramps):
        for i, (lo, hi_) in enumerate(ramp):
            lo, hi_ = hexc(lo) * 255, hexc(hi_) * 255
            y, x = np.mgrid[0:cell, 0:cell] / cell; u = np.abs(x - .5) * 2; v = 1 - y
            t = np.clip(.15 + .75 * v + .12 * np.sin(v * 9 + u * 6), 0, 1)
            a = lo + (hi_ - lo) * t[..., None]
            a = a * (1 + .05 * np.where(x > .5, 1, -1))[..., None]             # painted fold
            c = Image.fromarray(np.clip(a, 0, 255).astype('uint8')); d = ImageDraw.Draw(c)
            P = lambda p: ((.5 + p[0] * .8) * cell, (1 - (.08 + p[1] * .86)) * cell)
            vein = tuple(int(q) for q in np.clip(hi_ * 1.13 + 8, 0, 255)); sh = tuple(int(q) for q in lo * .86)
            for s in (-1, 1):
                for a0, b0 in (((0, .04), (.48, .26)), ((0, .36), (.28, .70))):
                    a1, b1 = P((a0[0], a0[1])), P((b0[0] * s, b0[1]))
                    d.line([a1[0], a1[1] + 4, b1[0], b1[1] + 4], fill=sh, width=4); d.line([*a1, *b1], fill=vein, width=4)
            d.line([*P((0, 0)), *P((0, .97))], fill=vein, width=6)
            for _ in range(26):
                q = rng.random(2) * cell; w = rng.integers(8, 26); col = tuple(int(z) for z in np.clip(lerp(lo, hi_, rng.random()) * 1.03, 0, 255))
                d.line([q[0], q[1], q[0] + w * rng.choice([-1, 1]) * .5, q[1] - w], fill=col, width=3)
            im.paste(c.filter(ImageFilter.GaussianBlur(1.1)), (i * cell, j * cell))
    im.save(path); return path

class Leaves:
    def __init__(s, rows, seed=1): s.V, s.F, s.UV, s.N, s.rows = [], [], [], [], rows; s.rng = np.random.default_rng(seed)
    def uv(s, x, y, row, col): return ((col + .5 + x * .8) / 4, 1 - (row + 1 - (.08 + y * .86)) / s.rows)
    def leaf(s, p, tipdir, normal, size, row, col, nrm, droop=.22, fold=.16):
        t = tipdir / np.linalg.norm(tipdir); n = normal - t * normal.dot(t); n /= np.linalg.norm(n); b = np.cross(t, n)
        half = leaf_outline(); b0 = len(s.V)
        def put(x, y):
            z = -fold * abs(x) - droop * max(0, y) ** 2
            s.V.append(p + size * (x * b + y * t + z * n)); s.UV.append(s.uv(x, y, row, col)); s.N.append(nrm)
        put(0, 0); put(0, 1.0)
        for sg in (1, -1):
            i0 = len(s.V)
            for q in half[1:-1]: put(q[0] * sg, q[1])
            tri = [(b0, i0, i0 + 1), (b0, i0 + 1, b0 + 1), (i0 + 1, i0 + 2, b0 + 1)]
            s.F += tri if sg == 1 else [f[::-1] for f in tri]
    def core(s, c, rad, row):
        """closed dark volume behind the leaves so the canopy has no holes"""
        import bmesh
        bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1); b0 = len(s.V); u = s.uv(0.1, .3, row, 0)
        for v in bm.verts:
            q = np.array(v.co); q = q * (1 + .16 * mnoise.noise(Vector(q * 1.7 + c)));
            if q[2] < 0: q[2] *= .30 + .25 * abs(mnoise.noise(Vector(q * 3 + c)))
            s.V.append(c + q * rad * .74); s.UV.append(u); s.N.append(np.array(v.co))
        s.F += [tuple(b0 + v.index for v in f.verts) for f in bm.faces]; bm.free()
    def clump(s, c, rad, count, size, row=0, light=0.0, skirt=.72):
        c = np.array(c, float); rad = np.array(rad, float); rng = s.rng; s.core(c, rad, row)
        ga = math.pi * (3 - math.sqrt(5)); ph = rng.random() * 6.28
        for i in range(count):
            z = 1 - (i + .5) / count * (1 + skirt); a = i * ga + ph + rng.normal(0, .12); r = math.sqrt(max(0, 1 - z * z))
            q = np.array([r * math.cos(a), r * math.sin(a), z if z > 0 else z * .42])
            nrm = q / rad; nrm /= np.linalg.norm(nrm)
            out = np.array([math.cos(a), math.sin(a), 0.]); down = np.array([0, 0, -1.])
            t = out * (.35 + .75 * max(z, 0)) + down * (.25 + 1.0 * r * (1 - max(z, 0) * .6)); t -= nrm * t.dot(nrm) * (.72 if z > -.2 else .3)
            t += rng.normal(0, .16, 3); n2 = nrm + np.array([0, 0, .45]) + rng.normal(0, .13, 3)
            sz = size * rng.uniform(.82, 1.2) * (1.0 if z > 0 else .9)
            p = c + q * rad * rng.uniform(.88, 1.02) - t / np.linalg.norm(t) * sz * .38
            tone = .50 + .42 * max(z, -.8) + light + rng.normal(0, .13); col = int(np.clip(tone * 3.4, 0, 3))
            sn = nrm * .75 + np.array([0, 0, .45]); sn /= np.linalg.norm(sn)
            s.leaf(p, t, n2, sz, row, col, sn)
        s.under(c, rad, int(count * .32), size * 1.05, row)
    def under(s, c, rad, count, size, row):
        """drooping leaves that cover the underside of a clump"""
        c = np.array(c, float); rad = np.array(rad, float); rng = s.rng
        for i in range(count):
            a = i * 2.39996; r = math.sqrt((i + .5) / count) * .86; o = np.array([math.cos(a), math.sin(a), 0.])
            p = c + np.array([r * rad[0] * o[0], r * rad[1] * o[1], -rad[2] * .36 * math.sqrt(1 - r * r) + .3])
            t = o * .9 + np.array([0, 0, -.62]) + rng.normal(0, .28, 3)
            s.leaf(p - t * size * .3, t, np.array([0, 0, 1.]) + rng.normal(0, .2, 3), size * rng.uniform(.8, 1.15), row, int(rng.random() < .45), o * .5 + np.array([0, 0, .35]))
    def vine(s, p, length, row=0, size=1.0):
        rng = s.rng; p = np.array(p, float); a = rng.random() * 6.28; n = int(length / (size * .62))
        for i in range(n):
            a += 2.4 + rng.normal(0, .3); o = np.array([math.cos(a), math.sin(a), 0]); k = 1 - .55 * i / n
            q = p + np.array([math.sin(i * .5) * .2, math.cos(i * .4) * .2, -i * size * .62])
            s.leaf(q, o * .55 + np.array([0, 0, -1.]), o + np.array([0, 0, .5]), size * k * rng.uniform(.9, 1.15), row, int(rng.integers(0, 3)), (o * .7 + np.array([0, 0, .6])))
    def build(s, name, img):
        o = mesh_obj(name, s.V, s.F); me = o.data; uv = me.uv_layers.new(name='UVMap'); vi = np.empty(len(me.loops), int); me.loops.foreach_get('vertex_index', vi)
        uv.data.foreach_set('uv', np.array(s.UV)[vi].ravel()); N = np.array(s.N); N /= np.linalg.norm(N, axis=1)[:, None]
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); me.normals_split_custom_set([tuple(N[i]) for i in vi])
        me.materials.append(img_mat(name + '_Mat', img)); return o
