"""The Home Tree as one signed distance field (owner's brief 2026-12-23, docs/HUB_DESIGN.md): broad folded trunk, wrapping
mossy terraces that are the player plots, root ways, heart hollow, low wide limbs. Design axes: columns (x, z, y) in studs with
y up and z as in Roblox; angle a: x = cos, z = sin. sdf(points) is evaluated on a grid (build) or at loose points (Shape.at)."""
import numpy as np, math
rad = math.radians
_r = np.random.default_rng(77); _P = np.tile(_r.permutation(256), 3); _G = _r.normal(size=(256, 3)); _G /= np.linalg.norm(_G, axis=1)[:, None]
def noise(p):
    """gradient noise, about -1..1"""
    p = np.asarray(p, np.float32); i = np.floor(p).astype(int); f = p - i; i &= 255; u = f * f * f * (f * (f * 6 - 15) + 10); out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                g = _G[_P[_P[_P[i[..., 0] + dx] + i[..., 1] + dy] + i[..., 2] + dz]]; d = f - (dx, dy, dz)
                w = (u[..., 0] if dx else 1 - u[..., 0]) * (u[..., 1] if dy else 1 - u[..., 1]) * (u[..., 2] if dz else 1 - u[..., 2]); out = out + w * (g * d).sum(-1)
    return out * 1.6
def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def pol(a, r, y): return np.array([r * math.cos(rad(a)), r * math.sin(rad(a)), y], float)
def catmull(P, step):
    """smooth curve through the rows of P (any number of columns)"""
    P = np.asarray(P, float); Q = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]]); out = []
    for i in range(len(P) - 1):
        a, b, c, d = Q[i:i + 4]; n = max(2, int(np.linalg.norm(c[:3] - b[:3]) / step))
        for t in np.arange(n) / n: out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [P[-1]])

# ---------------------------------------------------------------- layout
PLOTS = [(42, 122, 9), (97, 118, 21), (152, 96, 34), (207, 106, 47), (262, 104, 60), (318, 122, 13)]
PC = [pol(*p) for p in PLOTS]; PLOT_R = 22.5
def _way(pts):                                  # rows x, z, y
    return catmull(pts, 1.5)
def _join(i, j, mids):
    """from plot i to plot j: level while on a plot, one even slope between the rims"""
    p = catmull([PC[i][:2].tolist() + [0]] + [[*m, 0] for m in mids] + [PC[j][:2].tolist() + [0]], 1.5); R = 21.
    di = np.hypot(*(p[:, :2] - PC[i][:2]).T); dj = np.hypot(*(p[:, :2] - PC[j][:2]).T); L = np.r_[0, np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))]
    a, b = L[di <= R].max(), L[dj <= R].min(); t = np.clip((L - a) / (b - a), 0, 1); p[:, 2] = PC[i][2] + (PC[j][2] - PC[i][2]) * t; return p
def _ground(i, start, mid):
    p = catmull([[*start, 0], [*mid, 0], [*PC[i][:2], 0]], 1.5); di = np.hypot(*(p[:, :2] - PC[i][:2]).T); L = np.r_[0, np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))]
    b = L[di <= 21].min(); p[:, 2] = PC[i][2] * np.clip(L / b, 0, 1); return p
xz = lambda a, r: pol(a, r, 0)[:2]
WAYS = [_ground(0, xz(20.5, 156), xz(27, 144)), _join(0, 1, [xz(69, 107)]), _join(1, 2, [xz(126, 98)]), _join(2, 3, [xz(180, 93)]), _join(3, 4, [xz(234, 95)]),
        _join(4, 5, [xz(273, 131), xz(283, 146), xz(294, 150), xz(305, 143)]), _ground(5, xz(339, 164), xz(333, 150))]
HALF = [7.6, 7.4, 7.2, 7.2, 7.2, 6.6, 7.6]
def axis(y): t = np.asarray(y) / 200.; return -5 * np.sin(t * 2.4) - 7 * t * t, 7 * np.sin(t * 2.2)
def girth(y): y = np.asarray(y); return 47 + 48 * np.exp(-np.maximum(y, -8) / 36) - 7 * smooth(90, 175, y) + 3 * smooth(140, 170, y) - 24 * smooth(150, 206, y)
RIDGE = np.cumsum([0, .62, .44, .70, .50, .58, .40, .66, .47, .60, .52]); RIDGE = RIDGE * 2 * np.pi / (RIDGE[-1] + .48)     # crease angles of the folds
def folds(a, y):
    """depth of the bark folds: broad planes meeting in creases, slowly turning round the trunk"""
    q = (a + .0052 * y + .10 * np.sin(y * .021 + 1.3 * np.sin(a)) ) % (2 * np.pi); e = np.r_[RIDGE, 2 * np.pi]; k = np.clip(np.searchsorted(e, q, 'right') - 1, 0, len(RIDGE) - 1)
    w = e[k + 1] - e[k]; t = np.clip((q - e[k]) / w, 0, 1); peak = .35 + .3 * ((k * 7) % 5) / 4; tri = np.where(t < peak, t / peak, (1 - t) / (1 - peak)); big = np.minimum(tri * 1.5, 1) ** .8
    t2 = (q * 23 / (2 * np.pi) + .8 * np.sin(y * .03 + k)) % 1; small = 1 - np.abs(2 * t2 - 1); return big * w / .57 - .62, small - .5
def _shelf(a0, a1, y0, y1, out):                # ledges that wrap the trunk; nobody needs to reach them
    A = np.linspace(a0, a1, 9); Y = np.linspace(y0, y1, 9); return catmull([[*(np.array(axis(y)) + xz(a, float(girth(y)) + out)), y] for a, y in zip(A, Y)], 2.)
SHELF = [(_shelf(-44, 30, 51, 58, 9), 12), (_shelf(8, 84, 76, 69, 6), 11), (_shelf(-86, -14, 88, 77, 7), 11), (_shelf(96, 176, 71, 80, 4), 10), (_shelf(168, 226, 93, 86, 5), 10), (_shelf(20, 74, 48, 41, 5), 8), (_shelf(282, 312, 47, 43, 5), 9)]
def limbs():
    """rows x, z, y, radius; and where the leaves go"""
    L, tips = [], []; rng = np.random.default_rng(11)
    # angle, height at the trunk, reach, end height, radius, belly (sag before it rises), sweep in degrees
    D = [(236, 84, 222, 172, 20, -8, 14), (287, 92, 205, 196, 18, -4, -12), (18, 116, 212, 214, 18, -6, 16), (338, 128, 186, 246, 15, 0, -10), (72, 100, 226, 184, 20, -8, -14), (127, 118, 205, 232, 17, 0, 13), (184, 108, 232, 204, 19, -7, -12),
         (48, 172, 118, 330, 18, 0, 26), (165, 174, 126, 318, 18, 0, -24), (285, 178, 112, 340, 18, 0, 22), (230, 170, 150, 286, 13, 0, 16), (355, 176, 140, 300, 13, 0, -14), (110, 196, 60, 376, 16, 0, 40)]
    for i, (a, y0, R, y1, r, sag, sw) in enumerate(D):
        ax, az = axis(y0); g = float(girth(y0)); c = np.array([ax, az]); top = i >= 7; P = []
        P.append([*(c + xz(a, g * .15)), y0 - (46 if not top else 40), r * .8]); P.append([*(c + xz(a, g * (.80 if not top else .55))), y0 - (16 if not top else 8), r * 1.32])
        for t in (.0, .2, .42, .64, .84, 1.):
            rr = g * 1.02 + (R - g) * t if not top else g * .6 + (R - g * .6) * t; h = y0 + (y1 - y0) * (t ** 1.35) + sag * math.sin(math.pi * min(1, t * 1.5)) + (7 if t in (.42, .84) else 0) * (1 if i % 2 else -1)
            P.append([*(c * (1 - t) + xz(a + sw * math.sin(t * 2.6) + (5 if i % 3 else -5) * math.sin(t * 7), rr)), h, r * (1.12 - .80 * t ** .75)])
        q = catmull(P, 3.); L.append(q); n = len(q); e = q[-1]; tips.append((e[:3], 1.22 if not top else 1.12, i))
        for t, sg, k in ((.52, 1, .42), (.66, -1, .40), (.82, 1, .25)):
            b = q[int(t * (n - 1))]; d = q[min(n - 1, int(t * (n - 1)) + 3)][:3] - b[:3]; d /= np.linalg.norm(d); s = np.array([-d[1], d[0], 0]) * sg * (1 if i % 2 else -1); Ln = k * (R - g * .4) + 14; up = rng.uniform(.30, .62)
            m = b[:3] + (d * .62 + s * .5) * Ln * .5 + [0, 0, Ln * .06]; f = b[:3] + (d * .60 + s * .80) * Ln + [0, 0, Ln * up]
            L.append(catmull([[*(b[:3] - d * 5), b[3] * .75], [*b[:3], b[3] * .78], [*m, b[3] * .52], [*f, 2.6]], 3.)); tips.append((f, (1.0 if t < .8 else .86) * (.95 if top else 1), i))
    return L, tips
def roots():
    """great roots; rows x, z, y, radius. Some leave the ground as arches."""
    out = []; rng = np.random.default_rng(4)
    #  angle, reach, radius, arch height (0 = lies on the ground), bend
    for a, R, r, arch, b in [(29, 118, 9, 0, 2), (56, 172, 11, 0, -8), (74, 196, 12, 20, 9), (92, 168, 9, 0, -6), (112, 190, 12, 0, 10), (131, 206, 11, 22, -7), (150, 186, 13, 0, 8), (168, 160, 9, 0, -6), (192, 164, 9, 0, 7), (207, 200, 13, 24, -9), (226, 178, 11, 0, 8),
                             (243, 204, 12, 0, -6), (262, 186, 12, 26, 8), (281, 158, 9, 0, -5), (309, 176, 11, 0, 7), (331, 120, 8, 0, -2)]:
        P = [[*pol(a - b * .3, 46, 44)[:2], 44, r * 1.1], [*pol(a, 72, 22)[:2], 25, r * 1.35], [*pol(a + b * .2, 94, 0)[:2], 10, r * 1.2]]
        for t in (.25, .5, .75, 1.):
            q = pol(a + b * math.sin(t * 3.0), 94 + (R - 94) * t, 0); h = {.25: 5.5, .5: 3.2, .75: 1.0, 1.: -4.5}[t]
            if arch: h = {.25: arch * .85, .5: arch, .75: arch * .55, 1.: -5}[t]
            P.append([q[0], q[1], h, r * (1.05 - .72 * t)])
        out.append(catmull(P, 2.5))
    out.append(catmull([[52, 62, 40, 9], [72, 50, 22, 8.5], [84, 42, 25, 7.6], [91, 27, 37.5, 7.2], [94.5, 8, 42.5, 7.4], [94, -10, 42.8, 7.2], [91, -27, 37.8, 7.4], [84, -42, 25, 7.8], [72, -51, 21, 8.5], [52, -62, 40, 9]], 2.5))    # the brow: hatchery bough
    for s in (1, -1): out.append(catmull([[86, 40 * s, 27, 6], [89, 47 * s, 14, 6.4], [94, 52 * s, 4, 6], [102, 56 * s, -5, 3]], 2.))
    p = PC[5]                                       # plot 6: thick curved growth round it
    for da, dr, hh, r in ((-15, 12, 30, 5.5), (0, 26, 34, 6.5), (15, 10, 31, 5.5)):
        e = pol(318 + da * 1.25, 122 + dr + 4, 0); out.append(catmull([[*pol(318 + da * .5, 66, 0)[:2], 44, r * 1.3], [*pol(318 + da * .9, 92, 0)[:2], hh + 11, r * 1.15], [*pol(318 + da * 1.25, 122, 0)[:2], hh + 5, r], [*pol(318 + da * 1.4, 122 + dr * .8 + 14, 0)[:2], hh * .55, r * .9], [*pol(318 + da * 1.45, 140 + dr * .6, 0)[:2], -5, r * .8]], 2.5))
    rn = np.random.default_rng(9)                    # plot 2: platform of intertwined roots; plot 5 way: legs of the falling root
    for k in range(8):
        a = k * 45 + 10; q0 = PC[1] + [*xz(a, 21), -4]; q1 = PC[1] + [*xz(a + 60, 24), -13]; q2 = PC[1] + [*xz(a + 95, 31), -27]
        out.append(catmull([[*(PC[1] + [*xz(a - 70, 12), -4.4]), 3.4], [*q0, 3.6], [*q1, 3.4], [*q2, 2.6]], 2.))
    w = WAYS[5]
    for t, da in ((.40, 5), (.55, -4), (.70, 5)):
        q = w[int(t * len(w))]; a = math.degrees(math.atan2(q[1], q[0])); r = math.hypot(q[0], q[1]); out.append(catmull([[*xz(a - 4, r - 6), q[2] - 3, 5], [*xz(a + da * .4, r + 1), q[2] * .55, 4.6], [*xz(a + da, r + 5), 4, 5], [*xz(a + da * 1.7, r + 16), -5, 3]], 2.))
    return out

# ---------------------------------------------------------------- distance field
def frames(P):
    T = np.gradient(P[:, :3], axis=0); T /= np.linalg.norm(T, axis=1)[:, None] + 1e-9; n = np.cross(T[0], [0, 0, 1.] if abs(T[0][2]) < .9 else [1., 0, 0]); N = []
    for t in T: n = n - t * n.dot(t); n /= np.linalg.norm(n); N.append(n)
    N = np.array(N); return T, N, np.cross(T, N)
def smin(a, b, k): h = np.maximum(k - np.abs(a - b), 0) / k; return np.minimum(a, b) - h * h * k * .25
class Shape:
    def __init__(s): s.limbs, s.tips = limbs(); s.roots = roots()
    def capsules(s, p, d, S, k, flat=1.):
        """smooth union of a swept strand, only where it matters"""
        lo = S[:, :3].min(0) - S[:, 3].max() - k - 4; hi = S[:, :3].max(0) + S[:, 3].max() + k + 4; w = np.nonzero(((p > lo) & (p < hi)).all(1))[0]
        if not len(w): return
        q = p[w]; from_ = np.full(len(w), 1e6, np.float32); T, N, B = frames(S); Ls = np.r_[0, np.cumsum(np.linalg.norm(np.diff(S[:, :3], axis=0), axis=1))]; seed = S[0, 0] * .37 + S[0, 1] * .11; kf = 5 if S[:, 3].max() > 8 else 4
        for i, (a, b) in enumerate(zip(S[:-1], S[1:])):
            m = max(a[3], b[3]) + k + 4; ww = np.nonzero((np.abs(q - (a[:3] + b[:3]) / 2) < m + np.abs(b[:3] - a[:3]) / 2).all(1))[0]
            if not len(ww): continue
            v = b[:3] - a[:3]; r = q[ww] - a[:3]; t = np.clip(r @ v / (v @ v), 0, 1); e = np.linalg.norm(r - t[:, None] * v, axis=1); rr = a[3] + (b[3] - a[3]) * t; al = Ls[i] + t * (Ls[i + 1] - Ls[i])
            g = np.arctan2(r @ B[i], r @ N[i]) / (2 * np.pi) + .0035 * al + .05 * np.sin(al * .07 + seed) + seed; u = (g * kf) % 1; u2 = (g * (2 * kf + 1) + .13 * np.sin(al * .05)) % 1      # planes and creases along the grain
            e = e - rr * (.90 + .20 * np.minimum(1.6 * np.minimum(u / .38, (1 - u) / .62), 1) + .07 * (1 - np.abs(2 * u2 - 1))); from_[ww] = np.minimum(from_[ww], e)
        d[w] = smin(d[w], from_, k)
    def at(s, p):
        p = np.asarray(p, np.float32); x, z, y = p.T; n = len(p); ax, az = axis(y); a = np.arctan2(z - az, x - ax); r = np.hypot(x - ax, z - az); G = girth(y); big, small = folds(a, y)
        lump = noise(p * .021); fade = 1 - .35 * smooth(60, 190, y); d = (r - G - (big * 15.0 + small * 4.0) * fade * (.8 + .4 * np.exp(-np.maximum(y, 0) / 30)) - lump * 4.5) * .86
        d = np.maximum(d, y - 204 - 8 * lump); d = np.maximum(d, -(y + 9))
        wob = p + np.stack([noise(p * .05 + 9), noise(p * .05 + 31), noise(p * .05 + 57)], 1) * 3.2                    # bends and planes in everything that is a strand
        for S in s.limbs: s.capsules(wob, d, S, 9 if S[0, 3] > 10 else 5)
        for S in s.roots: s.capsules(wob, d, S, 5.5)
        # moss shelves
        for W, hw in SHELF: s.way(p, d, W, hw, 17, True)
        s.terrace(p, d, PC[0], 26.5, 60, -.16, 5); s.terrace(p, d, PC[5], 26.5, 60, -.16, 5); s.terrace(p, d, PC[1], 25.5, 4.6, 2.2, 4)
        hood = np.linalg.norm((p - pol(152, 70, 50)) / (1, 1, .86), axis=1) - 35 - 2.5 * big; d[:] = smin(d, hood.astype(np.float32), 8)
        s.terrace(p, d, PC[2], 26.5, 7, .62, 6); s.terrace(p, d, PC[3], 26.5, 6, .70, 6); s.terrace(p, d, PC[4], 26.5, 6, .72, 6)
        for w, hw, deep in zip(WAYS, HALF, (30, 16, 14, 13, 13, 3.6, 30)): s.way(p, d, w, hw + 1.6, deep)
        # hollows, then headroom over everything that is walked on
        c = s.hollow(p); d[:] = -smin(-d, c, 3.5); s.headroom(p, d); return d
    def terrace(s, p, d, c, R, thick, shrink, k):
        """level top at c, reaching back into the trunk; below 'thick' the body draws in by 'shrink' per stud"""
        w = np.nonzero((np.abs(p[:, :2] - c[:2]) < R + 34).all(1) & (p[:, 2] < c[2] + 12) & (p[:, 2] > c[2] - 62))[0]
        if not len(w): return
        q = p[w]; v = -c[:2] * (1 - 48 / np.hypot(*c[:2])); rel = q[:, :2] - c[:2]; t = np.clip(rel @ v / (v @ v), 0, 1); e = rel - t[:, None] * v; lat = np.hypot(*e.T); a = np.arctan2(rel[:, 1], rel[:, 0]); dep = c[2] - q[:, 2]
        out = R + 1.7 * np.sin(a * 3 + c[0]) + 1.1 * np.sin(a * 7 + c[1]) + 1.5 * noise(np.c_[np.cos(a) * 2.2, np.sin(a) * 2.2, dep * .09 + c[0]]) - np.maximum(dep - thick, 0) * shrink; f = np.maximum(lat - out, q[:, 2] - c[2])
        if thick < 50: f = np.maximum(f, dep - thick - (R + 6) / max(shrink, .3))
        d[w] = smin(d[w], (f * .9).astype(np.float32), k)
    def near(s, p, W, reach):
        """nearest place on a way: rows of p within reach, sideways distance, height of the way there"""
        lo = W[:, :2].min(0) - reach; hi = W[:, :2].max(0) + reach; w = np.nonzero(((p[:, :2] > lo) & (p[:, :2] < hi)).all(1) & (p[:, 2] < W[:, 2].max() + 22) & (p[:, 2] > W[:, 2].min() - 50))[0]; best = np.full(len(w), 1e9, np.float32); top = np.zeros(len(w), np.float32)
        for a, b in zip(W[:-1:2], np.r_[W[2::2], W[-1:]]):
            v = b[:2] - a[:2]; r = p[w, :2] - a[:2]; t = np.clip(r @ v / (v @ v + 1e-9), 0, 1); e = np.hypot(*(r - t[:, None] * v).T); m = e < best; best[m] = e[m]; top[m] = (a[2] + (b[2] - a[2]) * t)[m]
        m = best < reach; return w[m], best[m], top[m]
    def way(s, p, d, W, hw, deep, taper=False):
        w, lat, top = s.near(p, W, hw + 10); q = p[w]; dep = top - q[:, 2]; hw = hw * np.clip(np.minimum(np.hypot(*(q[:, :2] - W[0, :2]).T), np.hypot(*(q[:, :2] - W[-1, :2]).T)) / 16, .25, 1) if taper else hw; out = hw + 1.1 * noise(np.c_[q[:, :2] * .11, q[:, 2:] * .05]) - np.maximum(dep - deep * .35, 0) * (.55 if deep < 29 else -.1); f = np.maximum(np.maximum(lat - out, -dep), dep - deep - 3 if deep < 29 else -99)
        d[w] = smin(d[w], (f * .85).astype(np.float32), 4 if deep < 29 else 5)
    def hollow(s, p):
        x, z, y = p.T; c = np.full(len(p), 1e3, np.float32)
        def tube(a, c0, L0, L1, half, H, wob=0):      # pointed arch profile, standing on the ground
            v = xz(a, 1); rx = x - c0[0]; rz = z - c0[1]; al = rx * v[0] + rz * v[1]; si = -rx * v[1] + rz * v[0] - wob * np.sin(al * .05); yy = np.maximum(y, -2); f = np.maximum(np.hypot(si / half, yy / H) - 1, 0) * 0 + (np.hypot(np.abs(si) / half, np.maximum(yy, 0) / H) - 1) * half * .85
            return np.maximum(np.maximum(f, np.maximum(L0 - al, al - L1)), -2 - y * 0 - y * 1.0 - 0)
        n = 1.6 * noise(p * .07 + 3); ch = np.maximum((np.sqrt(((x - 38) / 34) ** 2 + (z / 34) ** 2 + (np.maximum(y, 0) / 40) ** 2) - 1) * 32, -y)
        for f in (ch, np.maximum(tube(0, (38, 0), 20, 90, 20.5, 35.5), -y), np.maximum(tube(180, (38, 0), 20, 190, 11.5, 22, 7), -y), np.maximum(tube(282, (38, 0), 20, 92, 11, 24, 2), -y), np.maximum(tube(74, (38, 0), 20, 78, 7.5, 11.2, 2), -y)): c = np.minimum(c, f + n)
        plot3 = np.linalg.norm((p - (pol(152, 98, 35))) / (1, 1, .88), axis=1) - 27 + 1.2 * noise(p * .09); plot3 = np.maximum(plot3, PC[2][2] + 2.8 - y); return np.minimum(c, plot3).astype(np.float32)
    def headroom(s, p, d):
        for i, c in enumerate(PC):
            w = np.nonzero((np.abs(p[:, :2] - c[:2]) < 30).all(1) & (p[:, 2] > c[2] - 6) & (p[:, 2] < c[2] + 30))[0]; q = p[w]; dy = q[:, 2] - c[2]; lat = np.hypot(*(q[:, :2] - c[:2]).T); e = np.maximum(lat - PLOT_R - .8, np.maximum(-dy, dy - 17)); d[w] = np.maximum(d[w], -e)
        for W, hw in zip(WAYS, HALF): w, lat, top = s.near(p, W, hw + 6); dy = p[w, 2] - top; e = np.maximum(lat - hw + np.maximum(dy - 8, 0) * .5, np.maximum(-dy, dy - 14)); d[w] = np.maximum(d[w], -e)
    def normal(s, p, h=1.2):
        g = np.stack([s.at(p + np.eye(3, dtype=np.float32)[i] * h) - s.at(p - np.eye(3, dtype=np.float32)[i] * h) for i in range(3)], 1); return g / (np.linalg.norm(g, axis=1)[:, None] + 1e-9)
def grid(shape, vox=1.6, lo=(-262, -262, -5), hi=(262, 262, 384)):
    ax = [np.arange(a, b, vox, dtype=np.float32) for a, b in zip(lo, hi)]; X, Z = np.meshgrid(ax[0], ax[1], indexing='ij'); D = np.empty((len(ax[0]), len(ax[1]), len(ax[2])), np.float32)
    from multiprocessing import Pool
    with Pool(4) as pool:
        for i, sl in pool.imap_unordered(_slab, [(i, i + 14, X, Z, ax[2]) for i in range(0, len(ax[2]), 14)]): D[:, :, i:i + sl.shape[2]] = sl
    return D, np.array(lo, float), vox
def _slab(a):
    i, j, X, Z, ys = a; y = ys[i:j]; P = np.stack([np.repeat(X[..., None], len(y), 2), np.repeat(Z[..., None], len(y), 2), np.broadcast_to(y, X.shape + (len(y),))], -1).reshape(-1, 3); s = _slab.s = getattr(_slab, 's', None) or Shape(); return i, s.at(P).reshape(X.shape + (len(y),))
if __name__ == '__main__':
    import time, sys
    for w, n in zip(WAYS, ('ground-1', '1-2', '2-3', '3-4', '4-5', '5-6', 'ground-6')):
        L = np.hypot(*np.diff(w[:, :2], axis=0).T); s = np.degrees(np.arctan2(np.abs(np.diff(w[:, 2])), L)); print(n, 'len', round(L.sum()), 'max slope', round(s.max(), 1))
    t = time.time(); D, lo, v = grid(Shape(), float(sys.argv[1]) if len(sys.argv) > 1 else 1.6); from skimage.measure import marching_cubes
    V, F, _, _ = marching_cubes(D, 0); F = F[:, ::-1]; np.savez('/tmp/hubart/raw.npz', V=(V * v + lo).astype(np.float32), F=F, D=D.astype(np.float16), lo=lo, v=v); print(D.shape, len(V), len(F), round(time.time() - t))
