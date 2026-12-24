"""Frog Warlock animation: sits, croaks, hops on the server's clock (.85 s: down till .22, in the air till .78)."""
from quad import *
import frog

Q = Quad((.66, .82, .10), (1.20, -.62, .10), [(['HatMid', 'HatTip'], 230, 11), (['Cape', 'CapeEnd'], 330, 18), (['CapeSL'], 260, 13), (['CapeSR'], 260, 13)], lid=.30, floor=dict(CapeEnd=.10))
P, lids, rig = Q.P, Q.lids, Q.rig
TZ = Q.TZ


def croak(k, tip=0.):
    m = {}
    if abs(k) > .01:
        m['Throat'] = A(0, .30 * k, -.10 * k)
    if tip:
        m['TongueTip'] = A(0, tip, 0)
    return m


def idle(t):
    """6 s: breathes with its throat, looks round under its hat, croaks twice, shuffles a hand"""
    b = sin(TAU * t / 2)
    yaw = F1(t, (0, 0), (.7, 0), (1.0, 26), (2.0, 24), (2.35, 0), (4.5, 0), (4.8, -28), (5.5, -26), (5.85, 0), (6, 0))
    cr = bump(t, 2.65, .45) + bump(t, 3.25, .60)
    h = bump(t, 4.1, .5)
    p = P(root=(.02 * sin(TAU * t / 6), 0, .02 * b - .02 + .04 * cr), Chest=(1.2 * b + 3 * cr, yaw * .12, 0), Head=(-1.2 * b + 7 * cr, yaw * .8, yaw * .08), Hat=(1.2 * b - 5 * cr, 0, -yaw * .06), jaw=1 + 5 * cr, move=croak(.14 * (1 + sin(TAU * 2 * t)) * (1 - min(1, cr)) + cr), front=dict(L=(.10 * h, .22 * h, -22 * h), R=(0, 0, 0)))
    return lids(p, wave_blink(t, .85, 2.2, 3.95, 4.62, 5.7))


def hop(t):
    """one hop, 0..1"""
    K = track([0, .10, .22, .34, .50, .66, .78, .88, 1])(t)
    f = lambda *v: float(K(*v))
    return P(root=(0, f(0, -.08, .22, .10, 0, -.05, .05, .05, 0), f(0, -.20, .22, 1.50, 2.05, 1.45, .04, -.22, 0)), rootrot=(f(0, -3, 20, 22, 2, -15, -13, -2, 0), 0, 0), Chest=(f(0, 0, 4, 2, 0, 4, 4, 0, 0), 0, 0), Head=(f(0, 5, -10, -14, 0, 10, 8, -4, 0), 0, 0), Hat=(f(0, 3, -6, -5, 3, 6, 0, -5, 0), 0, 0),
             front=(f(0, 0, .06, -.55, -.40, .45, .32, .05, 0), f(0, 0, .22, 1.20, 1.85, 1.30, .04, 0, 0), f(0, 0, -20, -80, -60, -5, 0, 0, 0), f(0, 0, 0, .10, .12, .08, 0, 0, 0)),
             hind=(f(0, 0, -.04, -1.45, -1.35, -.10, .06, 0, 0), f(0, 0, 0, .75, 1.55, 1.55, .22, 0, 0), f(0, 0, -36, -98, -92, -38, 0, 0, 0), f(0, 0, 0, -.25, -.20, .08, .05, 0, 0)), jaw=f(1, 1, 4, 4, 2, 2, 2, 1, 1), move=croak(f(.1, .3, 0, 0, 0, .1, .2, .5, .1)))


def hex_wind(t):
    """hex_hop .85: sinks flat, trembles, the throat swells, the hat stands on end"""
    k = ease(t / .40)
    j = ease((t - .74) / .11)
    s = sin(TAU * 9 * t) * k * (1 - j)
    return P(root=(.035 * s, -.12 * k + .20 * j, -.24 * k + .34 * j), rootrot=(-5 * k + 24 * j, 0, 1.5 * s), Chest=(5 * k, 0, 0), Head=(12 * k - 8 * j, 0, 0), Hat=(-13 * k + 6 * j, 0, 2 * s), HatMid=(-14 * k, 0, 0), jaw=1 + 5 * k, move=croak(1.1 * k * (1 - j)), front=(.10 * k, 0, 0, .10 * k), hind=(0, 0, -20 * j))


def hex_air(t):
    """0..1: a high leap, limbs flung wide, then feet first onto the spot"""
    K = track([0, .16, .45, .74, 1])(t)
    f = lambda *v: float(K(*v))
    return P(root=(0, 0, f(.1, .8, 1.3, .9, .1)), rootrot=(f(19, 30, 6, -4, 0), 0, 0), Head=(f(4, -10, -4, 14, 10), 0, 0), Hat=(f(-7, 0, 6, 12, 4), 0, 0), front=(f(.05, .1, .55, .5, .2), f(.1, 1.5, 2.1, 1.5, .1), f(-20, -70, -10, 20, 0), f(0, .3, .55, .45, .15)), hind=(f(0, -1.3, -.9, .25, .1), f(0, .25, .9, 1.0, .1), f(-20, -92, -70, 0, 0), f(0, -.1, .30, .35, .15)), jaw=f(4, 12, 16, 12, 6))


def hex_land(t):
    """1.0: splashes down flat, wobbles, straightens its hat"""
    K = track([0, .08, .24, .42, .64, 1.0])(t)
    f = lambda *v: float(K(*v))
    return P(root=(0, 0, f(.1, -.30, -.26, .06, -.03, 0)), rootrot=(f(0, -3, -2, 2, 0, 0), 0, f(0, 0, 3, -3, 1, 0)), Chest=(f(0, 5, 4, -1, 0, 0), 0, 0), Head=(f(10, -8, -5, 4, 0, 0), 0, f(0, 0, -5, 5, -2, 0)), Hat=(f(4, -16, -10, 6, -2, 0), 0, f(0, 0, 8, 8, 3, 0)), front=(.20 * f(1, 1, 1, .5, 0, 0), 0, 0, .32 * f(.5, 1, 1, .4, 0, 0)), hind=(0, 0, 0, .18 * f(1, 1, 1, .4, 0, 0)), jaw=f(6, 14, 9, 3, 1, 1), move=croak(f(0, .8, .5, .1, .3, .1)))


def spit(t):
    """bog_spit .7 + .4: draws in, cheeks full, leans back, spits"""
    K = track([0, .26, .56, .70, .78, 1.1])(t)
    f = lambda *v: float(K(*v))
    return P(root=(0, f(0, -.12, -.22, .20, .14, 0), f(0, -.04, .06, -.02, -.06, 0)), rootrot=(f(0, 6, 13, -6, -4, 0), 0, 0), Chest=(f(0, 4, 8, -4, -2, 0), 0, 0), Head=(f(0, 4, 12, -4, -6, 0), 0, 0), Hat=(f(0, -2, -8, 10, 8, 0), 0, 0), jaw=f(1, 2, 0, 34, 24, 1), move=croak(f(.1, .8, 1.35, 0, 0, .1)), front=(f(0, 0, .04, .04, 0, 0), 0, 0))


def lash(t):
    """tongue_lash .6 + .3: takes aim, mouth springs open, the tongue flies out at .6 and snaps back"""
    K = track([0, .24, .50, .60, .68, .90])(t)
    f = lambda *v: float(K(*v))
    tip = float(key(t, (0, 0), (.50, 0), (.60, 13.2), (.65, 13.4), (.80, 0), (.90, 0)))
    p = P(root=(0, f(0, -.10, -.18, .22, .16, 0), f(0, -.08, -.10, .02, 0, 0)), rootrot=(f(0, -2, -3, 2, 1, 0), 0, 0), Head=(f(0, 2, 3, 7, 6, 0), 0, f(0, 3, 4, 0, 0, 0)), Hat=(f(0, 2, 3, -9, -4, 0), 0, 0), jaw=f(1, 2, 6, 27, 25, 1), Tongue=(f(0, 0, 0, 16, 17, 0), 0, 0), move=croak(f(.1, .5, .6, 0, 0, .1), tip))
    return lids(p, .30 * f(0, .8, 1, 0, 0, 0))


def winded(t):
    b, c = sin(TAU * 2 * t), sin(TAU * t)
    p = P(root=(.03 * c, 0, -.12 + .03 * b), rootrot=(-3 + b, 0, 1.2 * c), Chest=(-3 + 2 * b, 0, 0), Head=(-5 + 3 * b, 0, 3 * c), Hat=(-9 - 2 * b, 0, 7 + 2 * c), jaw=9 + 4 * b, move=croak(.4 + .35 * b), front=(.12, 0, 0, .15))
    return lids(p, max(.36, wave_blink(t, .55)))


def hurt(t):
    K = track([0, .06, .16, .30, .45])(t)
    k = float(K(0, 1, .8, .2, 0))
    return lids(P(root=(.05 * k, -.22 * k, -.10 * k), rootrot=(9 * k, 7 * k, 6 * k), Head=(float(K(0, 12, -7, -3, 0)), 8 * k, -9 * k), Hat=(12 * k, 0, -10 * k), jaw=1 + 22 * k, front=dict(R=(.05 * k, .22 * k, -16 * k), L=(0, 0, 0))), k)


def death(t):
    """1.4: hiccups, all four legs slide away, flat on its belly, the hat sinks over its eyes"""
    K = track([0, .16, .38, .62, .80, 1.4])(t)
    f = lambda *v: float(K(*v))
    p = P(root=(0, f(0, -.05, .05, .10, .10, .10), f(0, .28, -.05, -.34, -.30, -.33)), rootrot=(f(0, 10, 4, -3, -1, -2), f(0, 4, 8, 10, 10, 10), f(0, -4, 4, 5, 3, 4)), Chest=(f(0, 4, 2, -8, -6, -7), 0, 0), Head=(f(0, 14, 4, -10, -4, -8), 0, f(0, 0, 4, 10, 8, 9)), Hat=(f(0, 8, 2, -16, -14, -17), 0, f(0, 0, 4, 10, 9, 10)), move={'Hat': A(0, f(0, 0, .05, .16, .16, .18), f(0, .12, .04, -.14, -.12, -.16)), **croak(f(.1, .9, .3, .4, .2, 0))},
          front=dict(R=(f(0, .05, .35, .60, .62, .62), f(0, .28, .05, 0, 0, 0), 0, f(0, 0, .30, .62, .62, .62)), L=(f(0, .05, .25, .40, .42, .42), f(0, .28, .05, 0, 0, 0), 0, f(0, 0, .35, .75, .75, .75))), hind=(f(0, 0, -.35, -.95, -1.0, -1.0), f(0, .20, .05, .02, .02, .02), f(0, 0, -20, -10, -8, -8), f(0, 0, .15, .25, .25, .25)), jaw=f(1, 24, 10, 6, 3, 3))
    return lids(p, f(0, .6, .2, .8, 1, 1))


CLIPS = dict(idle=(idle, 6, True), hop=(hop, 1, True), hex_wind=(hex_wind, .85, False), hex_air=(hex_air, 1, False), hex_land=(hex_land, 1.0, False), spit=(spit, 1.1, False), lash=(lash, .9, False), winded=(winded, 1, True), hurt=(hurt, .45, False), death=(death, 1.4, False))
REAL = dict(hop=.85, hex_air=.65)


def bake(sk, _bake=bake):
    return _bake(rig(sk), CLIPS, REAL, {'hop': 0}, {}, 40)
