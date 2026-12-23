"""Models for ability effects: three root claws and a blade of light. Usage: python3 props.py <out folder>
Faceted and low in triangles, like the forest. Roots carry UVs along the grain for the trees' own bark tile."""
import os
import sys

import numpy as np
import trimesh

OUT = sys.argv[1] if len(sys.argv) > 1 else "out"
os.makedirs(OUT, exist_ok=True)


def tube(points, radii, sides, seed, flat=1.0):
    """A tapering tube along points; every face has corners of its own, so it shades flat."""
    r = np.random.default_rng(seed)
    pts = np.asarray(points, float)
    rings = []
    side = np.array([1.0, 0, 0])
    for i, p in enumerate(pts):
        t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        side = side - t * side.dot(t)
        side /= np.linalg.norm(side)
        up = np.cross(t, side)
        a = np.arange(sides) / sides * 2 * np.pi + i * 0.22  # the grain winds round the root
        k = radii[i] * (1 + r.uniform(-0.16, 0.16, sides))
        rings.append(p + np.outer(np.cos(a) * k, side) + np.outer(np.sin(a) * k * flat, up))
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    v, uv = [], []
    for i in range(len(pts) - 1):
        for j in range(sides):
            n = (j + 1) % sides
            quad = [rings[i][j], rings[i][n], rings[i + 1][n], rings[i + 1][j]]
            q = [(j / sides, along[i] / 4), ((j + 1) / sides, along[i] / 4), ((j + 1) / sides, along[i + 1] / 4), (j / sides, along[i + 1] / 4)]
            for k in (0, 1, 2, 0, 2, 3):
                v.append(quad[k])
                uv.append(q[k])
    return np.array(v), np.array(uv)


def save(name, parts):
    v = np.concatenate([p[0] for p in parts])
    uv = np.concatenate([p[1] for p in parts])
    m = trimesh.Trimesh(v, np.arange(len(v)).reshape(-1, 3), process=False)
    m.visual = trimesh.visual.TextureVisuals(uv=uv)
    m.vertex_normals  # flat, since no corner is shared
    m.export(f"{OUT}/{name}.glb", include_normals=True)
    print(name, len(v) // 3, "triangles", np.round(m.extents, 2), "base at", np.round(m.bounds[0], 2))


def claw(seed, lean, curl, height, thick):
    """A root that breaks out, bends over and ends in a point, with two thinner ones at its foot."""
    r = np.random.default_rng(seed)
    s = np.linspace(0, 1, 9)
    main = np.stack([lean * s + curl * s ** 3, height * (s - 0.16 * s ** 4), 0.35 * np.sin(s * 4 + seed)], 1)
    parts = [tube(main, thick * (1 - s) ** 0.8 * (1 + 0.5 * np.exp(-s * 9)) + 0.02, 6, seed)]
    for q in (1, -1):
        h = height * r.uniform(0.35, 0.55)
        s2 = np.linspace(0, 1, 6)
        way = np.array([r.uniform(-0.9, 0.2), 0, q * r.uniform(0.7, 1.1)])
        p = np.outer(s2 * 1.3 + s2 ** 3 * 0.5, way) + np.outer(h * np.sin(s2 * 2.0), [0, 1, 0]) + [0, 0, q * thick * 0.4]
        parts.append(tube(p, thick * 0.5 * (1 - s2) ** 0.8 + 0.015, 5, seed + 10 + q))
    save(f"root_{seed}", parts)


claw(1, 0.5, 1.5, 6.0, 0.72)
claw(2, -0.7, 2.4, 5.2, 0.62)
claw(3, 0.9, 0.7, 6.8, 0.60)

# Blade of light: a leaf-shaped sword, diamond in section, pointing along +Y
half = [(-1.7, 0.10, 0.10), (-1.05, 0.10, 0.10), (-1.0, 0.62, 0.13), (-0.8, 0.26, 0.12), (0.5, 0.36, 0.11), (1.35, 0.26, 0.07), (2.2, 0.0, 0.0)]
v, uv = [], []
for (y0, w0, d0), (y1, w1, d1) in zip(half, half[1:]):
    a = [np.array(p) for p in ((w0, y0, 0), (0, y0, d0), (-w0, y0, 0), (0, y0, -d0))]
    b = [np.array(p) for p in ((w1, y1, 0), (0, y1, d1), (-w1, y1, 0), (0, y1, -d1))]
    for j in range(4):
        n = (j + 1) % 4
        for p in (a[j], b[n], a[n], a[j], b[j], b[n]):
            v.append(p)
            uv.append((0.5, 0.5))
m = trimesh.Trimesh(np.array(v), np.arange(len(v)).reshape(-1, 3), process=False)
flip = np.einsum("ij,ij->i", m.triangles.mean(1) * [1, 0, 1], m.face_normals) < 0
vv = np.array(v).reshape(-1, 3, 3)
vv[flip] = vv[flip][:, ::-1]
save("light_blade", [(vv.reshape(-1, 3), np.array(uv))])
