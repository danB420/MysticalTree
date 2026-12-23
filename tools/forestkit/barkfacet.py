"""The forest's bark tile, painted as low poly planes (dan 2026-12-23, References/Trees/BarkBySpecies.png + TreeMaterialBoard.png):
long angular plates with flat chamfers, dark faceted crevices, no photographic grain. Neutral and tileable; every species gets its
own brown, moss and shade from the corner colours (barkuv.py). Mean brightness is kept at TILE.   barkfacet.py <out.png> [size]"""
import sys, numpy as np, cv2
from scipy.spatial import cKDTree
OUT = sys.argv[1]; S = int(sys.argv[2]) if len(sys.argv) > 2 else 2048; TILE = .543; Q = 2 * S      # drawn at twice the size
rng = np.random.default_rng(12)
def cells(C, R, jx, jy, seed):
    r = np.random.default_rng(seed); return np.array([((i + .5 + jx * r.uniform(-1, 1)) / C, (j + .5 * (i % 2) + jy * r.uniform(-1, 1) + .25) / R) for i in range(C) for j in range(R)])
def noise(sx, sy, seed, n=512):
    f = np.fft.fftfreq(n)[:, None], np.fft.fftfreq(n)[None]; g = np.exp(-2 * np.pi ** 2 * ((f[0] * sy) ** 2 + (f[1] * sx) ** 2)); v = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).standard_normal((n, n))) * g).real; return v / v.std()
def at(n, x, y): return cv2.remap(np.pad(n.astype(np.float32), 1, mode='wrap'), ((x % 1) * n.shape[1] + .5).astype(np.float32), ((y % 1) * n.shape[0] + .5).astype(np.float32), cv2.INTER_LINEAR)
def tiled(P, K):
    o = np.array([(a, b) for a in (-1, 0, 1) for b in (-1, 0, 1)]); return (P[None] + o[:, None]).reshape(-1, 2) * (1, K), np.tile(np.arange(len(P)), 9)
def tilt(n, amt, seed): r = np.random.default_rng(seed); v = np.c_[r.normal(0, amt, n), r.normal(0, amt * .7, n), np.ones(n)]; return v / np.linalg.norm(v, axis=1)[:, None]
L = np.array([-.52, -.42, .74]); L /= np.linalg.norm(L)
KP, KF = .17, .30
Pp, Ip = tiled(cells(7, 3, .30, .34, 5), KP); Pf, If = tiled(cells(24, 11, .42, .42, 8), KF); Pg, Ig = tiled(cells(15, 6, .4, .4, 31), KF)
Tp, Tf = cKDTree(Pp), cKDTree(Pf); Tg = cKDTree(Pg); np_ = 21; tone = rng.uniform(-1, 1, np_); Np = tilt(np_, .16, 3); Nf = tilt(264, .20, 4); Ng = tilt(90, .24, 6); H = rng.uniform(0, 1, (np_, np_)); H = (H + H.T) / 2; wn = [noise(34, 60, s) for s in (1, 2)]; fine = noise(3.5, 15, 7); wide = noise(50, 90, 9)
def band(y0, y1):
    y, x = np.mgrid[y0:y1, 0:Q] / Q; wx = x + .013 * at(wn[0], x, y); wy = y + .02 * at(wn[1], x, y); q = np.c_[wx.ravel(), wy.ravel() * KP]
    d, k = Tp.query(q, 5); own = Ip[k[:, 0]]; e = np.full(len(q), 9.); n = np.zeros((len(q), 2)); g = np.zeros(len(q))
    for j in range(1, 5):                        # exact distance to the straight edges of the plate, less half the crevice
        v = Pp[k[:, j]] - Pp[k[:, 0]]; ln = np.linalg.norm(v, axis=1); gap = .0015 + .026 * np.clip((H[own, Ip[k[:, j]]] - .28) / .5, 0, 1) ** 1.3; b = (d[:, j] ** 2 - d[:, 0] ** 2) / (2 * ln) - gap; m = b < e; e[m] = b[m]; n[m] = (v / ln[:, None])[m]
    f = If[Tf.query(np.c_[x.ravel(), y.ravel() * KF])[1]]; h = Ig[Tg.query(np.c_[wx.ravel(), wy.ravel() * KF])[1]]
    top = e > .017; chamfer = (e > 0) & ~top; N = Np[own] + (Nf[f] - (0, 0, 1)) * .55 + (Ng[h] - (0, 0, 1)) * .75
    N[chamfer, 0] += n[chamfer, 0] * .62; N[chamfer, 1] += n[chamfer, 1] * .50; N /= np.linalg.norm(N, axis=1)[:, None]; v = .60 + .62 * (N @ L - L[2]) + .05 * tone[own]
    pit = e <= 0; v = np.where(pit, .315 + .30 * (N @ L - L[2]) + .03 * tone[h % np_], v); rim = (e > 0) & (e < .0035); v = v + rim * np.clip(-(n @ L[:2]), -.4, 1) * -.0 + rim * np.clip(n @ L[:2], 0, 1) * .07
    v = v.reshape(x.shape); v = v * (1 + .022 * at(fine, x, y) + .045 * at(wide, x, y)); return v.astype(np.float32), pit.reshape(x.shape)
R = [band(a, min(a + 512, Q)) for a in range(0, Q, 512)]; v = cv2.resize(np.vstack([r[0] for r in R]), (S, S), interpolation=cv2.INTER_AREA); pit = cv2.resize(np.vstack([r[1] for r in R]).astype(np.float32), (S, S), interpolation=cv2.INTER_AREA)
v = v * TILE / v.mean() * 1.0; m = at(noise(70, 90, 10), *np.meshgrid(np.arange(S) / S, np.arange(S) / S)); c = v[..., None] * (1 + .022 * m[..., None] * np.array([-1.2, -.1, 1.])) * (1 + pit[..., None] * np.array([.06, -.02, -.05]))
cv2.imwrite(OUT, (np.clip(c, 0, 1) * 255).round().astype(np.uint8)); print('mean', c.mean((0, 1))[::-1], 'max', v.max())
