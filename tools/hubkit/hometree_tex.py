"""HomeTree_Moss.png: tiling painted moss for the level tops of the Home Tree (1024 px = 20 studs)."""
import numpy as np, cv2, sys
S = 1024; rng = np.random.default_rng(3); im = np.zeros((S, S, 3), np.float32); im[:] = (30, 52, 38)                     # b,g,r
def tile(n, sig, seed):
    f = np.fft.fftfreq(S); g = np.exp(-2 * (np.pi * sig) ** 2 * (f[:, None] ** 2 + f[None] ** 2)); a = np.fft.ifft2(np.fft.fft2(np.random.default_rng(seed).standard_normal((S, S))) * g).real; return a / a.std()
big, mid = tile(1, 90, 1), tile(1, 30, 2)
ramp = np.array([(34, 62, 44), (42, 84, 58), (52, 106, 74), (70, 130, 94), (92, 152, 120)], np.float32)
def leaf(x, y, a, L, w, c):
    d = np.array([np.cos(a), np.sin(a)]); n = np.array([-d[1], d[0]]); P = np.array([d * 0, d * L * .45 + n * w, d * L, d * L * .45 - n * w])
    for ox in (-S, 0, S):
        for oy in (-S, 0, S):
            q = P + (x + ox, y + oy)
            if (q.max(0) < 0).any() or (q.min(0) > S).any(): continue
            cv2.fillPoly(im, [np.round(q[[0, 1, 2]] * 16).astype(np.int32)], tuple(float(v) for v in c * 1.07), cv2.LINE_AA, 4); cv2.fillPoly(im, [np.round(q[[0, 2, 3]] * 16).astype(np.int32)], tuple(float(v) for v in c * .90), cv2.LINE_AA, 4)
for layer, (n, L0) in enumerate(((2600, 46), (3000, 40), (2600, 34), (900, 28))):
    for _ in range(n):
        x, y = rng.uniform(0, S, 2); b = big[int(y), int(x)] * .5 + mid[int(y), int(x)] * .7; k = np.clip(layer * .8 + .7 + b * .8 + rng.normal(0, .35), 0, 3.999); i = int(k); c = ramp[i] + (ramp[i + 1] - ramp[i]) * (k - i)
        if layer == 3 and b < .2: continue
        leaf(x, y, rng.uniform(0, 6.283), L0 * rng.uniform(.7, 1.25), L0 * rng.uniform(.16, .26), c * rng.uniform(.93, 1.07))
im *= (1 + .07 * big)[..., None]; cv2.imwrite(sys.argv[1], im.clip(0, 255).astype(np.uint8)); print('moss mean rgb', im.reshape(-1, 3).mean(0)[::-1] / 255)
