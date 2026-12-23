"""Home Tree hub kit: shared helpers. 1 unit = 1 stud, Blender Z up, model front = +X, origin on the ground.
Organic wood = strands (spline tubes) fused by a voxel remesh, decimated to facets, and painted per texel with the
forest's bark palette. Hard pieces (planks, stones, iron) get a procedural painted shader. Everything is baked into
plain colour textures for MeshPart.TextureID. Leaves use the forest's LeafAtlas (layout of KitAtlas2)."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); W = os.environ.get('HUBART', '/tmp/hubart')
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'forestkit'), W]  # W holds trees.py (AncientTrees/_scripts)
import bpy, numpy as np
from mathutils import Vector
from scipy.spatial import cKDTree
import kit as K
from kit import Kit, CELL, spline, tube, frames, mesh_obj, activate, apply_mod, coords, hexc, lerp, smooth, img_mat
CELL.update(oak=(5, 4, 4), ash=(6, 0, 4), yew=(6, 4, 4), cedar=(7, 0, 4), hazel=(7, 4, 4), berry=(5, 3, 1))
OUT = W + '/out'; U = np.array([0, 0, 1.])
rad = math.radians

# ------------------------------------------------------------------ vectorised gradient noise, -1..1
_r = np.random.default_rng(77); _P = np.tile(_r.permutation(256), 3); _G = _r.normal(size=(256, 3)); _G /= np.linalg.norm(_G, axis=1)[:, None]
def noise(p):
    i = np.floor(p).astype(int); f = p - i; i &= 255; u = f * f * f * (f * (f * 6 - 15) + 10); out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                g = _G[_P[_P[_P[i[:, 0] + dx] + i[:, 1] + dy] + i[:, 2] + dz]]; d = f - (dx, dy, dz)
                w = (u[:, 0] if dx else 1 - u[:, 0]) * (u[:, 1] if dy else 1 - u[:, 1]) * (u[:, 2] if dz else 1 - u[:, 2]); out = out + w * (g * d).sum(1)
    return out * 1.6
def fbm(p, s, seed=0, o=3): return sum(noise(p * s * 2 ** k + seed * 7.13 + k * 3.7) * .5 ** k for k in range(o)) / 1.5

class Field:
    """nearest strand of a point: which, how far along, angle round it, radius, depth of the crease to the next strand"""
    def __init__(s, strands):
        s.S = strands; s.T = [cKDTree(q[:, :3]) for q in strands]; s.fr = [frames(q) for q in strands]
        s.L = [np.r_[0, np.cumsum(np.linalg.norm(np.diff(q[:, :3], axis=0), axis=1))] + 53.7 * i for i, q in enumerate(strands)]
    def __call__(s, p, reach):
        n = len(p); best = np.full(n, 1e9); sec = np.full(n, 1e9); al = np.zeros(n); an = np.zeros(n); rr = np.ones(n); sid = np.zeros(n, int)
        for i, (q, T, (t, N, B), L) in enumerate(zip(s.S, s.T, s.fr, s.L)):
            m = q[:, 3].max() + reach; lo = q[:, :3].min(0) - m; hi = q[:, :3].max(0) + m; w = np.where(((p > lo) & (p < hi)).all(1))[0]
            if not len(w): continue
            d, k = T.query(p[w], distance_upper_bound=m); ok = np.isfinite(d); w, d, k = w[ok], d[ok], k[ok]; e = d - q[k, 3]
            b = e < best[w]; sec[w] = np.where(b, best[w], np.minimum(sec[w], e)); wb, kb = w[b], k[b]; rel = p[wb] - q[kb, :3]
            best[wb] = e[b]; al[wb] = L[kb] + (rel * t[kb]).sum(1); an[wb] = np.arctan2((rel * B[kb]).sum(1), (rel * N[kb]).sum(1)); rr[wb] = q[kb, 3]; sid[wb] = i
        return al, an, rr, sid, np.clip(sec - best, 0, 1e3)

BARK = ('3a2a1e', '5f4734', '92704f', 'c6a680', 'a67a55')
def bark_height(f, fs):
    al, an, r, sid, cre = f; c, s_ = np.cos(an), np.sin(an); q = np.c_[al * .16 / fs, c * 1.2, s_ * 1.2 + sid * 3.1]
    wob = noise(q); k = np.clip(np.round(r * 3.0 / fs), 3, 44); ridge = np.abs(np.sin(an * k / 2 + wob * 3.2 + al * .10 / fs))
    q2 = np.c_[al * .42 / fs, c * np.maximum(1.8, r * .5 / fs), s_ * np.maximum(1.8, r * .5 / fs) + sid * 5.3]; crack = noise(q2); return ridge, crack
def bark_paint(p, n, f, fs, moss=1., low=0., H=60., pal=BARK, mosscol=('3d5230', '7f9150'), glow=None):
    al, an, r, sid, cre = f; ridge, crack = bark_height(f, fs); deep, dark, base, light, warm = [hexc(c) for c in pal]
    big = fbm(p, .10 / fs, 5); mid = fbm(p, .42 / fs, 9); fine = fbm(p, 1.5 / fs, 2); hz = p[:, 2]
    mix = lambda c, t, w: c + (t - c) * np.clip(w, 0, 1)[:, None]
    c = np.broadcast_to(base, p.shape).copy(); c = mix(c, warm, smooth(-.12, .4, big) * .65); c = mix(c, dark, smooth(.0, .5, -big) * .45)
    strip = noise(np.c_[al * .09 / fs, np.cos(an) * r * .9 / fs, np.sin(an) * r * .9 / fs + sid * 2.7])          # long painted strokes
    c = mix(c, light, smooth(.05, .5, strip) * .28); c = mix(c, dark, smooth(.1, .5, -strip) * .35)
    groove = 1 - smooth(.0, .38, ridge); plate = smooth(.07, .0, np.abs(crack)) * smooth(.2, .6, ridge) * .55
    c = mix(c, light, smooth(.74, .97, ridge) * (.30 + .5 * smooth(-.2, .4, mid))); c = mix(c, dark, groove * .72); c = mix(c, deep, smooth(.5, 1, groove) * .5 + plate * .35)
    c = mix(c, deep, (1 - smooth(0, .9 * fs, cre)) * .7); c = mix(c, light, smooth(.35, .95, n[:, 2]) * .22); c *= (1 + .09 * fine)[:, None]
    m = smooth(.22, .62, n[:, 2] + .55 * mid + .28 * fine - .15) * moss * (1 - .75 * smooth(H * .25, H * .8, hz))
    m = np.clip(m + smooth(.05, .4, big + .35 * mid) * smooth(H * .18, 0, hz) * .6 * moss, 0, 1) * (1 - .35 * groove)
    a, b = hexc(mosscol[0]), hexc(mosscol[1]); mg = a + (b - a) * smooth(-.35, .55, fine + .55 * n[:, 2] - .45 * groove)[:, None]
    c = c + (mg - c) * (m * .86)[:, None]; c *= np.array([.93, .97, .93])
    return np.clip(c, 0, 1)

def organic(name, strands, tris, voxel=.2, fs=1., groove=1., smoothit=3, cut=None, floor=None, thin=None):
    """strands -> (hi, lo, field). cut: closed meshes to carve away. floor: drop everything under this height"""
    V, F, off = [], [], 0
    for s in strands: v, f = tube(s, 14); V.append(v); F += [tuple(i + off for i in q) for q in f]; off += len(v)
    hi = mesh_obj(name + '_hi', np.vstack(V), F); apply_mod(hi, 'REMESH', mode='VOXEL', voxel_size=voxel); apply_mod(hi, 'SMOOTH', factor=.5, iterations=smoothit)
    for c in cut or []: apply_mod(hi, 'BOOLEAN', operation='DIFFERENCE', object=c, solver='FLOAT'); bpy.data.objects.remove(c)
    fld = Field(strands); me = hi.data; co = coords(me); no = coords(me, 'n'); f = fld(co, voxel * 4 + fs)
    ridge, crack = bark_height(f, fs); dep = np.clip((1 - smooth(0, .42, ridge)) + smooth(.05, 0, np.abs(crack)) * .3, 0, 1)
    co = co + no * (np.minimum(f[2] * .11, .5 * fs) * groove * (.55 - dep))[:, None]; me.vertices.foreach_set('co', co.ravel()); me.update()
    lo = hi.copy(); lo.data = hi.data.copy(); lo.name = name; bpy.context.collection.objects.link(lo); lo.data.calc_loop_triangles()
    apply_mod(lo, 'SMOOTH', factor=.5, iterations=3); apply_mod(lo, 'DECIMATE', ratio=min(1, tris / len(lo.data.loop_triangles)), use_collapse_triangulate=True)
    if floor is not None:                       # hidden underground faces go
        import bmesh
        bm = bmesh.new(); bm.from_mesh(lo.data); bmesh.ops.delete(bm, geom=[q for q in bm.faces if max(v.co.z for v in q.verts) < floor], context='FACES'); bm.to_mesh(lo.data); bm.free()
    if thin:                                    # fewer triangles where nobody comes close
        g = lo.vertex_groups.new(name='thin'); g.add([v.index for v in lo.data.vertices if v.co.z > thin[0]], 1., 'REPLACE'); apply_mod(lo, 'DECIMATE', ratio=thin[1], vertex_group='thin', use_collapse_triangulate=True); lo.vertex_groups.clear()
    lo.data.polygons.foreach_set('use_smooth', [False] * len(lo.data.polygons)); return hi, lo, fld

def unwrap(objs, margin=.003, angle=70):
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in objs]; bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=rad(angle), island_margin=margin)
    bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=margin, rotate=True); bpy.ops.object.mode_set(mode='OBJECT')

def newimg(name, tex, fl=False): im = bpy.data.images.new(name, tex, tex, alpha=True, float_buffer=fl); im.generated_color = (0, 0, 0, 0); im.colorspace_settings.name = 'Non-Color' if fl else 'sRGB'; return im
def pix(im, tex): a = np.empty(tex * tex * 4, np.float32); im.pixels.foreach_get(a); return a.reshape(tex, tex, 4)
def _bake(lo, hi, kind, im, ext, samples=1, margin=0, clear=True):
    sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = samples; sc.cycles.use_denoising = False; sc.cycles.device = 'CPU'
    keep = list(lo.data.materials); idx = [q.material_index for q in lo.data.polygons]
    if hi is not None or kind != 'EMIT': lo.data.materials.clear(); lo.data.materials.append(img_mat('_t', im))
    activate(lo)
    if hi is not None: hi.hide_render = False; hi.select_set(True)
    if not hi and kind == 'EMIT':
        for m in keep: nt = m.node_tree; t = nt.nodes.get('BAKE') or nt.nodes.new('ShaderNodeTexImage'); t.name = 'BAKE'; t.image = im; [setattr(q, 'select', False) for q in nt.nodes]; t.select = True; nt.nodes.active = t
    kw = dict(use_selected_to_active=True, cage_extrusion=ext, max_ray_distance=ext * 2.6) if hi is not None else dict(use_selected_to_active=False)
    bpy.ops.object.bake(type=kind, margin=margin, use_clear=clear, **kw)
    lo.data.materials.clear(); [lo.data.materials.append(m) for m in keep]; lo.data.polygons.foreach_set('material_index', idx)

def dilate(rgb, m, n=10):
    """push colour past the island borders"""
    rgb = rgb * m[..., None]; m = m.astype(np.float32)
    for _ in range(n):
        s = sum(np.roll(rgb, d, a) for d in (1, -1) for a in (0, 1)); w = sum(np.roll(m, d, a) for d in (1, -1) for a in (0, 1)); t = (m == 0) & (w > 0); rgb[t] = s[t] / w[t][:, None]; m[t] = 1
    fill = rgb[m > 0].mean(0); rgb[m == 0] = fill; return rgb

def bake_organic(hi, lo, fld, tex, fs=1., ext=.5, ao=3., samples=24, **paint):
    """returns rgb, mask in sRGB for the texels this object owns"""
    pos = newimg('p', tex, True); _bake(lo, hi, 'POSITION', pos, ext); P = pix(pos, tex)
    nrm = newimg('n', tex, True); sc = bpy.context.scene; sc.render.bake.normal_space = 'OBJECT'; _bake(lo, hi, 'NORMAL', nrm, ext); N = pix(nrm, tex)[..., :3] * 2 - 1
    a = newimg('a', tex, True); (sc.world.light_settings).distance = ao; _bake(lo, hi, 'AO', a, ext, samples); A = pix(a, tex)[..., :3].mean(-1)
    m = np.abs(P[..., :3]).sum(-1) > 1e-5; p = P[..., :3][m].astype(float); n = N[m].astype(float); n /= np.linalg.norm(n, axis=1)[:, None] + 1e-6
    c = np.empty_like(p)
    for i in range(0, len(p), 200000): q = p[i:i + 200000]; c[i:i + 200000] = bark_paint(q, n[i:i + 200000], fld(q, fs * 3), fs, **paint)
    ao_ = np.clip(A[m], 0, 1) ** 1.15; tint = np.array([.30, .29, .34]); c *= tint + (1 - tint) * ao_[:, None]
    out = np.zeros((tex, tex, 3)); out[m] = np.clip(c * 1.10, 0, 1); [bpy.data.images.remove(i) for i in (pos, nrm, a)]; return out, m
def save_png(rgb, path):
    from PIL import Image
    Image.fromarray((np.clip(rgb[::-1], 0, 1) * 255 + .5).astype('uint8')).save(path); return path
def split(o, key):
    """separate faces by key(centre) -> name; returns objects"""
    import bmesh
    names = [key(np.array(q.center)) for q in o.data.polygons]; res = []
    for n in dict.fromkeys(names):
        c = o.copy(); c.data = o.data.copy(); c.name = c.data.name = n; bpy.context.collection.objects.link(c); bm = bmesh.new(); bm.from_mesh(c.data); bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[i] for i, q in enumerate(names) if q != n], context='FACES'); bm.to_mesh(c.data); bm.free(); res.append(c)
    bpy.data.objects.remove(o); return res
def fresh():
    bpy.ops.wm.read_factory_settings(use_empty=True); w = bpy.data.worlds.new('w'); bpy.context.scene.world = w; sc = bpy.context.scene; sc.render.threads_mode = 'FIXED'; sc.render.threads = 3
def tris(o): o.data.calc_loop_triangles(); return len(o.data.loop_triangles)
def join(objs, name):
    objs = [o for o in objs if o]; bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in objs]; bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; o.name = o.data.name = name; return o
def export(path, objs):
    """as tools/forestkit/pack.py"""
    for o in objs: o.data.name = o.name
    bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in objs]
    bpy.ops.export_scene.fbx(filepath=path, use_selection=True, path_mode='STRIP', mesh_smooth_type='FACE', add_leaf_bones=False, axis_forward='-Z', axis_up='Y'); print('PACK', path, os.path.getsize(path))

# ------------------------------------------------------------------ light: HubGlow.png, 4 x 4 cells
GLOW = dict(heart=(0, 0, 2), teal=(0, 2, 1), warm=(0, 3, 1), ember=(1, 2, 1), pale=(1, 3, 1), rune=(2, 0, 1), dusk=(2, 1, 1))
def glow_atlas():
    from PIL import Image
    im = np.zeros((1024, 1024, 3)) + hexc('2a5a4c'); S = 256; rng = np.random.default_rng(6)
    y, x = np.mgrid[0:512, 0:512] / 256. - 1; r = np.hypot(x, y); a = np.arctan2(y, x); n = noise(np.c_[(np.cos(a) * 2.2).ravel(), (np.sin(a) * 2.2).ravel(), (r * 2.4).ravel()]).reshape(r.shape); q = np.clip(r * (1 + .16 * n), 0, 1.4)
    stops = [0, .16, .36, .6, .82, 1.0, 1.5]; cols = np.array([hexc(c) for c in ('fff4c8', 'e9f6b4', '8fe6b8', '3fae93', '26624f', '2b2a20', '2b2a20')]); im[:512, :512] = np.stack([np.interp(q, stops, cols[:, k]) for k in range(3)], -1)
    for k, (lo, hi) in dict(teal=('1f8f7c', 'a6ffe2'), warm=('d9822b', 'ffe9a6'), ember=('b5300e', 'ffc04a'), pale=('7fd8c0', 'f2ffe8'), rune=('2c8f80', '8df0d2'), dusk=('6d7a3a', 'e6e39a')).items():
        r0, c0, _ = GLOW[k]; v, u = np.mgrid[0:S, 0:S] / S; f = np.clip(1 - v + .10 * np.sin(u * 14 + v * 5) + .16 * noise(np.c_[(u * 5).ravel(), (v * 5).ravel(), np.full(S * S, r0 * 9. + c0)]).reshape(S, S), 0, 1)[..., None]; im[r0 * S:r0 * S + S, c0 * S:c0 * S + S] = hexc(lo) + (hexc(hi) - hexc(lo)) * f
    Image.fromarray((np.clip(im, 0, 1) * 255).astype('uint8')).save(OUT + '/HubGlow.png')
class Glow:
    def __init__(s): s.V, s.F, s.UV = [], [], []
    def poly(s, V, F, cell, uvs=None):
        r, c, n = GLOW[cell]; V = [np.array(v, float) for v in V]; lo = min(v[2] for v in V); hi = max(v[2] for v in V) + 1e-6
        for f in F:
            b = len(s.V)
            for k in f: x, y = uvs[k] if uvs else (.5, (V[k][2] - lo) / (hi - lo)); s.V.append(V[k]); s.UV.append(((c + (.04 + x * .92) * n) / 4, 1 - (r + (1 - (.04 + y * .92)) * n) / 4))
            s.F.append(tuple(range(b, b + len(f))))
    def bud(s, p, r, h, cell='warm', n=5):
        p = np.array(p, float); R = [p + [r * math.cos(a), r * math.sin(a), 0] for a in np.linspace(0, 2 * math.pi, n, endpoint=False)]; s.poly(R + [p + U * h * .55, p - U * h * .45], [(i, (i + 1) % n, n) for i in range(n)] + [((i + 1) % n, i, n + 1) for i in range(n)], cell)
    def build(s, name):
        o = mesh_obj(name, s.V, s.F); uv = o.data.uv_layers.new(name='UVMap'); vi = [l.vertex_index for l in o.data.loops]; uv.data.foreach_set('uv', np.array(s.UV)[vi].ravel()); o.data.materials.append(glow_mat()); return o
def glow_mat(strength=.9):
    m = bpy.data.materials.get('HubGlow')
    if m: return m
    m = img_mat('HubGlow', bpy.data.images.load(OUT + '/HubGlow.png')); nt = m.node_tree; b = nt.nodes['Principled BSDF']; t = nt.nodes.active; nt.links.new(t.outputs[0], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = strength; b.inputs['Base Color'].default_value = (0, 0, 0, 1); [nt.links.remove(l) for l in b.inputs['Base Color'].links]; return m
def leaf_img():
    i = bpy.data.images.get('LeafAtlas.png'); return i or bpy.data.images.load(W + '/LeafAtlas.png')
