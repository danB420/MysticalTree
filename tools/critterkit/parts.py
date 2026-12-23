"""Shared pieces for the creatures after the Foxcat: eyes with lids, cupped ears, paws, claws, leaves, skeleton mirroring."""
from ckit import *

FUR, CREAM, DARK, EARIN, NOSE, EYE, LID, LASH, MOUTH, TONGUE, EARSH, EARRIM, HEAD, PAW, CLOTH, GOLD, GEM, LEAF, WOOD, HORN, STAR, HOOF, FEATH, BEAK, TAIL, HAT, SKIN, TRIM, EXTRA = range(29)
flat3 = lambda h: np.repeat(hexc(h)[None], 3, 0)


def skeleton(BONES):
    """right side by hand ('*'), left side mirrored; parents first"""
    out = []
    for n, p, a, b in BONES:
        for s in ('R', 'L') if '*' in n else ('',):
            k = A(-1, 1, 1) if s == 'L' else A(1, 1, 1)
            out.append((n.replace('*', s), p and p.replace('*', s), A(*a) * k, A(*b) * k))
    done, res = set(), []
    while len(res) < len(out):
        n0 = len(res)
        for b in out:
            if b[0] not in done and (b[1] is None or b[1] in done):
                res.append(b)
                done.add(b[0])
        assert len(res) > n0, 'bone without parent'
    return res


class Eye:
    """an eye plate: centre c, u = inner to outer corner, n = where it looks; w = half width, up/lo = half heights"""

    def __init__(s, c, u, n, w, up, lo, tilt=.0, flat=.85):
        s.c, s.u = A(*c), nz(A(*u))
        n = A(*n)
        s.n = nz(n - s.u * n.dot(s.u))
        s.v = np.cross(s.n, s.u)
        s.v = s.v * np.sign(s.v[2])
        s.w, s.up, s.lo, s.tilt, s.flat = w, up, lo, tilt, flat

    def p(s, u, v, out=0.):
        return s.c + s.u * u + s.v * v + s.n * out

    def uv(s, P):
        Q = np.stack([np.abs(P[:, 0]), P[:, 1], P[:, 2]], -1) - s.c
        return Q @ s.u, Q @ s.v, Q @ s.n

    def rim(s, k=1., n=16):
        out = []
        for i in range(n):
            a = 2 * math.pi * i / n
            c, q = math.cos(a), math.sin(a)
            u = s.w * c * k
            out.append((u, (s.up if q > 0 else s.lo) * k * np.sign(q) * abs(q)**s.flat + s.tilt * u))
        return out

    def disc(s, out=.015, dome=.05, k=1.):
        pts = s.rim(k)
        n = len(pts)
        V = np.array([s.p(u, v, out) for u, v in pts] + [s.p(u * .5, v * .5, out + dome) for u, v in pts] + [s.p(0, 0, out + dome * 1.15)])
        F = []
        for i in range(n):
            j = (i + 1) % n
            F += [(i, j, n + j), (i, n + j, n + i), (n + i, n + j, 2 * n)]
        F = np.array(F)
        if np.cross(V[F[0][1]] - V[F[0][0]], V[F[0][2]] - V[F[0][0]]) @ s.n < 0:
            F = F[:, ::-1]
        return V, F

    def add(s, B, lash=.09, tail=.12, slide=.25, dome=.05, boost=3., bone='Head'):
        """eye, a lid that waits inside the head (bone Lid slides it out by +y slide), upper lash line"""
        V, F = s.disc(dome=dome)
        B.add('Eye', (V, F), EYE, [bone], True, boost=boost)
        B.add('Lid', (V + s.n * .022 - A(0, slide, 0), F), LID, ['Lid'], True)
        if not lash:
            return
        N = 7
        arc, th = [], []
        for i in range(N):
            a = math.pi * (1 - (i / (N - 1)) * .94)
            u = s.w * math.cos(a) * 1.04
            arc.append((u, s.up * 1.02 * abs(math.sin(a))**s.flat + s.tilt * u))
            th.append(lash * math.sin(math.pi * (.12 + .80 * i / (N - 1)))**.7)
        arc[-1] = (s.w + tail, arc[-1][1] + tail * .5)
        th[0], th[-1] = .015, 0
        L, LF = [], []
        for (u, v), t in zip(arc, th):
            L += [s.p(u, v - t * .7, .03), s.p(u, v + t * .5, .02), s.p(u, v, .03 + lash * .6)]
        for i in range(N - 1):
            a, b = i * 3, i * 3 + 3
            LF += [(a, b, b + 2), (a, b + 2, a + 2), (a + 2, b + 2, b + 1), (a + 2, b + 1, a + 1)]
        L, LF = np.array(L), np.array(LF)
        nn = np.cross(L[LF[:, 1]] - L[LF[:, 0]], L[LF[:, 2]] - L[LF[:, 0]])
        LF[nn @ s.n < 0] = LF[nn @ s.n < 0][:, ::-1]
        B.add('Lash', (L, LF), LASH, [bone], True)

    def paint(s, P, tag, out, fl, iris=('4a322a', '1d1412'), pupil=.62, white='5a3c30', hl=.17, size=1., px=0., py=0.):
        """iris (light at the bottom), pupil, one highlight, all with hard edges"""
        e = tag == EYE
        u, v, _ = s.uv(P)
        v = v - s.tilt * u
        iu, iv = (u - px) / (s.w * .94 * size), np.where(v > 0, v / (s.up * .98 * size), v / (s.lo * .94 * size)) - py
        r = iu**2 + iv**2
        out[e] = flat3(white)
        g = np.clip((iv + .8) / 1.3, 0, 1)[:, None]
        ic = hexc(iris[0]) * (1 - g) + hexc(iris[1]) * g
        k = e & (r < 1)
        out[k] = np.repeat(ic[k][:, None], 3, 1)
        out[e & (r < pupil**2)] = flat3('120c0c')
        out[e & (((u - px + s.w * .28) / (s.w * hl))**2 + ((v - s.up * .42) / (s.w * hl * 1.15))**2 < 1)] = flat3('fff6ea')
        out[e & (((u - px - s.w * .30) / (s.w * hl * .5))**2 + ((v + s.lo * .42) / (s.w * hl * .5))**2 < 1)] = flat3('9a7a6c')
        fl[e] = 1


def ear(B, a, b, face, prof, depth, bones, rim=.24, bow=0., curl=0., boost=1.2, mirror=True, sink=.55):
    """cupped leaf: prof rows (t, half width outer, half width inner side). bow bends it along `face`, curl sweeps it sideways"""
    a, b = A(*a), A(*b)
    d = b - a
    L = np.linalg.norm(d)
    d = d / L
    f = A(*face)
    f = nz(f - d * f.dot(d))
    s = np.cross(d, f)
    s = s * np.sign(s[0])                       # s points outwards (+x)
    V, F, K = [], [], []
    m = len(prof)
    for t, wo, wi in prof:
        c = a + d * L * t + f * bow * 4 * t * (1 - t) + s * curl * 4 * t * (1 - t)
        dd = depth * min(1, (wo + wi) / max(p[1] + p[2] for p in prof) + .1)
        q = c + s * (wo - wi) / 2
        V += [c + s * wo, c + s * wo * (1 - rim) - f * .02, q - f * dd * sink, c - s * wi * (1 - rim) - f * .02, c - s * wi, q - f * dd]
    tip = len(V)
    V.append(b)
    for i in range(m):
        o = i * 6
        n = [o + 6 + k for k in range(6)] if i < m - 1 else [tip] * 6
        for k, j, g in ((0, 1, EARRIM), (1, 2, EARIN), (2, 3, EARIN), (3, 4, EARRIM), (4, 5, EARSH), (5, 0, EARSH)):
            F.append((o + k, o + j, n[j]))
            K.append(g)
            if i < m - 1:
                F.append((o + k, n[j], n[k]))
                K.append(g)
    V, F, K = np.array(V), np.array(F), np.array(K)
    T = V[F]
    q = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]) @ f
    bad = np.where(K == EARSH, q > 0, q < 0)
    F[bad] = F[bad][:, ::-1]
    for g in (EARSH, EARRIM, EARIN):
        B.add('Ear', (V, F[K == g]), g, bones, mirror, boost=boost)


def paw(B, c, w, l, h, bones, tag=PAW, toes=3, heel=.8, mirror=True):
    """rounded faceted paw: c = under the toe joint; w half width, l toe length, h height; bones (foot, toe)"""
    cx, cy = c
    B.add('Paw', hull([(cx + x * w, cy + y, z * h) for x, y, z in ((-.80, -heel * l, .02), (.80, -heel * l, .02), (-1, .30 * l, .02), (1, .30 * l, .02), (-.70, -heel * l * .9, .85), (.70, -heel * l * .9, .85),
                                                                    (-.74, .20 * l, 1.), (.74, .20 * l, 1.), (0, -heel * l * 1.12, .45))]), tag, list(bones), mirror, power=3)
    ds = (-.60, 0, .60) if toes == 3 else (-.48, .48)
    k = .37 if toes == 3 else .52
    for dx in ds:
        q = l * (1.0 if dx == 0 or toes == 2 else .86)
        B.add('Toe', hull([(cx + dx * w * (1 + .10 * y) + x * w * k, cy + y * q, z * h) for x, y, z in ((-1, 0, .04), (1, 0, .04), (-1.1, .68, .04), (1.1, .68, .04), (-.5, .97, .04), (.5, .97, .04), (0, 1.02, .30),
                                                                                                          (-1.1, .68, .42), (1.1, .68, .42), (-.7, .66, .78), (.7, .66, .78), (-.9, .1, .98), (.9, .1, .98))]), tag, [bones[1]], mirror)


def leaf(a, b, n, w, th=.05, bow=.08, wide=.42):
    return lock(a, b, n, w, th, bow, wide)


GLOW = 29                                        # faces of this tag become a mesh of their own (Neon in the game)


def curve(pts, n):
    """n points (rows of any width) on a smooth line through pts"""
    from scipy.interpolate import CubicSpline
    P = np.array(pts, float)
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P[:, :3], axis=0), axis=1))]
    return CubicSpline(d / d[-1], P)(np.linspace(0, 1, n))


def ribbon(pts, face, n=9, ridge=.35, cup=0.):
    """flat flowing fin: pts rows (x, y, z, half width, half thickness); face = the way its broad side looks. Closed, with a ridge on both sides"""
    R = curve(pts, n)
    C = R[:, :3]
    T = nz(np.gradient(C, axis=0))
    V, F = [], []
    for i in range(n):
        f = A(*face)
        f = nz(f - T[i] * f.dot(T[i]))
        s = np.cross(T[i], f)
        w, h = max(R[i, 3], .012), max(R[i, 4], .008)
        V += [C[i] + s * w - f * cup * w, C[i] + s * w * ridge + f * h, C[i] - s * w * ridge * .4 + f * h * .8, C[i] - s * w - f * cup * w, C[i] - s * w * ridge * .2 - f * h]
    m = 5
    for i in range(n - 1):
        for k in range(m):
            a, b = i * m + k, i * m + (k + 1) % m
            F += [(a, b, b + m), (a, b + m, a + m)]
    for k in range(1, m - 1):
        F += [(0, k, k + 1), ((n - 1) * m, (n - 1) * m + k + 1, (n - 1) * m + k)]
    V, F = np.array(V), np.array(F)
    c = V[F].mean(1)
    X = V[F]
    i = np.minimum(F.min(1) // m, n - 2)
    near = (C[i] + C[i + 1]) / 2
    bad = (np.cross(X[:, 1] - X[:, 0], X[:, 2] - X[:, 0]) * (c - near)).sum(1) < 0
    if bad.mean() > .5:
        F = F[:, ::-1]
    return V, F


def decal(under, strokes, at, u, v, w=.08, out=.03, step=.18, closed=False):
    """glowing lines laid on a surface. under = (V, F) of the part(s) below; strokes = lists of 2D points on the plane at + u * a + v * b,
    thrown on the surface along -(u x v). Every stroke becomes a thin raised strip that follows the facets."""
    import bpy  # noqa: F401 (brings mathutils)
    from mathutils.bvhtree import BVHTree
    from mathutils import Vector
    UV, UF = under
    tree = BVHTree.FromPolygons(UV.tolist(), UF.tolist())
    at, u, v = A(*at), nz(A(*u)), A(*v)
    v = nz(v - u * v.dot(u))
    n = np.cross(u, v)
    VV, FF = [], []

    def drop(q):
        p = at + u * q[0] + v * q[1]
        h = tree.ray_cast(Vector(p + n * 6), Vector(-n), 30)
        if h[0] is None:
            h = tree.find_nearest(Vector(p))
        return np.array(h[0]), nz(np.array(h[1]) * (1 if np.array(h[1]) @ n > 0 else -1))
    for st in strokes:
        ww = w
        if isinstance(st, tuple):
            st, ww = st
        S = np.array(st, float)
        Q = [S[0]]
        for a, b in zip(S[:-1], S[1:]):
            k = max(1, int(np.ceil(np.linalg.norm(b - a) / step)))
            Q += [a + (b - a) * (j + 1) / k for j in range(k)]
        Q = np.array(Q)
        loop = np.linalg.norm(S[0] - S[-1]) < 1e-6
        T = np.gradient(Q, axis=0)
        # mitred corners
        N = []
        for i in range(len(Q)):
            a = Q[i] - Q[i - 1] if i else (Q[0] - Q[-2] if loop else Q[1] - Q[0])
            b = Q[i + 1] - Q[i] if i < len(Q) - 1 else (Q[1] - Q[0] if loop else Q[-1] - Q[-2])
            a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
            t = (a + b) / (np.linalg.norm(a + b) + 1e-9)
            m = A(-t[1], t[0])
            N.append(m / max(.45, abs(m @ A(-a[1], a[0]))))
        o = len(VV)
        for i, q in enumerate(Q):
            taper = 1 if loop else min(1, .35 + 1.3 * min(i, len(Q) - 1 - i) / max(1, len(Q) - 1) * 2)
            for s in (-1, 0, 1):
                p, nn = drop(q + N[i] * ww * s * taper)
                VV.append(p + nn * (out * (1.5 if s == 0 else .55)))
        for i in range(len(Q) - 1):
            for k in (0, 1):
                a = o + i * 3 + k
                FF += [(a, a + 1, a + 4), (a, a + 4, a + 3)]
    VV, FF = np.array(VV), np.array(FF)
    X = VV[FF]
    q = np.cross(X[:, 1] - X[:, 0], X[:, 2] - X[:, 0]) @ n
    FF[q < 0] = FF[q < 0][:, ::-1]
    return VV, FF


def merged(B, *names):
    """V, F of all parts with these names (for decals)"""
    V, F, n = [], [], 0
    for p in B.parts:
        if p['name'] in names:
            V.append(p['V'])
            F.append(p['F'] + n)
            n += len(p['V'])
    return np.concatenate(V), np.concatenate(F)


def near_line(a, b, pts, w):
    """which points (a, b) lie within w of a polyline"""
    P = np.array(pts, float)
    d = np.full(len(a), 1e9)
    for p, q in zip(P[:-1], P[1:]):
        e = q - p
        t = np.clip(((a - p[0]) * e[0] + (b - p[1]) * e[1]) / (e @ e + 1e-9), 0, 1)
        d = np.minimum(d, np.hypot(a - p[0] - t * e[0], b - p[1] - t * e[1]))
    return d < w
