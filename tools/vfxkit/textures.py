"""Draws the effect textures (white shapes on transparent, tinted in game). Usage: python3 textures.py <out folder>
Every image is drawn here from scratch: angular, painted shapes that suit the low-poly world, not soft photo smoke."""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(11)
SS = 3  # supersampling


def save(name, alpha, light=None):
    """alpha 0..1; light 0..1 = brightness of the white (gives painted planes inside a shape)."""
    a = np.clip(alpha, 0, 1)
    v = np.ones_like(a) if light is None else np.clip(light, 0, 1)
    g = (v * 255).astype(np.uint8)
    Image.fromarray(np.dstack([g, g, g, (a * 255).astype(np.uint8)]), "RGBA").save(f"{OUT}/{name}.png")


def lengthwise(name, alpha):
    """Beams and trails run along the image's height (top = start) and lie across its width, so these are turned."""
    save(name, alpha.T)


def canvas(w, h):
    return Image.new("L", (w * SS, h * SS), 0)


def arr(img, w, h):
    return np.asarray(img.resize((w, h), Image.LANCZOS), np.float32) / 255


def polar(n):
    y, x = np.mgrid[0:n, 0:n].astype(np.float32)
    x, y = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1
    return np.hypot(x, y), np.arctan2(y, x)


def step(x, lo, hi):
    t = np.clip((x - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def noise1(n, cells, seed, wrap=False):
    r = np.random.default_rng(seed)
    k = r.random(cells + 1)
    if wrap:
        k[-1] = k[0]
    return np.interp(np.arange(n) / n * cells, np.arange(cells + 1), k)


# Slashes, drawn lying down: u along the swing (start to tip), v = 0 the outer edge, 1 the inner side --------
W, H = 1024, 256
u = (np.arange(W) + 0.5) / W
v = ((np.arange(H) + 0.5) / H)[:, None]
belly = np.sin(np.pi * np.clip(u, 0, 1) ** 0.72) ** 0.75  # crescent: thin at both ends, fullest past the middle
depth = 0.06 + 0.82 * belly
fingers = noise1(H, 26, 3)[:, None] * 0.6 + noise1(H, 60, 4)[:, None] * 0.4
inner = depth * (0.72 + 0.28 * noise1(W, 18, 5))
t = np.clip((v - 0.04) / inner[None, :], 0, 9)
body = step(v, 0.012, 0.045) * (1 - step(t, 0.5, 1.0))
grain = np.clip(fingers * 1.5 - 0.15 - 0.55 * t, 0, 1)
body = body * (0.62 + 0.38 * grain)
ends = step(u, 0.0, 0.10) * (1 - step(u, 0.955, 1.0))
lengthwise("slash", body * ends)
thick = 0.022 + 0.13 * belly
core = step(v, 0.012, 0.04) * (1 - step(v, 0.035 + thick * 0.45, 0.05 + thick))
lengthwise("slash_edge", core * ends)

# Ribbon for flying things: bright core, feathered sides, thinning towards the tail (u = 0 is the head)
W, H = 512, 64
u = ((np.arange(W) + 0.5) / W)[None, :]
v = np.abs((np.arange(H) + 0.5) / H * 2 - 1)[:, None]
half = 0.95 * (1 - u) ** 0.7
rib = 0.45 * np.clip(1 - v / np.maximum(half, 1e-3), 0, 1) + 0.75 * (1 - step(v, half * 0.22, half * 0.45 + 0.02))
lengthwise("ribbon", rib * (1 - step(u, 0.7, 1.0)))

# Soft light and rings ----------------------------------------------------------------------------------------
r, a = polar(256)
save("glow", np.clip(1 - r, 0, 1) ** 2.2)

N = 512
r, a = polar(N)
wob = np.interp((a + np.pi) / (2 * np.pi), np.linspace(0, 1, 49), np.append(k := rng.random(48), k[0]))
rim = 0.93 - 0.035 * wob
ring = (1 - step(r, rim - 0.012, rim)) * (0.95 * step(r, rim - 0.10 - 0.05 * wob, rim - 0.05) + 0.30 * step(r, 0.35, rim) ** 2)
save("ring", ring)

# Angular flash for impacts: long and short facets around a hot middle
def spikes(n, count, lo, hi, width, seed, name, core_r, wild=0.28):
    rr = np.random.default_rng(seed)
    img = canvas(n, n)
    d = ImageDraw.Draw(img)
    c = n * SS / 2
    for i in range(count):
        ang = (i + rr.uniform(-wild, wild)) / count * 2 * np.pi
        long = (hi if i % 2 == 0 else lo) * rr.uniform(0.78, 1.0) * c
        w = width * rr.uniform(0.7, 1.2)
        p = [(c + np.cos(ang) * long, c + np.sin(ang) * long)]
        for s in (1, -1):
            p.append((c + np.cos(ang + s * w) * c * core_r, c + np.sin(ang + s * w) * c * core_r))
        d.polygon([p[0], p[1], (c, c), p[2]], fill=255)
    al = arr(img, n, n)
    rad, _ = polar(n)
    save(name, np.maximum(al * (1 - 0.35 * rad), np.clip(1 - rad / 0.55, 0, 1) ** 1.5 * 0.8))


spikes(512, 14, 0.52, 0.98, 0.17, 5, "impact", 0.30)
spikes(256, 4, 0.98, 0.98, 0.55, 8, "flare", 0.11, 0)

# Needle for sparks that point where they fly
W, H = 64, 256
img = canvas(W, H)
ImageDraw.Draw(img).polygon([(W * SS / 2, 0), (W * SS * 0.78, H * SS * 0.3), (W * SS / 2, H * SS), (W * SS * 0.22, H * SS * 0.3)], fill=255)
sq = Image.new("L", (256, 256), 0)
sq.paste(img.resize((W, H), Image.LANCZOS), (96, 0))
save("needle", np.asarray(sq, np.float32) / 255)

# Dust puff: overlapping faceted lumps, lit from above
def puff(n=256):
    img, lum = canvas(n, n), canvas(n, n)
    d, l = ImageDraw.Draw(img), ImageDraw.Draw(lum)
    rr = np.random.default_rng(21)
    s = n * SS
    for cx, cy, rad in [(0.34, 0.6, 0.23), (0.66, 0.62, 0.22), (0.5, 0.44, 0.27), (0.5, 0.66, 0.24)]:
        k = 9
        pts = [(s * (cx + np.cos(q) * rad * rr.uniform(0.88, 1.08)), s * (cy + np.sin(q) * rad * rr.uniform(0.88, 1.08))) for q in np.linspace(0, 2 * np.pi, k, endpoint=False)]
        d.polygon(pts, fill=255)
        for i in range(k):
            p, q = pts[i], pts[(i + 1) % k]
            up = 0.5 - ((p[1] + q[1]) / 2 / s - cy) / rad / 2
            l.polygon([p, q, (s * cx, s * (cy - rad * 0.15))], fill=int(150 + 105 * np.clip(up, 0, 1)))
    save("puff", arr(img, n, n) * 0.95, arr(lum, n, n))


puff()

# Little shapes each weapon throws ----------------------------------------------------------------------------
def motif(name, polys, n=128):
    """polys: (points in 0..1, brightness)."""
    img, lum = canvas(n, n), Image.new("L", (n * SS, n * SS), 255)
    d, l = ImageDraw.Draw(img), ImageDraw.Draw(lum)
    for pts, b in polys:
        q = [(x * n * SS, y * n * SS) for x, y in pts]
        d.polygon(q, fill=255)
        l.polygon(q, fill=int(b * 255))
    save(name, arr(img, n, n), arr(lum, n, n))


motif("leaf", [([(0.5, 0.04), (0.26, 0.3), (0.22, 0.58), (0.5, 0.9)], 0.78), ([(0.5, 0.04), (0.74, 0.3), (0.78, 0.58), (0.5, 0.9)], 1), ([(0.48, 0.6), (0.52, 0.6), (0.53, 0.99), (0.47, 0.99)], 0.7)])
motif("petal", [([(0.5, 0.95), (0.2, 0.5), (0.27, 0.16), (0.46, 0.08), (0.5, 0.22)], 1), ([(0.5, 0.95), (0.8, 0.5), (0.73, 0.16), (0.54, 0.08), (0.5, 0.22)], 0.8)])
motif("shard", [([(0.52, 0.05), (0.25, 0.5), (0.45, 0.95), (0.55, 0.5)], 0.75), ([(0.52, 0.05), (0.55, 0.5), (0.45, 0.95), (0.76, 0.58)], 1)])
motif("feather", [([(0.5, 0.03), (0.3, 0.25), (0.27, 0.55), (0.36, 0.52), (0.34, 0.72), (0.5, 0.82)], 0.8), ([(0.5, 0.03), (0.68, 0.22), (0.72, 0.5), (0.62, 0.5), (0.65, 0.7), (0.5, 0.82)], 1), ([(0.485, 0.5), (0.515, 0.5), (0.52, 0.99), (0.48, 0.99)], 0.9)])
r, a = polar(128)
save("moon", (1 - step(r, 0.84, 0.9)) * step(np.hypot(((np.arange(128) + 0.5) / 64 - 1)[None, :] - 0.36, ((np.arange(128) + 0.5) / 64 - 1)[:, None] + 0.18), 0.68, 0.74))
save("spore", np.maximum((1 - step(r, 0.34, 0.42)), 0.45 * np.clip(1 - r, 0, 1) ** 1.4))

# Cracked ground under heavy blows
N = 512
img = canvas(N, N)
d = ImageDraw.Draw(img)
c = N * SS / 2
rr = np.random.default_rng(31)
for i in range(9):
    ang = (i + rr.uniform(-0.3, 0.3)) / 9 * 2 * np.pi
    p, w, reach = np.array([c, c]), 17.0 * SS, 0
    for j in range(5):
        ang += rr.uniform(-0.45, 0.45)
        q = p + np.array([np.cos(ang), np.sin(ang)]) * c * rr.uniform(0.13, 0.21)
        nrm = np.array([-np.sin(ang), np.cos(ang)])
        w2 = w * 0.62 if j < 4 else 0
        d.polygon([tuple(p + nrm * w / 2), tuple(q + nrm * w2 / 2), tuple(q - nrm * w2 / 2), tuple(p - nrm * w / 2)], fill=255)
        if j in (1, 2):
            b = ang + rr.choice([-1, 1]) * rr.uniform(0.6, 1.0)
            e = q + np.array([np.cos(b), np.sin(b)]) * c * 0.16
            d.polygon([tuple(q + nrm * w2 / 2), tuple(e), tuple(q - nrm * w2 / 2)], fill=255)
        p, w = q, w2
save("crack", arr(img, N, N))

# Casting circle: growth rings, a vine with leaves and four root marks (the forest's own magic, no pentagrams)
N = 1024
img = canvas(N, N)
d = ImageDraw.Draw(img)
c = N * SS / 2


def circle(rad, w):
    d.ellipse([c - rad * c, c - rad * c, c + rad * c, c + rad * c], outline=255, width=int(w * c))


circle(0.975, 0.016)
circle(0.93, 0.006)
circle(0.60, 0.010)
th = np.linspace(0, 2 * np.pi, 721)
vr = 0.765 + 0.055 * np.sin(8 * th)
pts = [(c + np.cos(q) * s * c, c + np.sin(q) * s * c) for q, s in zip(th, vr)]
d.line(pts, fill=255, width=int(0.013 * c), joint="curve")


def leaf(q, rad, turn, size):
    m = np.array([c + np.cos(q) * rad * c, c + np.sin(q) * rad * c])
    f = np.array([np.cos(q + turn), np.sin(q + turn)])
    n_ = np.array([-f[1], f[0]])
    s = size * c
    d.polygon([tuple(m), tuple(m + f * s * 0.45 + n_ * s * 0.24), tuple(m + f * s), tuple(m + f * s * 0.45 - n_ * s * 0.24)], fill=255)


for i in range(16):
    q = (i + 0.5) / 16 * 2 * np.pi
    s = 0.765 + 0.055 * np.sin(8 * q)
    leaf(q, s, 0.9 if i % 2 else np.pi - 0.9, 0.115)
for i in range(4):
    q = i / 4 * 2 * np.pi + np.pi / 4
    for off, lng in ((0, 0.40), (-0.17, 0.27), (0.17, 0.27)):
        o = np.array([c + np.cos(q) * 0.58 * c, c + np.sin(q) * 0.58 * c])
        e = np.array([c + np.cos(q + off * 2.2) * (0.58 - lng) * c, c + np.sin(q + off * 2.2) * (0.58 - lng) * c])
        n_ = np.array([-(e - o)[1], (e - o)[0]]) / np.hypot(*(e - o)) * 0.014 * c
        d.polygon([tuple(o + n_), tuple(e), tuple(o - n_)], fill=255)
al = arr(img, N, N)
r, _ = polar(N)
save("circle", np.maximum(al, 0.16 * step(r, 0.2, 0.97) * (1 - step(r, 0.97, 0.98))))
print(len(os.listdir(OUT)), "files")

# Channelled fire: three layers of leaning tongues round a hot core. Repeats along its length so it can run
W, H = 1024, 256
rr = np.random.default_rng(77)
fire = np.zeros((H, W), np.float32)
for count, band, low, high, strength in ((9, 0.34, 0.62, 0.98, 0.38), (12, 0.24, 0.42, 0.66, 0.68), (15, 0.12, 0.2, 0.34, 1.0)):
    img = canvas(W, H)
    d = ImageDraw.Draw(img)
    d.rectangle([0, (0.5 - band / 2) * H * SS, W * SS, (0.5 + band / 2) * H * SS], fill=255)
    for side in (1, -1):
        for i in range(count):
            x = (i + rr.uniform(-0.25, 0.25)) / count
            long, tall = rr.uniform(1.1, 1.7) / count, rr.uniform(low, high) / 2
            for wrap in (-1, 0, 1):  # the tongue leans back along the stream (towards u = 1)
                q = [(x, band / 2 - 0.02), (x + long * 0.35, tall * 0.72), (x + long * 1.25, tall), (x + long * 0.95, band / 2 - 0.02)]
                d.polygon([((a + wrap) * W * SS, (0.5 + side * b) * H * SS) for a, b in q], fill=255)
    fire = np.maximum(fire, arr(img, W, H) * strength)
lengthwise("fire", fire)

# Sun: a ring of pointed rays with nothing in the middle, turned behind the glowing ball
N = 512
img = canvas(N, N)
d = ImageDraw.Draw(img)
c = N * SS / 2
for i in range(16):
    ang = i / 16 * 2 * np.pi
    long = c * (0.98 if i % 2 == 0 else 0.72)
    d.polygon([(c + np.cos(ang) * long, c + np.sin(ang) * long)] + [(c + np.cos(ang + s * 0.13) * c * 0.45, c + np.sin(ang + s * 0.13) * c * 0.45) for s in (1, -1)], fill=255)
r, a = polar(N)
al = arr(img, N, N) * (1 - 0.55 * step(r, 0.45, 1.0))
save("rays", np.maximum(al, 0.55 * np.clip(1 - r / 0.8, 0, 1) ** 1.3))
