"""Low-poly painter: turns flat polygons into faceted, hand-painted looking shapes.

Every shape gets a height field from its distance to the edge, is triangulated, and each triangle is lit as one
flat facet (light from the upper left), with cool violet shadows and warm highlights like the forest references.
Coordinates are 0..100 inside the canvas; everything is drawn 4x too large and scaled down at the end."""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage
from scipy.spatial import Delaunay

INK = (26, 18, 30)
SHADOW = np.array([44, 26, 62], float)
WARM = np.array([255, 240, 205], float)
LIGHT = np.array([-0.48, -0.66, 0.58])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


# geometry -------------------------------------------------------------------------------------------------
def smooth(pts, n=8, closed=True):
    p = [np.array(q, float) for q in pts]
    out, m = [], len(p)
    for i in range(m if closed else m - 1):
        a = p[(i - 1) % m] if closed or i > 0 else p[i]
        b, c = p[i], p[(i + 1) % m]
        d = p[(i + 2) % m] if closed or i + 2 < m else c
        for k in range(n):
            t = k / n
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed:
        out.append(p[-1])
    return [tuple(q) for q in out]


def ell(cx, cy, rx, ry=None, n=40, a0=0, a1=360, rot=0):
    ry = rx if ry is None else ry
    pts = []
    for i in range(n + (0 if a1 - a0 >= 360 else 1)):
        a = math.radians(a0 + (a1 - a0) * i / n)
        pts.append((cx + rx * math.cos(a), cy + ry * math.sin(a)))
    return rot_(pts, rot, cx, cy)


def ngon(cx, cy, r, n, rot=-90):
    return ell(cx, cy, r, r, n, rot, rot + 360 - 1e-6)[:n]


def star(cx, cy, r, r2, n=5, rot=-90):
    return [(cx + (r if i % 2 == 0 else r2) * math.cos(math.radians(rot + i * 180 / n)),
             cy + (r if i % 2 == 0 else r2) * math.sin(math.radians(rot + i * 180 / n))) for i in range(2 * n)]


def rot_(pts, deg, cx=50, cy=50):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [(cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c) for x, y in pts]


def move(pts, dx, dy, k=1.0, cx=50, cy=50):
    return [(cx + (x - cx) * k + dx, cy + (y - cy) * k + dy) for x, y in pts]


def mir(pts, cx=50):
    """Right half (top to bottom) -> closed symmetric outline."""
    return pts + [(2 * cx - x, y) for x, y in reversed(pts)]


def stroke(path, w0, w1=None, mid=None, curve=True, n=8):
    """A tapered line as a polygon. w0/w1 = widths at the ends, mid = width in the middle."""
    w1 = w0 if w1 is None else w1
    p = smooth(path, n, closed=False) if curve and len(path) > 2 else [tuple(map(float, q)) for q in path]
    if len(p) == 2:
        p = [tuple(np.array(p[0]) + (np.array(p[1]) - np.array(p[0])) * t) for t in np.linspace(0, 1, 8)]
    left, right, m = [], [], len(p)
    for i, (x, y) in enumerate(p):
        a, b = p[max(0, i - 1)], p[min(m - 1, i + 1)]
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy) or 1
        t = i / (m - 1)
        w = w0 + (w1 - w0) * t
        if mid is not None:
            w += (mid - (w0 + w1) / 2) * math.sin(math.pi * t)
        left.append((x - dy / L * w / 2, y + dx / L * w / 2))
        right.append((x + dy / L * w / 2, y - dx / L * w / 2))
    return left + right[::-1]


def leaf(x, y, length, width, deg):
    pts = [(0, 0), (length * .3, -width * .5), (length * .65, -width * .42), (length, 0), (length * .65, width * .42), (length * .3, width * .5)]
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [(x + px * c - py * s, y + px * s + py * c) for px, py in smooth(pts, 5)]


def rgb(c):
    if isinstance(c, str):
        c = c.lstrip("#")
        return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))
    return tuple(c)


# canvas ---------------------------------------------------------------------------------------------------
class Canvas:
    def __init__(self, w, h=None, ss=4, unit=None, origin=0):
        h = h or w
        self.w, self.h, self.ss = w, h, ss
        self.W, self.H = w * ss, h * ss
        self.k = (unit or w / 100) * ss  # canvas pixels per unit
        self.rgb = np.zeros((self.H, self.W, 3), float)
        self.a = np.zeros((self.H, self.W), float)
        self.seed = 1
        self.o = origin  # added to every coordinate: room around the picture

    def mask(self, *polys, holes=()):
        im = Image.new("L", (self.W, self.H), 0)
        d = ImageDraw.Draw(im)
        for p in polys:
            d.polygon([((x + self.o) * self.k, (y + self.o) * self.k) for x, y in p], fill=255)
        for p in holes:
            d.polygon([((x + self.o) * self.k, (y + self.o) * self.k) for x, y in p], fill=0)
        return np.asarray(im) > 127

    def over(self, color, alpha):
        """alpha: array 0..1; color: rgb or array."""
        c = np.asarray(color, float)
        if c.ndim == 1:
            c = np.broadcast_to(c, self.rgb.shape)
        out = alpha + self.a * (1 - alpha)
        safe = np.where(out > 0, out, 1)
        self.rgb = (c * alpha[..., None] + self.rgb * (self.a * (1 - alpha))[..., None]) / safe[..., None]
        self.a = out

    def glow(self, poly, color, radius, strength=0.8):
        m = Image.fromarray((self.mask(poly) * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(radius * self.k))
        self.over(rgb(color), np.asarray(m, float) / 255 * strength)

    def shape(self, *polys, color="#888888", holes=(), bevel=14, facet=11, ridge=False, ink=1.5, jitter=0.05,
              contrast=1.0, gloss=0.0, grain=None):
        """One faceted form. bevel = how far the rounding reaches in from the edge; ridge = a sharp middle line (blades)."""
        color = np.array(rgb(color), float)
        m = self.mask(*polys, holes=holes)
        if not m.any():
            return
        self.seed += 1
        rng = np.random.default_rng(self.seed * 7919)
        ys, xs = np.where(m)
        pad = int(4 * self.k)
        y0, y1, x0, x1 = max(0, ys.min() - pad), min(self.H, ys.max() + pad), max(0, xs.min() - pad), min(self.W, xs.max() + pad)
        sub = m[y0:y1, x0:x1]
        dist = ndimage.distance_transform_edt(np.pad(sub, 1))[1:-1, 1:-1]
        B = bevel * self.k
        if ridge:
            hgt = np.minimum(dist, B) * 0.85
        else:
            t = np.clip(dist / B, 0, 1)
            hgt = B * 0.8 * np.sqrt(1 - (1 - t) ** 2)
        # points: along the outline, a jittered grid inside, and the ridge
        step = facet * self.k
        pts = []
        for p in list(polys) + list(holes):
            q = np.array([((x + self.o) * self.k - x0, (y + self.o) * self.k - y0) for x, y in p])
            carry = 0.0
            for i in range(len(q)):
                a, b = q[i], q[(i + 1) % len(q)]
                L = np.hypot(*(b - a))
                prev, nxt = q[i - 1], b
                ang = np.dot(a - prev, nxt - a) / ((np.hypot(*(a - prev)) * np.hypot(*(nxt - a))) or 1)
                if ang < 0.8:
                    pts.append(a)
                    carry = 0
                while carry + L >= step * 0.75:
                    f = (step * 0.75 - carry) / L if L else 1
                    a = a + (b - a) * f
                    pts.append(a)
                    L = np.hypot(*(b - a))
                    carry = 0
                    if L < 1e-3:
                        break
                carry += L
        H, W = sub.shape
        for gy in np.arange(step / 2, H, step * 0.86):
            odd = int(gy / (step * 0.86)) % 2
            for gx in np.arange(step / 2 * (1 + odd), W, step):
                x, y = gx + rng.uniform(-.32, .32) * step, gy + rng.uniform(-.32, .32) * step
                xi, yi = int(np.clip(x, 0, W - 1)), int(np.clip(y, 0, H - 1))
                if dist[yi, xi] > step * 0.22:
                    if ridge or True:  # climb a little toward the ridge so facets meet on it
                        for _ in range(6 if ridge else 2):
                            r = max(2, int(step * 0.18))
                            wy0, wx0 = max(0, yi - r), max(0, xi - r)
                            win = dist[wy0:yi + r + 1, wx0:xi + r + 1]
                            j = np.unravel_index(win.argmax(), win.shape)
                            yi, xi = wy0 + j[0], wx0 + j[1]
                            if not ridge:
                                break
                    pts.append(np.array([xi, yi], float) if ridge else np.array([x, y]))
        pts = np.unique(np.round(np.array(pts), 1), axis=0)
        col = np.zeros((H, W, 3)) + color
        shade_im = Image.new("RGB", (W, H), tuple(int(v) for v in color))
        d = ImageDraw.Draw(shade_im)
        if len(pts) >= 4:
            try:
                tri = Delaunay(pts + rng.uniform(-.01, .01, pts.shape)).simplices
            except Exception:
                tri = []
            hv = [hgt[int(np.clip(p[1], 0, H - 1)), int(np.clip(p[0], 0, W - 1))] for p in pts]
            for t3 in tri:
                P = [np.array([pts[i][0], pts[i][1], hv[i]]) for i in t3]
                n = np.cross(P[1] - P[0], P[2] - P[0])
                L = np.linalg.norm(n)
                if L < 1e-6:
                    continue
                n = n / L
                if n[2] < 0:
                    n = -n
                s = float(np.dot(n, LIGHT)) - LIGHT[2]  # 0 = a flat facet facing us
                s = s * 1.25 * contrast + rng.uniform(-jitter, jitter)
                d.polygon([(p[0], p[1]) for p in P], fill=self.tone(color, s))
        col = np.asarray(shade_im, float)
        # a painted sheen: lighter toward the top left, cooler toward the bottom right
        yy, xx = np.mgrid[0:H, 0:W]
        g = 0.5 - (xx / max(W, 1) * 0.35 + yy / max(H, 1) * 0.65)
        col = col * (1 + 0.24 * g[..., None])
        if grain is not None:
            col = col * grain[y0:y1, x0:x1][..., None]
        # brush rims: a lit line on the upper-left edge, a dark one on the lower right
        e = max(1, int(0.95 * self.k))
        up = sub & ~np.roll(sub, (e, e), (0, 1))
        dn = sub & ~np.roll(sub, (-e, -e), (0, 1))
        col = np.where(up[..., None], col * 0.5 + (color * 0.45 + WARM * 0.55) * 0.5, col)
        col = np.where(dn[..., None], col * 0.78 + SHADOW * 0.12, col)
        if gloss:
            hl = ndimage.gaussian_filter(((dist > B * .25) & (g > 0.12)).astype(float), self.k * 1.2)
            col = col + (WARM - col) * (hl[..., None] * gloss)
        if ink:
            r = ink * self.k
            out = ndimage.distance_transform_edt(~m)
            self.over(INK, np.clip(r - out + 0.5, 0, 1))
        full = np.zeros_like(self.rgb)
        full[y0:y1, x0:x1] = np.clip(col, 0, 255)
        self.over(full, m.astype(float))

    @staticmethod
    def tone(c, s):
        if s >= 0:
            t = min(0.62, s * 1.0)
            v = c * (1 + 0.35 * t) * (1 - t * 0.55) + WARM * t * 0.55
        else:
            t = min(0.8, -s * 0.85)
            v = c * (1 - t) + (SHADOW * 0.75 + c * 0.12) * t
        return tuple(int(x) for x in np.clip(v, 0, 255))

    def flat(self, poly, color, alpha=1.0, holes=(), blur=0):
        m = self.mask(poly, holes=holes).astype(float)
        if blur:
            m = ndimage.gaussian_filter(m, blur * self.k)
        self.over(rgb(color), m * alpha)

    def sparkle(self, x, y, r, color="#fff3cf"):
        self.glow(ell(x, y, r * .55), color, r * .35, .55)
        self.flat(star(x, y, r, r * .2, 4), color)

    def outline(self, px=2.0, soft=2.2, drop=1.2):
        """Dark contour round the whole picture and a soft drop shadow, so it reads on any ground."""
        m = self.a > 0.45
        dist = ndimage.distance_transform_edt(~m)
        edge = np.clip(px * self.k - dist + .5, 0, 1)
        sh = ndimage.gaussian_filter(np.roll(edge, int(drop * self.k), 0), soft * self.k) * 0.55
        over_rgb, over_a = self.rgb.copy(), self.a.copy()
        self.rgb[:] = 0
        self.a[:] = 0
        self.over((12, 8, 16), sh)
        self.over(INK, edge)
        self.over(over_rgb, over_a)

    def image(self):
        # premultiplied downscale: no dark or white fringes
        pm = np.dstack([self.rgb * self.a[..., None], self.a * 255])
        chans = [Image.fromarray(pm[..., i].astype("float32"), "F").resize((self.w, self.h), Image.LANCZOS) for i in range(4)]
        arr = np.stack([np.asarray(c) for c in chans], -1)
        a = np.clip(arr[..., 3:], 0, 255)
        out = np.where(a > 0.5, arr[..., :3] / np.maximum(a, 1) * 255, np.array(INK, float))
        return Image.fromarray(np.concatenate([np.clip(out, 0, 255), a], -1).round().astype("uint8"), "RGBA")
