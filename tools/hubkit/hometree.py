"""The Home Tree, from the distance field to the kit files.   hometree.py bark|veins|leaves|pack|data|shots
Blender: x = Roblox x, y = -Roblox z, z = up. Bark is the forest's tile (tools/forestkit/barkuv.py): UVs along the grain, colour,
moss and shade in the corner colours. Needs $HUBART/raw.npz (hometree_shape.py) and out/HomeTree_Moss.png (hometree_tex.py)."""
import os, sys, math, json
os.environ.setdefault('HUBART', '/tmp/hubart')
from hublib import *
import hometree_shape as H
FK = '/mnt/project-files/MysticalTreeReworked/ForestKit/pass6/'; DST = '/mnt/project-files/MysticalTreeReworked/HubKit/'
B = lambda p: np.asarray(p, float)[..., [0, 1, 2]] * (1, -1, 1)          # design (x, z, y) <-> Blender
TILE = .543
def lin(c): return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def mesh(name, V, F, uv=None, col=None, mat=None):
    """triangles; uv (nf,3,2), col = sRGB per corner (nf,3,3)"""
    V, F = np.asarray(V, np.float32), np.asarray(F, np.int32); used, inv = np.unique(F, return_inverse=True); V = V[used]; F = inv.reshape(F.shape)
    me = bpy.data.meshes.new(name); me.vertices.add(len(V)); me.vertices.foreach_set('co', V.ravel()); me.loops.add(F.size); me.loops.foreach_set('vertex_index', F.astype(np.int32).ravel()); me.polygons.add(len(F)); me.polygons.foreach_set('loop_start', np.arange(0, F.size, 3, dtype=np.int32)); me.polygons.foreach_set('use_smooth', np.zeros(len(F), bool)); me.update()
    if uv is not None: me.uv_layers.new(name='UVMap').data.foreach_set('uv', np.asarray(uv, np.float32).ravel())
    if col is not None: at = me.color_attributes.new('Col', 'BYTE_COLOR', 'CORNER'); at.data.foreach_set('color', np.concatenate([lin(np.clip(col, 0, 1)), np.ones(col.shape[:2] + (1,))], 2).astype(np.float32).ravel()); me.color_attributes.active_color = at
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    if mat: me.materials.append(mat)
    return o
def tex_mat(name, path, colour=True, emit=0.):
    m = bpy.data.materials.get(name)
    if m: return m
    m = img_mat(name, bpy.data.images.load(path)) if path else bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value = 1; b.inputs['Specular IOR Level'].default_value = 0
    if colour:
        a = nt.nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Col'; src = a.outputs[0]
        if path: t = nt.nodes.active if nt.nodes.active and nt.nodes.active.type == 'TEX_IMAGE' else [n for n in nt.nodes if n.type == 'TEX_IMAGE'][0]; x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1; nt.links.new(t.outputs[0], x.inputs[6]); nt.links.new(src, x.inputs[7]); src = x.outputs[2]
        nt.links.new(src, b.inputs['Base Color'])
        if emit: nt.links.new(src, b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = emit; b.inputs['Base Color'].default_value = (0, 0, 0, 1)
    return m
bark_mat = lambda: tex_mat('HomeBark', FK.replace('pass6', 'pass7') + 'BarkTile_Color.png'); moss_mat = lambda: tex_mat('HomeMoss', OUT + '/HomeTree_Moss.png')

# ---------------------------------------------------------------- bark
def grain(P, F, N):
    """tile UVs along the nearest strand, as barkuv.py"""
    Sh = H.Shape(); ys = np.arange(-9, 232, 4.); ax = H.axis(ys); S = [np.c_[ax[0], ax[1], ys, H.girth(ys)]] + [s for s in Sh.limbs if len(s) > 3] + [s for s in Sh.roots if len(s) > 3]; W = [25.] + [21. if s[:, 3].max() > 9 else 15. for s in S[1:]]
    for c, R in zip(H.PC, (26, 25, 26, 26, 26, 26)): y = np.arange(c[2] - 34, c[2] + 1, 3.); S.append(np.c_[np.full(len(y), c[0]), np.full(len(y), c[1]), y, np.full(len(y), R)]); W.append(22.)
    for w, hw in list(zip(H.WAYS, H.HALF)) + H.SHELF: S.append(np.c_[w[::3, :2], w[::3, 2] - hw * .8, np.full(len(w[::3]), hw * 1.05)]); W.append(20.)
    from scipy.spatial import cKDTree
    A = np.vstack(S); sid = np.concatenate([np.full(len(s), i) for i, s in enumerate(S)]); fr = [H.frames(s) for s in S]; T, Nn, Bn = [np.vstack([f[k] for f in fr]) for k in range(3)]; C = P[F].mean(1); best = np.full(len(F), 1e9); fid = np.zeros(len(F), int)
    for i, s in enumerate(S):
        d, k = cKDTree(s[:, :3]).query(C); e = np.abs(d - s[k, 3]) + (6 if i > len(S) - 14 else 0); e = e + np.where(C[:, 2] > s[:, 2].max() + 1.5, 40, 0) * (i > len(S) - 20 and i < len(S) - 14 + 0 or np.ptp(s[:, :2]) < .01); b = e < best; best[b] = e[b]; fid[b] = i
    # neighbours agree on their strand, so the bark is not a patchwork
    from scipy.sparse import coo_matrix
    e = np.sort(np.r_[F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]], 1); f = np.tile(np.arange(len(F)), 3); o = np.lexsort((e[:, 1], e[:, 0])); e, f = e[o], f[o]; same = np.nonzero((e[1:] == e[:-1]).all(1))[0]; a, b = f[same], f[same + 1]; G = coo_matrix((np.ones(len(a) * 2), (np.r_[a, b], np.r_[b, a])), (len(F),) * 2).tocsr(); G = G + coo_matrix((np.full(len(F), .9), (np.arange(len(F)),) * 2), G.shape)
    for _ in range(14): fid = np.asarray((G @ coo_matrix((np.ones(len(F)), (np.arange(len(F)), fid)), (len(F), len(S))).tocsr()).argmax(1)).ravel()
    uv = np.zeros((len(F), 3, 2)); off = np.cumsum([0] + [len(s) for s in S])
    for i, s in enumerate(S):
        w = np.nonzero(fid == i)[0]
        if not len(w): continue
        r = np.maximum(s[:, 3], 2.); reps = max(1, round(2 * math.pi * np.percentile(r, 60) / W[i])); dl = np.r_[0, np.linalg.norm(np.diff(s[:, :3], axis=0), axis=1)]; vv = np.cumsum(dl * reps / (2 * math.pi * r)) + .37 * i
        q = P[F[w]].reshape(-1, 3); j = cKDTree(s[:, :3]).query(q)[1]; g = off[i] + j; rel = q - s[j, :3]; al = (rel * T[g]).sum(1); slope = np.gradient(vv) / np.maximum(np.linalg.norm(np.gradient(s[:, :3], axis=0), axis=1), 1e-6)
        ang = np.arctan2((rel * Bn[g]).sum(1), (rel * Nn[g]).sum(1)) / (2 * math.pi); u = ang.reshape(-1, 3); u = u - np.round(u - u[:, :1]); uv[w] = np.dstack([u * reps, (vv[j] + np.clip(al, -8, 8) * slope[j]).reshape(-1, 3)])
    # where a face does not follow its strand the bark would smear: grain runs straight up there instead
    A3 = P[F]; e1, e2 = A3[:, 1] - A3[:, 0], A3[:, 2] - A3[:, 0]; area = np.linalg.norm(np.cross(e1, e2), axis=1) + 1e-9; d1, d2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]; x1 = np.linalg.norm(e1, axis=1) + 1e-9; X = e1 / x1[:, None]; Nf = np.cross(e1, e2) / area[:, None]; Yv = np.cross(Nf, X); a2, b2 = (e2 * X).sum(1), (e2 * Yv).sum(1)
    J = np.stack([d1 / x1[:, None], (d2 - d1 * (a2 / x1)[:, None]) / (np.where(np.abs(b2) < 1e-6, 1e-6, b2))[:, None]], 2); sv = np.linalg.svd(J, compute_uv=False); bad = (sv[:, 1] < .5 / 24.) | (sv[:, 0] > 2.6 / 15.)
    for _ in range(3): bad = np.asarray(G @ bad.astype(float)).ravel() > 1.7
    ax_ = np.abs(N).argmax(1); hor = np.where((ax_ == 0)[:, None], A3[:, :, 1], A3[:, :, 0]); up_ = np.where((ax_ == 2)[:, None], A3[:, :, 1], A3[:, :, 2]); uv[bad] = np.dstack([hor / 21., up_ / 21.])[bad]; print('straight grain on', round(bad.mean(), 3), flush=True)
    return uv
def paint(P, N, Sh):
    """corner colours before the tile: warm brown planes, dark creases, light ridges, moss low down and on top; soft shade"""
    ao = np.ones(len(P)); q = P + N * .6
    for d, w in ((3., .35), (8., .35), (20., .40)): ao *= 1 - w * np.clip(1 - Sh.at(q + N * d) / (d * .80), 0, 1)
    con = np.clip(Sh.at(P + N * 2.2) / 1.75, 0, 1.3); y = P[:, 2]; big = H.noise(P * .018 + 3); mid = H.noise(P * .06 + 8); c = np.array([.385, .285, .222]) + 0 * P
    def mix(t, w): nonlocal c; c = c + (np.array(t) - c) * np.clip(w, 0, 1)[:, None]
    mix((.455, .335, .245), H.smooth(-.1, .5, big) * .7); mix((.300, .215, .180), H.smooth(.0, .5, -big) * .6); mix((.56, .43, .325), H.smooth(1.02, 1.25, con) * .6 + H.smooth(.1, .6, mid) * .22); mix((.19, .13, .115), H.smooth(.95, .45, con) * .8)
    m = H.smooth(.25, .75, N[:, 2] + .55 * mid) * (1 - .55 * H.smooth(90, 220, y)); m = np.maximum(m, H.smooth(.05, .55, big + .5 * mid) * H.smooth(34, 0, y) * .75); m = m * np.where(np.hypot(P[:, 0] - 38, P[:, 1]) < 37, .18, 1); mix((.200, .285, .135), m * .82)
    return c * (.40 + .60 * ao)[:, None], ao, con
def bark(tris_=124000):
    fresh(); r = np.load(W + '/raw.npz'); o = mesh('HT', B(r['V']), r['F']); apply_mod(o, 'SMOOTH', factor=.4, iterations=2)
    # the ragged lip over the front hollow, not the ground people walk on
    q = B(coords(o.data)); lip = (q[:, 0] > 52) & (q[:, 0] < 104) & (np.abs(q[:, 1]) < 36) & (q[:, 2] > 26) & (q[:, 2] < 64); near = np.zeros(len(q), bool); Sq = H.Shape()
    for pc in H.PC: near |= np.hypot(*(q[:, :2] - pc[:2]).T) < 30
    for w, hw in list(zip(H.WAYS, H.HALF)) + H.SHELF: near[Sq.near(q.astype(np.float32), w, hw + 4)[0]] = True
    lg = o.vertex_groups.new(name='lip'); lg.add([int(i) for i in np.nonzero(lip & ~near)[0]], 1., 'REPLACE'); print('lip', (lip & ~near).sum()); apply_mod(o, 'SMOOTH', factor=.5, iterations=40, vertex_group='lip')
    o.data.calc_loop_triangles(); apply_mod(o, 'DECIMATE', ratio=tris_ / len(o.data.loop_triangles), use_collapse_triangulate=True)
    z = coords(o.data)[:, 2]; o.data.calc_loop_triangles(); T3 = np.array([t.vertices[:] for t in o.data.loop_triangles]); high = z > 138; g = o.vertex_groups.new(name='high'); g.add([int(i) for i in np.nonzero(high)[0]], 1., 'REPLACE')
    apply_mod(o, 'DECIMATE', ratio=1 - .62 * high[T3].all(1).mean(), vertex_group='high', use_collapse_triangulate=True); o.vertex_groups.clear()      # fewer triangles where nobody comes close
    me = o.data; P = B(coords(me)); F = np.array([p.vertices[:] for p in me.polygons]); keep = P[F][:, :, 2].max(1) > -2.5; F = F[keep]; fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); fn = -fn / (np.linalg.norm(fn, axis=1)[:, None] + 1e-9)      # mirrored axes: turn round
    # loose crumbs go
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    n = len(P); G = coo_matrix((np.ones(len(F) * 2), (np.r_[F[:, 0], F[:, 1]], np.r_[F[:, 1], F[:, 2]])), (n, n)); _, lab = connected_components(G, False); main = np.bincount(lab[F[:, 0]]).argmax(); k = lab[F[:, 0]] == main; F, fn = F[k], fn[k]
    Sh = H.Shape(); vn = np.zeros_like(P); [np.add.at(vn, F[:, j], fn) for j in range(3)]; vn /= np.linalg.norm(vn, axis=1)[:, None] + 1e-9; c, ao, con = paint(P, vn, Sh); C = P[F].mean(1); uv = grain(P, F, fn)
    walk = np.zeros(len(F), bool); up = fn[:, 2] > .8
    for pc in H.PC: walk |= up & (np.hypot(*(C[:, :2] - pc[:2]).T) < 29) & (np.abs(C[:, 2] - pc[2]) < 1.6)
    for w, hw in list(zip(H.WAYS, H.HALF)) + H.SHELF: i, lat, top = Sh.near(C.astype(np.float32), w, hw + 3); ok = np.abs(C[i, 2] - top) < 1.8; walk[i[ok]] |= up[i[ok]]
    nz = H.noise(C * .045 + 5); moss = walk | ((fn[:, 2] > .74 + .16 * H.smooth(70, 190, C[:, 2])) & (nz > -.25 + .55 * H.smooth(90, 210, C[:, 2])))
    a = np.degrees(np.arctan2(C[:, 1], C[:, 0])) % 360; y = C[:, 2]; part = np.where(y < 66, np.array(['Root1', 'Root2', 'Root3', 'Root4', 'Root5'])[np.minimum(((a + 36) % 360 // 72).astype(int), 4)], np.where(y < 128, np.where((a > 100) & (a < 280), 'Trunk2', 'Trunk1'), np.where((a > 90) & (a < 270), 'Limb2', 'Limb1')))
    moss_uv = np.dstack([P[F][:, :, 0], P[F][:, :, 1]]) / 20.; mc = np.clip(.62 + .42 * ao, 0, 1)[:, None] * (1 + .10 * H.noise(P * .03 + 40)[:, None]) * np.array([.96, .95, .93]); tone = 1 + .15 * np.random.default_rng(2).normal(0, .5, len(F)).clip(-1, 1) + .10 * np.clip(fn @ np.array([.55, .5, .65]), -1, 1); FB = F
    [bpy.data.objects.remove(x) for x in list(bpy.data.objects)]; total = 0
    for p in np.unique(part): w = (part == p) & ~moss; x = mesh('Bark_' + p, B(P), FB[w], uv[w], c[FB[w]] * tone[w][:, None, None] / TILE, bark_mat()); total += w.sum(); print(x.name, w.sum(), flush=True)
    for i, s in enumerate((y < 40, y >= 40)): w = moss & s; x = mesh(f'Moss_{i + 1}', B(P), FB[w], moss_uv[w], np.clip(mc[FB[w]], 0, 1), moss_mat()); total += w.sum(); print(x.name, w.sum())
    print('total', total, 'colour', c.mean(0), 'over', (c / TILE > 1).mean()); np.savez(W + '/tree_mesh.npz', P=P, F=F, moss=moss); bpy.ops.wm.save_as_mainfile(filepath=OUT + '/ht_bark.blend')

# ---------------------------------------------------------------- conduits
VCOL = [(52, 208, 188), (54, 206, 200), (58, 204, 214), (66, 202, 228), (78, 200, 240), (92, 192, 250), (112, 180, 255), (134, 168, 255), (154, 160, 255), (174, 156, 255)]
def veins():
    bpy.ops.wm.open_mainfile(filepath=OUT + '/ht_bark.blend'); Sh = H.Shape(); rng = np.random.default_rng(21); [bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.name.startswith('Vein')]
    def settle(p, n=3):
        for _ in range(n): d = Sh.at(p); g = Sh.normal(p); p = p - g * (d * .95)[:, None]
        return p, g
    runs = []                                    # walkers climb the bark: rows start, stop height, radius, phase
    st = [(H.pol(a, R, 0), top, r, 0.) for a, R, top, r in ((56, 156, 150, 1.0), (92, 150, 118, .85), (112, 172, 190, 1.), (150, 166, 128, 1.), (192, 148, 176, .9), (226, 160, 122, 1.), (243, 184, 205, 1.05), (281, 140, 150, .9), (309, 158, 118, .85), (26, 101, 205, 1.05), (334, 101, 160, 1.0))]
    st += [(np.array([38 + 33 * math.cos(rad(b)), 33 * math.sin(rad(b)), 0.]), t, .7, 1.) for b, t in ((66, 34), (100, 36), (128, 38), (160, 30), (200, 34), (232, 38), (262, 34), (294, 36))]
    pos = np.array([s[0] for s in st]) + [0, 0, .6]; info = [dict(pts=[], stop=s[1], r=s[2], heart=s[3], y0=0., ph=rng.uniform(0, 6), side=rng.choice([-1, 1]), on=True, L=0.) for s in st]; step = 2.4
    for it in range(170):
        act = [i for i, w in enumerate(info) if w['on']]
        if not act: break
        p, n = settle(pos[act]); inward = -p * (1, 1, 0) / (np.linalg.norm(p[:, :2], axis=1)[:, None] + 1e-6)
        for j, i in enumerate(act):
            w = info[i]; w['pts'].append(np.r_[p[j], n[j]]); d = np.array([0, 0, 1.]) + inward[j] * (.7 if not w['heart'] else .0); s = np.cross(n[j], [0, 0, 1.]); d = d + s * (.42 * math.sin(w['L'] * .085 + w['ph']) + .30 * math.sin(w['L'] * .23 + w['ph'] * 2) + .12 * w['side']); d -= n[j] * d.dot(n[j]); ln = np.linalg.norm(d)
            if ln < .05 or p[j][2] > w['stop'] or len(w['pts']) > 150: w['on'] = False; continue
            pos[i] = p[j] + d / ln * step; w['L'] += step
            if len(w['pts']) > 9 and rng.random() < .03 and len(info) < 58 and p[j][2] > 8: info.append(dict(pts=[np.r_[p[j], n[j]]], stop=min(w['stop'], p[j][2] + rng.uniform(16, 46)), r=w['r'] * .62, heart=w['heart'], ph=rng.uniform(0, 6), side=-w['side'] * 4, on=True, L=0.)); pos = np.vstack([pos, p[j] + s * step * -w['side'] + d / ln * step * .6])
    runs = [(np.array(w['pts']), w['r'], None) for w in info if len(w['pts']) > 6]
    for li, off, t1, r in ((0, .9, .62, .95), (0, 2.6, .40, .6), (8, 2.2, .60, .95), (8, .7, .42, .6), (16, .8, .60, .95), (16, 2.5, .40, .6)):      # out along three limbs
        S = Sh.limbs[li]; T, N, Bn = H.frames(S); n = int(len(S) * t1); a = off + .5 * np.sin(np.arange(4, n) * .22 + li); side = np.cross(T[4:n], [0, 0, 1.]); side /= np.linalg.norm(side, axis=1)[:, None]; up = np.cross(side, T[4:n]); q = S[4:n, :3] + (side * np.cos(a)[:, None] * -1 + up * np.sin(a)[:, None]) * S[4:n, 3:4] * 1.1; q, g = settle(q, 4); runs.append((np.c_[q, g], r, 'limb'))
    np.savez(W + '/veinruns.npz', n=len(runs), **{f'p{i}': r[0] for i, r in enumerate(runs)}, r=[r[1] for r in runs], k=[r[2] or '' for r in runs]); vein_mesh()
def vein_mesh():
    if 'Bark_Root1' not in bpy.data.objects: bpy.ops.wm.open_mainfile(filepath=OUT + '/ht_bark.blend')
    Sh = H.Shape(); Z = np.load(W + '/veinruns.npz'); runs = [(Z[f'p{i}'], float(Z['r'][i]), str(Z['k'][i]) or None) for i in range(int(Z['n']))]
    V, F, band = [], [], []; VC = []; RV, RF, RU = [], [], []; b0 = 0; walkcut = 0
    for pts, r, kind in runs:
        q = pts.copy()
        for _ in range(5): q[1:-1] = (q[:-2] + 2 * q[1:-1] + q[2:]) / 4          # no kinks
        q = q[::2] if len(q) > 14 else q; p, n = q[:, :3], q[:, 3:]; g_ = Sh.at(p); n = n / np.linalg.norm(n, axis=1)[:, None]; p = p - n * np.clip(g_, -2, 2)[:, None]; m = len(p); t = np.linspace(0, 1, m); rad_ = r * .62 * (1.05 - .55 * t) * (1 + .16 * np.sin(np.arange(m) * 2.2 + r * 40)); rad_[-1] = .12; ok = np.ones(m, bool)      # not across the ground people walk on
        for i, pc in enumerate(H.PC): ok &= ~((np.hypot(*(p[:, :2] - pc[:2]).T) < 23.5) & (np.abs(p[:, 2] - pc[2]) < 2.))
        for w, hw in zip(H.WAYS, H.HALF): i, lat, top = Sh.near(p.astype(np.float32), w, hw + .5); ok[i[np.abs(p[i, 2] - top) < 2.]] = False
        ok &= n[:, 2] < .82; hid = ~ok; p = p - n * (2.6 * hid)[:, None]; ok = np.ones(m, bool); ok[1:-1] = ~(hid[1:-1] & hid[:-2] & hid[2:])      # they dive under moss and paths instead of stopping
        walkcut += (~ok).sum(); tan = np.gradient(p, axis=0); tan /= np.linalg.norm(tan, axis=1)[:, None] + 1e-9; s = np.cross(tan, n); s /= np.linalg.norm(s, axis=1)[:, None] + 1e-9
        for rr, sink, K, VV, FF in ((rad_, .28, 4, V, F), (rad_ * 1.75 + .12, -.80, 5, RV, RF)):
            base = sum(len(v) for v in VV); ang = np.linspace(0, 2 * math.pi, K, endpoint=False) + math.pi / 2; ring = p[:, None] + n[:, None] * ((sink * rr)[:, None, None]) + rr[:, None, None] * (np.cos(ang)[None, :, None] * s[:, None] + np.sin(ang)[None, :, None] * n[:, None]); VV.append(ring.reshape(-1, 3))
            for i in range(m - 1):
                if not (ok[i] and ok[i + 1]): continue
                for k in range(K):
                    if VV is RV and k == 2: continue                  # the underside never shows
                    a, b, c, d = base + i * K + k, base + i * K + (k + 1) % K, base + (i + 1) * K + (k + 1) % K, base + (i + 1) * K + k; FF += [(a, b, c), (a, c, d)]
                    if VV is V: bd = min(9, int(p[i, 2] / 21.)) if kind is None else min(9, 5 + int(t[i] * 5)); band += [bd, bd]; sh = lambda kk: (1., .52, .40, .52)[kk % 4] * (.92 + .08 * math.sin(i * 1.7)); VC += [(sh(k), sh(k + 1), sh(k + 1)), (sh(k), sh(k + 1), sh(k))]
                    else: RU += [[(k / 5, i * .3), ((k + 1) / 5, i * .3), ((k + 1) / 5, i * .3 + .3)], [(k / 5, i * .3), ((k + 1) / 5, i * .3 + .3), (k / 5, i * .3 + .3)]]
    V = np.vstack(V); F = np.array(F); band = np.array(band)
    def outward(V, F):                           # face the way the centre of the ring does not
        return F
    for b in range(10):
        w = band == b
        if w.any():
            col = np.array(VC)[w][:, :, None] * np.ones(3)      # shade only: the game gives the colour
            mesh(f'Vein{b + 1:02d}', B(V), F[w], np.zeros((w.sum(), 3, 2)), col, tex_mat('HomeVein', None, True, 1.6)); print(f'Vein{b + 1:02d}', w.sum())
    RV = np.vstack(RV); RF = np.array(RF); c = np.ones((len(RF), 3, 3)) * np.array([.34, .25, .20]) / TILE; mesh('VeinBark', B(RV), RF, np.array(RU), c, bark_mat()); print('VeinBark', len(RF), 'runs', len(runs), 'cut', walkcut)
    for o in bpy.data.objects:                   # orientation
        if o.name.startswith('Vein'): activate(o); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.mesh.normals_make_consistent(inside=False); bpy.ops.object.mode_set(mode='OBJECT')
    np.savez(W + '/veins.npz', V=V); bpy.ops.wm.save_as_mainfile(filepath=OUT + '/ht_veins.blend')
if __name__ == '__main__':
    import hometree as M
    if sys.argv[1] in ('leaves', 'pack', 'data', 'shots'): import hometree2 as M
    getattr(M, sys.argv[1])()
