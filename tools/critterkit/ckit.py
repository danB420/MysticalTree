"""Critter kit: hand-placed low-poly parts -> one skinned mesh with a painted atlas.
Space: +X right, +Y forward, +Z up, 1 unit = 1 stud, feet on z = 0 (Roblox: x, z, -y)."""
import math
import numpy as np

A = lambda *a: np.array(a, float)
nz = lambda a: a / (np.linalg.norm(a, axis=-1, keepdims=True) + 1e-9)
MIR = A(-1, 1, 1)


def hexc(h):
    return A(*[int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255


def ramp(s):
    """'dark mid light' hex triple"""
    return np.array([hexc(h) for h in s.split()])


def orient(V, F, c=None):
    """faces of a roughly convex part point away from its centre"""
    c = V.mean(0) if c is None else A(*c)
    T = V[F]
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
    bad = (n * (T.mean(1) - c)).sum(1) < 0
    F = F.copy()
    F[bad] = F[bad][:, ::-1]
    return F


def loft(rows, sides=8, jit=.0, seed=0, phase=.5, cap=(.25, .25), shape=None, mirror_sym=False):
    """rows: x,y,z, half width, half depth[, roll of the ring normal given by the path]. Rings follow the path; width stays along X.
    shape(i, a) may scale the radius of ring i at angle a (0 = +X, 90 = up/front side)."""
    P = np.array(rows, float)
    C = P[:, :3]
    T = nz(np.gradient(C, axis=0))
    rng = np.random.default_rng(seed)
    V, F = [], []
    n = len(P)
    ph = [phase + (0 if mirror_sym else .5 * (i % 2)) for i in range(n)]
    for i in range(n):
        r = nz(A(1, 0, 0) - T[i] * T[i][0])
        u = np.cross(r, T[i])
        for k in range(sides):
            a = 2 * math.pi * (k + ph[i]) / sides
            s = 1 + (0 if mirror_sym else rng.normal(0, jit))
            if shape:
                s *= shape(i, a)
            V.append(C[i] + (r * math.cos(a) * P[i, 3] + u * math.sin(a) * P[i, 4]) * s)
    for i in range(n - 1):
        for k in range(sides):
            a, b = i * sides + k, i * sides + (k + 1) % sides
            c, d = a + sides, b + sides
            if mirror_sym:
                mid = math.cos(2 * math.pi * (k + .5 + phase) / sides) > 0
                q = (i % 2 == 0) ^ mid
            else:
                q = i % 2 == 0
            F += [(a, b, c), (b, d, c)] if q else [(a, b, d), (a, d, c)]
    if not mirror_sym:  # staggered rings: always cut the short way
        F = []
        for i in range(n - 1):
            for k in range(sides):
                a, b = i * sides + k, i * sides + (k + 1) % sides
                c, d = a + sides, b + sides
                if np.linalg.norm(V[a] - V[d]) < np.linalg.norm(V[b] - V[c]):
                    F += [(a, b, d), (a, d, c)]
                else:
                    F += [(a, b, c), (b, d, c)]
    m = len(V)
    V.append(C[0] - T[0] * cap[0])
    V.append(C[-1] + T[-1] * cap[1])
    for k in range(sides):
        q = (n - 1) * sides
        F += [(m, (k + 1) % sides, k), (m + 1, q + k, q + (k + 1) % sides)]
    V, F = np.array(V), np.array(F)
    # outward: test against the nearest path point
    c = V[F].mean(1)
    near = C[np.linalg.norm(c[:, None] - C[None], axis=2).argmin(1)]
    X = V[F]
    bad = (np.cross(X[:, 1] - X[:, 0], X[:, 2] - X[:, 0]) * (c - near)).sum(1) < 0
    if bad.mean() > .5:
        F = F[:, ::-1]
    return V, F


def hull(P):
    from scipy.spatial import ConvexHull
    P = np.array(P, float)
    F = ConvexHull(P).simplices
    u, i = np.unique(F, return_inverse=True)
    V = P[u]
    F = i.reshape(-1, 3)
    return V, orient(V, F)


def spike(base, tip, ridge=None):
    """pointed wedge: base polygon (sunk in the body) -> tip; ridge = optional extra point that lifts its outer face"""
    P = [*base, tip] + ([ridge] if ridge is not None else [])
    return hull(P)


def lock(a, b, n, w, th, bow=.12, wide=.4):
    """fur lock: leaf shaped, ridged shard from a to b; n = side it shows"""
    a, b = A(*a), A(*b)
    d = b - a
    L = np.linalg.norm(d)
    d = d / L
    n = A(*n)
    n = nz(n - d * n.dot(d))
    s = np.cross(d, n)
    m = a + d * L * wide + n * bow * L
    V = np.array([a + s * w * .7, a - s * w * .7, a + n * th * .8, m + s * w, m - s * w, m + n * th, b,
                  a - n * th * .6, m - n * th * .7])
    F = np.array([(0, 2, 5), (0, 5, 3), (2, 1, 4), (2, 4, 5), (3, 5, 6), (5, 4, 6), (0, 3, 8), (0, 8, 7), (1, 7, 8), (1, 8, 4),
                  (3, 6, 8), (8, 6, 4), (0, 7, 2), (7, 1, 2)])
    return V, orient(V, F, a + d * L * .35)


def cage(pts, faces):
    """right half by hand, mirrored over x; every edge must close. pts name -> xyz; faces 'a b c|a b c d'"""
    vm, V, F = {}, [], []

    def vert(k, s):
        key = (k, s if abs(pts[k][0]) > 1e-6 else 0)
        if key not in vm:
            vm[key] = len(V)
            V.append(A(*pts[k]) * A(s if key[1] else 1, 1, 1))
        return vm[key]
    for s in (1, -1):
        for f in faces.split('|'):
            q = [vert(k, s) for k in f.split()][::s]
            if len(q) == 4 and np.linalg.norm(V[q[0]] - V[q[2]]) > np.linalg.norm(V[q[1]] - V[q[3]]):
                q = q[1:] + q[:1]
            F += [(q[0], q[i], q[i + 1]) for i in range(1, len(q) - 1)]
    E = {}
    for t in F:
        for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])):
            E[(a, b)] = E.get((a, b), 0) + 1
    inv = {v: k for k, v in vm.items()}
    bad = [(inv[a], inv[b]) for (a, b), c in E.items() if E.get((b, a), 0) != c]
    if bad:
        raise SystemExit(f'open or flipped cage edges: {bad}')
    V, F = np.array(V), np.array(F)
    T = V[F]
    if (np.cross(T[:, 0], T[:, 1]) * T[:, 2]).sum() < 0:
        F = F[:, ::-1]
    return V, F


class Body:
    """collects parts; bones = candidate bones for the weights ('*' at the end = side letter L/R)"""

    def __init__(self):
        self.parts = []

    def add(self, name, VF, tag, bones, mirror=False, power=5, boost=1.):
        V, F = VF
        self.parts.append(dict(name=name, V=V, F=F, tag=tag, bones=[b.replace('*', 'R') for b in bones], power=power, boost=boost))
        if mirror:
            self.parts.append(dict(name=name + '_L', V=V * MIR, F=F[:, ::-1], tag=tag, bones=[b.replace('*', 'L') for b in bones],
                                   power=power, boost=boost))

    def join(self, segs):
        """-> V, F, face tag, weights (n, 4), bone index (n, 4), uv boost per face, part id per face"""
        names = list(segs)
        V, F, T, W, B, U, I = [], [], [], [], [], [], []
        n = 0
        for i, p in enumerate(self.parts):
            v = p['V']
            D = []
            for b in p['bones']:
                a, c = segs[b]
                d = c - a
                t = np.clip((v - a) @ d / (d @ d + 1e-9), 0, 1)
                D.append(np.linalg.norm(v - a - t[:, None] * d, axis=1))
            w = 1 / (np.array(D).T + .03)**p['power']
            w /= w.sum(1, keepdims=True)
            o = np.argsort(-w, axis=1)[:, :4]
            ww = np.take_along_axis(w, o, 1)
            ww[ww < .04] = 0
            ww /= ww.sum(1, keepdims=True)
            idx = np.array([names.index(b) for b in p['bones']])[o]
            pad = 4 - ww.shape[1]
            if pad > 0:
                ww = np.pad(ww, ((0, 0), (0, pad)))
                idx = np.pad(idx, ((0, 0), (0, pad)))
            V.append(v)
            F.append(p['F'] + n)
            T.append(np.full(len(p['F']), p['tag']))
            W.append(ww)
            B.append(idx)
            U.append(np.full(len(p['F']), p['boost']))
            I.append(np.full(len(p['F']), i))
            n += len(v)
        return map(np.concatenate, (V, F, T, W, B, U, I))


def vnoise(p, s, seed=0):
    q = p / s + seed * 17.3
    i = np.floor(q).astype(int)
    f = q - i
    f = f * f * (3 - 2 * f)
    r = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                h = (np.sin((i[..., 0] + dx) * 127.1 + (i[..., 1] + dy) * 311.7 + (i[..., 2] + dz) * 74.7 + seed) * 43758.5453) % 1
                r = r + h * np.where(dx, f[..., 0], 1 - f[..., 0]) * np.where(dy, f[..., 1], 1 - f[..., 1]) * np.where(dz, f[..., 2], 1 - f[..., 2])
    return r


saw = lambda x: 2 * np.abs(x - np.floor(x) - .5)


def unwrap(V, F, boost, size):
    """angle based islands from Blender, scaled by the boost of their part and packed. -> uv (faces, 3, 2)"""
    import bpy
    bpy.ops.wm.read_factory_settings(use_empty=True)
    me = bpy.data.meshes.new('u')
    me.from_pydata(V.tolist(), [], F.tolist())
    o = bpy.data.objects.new('u', me)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(50), island_margin=.003, area_weight=.3)
    bpy.ops.object.mode_set(mode='OBJECT')
    u = np.empty(len(me.loops) * 2, 'f')
    me.uv_layers.active.data.foreach_get('uv', u)
    u = (u.reshape(-1, 3, 2) * boost[:, None, None]).astype('f')
    me.uv_layers.active.data.foreach_set('uv', u.reshape(-1))
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(margin=4 / size, rotate=True)
    bpy.ops.object.mode_set(mode='OBJECT')
    u = np.empty(len(me.loops) * 2, 'f')
    me.uv_layers.active.data.foreach_get('uv', u)
    return u.reshape(-1, 3, 2)


def occlusion(V, F, rays=64, reach=1.6, skip=None):
    """ambient light per face corner (0 dark .. 1 open), the ground counts too"""
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    keep = np.arange(len(F)) if skip is None else np.where(~skip)[0]
    G = 40.
    tree = BVHTree.FromPolygons([*V.tolist(), (-G, -G, 0), (G, -G, 0), (G, G, 0), (-G, G, 0)],
                                [*F[keep].tolist(), [len(V), len(V) + 1, len(V) + 2, len(V) + 3]])
    rng = np.random.default_rng(3)
    D = nz(rng.normal(size=(rays, 3)))
    T = V[F]
    N = nz(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]))
    out = np.ones((len(F), 3))
    for i in range(len(F)):
        c = T[i].mean(0)
        d = D * np.where(D @ N[i] < 0, -1, 1)[:, None]
        w = d @ N[i]
        for k in range(3):
            o = Vector(T[i, k] * .82 + c * .18 + N[i] * .02)
            hit = 0
            for r in range(rays):
                h = tree.ray_cast(o, Vector(d[r]), reach)
                if h[0] is not None:
                    hit += w[r] * (1 - h[3] / reach)
            out[i, k] = 1 - hit / w.sum()
    return out


def raster(uv, S, pad):
    fid = np.full((S, S), -1, int)
    bc = np.zeros((S, S, 3), 'f')
    best = np.full((S, S), 1e9, 'f')
    for i, t in enumerate(uv * S):
        x0, y0 = np.maximum(np.floor(t.min(0) - pad), 0).astype(int)
        x1, y1 = np.minimum(np.ceil(t.max(0) + pad), S - 1).astype(int)
        X, Y = np.meshgrid(np.arange(x0, x1 + 1) + .5, np.arange(y0, y1 + 1) + .5)
        a, b, c = t
        D = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(D) < 1e-9:
            continue
        w1 = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / D
        w2 = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / D
        w0 = 1 - w1 - w2
        hs = [abs(D) / (np.linalg.norm(e) + 1e-9) for e in (c - b, a - c, b - a)]
        out = np.maximum(np.maximum(np.maximum(-w0 * hs[0], -w1 * hs[1]), -w2 * hs[2]), 0)
        s = (slice(y0, y1 + 1), slice(x0, x1 + 1))
        m = (out < pad) & (out < best[s])
        best[s][m] = out[m]
        fid[s][m] = i
        bc[s][m] = np.stack([w0, w1, w2], -1)[m]
    return fid, bc


def paint(V, F, tag, uv, occ, colour, path, size=1024, ss=2, seed=1):
    """colour(P, N, tag) -> ramps (n, 3, 3), flat (n,). Every facet gets its own tone, with a soft gradient from the baked shade."""
    from PIL import Image
    S = size * ss
    fid, bc = raster(uv, S, 4 * ss)
    m = fid >= 0
    f, B = fid[m], np.clip(bc[m], -.3, 1.3)
    T = V[F]
    N = nz(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]))
    c = T.mean(1) * A(1, 1, 1)
    key = np.round(np.c_[np.abs(c[:, 0]), c[:, 1:]] * 200).astype(int)  # mirrored facets share their tone
    _, k = np.unique(key, axis=0, return_inverse=True)
    jit = np.random.default_rng(seed).normal(0, .10, k.max() + 1)[k.reshape(-1)]
    C = np.empty((len(f), 3), 'f')
    for a in range(0, len(f), 500000):
        g, b = f[a:a + 500000], B[a:a + 500000]
        P = (T[g] * b[..., None]).sum(1)
        rmp, flat = colour(P, N[g], tag[g])
        o = np.clip((occ[g] * b).sum(1), 0, 1)
        t = .50 + .20 * N[g][:, 2] + .06 * N[g][:, 1] + jit[g] - .55 * (1 - o) + .05 * (vnoise(P, .5, 3) - .5)
        t = np.clip(t, 0, 1)[:, None]
        col = np.where(t < .5, rmp[:, 0] + (rmp[:, 1] - rmp[:, 0]) * t * 2, rmp[:, 1] + (rmp[:, 2] - rmp[:, 1]) * (t * 2 - 1))
        C[a:a + 500000] = np.where(flat[:, None] > 0, rmp[:, 1], col)
    im = np.zeros((S, S, 3), 'f')
    im[m] = C
    im[~m] = C.mean(0)
    im = im.reshape(size, ss, size, ss, 3).mean((1, 3))
    Image.fromarray((np.clip(im, 0, 1) * 255).astype('uint8')[::-1]).save(path)
