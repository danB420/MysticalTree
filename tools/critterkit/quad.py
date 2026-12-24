"""Shared posing for four-legged critters after the Foxcat and the Rabbit."""
from rig import *

sin, cos, pi, TAU = math.sin, math.cos, math.pi, 2 * math.pi
FL, FR, HL, HR = 'FL', 'FR', 'HL', 'HR'
F1 = lambda *a: float(key(*a))
wave_blink = lambda t, *at: max(max(0., 1 - abs(t - a) / .085)**.5 if abs(t - a) < .085 else 0. for a in at)


def track(T):
    return lambda t: (lambda *v: key(t, *zip(T, v)))


def cyc(rows):
    tr = Track(rows)
    return lambda u: [float(v) for v in tr(u)]


def bump(t, a, w):
    return max(0, sin(pi * (t - a) / w)) if 0 < t - a < w else 0


class Quad:
    """rest places of the toe joints: front (x, y, z), hind (x, y, z); tips = second ear bones? ; lid = how far the lids slide"""

    def __init__(s, front, hind, springs, lid=.25, tip=False, tail=(), floor=None, ears=True):
        s.f, s.h, s.springs, s.lid, s.tip, s.tail, s.floor, s.ears = A(*front), A(*hind), springs, lid, tip, tail, floor, ears
        s.TZ = max(front[2], hind[2])

    def rig(s, sk):
        legs = {k + d: tuple(n + d for n in b) for k, b in (('F', ('FArm', 'FLeg', 'FFoot', 'FToe')), ('H', ('HThigh', 'HShin', 'HFoot', 'HToe'))) for d in 'RL'}
        return Rig(sk, legs, s.springs, s.floor)

    def at(s, leg):
        b = s.f if leg[0] == 'F' else s.h
        return b * A(1 if leg[1] == 'R' else -1, 1, 1)

    def P(s, **k):
        """rest pose with parts replaced. Angles (pitch, yaw, roll); front/hind = (ahead, up, foot pitch[, wider]) for both or per side"""
        p = dict(root=A(0, 0, 0), feet={l: (tuple(s.at(l)), 0, 0, 0) for l in (FR, FL, HR, HL)}, move={}, aim={})
        for n, v in k.items():
            if n in ('feet', 'move', 'aim'):
                p[n] = {**p[n], **v}
            elif n == 'root':
                p[n] = A(*v)
            elif n == 'rootrot':
                p['Root'] = rot(*v)
            elif n == 'ears':                  # (back, spread)
                for d, e in (('L', -1), ('R', 1)):
                    a = v[d] if isinstance(v, dict) else v
                    p['Ear' + d] = rot(a[0], a[2] * -e if len(a) > 2 else 0, a[1] * e)
                    if s.tip:
                        p['EarTip' + d] = rot(a[0] * .5, 0, 0)
            elif n == 'jaw':
                p['Jaw'] = rot(-v)
            elif n == 'tail':
                for b, a in zip(s.tail, v):
                    p[b] = rot(*a)
            elif n in ('front', 'hind'):
                for d in 'LR':
                    a = v[d] if isinstance(v, dict) else v
                    l = n[0].upper() + d
                    b = s.at(l)
                    p['feet'][l] = ((b[0] + (a[3] if len(a) > 3 else 0) * (1 if d == 'R' else -1), b[1] + a[0], b[2] + a[1]), a[2], a[2] * (.8 if a[2] < 0 else 1), 0)
            else:
                p[n] = rot(*v)
        return p

    def lids(s, p, k):
        if k > .02:
            p['move'] = {**p['move'], 'Lid': A(0, s.lid * k, 0)}
        return p

    def steps(s, t, phases, duty, L, lift, push=-38, curl=-70, narrow=0., dy=(0, 0)):
        out = {}
        for l, ph in phases.items():
            b, fr = s.at(l), l[0] == 'F'
            y, z, fp, tp = step(t + ph, duty, L, lift * (1 if fr else .85), push, curl * (1 if fr else .8))
            out[l] = ((b[0] * (1 - narrow), b[1] + y + dy[0 if fr else 1], b[2] + max(z, 0)), fp, tp, 0)
        return out

    def gallop(s, t, touch, tracks, duty, dy=(0, 0), narrow=0., toe=.75):
        """touch: leg -> phase of its landing; tracks: (front, hind) from gallop rows"""
        out = {}
        for l, at in touch.items():
            b, fr = s.at(l), l[0] == 'F'
            u = (t - at) % 1
            y, z, fp = tracks[0 if fr else 1](u)
            air = ease((u - duty * .8) / .10) * (1 - ease((u - .88) / .12))
            out[l] = ((b[0] * (1 - narrow), b[1] + dy[0 if fr else 1] + y, b[2] + max(z, 0)), fp, fp * toe * air, 0)
        return out

    def lying(s, side_x, f, ro, rows):
        """feet of a creature that has rolled on its side: blends from standing (f = 0) to rows leg -> (x, y, z)"""
        return {l: (tuple(s.at(l) * (1 - f) + A(*rows[l]) * f), -30 * f, -40 * f, 0, ro) for l in rows}


def stance(duty, reach, land=8, push=-46):
    return [(duty * k, reach * (.5 - k), h, p) for k, h, p in ((0, 0, land), (.25, 0, 0), (.5, 0, 0), (.75, .02, push * .3), (1, .12, push))]


def bake(rig_, CLIPS, REAL, STRIDE, drag, fast=60):
    out = {}
    for n, (f, d, loop) in CLIPS.items():
        real = REAL.get(n, d)
        c = rig_.bake(lambda t: f(t * d / real), real, fast if n in STRIDE else 24 if real > .6 else 40, loop, speed=drag.get(n, 0))
        if n in STRIDE:
            c['stride'] = STRIDE[n]
        out[n] = c
    return out
