"""Posing for critters: forward kinematics, foot-planting IK, springs for loose parts, baking to clips.
Rest rotation of every bone is identity, so a bone's local rotation is simply its change from the model's rest pose.
Angles in degrees: +pitch lifts the nose, +yaw turns left, +roll leans right side down... all about the bone's own origin."""
import math
import numpy as np

A = lambda *a: np.array(a, float)
nz = lambda a: a / (np.linalg.norm(a) + 1e-9)


def rx(d):
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
    return A((1, 0, 0), (0, c, -s), (0, s, c))


def ry(d):
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
    return A((c, 0, s), (0, 1, 0), (-s, 0, c))


def rzz(d):
    c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
    return A((c, -s, 0), (s, c, 0), (0, 0, 1))


def rot(p=0, y=0, r=0):
    return rzz(y) @ rx(p) @ ry(r)


def between(a, b):
    """shortest rotation a -> b"""
    a, b = nz(a), nz(b)
    v = np.cross(a, b)
    c = a @ b
    if c < -.9999:
        return rot(180)
    K = A((0, -v[2], v[1]), (v[2], 0, -v[0]), (-v[1], v[0], 0))
    return np.eye(3) + K + K @ K / (1 + c)


def quat(R):
    from scipy.spatial.transform import Rotation
    return Rotation.from_matrix(R).as_quat()


def ease(a):
    a = min(max(a, 0.), 1.)
    return a * a * (3 - 2 * a)


def key(t, *ks):
    """smooth track: key(t, (0, v), (.3, v), ...) - numbers or tuples; Catmull tangents, flat at turning points"""
    T = [k[0] for k in ks]
    V = [np.array(k[1], float) for k in ks]
    if t <= T[0]:
        return V[0]
    if t >= T[-1]:
        return V[-1]
    i = max(j for j in range(len(T)) if T[j] <= t)
    h = T[i + 1] - T[i]
    u = (t - T[i]) / h

    def tan(j):
        if j == 0 or j == len(T) - 1:
            return V[0] * 0
        a, b = (V[j] - V[j - 1]) / (T[j] - T[j - 1]), (V[j + 1] - V[j]) / (T[j + 1] - T[j])
        return np.where(a * b > 0, 2 * a * b / (a + b + np.where(a + b == 0, 1, 0)), 0)
    m0, m1 = tan(i) * h, tan(i + 1) * h
    return V[i] * (2 * u**3 - 3 * u**2 + 1) + m0 * (u**3 - 2 * u**2 + u) + V[i + 1] * (3 * u**2 - 2 * u**3) + m1 * (u**3 - u**2)


class Rig:
    """legs: name -> (upper, lower, foot, toe) bones; springs: list of (chain of bones, stiffness, damping)"""

    def __init__(self, skel, legs, springs, floor=None):
        self.names = [b[0] for b in skel]
        self.parent = {b[0]: b[1] for b in skel}
        self.h = {b[0]: b[2] for b in skel}
        self.t = {b[0]: b[3] for b in skel}
        self.legs, self.springs, self.floor = legs, springs, floor or {}

    def solve(self, pose):
        """pose: bone -> local 3x3 (optional), 'root' -> offset, 'feet' -> leg -> (toe joint xyz, foot pitch, toe pitch, yaw), 'move' -> bone offsets"""
        R, P, mv = {}, {}, pose.get('move', {})
        limb = {b: l for l, c in self.legs.items() for b in c}
        for n in self.names:
            p = self.parent[n]
            if n in limb:
                if n == self.legs[limb[n]][0]:
                    self.leg(limb[n], pose, R, P)
                continue
            q = pose.get(n, np.eye(3))
            if p is None:
                R[n], P[n] = q, self.h[n] + pose.get('root', 0)
            else:
                R[n] = R[p] @ q
                if n in pose.get('aim', {}):  # world direction for the bone
                    R[n] = between(self.t[n] - self.h[n], A(*pose['aim'][n]))
                elif n in pose.get('rel', {}):  # full rotation as seen from the root bone (wings)
                    R[n] = R[self.names[0]] @ pose['rel'][n]
                P[n] = P[p] + R[p] @ (self.h[n] - self.h[p] + mv.get(n, 0))
        return R, P

    def leg(self, l, pose, R, P):
        up, lo, ft, toe = self.legs[l]
        p = self.parent[up]
        S = P[p] + R[p] @ (self.h[up] - self.h[p])
        tgt, fp, tp, yaw, *roll = pose['feet'][l]          # optional fifth value: roll, for a lying body
        roll = ry(roll[0]) if roll else np.eye(3)
        Rf = rzz(yaw) @ rx(fp) @ roll
        W = A(*tgt) + Rf @ (self.h[ft] - self.h[toe])
        a, b = self.h[lo] - self.h[up], self.h[ft] - self.h[lo]
        la, lb = np.linalg.norm(a), np.linalg.norm(b)
        d = W - S
        L = np.linalg.norm(d)
        full = (la + lb) * .998
        Lc = max(L, abs(la - lb) + .02)
        if Lc > .95 * full:                     # nears full stretch softly, so that a knee never snaps straight
            Lc = full * (1 - .05 * math.exp(-(Lc / full - .95) / .05))
        d = d / (L + 1e-9)
        W = S + d * Lc
        n0 = nz(np.cross(a, b))
        body = R[p] @ pose.get(up, np.eye(3))
        n = body @ n0
        n = nz(n - d * (n @ d))
        side = np.cross(n, d)
        ca = (la * la + Lc * Lc - lb * lb) / (2 * la * Lc)
        ang = math.acos(max(-1, min(1, ca)))
        u = d * math.cos(ang) - side * math.sin(ang)
        E = S + u * la
        v = nz(W - E)
        fr = lambda x: np.stack([nz(x), n0, np.cross(nz(x), n0)], 1)
        frn = lambda x: np.stack([nz(x), n, np.cross(nz(x), n)], 1)
        R[up], P[up] = frn(u) @ fr(a).T, S
        R[lo], P[lo] = frn(v) @ fr(b).T, E
        R[ft], P[ft] = Rf, W
        R[toe], P[toe] = rzz(yaw) @ rx(tp) @ roll, W + Rf @ (self.h[toe] - self.h[ft])

    def children_update(self, R, P, loc, chain):
        for n in chain:
            p = self.parent[n]
            R[n] = R[p] @ loc[n]
            P[n] = P[p] + R[p] @ (self.h[n] - self.h[p])

    def bake(self, fn, dur, fps=20, loop=True, sub=4, warm=None, speed=0.):
        """fn(t) -> pose. Springs run at fps * sub; a loop is run a few times first so that they settle. speed: forward studs/s
        felt by the springs as drag. -> clip dict"""
        n = max(2, round(dur * fps))
        dt = dur / n / sub
        loops = (warm or max(2, math.ceil(3 / dur))) if loop else 0
        X, Vv = {}, {}
        frames = []
        total = (loops + 1) * n * sub
        pre = 0 if loop else 30 * sub  # let a one-shot settle on its first pose
        for s in range(-pre, total + 1):
            tt = max(0, s) * dt
            t = tt % dur if loop else min(tt, dur)
            if loop and s == total:
                t = 0.
            pose = fn(t)
            R, P = self.solve(pose)
            loc = {b: (R[self.parent[b]].T @ R[b] if self.parent[b] else R[b]) for b in self.names}
            want, still = dict(loc), dict(R)
            for chain, k, c in self.springs:
                for i, b in enumerate(chain):
                    p = self.parent[b]
                    Rt = R[p] @ want[b]
                    H = P[p] + R[p] @ (self.h[b] - self.h[p])
                    v0 = self.t[b] - self.h[b]
                    L = np.linalg.norm(v0)
                    goal = H + nz(still[b] @ v0 * .65 + Rt @ v0 * .35) * L  # mostly its own place: a chain must not add up into a whip
                    if b not in X:
                        X[b], Vv[b] = goal.copy(), A(0, 0, 0)
                    kk = k * (1 - .10 * i)
                    acc = kk * (goal - X[b]) - c * Vv[b] - A(0, speed * .6, 0)
                    Vv[b] = Vv[b] + acc * dt
                    x = X[b] + Vv[b] * dt
                    if b in self.floor and x[2] < self.floor[b]:
                        x[2] = self.floor[b]
                        Vv[b][2] = max(0, Vv[b][2])
                    x = H + nz(x - H) * L
                    X[b] = x
                    R[b] = between(Rt @ v0, x - H) @ Rt
                    P[b] = H
                    loc[b] = R[p].T @ R[b]
            if s >= loops * n * sub and (s - loops * n * sub) % sub == 0 and s >= 0:
                frames.append((loc, pose.get('root', A(0, 0, 0)), pose.get('move', {})))
        q = {}
        for b in self.names:
            Q = np.array([quat(f[0][b]) for f in frames])
            for i in range(1, len(Q)):
                if Q[i] @ Q[i - 1] < 0:
                    Q[i] *= -1
            if loop:
                Q[-1] = Q[0] * np.sign(Q[0] @ Q[-1])
            if np.abs(np.abs(Q[:, 3]) - 1).max() > 1e-6:
                q[b] = np.round(Q, 4).reshape(-1).tolist()
        p = {}
        for b in [self.names[0]] + sorted({k for f in frames for k in f[2]}):
            M = np.array([f[1] if b == self.names[0] else f[2].get(b, A(0, 0, 0)) for f in frames], float)
            if np.abs(M).max() > 1e-5:
                p[b] = np.round(M, 4).reshape(-1).tolist()
        return dict(fps=n / dur, dur=dur, n=n + 1, loop=loop, q=q, p=p)


class Track:
    """periodic smooth curve through (phase, values) rows: no corners anywhere, also not where the loop closes"""

    def __init__(self, rows):
        from scipy.interpolate import CubicSpline
        R = np.array(sorted(rows), float)
        self.f = CubicSpline(np.r_[R[:, 0], R[0, 0] + 1], np.vstack([R[:, 1:], R[:1, 1:]]), bc_type='periodic')

    def __call__(self, u):
        return self.f(u % 1)


def gallop_foot(duty, reach, air):
    """a leg's path over one stride: straight stance of length `reach` at ground speed, then `air` rows (phase, ahead, height, foot pitch)"""
    st = [(duty * k, reach * (.5 - k), 0) for k in (0, .25, .5, .75, 1)]
    pitch = (4, 0, -4, -20, -44)
    return Track([(*a, p) for a, p in zip(st, pitch)] + list(air))


def step(u, duty, L, lift, push=-38., curl=-70., land=8.):
    """one foot over a stride phase u in 0..1 -> (forward offset, height, foot pitch, toe pitch). Stance slides back at ground speed."""
    u %= 1
    if u < duty:
        s = u / duty
        r = ease((s - .62) / .38)
        fp = push * r + land * (1 - ease(s / .18))
        return L * (.5 - s), .10 * r * abs(push) / 38, fp, 0.
    s = (u - duty) / (1 - duty)
    y = -.5 + (ease(s) * .75 + s * .25) * 1.0
    over = math.sin(math.pi * min(1, s * 1.02))
    y += .06 * math.sin(math.pi * s) * math.sin(math.pi * s * 2) * -1
    z = lift * over**.85 + .10 * (1 - s)**3 * abs(push) / 38
    fp = push + (curl - push) * ease(s / .35) if s < .35 else curl + (land - curl) * ease((s - .35) / .6)
    tp = fp * .75 if s < .9 else fp * .75 * (1 - ease((s - .9) / .1))
    return L * y, max(z, .46 * math.sin(math.radians(max(0, -tp))) - .17), fp, tp  # toes clear the ground
