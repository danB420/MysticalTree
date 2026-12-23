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
