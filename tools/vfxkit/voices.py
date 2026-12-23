"""Weapon sound set 3 (2026-12-23). dan on set 2: "really simple", "a bow and a spell doesnt sound the same".
Every weapon type is built from its own material: steel, wood and string, crystal, bone. Each sound has an onset, a
moving body and a soft tail; a set of "touch" layers (leaves, embers, moonlight ...) is played on top per weapon.
One family: the same forest air, the same scale (A major pentatonic) and the same soft room for all of them.
Usage: python3 voices.py <out folder>. Writes the clips, atlas_voices.wav and clips.txt (lines for Config/SoundPack)."""
import os, sys
import numpy as np, scipy.signal as sg, scipy.io.wavfile as wf

SR = 44100
OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
A = 440.0
SCALE = [0, 2, 4, 7, 9]  # A major pentatonic


def note(i, octave=0):
    return A * 2 ** (octave + i // 5 + SCALE[i % 5] / 12)


# Building blocks ----------------------------------------------------------------------------------------------------

def tt(d): return np.arange(int(SR * d)) / SR
def unit(s): return s / (np.abs(s).max() + 1e-9)
def decay(d, a, dec): x = tt(d); return np.minimum(x / a, 1) * np.exp(-np.maximum(x - a, 0) / dec)
def lp(x, f, o=2): return sg.sosfilt(sg.butter(o, f, fs=SR, output='sos'), x)
def hp(x, f, o=2): return sg.sosfilt(sg.butter(o, f, 'high', fs=SR, output='sos'), x)
def bp(x, lo, hi, o=2): return sg.sosfilt(sg.butter(o, [lo, hi], 'band', fs=SR, output='sos'), x)
def sat(x, k=1.5): return np.tanh(k * unit(x)) / np.tanh(k)


def air(r, d, freq, width=0.5, level=None, formants=((1, 1.0), (2.1, 0.35), (3.4, 0.14))):
    """Moving air: noise whose bands glide smoothly along freq(k), k = 0..1. No steps, no graininess."""
    n = int(SR * d); L, H = 1024, 128
    f, tm, Z = sg.stft(r.standard_normal(n + L), SR, nperseg=L, noverlap=L - H)
    k = np.clip(tm / d, 0, 1); c = freq(k); logf = np.log2(np.maximum(f, 20))[:, None]
    M = sum(g * np.exp(-0.5 * ((logf - np.log2(c * m)[None]) / width) ** 2) for m, g in formants)
    _, y = sg.istft(Z * M, SR, nperseg=L, noverlap=L - H)
    y = unit(y[:n]); k = np.arange(n) / n
    return y * (level(k) if level else 1)


def pass_by(lo, top, end, at=0.45):
    """Pitch of something sweeping past the ear: up to the closest point, then falling away."""
    def f(k):
        up = lo * (top / lo) ** np.clip(k / at, 0, 1) ** 1.4
        return np.where(k < at, up, top * (end / top) ** (np.clip((k - at) / (1 - at), 0, 1) ** 0.7))
    return f


def hump(at=0.45, rise=2.0, fall=1.7):
    return lambda k: np.where(k < at, (k / at) ** rise, np.clip((1 - k) / (1 - at), 0, 1) ** fall)


def modes(exc, d, f0, table):
    """A struck body: `exc` rings a few resonances. table = (ratio, seconds, gain)."""
    n = int(SR * d); x = np.zeros(n); x[:min(n, len(exc))] = exc[:n]; y = np.zeros(n)
    for ratio, sec, g in table:
        f = f0 * ratio
        if f > 17000: continue
        p = np.exp(-1 / (sec * SR)); w = 2 * np.pi * f / SR
        y += g * unit(sg.lfilter([1 - p], [1, -2 * p * np.cos(w), p * p], x))
    return unit(y)


def tap(r, d=0.006, lo=400, hi=8000):
    """A contact: a few milliseconds of noise, the way fingers, wood or metal meet."""
    return unit(bp(r.standard_normal(int(SR * (d + 0.01))), lo, hi) * decay(d + 0.01, 0.0004, d / 2.5))


STEEL = ((1, .34, 1), (1.02, .30, .6), (2.76, .20, .55), (2.79, .17, .3), (5.4, .11, .3), (8.9, .06, .14))
WOOD = ((1, .035, 1), (2.45, .022, .6), (4.1, .014, .4), (6.3, .008, .2))
BONE = ((1, .05, 1), (1.9, .035, .7), (3.2, .02, .5), (5.1, .012, .3))
CRYSTAL = ((1, .5, 1), (1.004, .45, .6), (2.0, .3, .35), (3.01, .2, .16), (4.2, .1, .08))
BRONZE = ((.5, 1.4, .6), (1, 1.1, 1), (1.19, .9, .5), (1.5, .7, .35), (2, .6, .4), (2.74, .35, .22), (3.76, .22, .12))


def string(r, d, f, damp=0.994, bright=3500, bend=0.06):
    """A plucked bowstring: a tight string that starts sharp and is stopped by the hand."""
    n = int(SR * d); N = int(SR / f); burst = lp(r.uniform(-1, 1, N), bright)
    x = np.zeros(n); x[:N] = burst - burst.mean()
    a = np.zeros(N + 2); a[0] = 1; a[N] = -damp * .5; a[N + 1] = -damp * .5
    y = sg.lfilter([1], a, x); s = tt(d)
    warp = np.clip(np.cumsum(1 + bend * np.exp(-s / .03)), 0, n - 1)  # tension bends the pitch down
    return unit(np.interp(warp, np.arange(n), y))


def thump(f0, f1, dec, d):
    s = tt(d); f = f1 + (f0 - f1) * np.exp(-s / .02)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * decay(d, .002, dec)


def grit(r, d, n, lo, hi, dec=.01, shape=1.0):
    """Many tiny contacts: leaves, chips, sparks."""
    o = np.zeros(int(SR * (d + .08)))
    for q in np.sort(r.random(n) ** shape) * d:
        c = r.uniform(lo, hi); g = bp(r.standard_normal(int(SR * .05)), c * .75, min(c * 1.3, 18000)) * decay(.05, .0006, dec * r.uniform(.5, 1.5))
        i = int(q * SR); m = min(len(g), len(o) - i); o[i:i + m] += unit(g)[:m] * r.uniform(.25, 1)
    return unit(o)


def voice(f, d, a=.02, dec=.3, vib=.004, breath=0.0, r=None, harm=(1, .32, .12, .05)):
    """A soft sung tone with slow beating, for magic."""
    s = tt(d); y = np.zeros(len(s))
    for det in (.997, 1.0, 1.0035):
        ph = 2 * np.pi * np.cumsum(f * det * (1 + vib * np.sin(2 * np.pi * 5.3 * s + det * 40))) / SR
        y += sum(h * np.sin((j + 1) * ph) for j, h in enumerate(harm))
    if breath and r is not None:
        y = unit(y) + breath * unit(bp(r.standard_normal(len(s)), f * 1.6, f * 5))
    return unit(y) * decay(d, a, dec)


def gather(r, d, lo, hi):
    """The breath a spell takes before it leaves: air and tone rushing together."""
    s = tt(d); k = s / d; f = lo * (hi / lo) ** (k ** 1.6)
    t = np.sin(2 * np.pi * np.cumsum(f) / SR) + .5 * np.sin(2 * np.pi * np.cumsum(f * 1.498) / SR)
    e = k ** 2.2 * np.clip((1 - k) / .08, 0, 1)
    return unit((.55 * unit(t) + air(r, d, lambda q: lo * 2 * (hi * 2.4 / lo / 2) ** q, .5)) * e)


def chimes(r, start, n, step, octave=1, dec=.8, spread=.012, up=True):
    out = []
    for j in range(n):
        f = note(start + (j if up else -j), octave)
        s = modes(tap(r, .002, 1500, 12000), .9 * dec + .2, f, tuple((q, sec * dec, g) for q, sec, g in CRYSTAL))
        out.append((max(0, j * step + r.uniform(-spread, spread)), s, .9 ** j))
    return out


def mix(*parts):
    n = max(int(p[0] * SR) + len(p[1]) for p in parts); o = np.zeros(n)
    for at, s, g in parts:
        s = s.copy(); m = min(len(s) // 3, int(SR * .02)); s[-m:] *= np.linspace(1, 0, m) ** 2
        i = int(at * SR); o[i:i + len(s)] += g * s
    return o


# The forest around it: a few early taps from the trunks, then a short soft tail. Shared by every sound.
_r = np.random.default_rng(99)
def _forest(sec, dark):
    n = int(SR * sec); s = np.arange(n) / SR
    ir = lp(_r.standard_normal(n), dark) * np.exp(-s / (sec / 4.5)) * np.minimum(s / .03, 1)
    ir /= np.sqrt((ir ** 2).sum()); e = np.zeros(n)
    for at, g in ((.017, .5), (.029, .38), (.043, .3), (.061, .2), (.083, .13)): e[int(at * SR)] = g
    return lp(e, dark * 1.3, 1) + .55 * ir
ROOMS = {'near': (_forest(.5, 5200), .16), 'mid': (_forest(.9, 4800), .24), 'wide': (_forest(1.6, 4300), .32)}

def loudness(s):
    """Loudest 120 ms as the ear hears it (dB): A-weighted, so deep blows and bright cuts can be matched."""
    n = len(s) + SR // 4; f = np.fft.rfftfreq(n, 1 / SR); f2 = f * f
    a = 1.2589 * 12194 ** 2 * f2 * f2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194 ** 2))
    y = np.fft.irfft(np.fft.rfft(s, n) * a, n); w = int(SR * .12)
    return 10 * np.log10(np.convolve(y * y, np.ones(w) / w).max() + 1e-12)


clips = {}
def put(name, s, level=-3.0, room='mid', drive=1.2):
    """level: 0 is the heaviest blow in the game, every other sound is set against it by ear loudness."""
    ir, wet = ROOMS[room]; s = sat(hp(s, 45), drive)
    y = np.concatenate([s, np.zeros(len(ir))]); w = sg.fftconvolve(s, ir)[:len(y)]
    y[:len(w)] += wet * unit(w)
    y = unit(y); y = y[:np.where(np.abs(y) > 5e-3)[0][-1] + 1]
    m = min(len(y) // 4, int(SR * .09)); y[-m:] *= np.linspace(1, 0, m) ** 1.5
    y = lp(y, 9000, 1)  # soft top: nothing in this forest hisses
    y *= 10 ** ((level - 14 - loudness(y)) / 20)
    top = np.abs(y).max()
    clips[name] = y if top < .7 else np.where(np.abs(y) < .6, y, np.sign(y) * (.6 + .36 * np.tanh((np.abs(y) - .6) / .36)))


def each(n, base, seed):
    """n takes of one sound: own dice, slightly different size."""
    for i in range(n):
        yield f"{base}_{i + 1}", np.random.default_rng(seed * 100 + i), [1, 1.05, .955, 1.1, .92][i]


# Blades --------------------------------------------------------------------------------------------------------------

for name, r, k in each(4, 'v_sword', 1):  # quick steel: grip, air, the flat of the blade singing
    w = air(r, .3, pass_by(420 * k, 3000 * k, 900 * k, .4), .42, hump(.4))
    hum = modes(w, .55, 1240 * k, STEEL)
    put(name, mix((0, tap(r, .004, 700, 3000), .16), (.0, w, 1), (.035, hum, .17), (.05, air(r, .2, pass_by(3800 * k, 7200 * k, 4200 * k, .3), .35, hump(.3)), .22), (.02, thump(210 * k, 90, .035, .15), .2)), -4, 'near')
for name, r, k in each(3, 'v_dagger', 2):  # short, dry and high, two edges close together
    w = air(r, .15, pass_by(900 * k, 3900 * k, 1700 * k, .35), .36, hump(.35, 1.5))
    put(name, mix((0, w, 1), (.028, air(r, .11, pass_by(2000 * k, 5600 * k, 3000 * k, .3), .3, hump(.3)), .45), (.02, modes(w, .3, 2650 * k, tuple((a, b * .4, c) for a, b, c in STEEL)), .13), (0, tap(r, .003, 1500, 6000), .14)), -6, 'near')
for name, r, k in each(3, 'v_axe', 3):  # a heavy head on a wooden shaft
    w = air(r, .4, pass_by(150 * k, 1250 * k, 300 * k, .4), .5, hump(.4, 2.4))
    put(name, mix((0, modes(tap(r, .004, 200, 2500), .12, 290 * k, WOOD), .2), (0, w, 1), (.04, air(r, .28, pass_by(1100 * k, 2700 * k, 1200 * k, .45), .4, hump(.45)), .34), (.11, thump(135 * k, 62, .07, .25), .5), (.13, modes(w, .4, 690 * k, tuple((a, b * .5, c) for a, b, c in STEEL)), .1)), -3, 'mid', 1.5)
for name, r, k in each(3, 'v_mace', 4):  # blunt: mostly weight, a little cloth and wood
    w = air(r, .4, pass_by(110 * k, 700 * k, 190 * k, .42), .55, hump(.42, 2.8))
    put(name, mix((0, w, 1), (.13, thump(120 * k, 48, .1, .35), .7), (.05, air(r, .24, pass_by(500, 1500 * k, 600, .5), .45, hump(.5)), .28), (.0, modes(tap(r, .005, 150, 1800), .12, 210 * k, WOOD), .22)), -3, 'mid', 1.6)
for name, r, k in each(3, 'v_great', 5):  # two hands, a long blade: slow swell and a low steel hum
    w = air(r, .54, pass_by(130 * k, 1500 * k, 260 * k, .38), .48, hump(.38, 2.6))
    hum = modes(w, .8, 520 * k, STEEL)
    put(name, mix((0, w, 1), (.08, hum, .2), (.09, air(r, .3, pass_by(1500 * k, 4200 * k, 1700 * k, .4), .36, hump(.4)), .3), (.14, thump(125 * k, 50, .1, .35), .55), (0, tap(r, .006, 400, 2200), .1)), -3, 'mid', 1.4)
for name, r, k in each(3, 'v_warstaff', 6):  # a spinning pole: wood whistle, two passes
    put(name, mix((0, air(r, .28, pass_by(300 * k, 1700 * k, 500 * k, .45), .38, hump(.45)), .9), (.13, air(r, .24, pass_by(380 * k, 2100 * k, 650 * k, .4), .36, hump(.4)), .7), (.05, voice(note(0, -1) * k, .4, .05, .09, r=r), .1), (.1, modes(tap(r, .004, 200, 2000), .12, 330 * k, WOOD), .16)), -4, 'near')
for name, r, k in each(3, 'v_finish', 7):  # the last blow of a combo: a push of air and a bright edge
    w = air(r, .34, pass_by(260 * k, 3400 * k, 500 * k, .34), .5, hump(.34))
    put(name, mix((0, w, 1), (.09, thump(170 * k, 48, .09, .35), .8), (.1, modes(tap(r, .003, 1500, 9000), .9, 1480 * k, STEEL), .16), (.12, grit(r, .22, 12, 2500, 8000, .006, 1.6), .1)), -3, 'mid', 1.5)
for name, r, k in each(3, 'v_slam', 8):  # ground: boom, split earth, stones falling back
    put(name, mix((0, thump(115 * k, 32, .19, .7), 1.2), (0, bp(r.standard_normal(int(SR * .3)), 90, 1100) * decay(.3, .001, .06) * .28, 1), (.005, tap(r, .012, 700, 4000), .3), (.06, grit(r, .55, 34, 500, 3200, .014, 1.7), .34), (.03, air(r, .6, lambda q: 900 * (.25) ** q, .6, lambda q: (1 - q) ** 2), .3)), -2, 'wide', 1.9)
r = np.random.default_rng(90)
put('v_rising', mix((0, air(r, .16, pass_by(300, 900, 700, .7), .5, hump(.7)), .4), (.05, air(r, .46, pass_by(380, 4600, 2200, .55), .45, hump(.5)), 1), (.12, modes(tap(r, .003, 1500, 9000), 1.1, 1108.7, STEEL), .16), (.08, thump(190, 60, .09, .3), .55), *[(.16 + a, s, .1 * g) for a, s, g in chimes(r, 5, 4, .055, 1, .6)]), -3, 'mid')

# Bows: string, wood and air ------------------------------------------------------------------------------------------

def creak(r, d, f, n):
    """Wood bending: small slips that come closer together."""
    o = np.zeros(int(SR * (d + .1))); k = 0.
    for j in range(n):
        q = (j / n) ** .75 * d + r.uniform(0, d / n * .5); g = modes(tap(r, .002, 200, 3000), .07, f * (1 + .35 * j / n) * r.uniform(.96, 1.04), WOOD)
        i = int(q * SR); m = min(len(g), len(o) - i); o[i:i + m] += g[:m] * r.uniform(.3, 1)
    return unit(o)

for name, r, k in each(2, 'v_draw', 10):  # nock click, string tightening, limbs bending
    s = tt(.75); f = 62 * k * (1 + .55 * s / .75)
    tense = lp(np.sign(np.sin(2 * np.pi * np.cumsum(f) / SR)) * r.uniform(.5, 1, len(s)), 900) * np.sin(np.pi * np.clip(s / .75, 0, 1)) ** .7
    put(name, mix((0, modes(tap(r, .003, 500, 5000), .08, 1150 * k, WOOD), .5), (.04, creak(r, .62, 420 * k, 17), .75), (.02, unit(tense), .16), (.05, air(r, .6, lambda q: 700 + 900 * q, .5, hump(.7)), .2)), -7, 'near')
for name, r, k in each(4, 'v_bow', 11):  # release: finger, string, limb knock, arrow leaving with its feathers
    s = tt(.4); flutter = 1 + .55 * np.sin(2 * np.pi * (46 - 28 * s / .4) * s)
    fly = air(r, .4, pass_by(2600 * k, 3600 * k, 1100 * k, .08), .38, lambda q: np.minimum(q / .04, 1) * (1 - q) ** 1.8) * flutter
    put(name, mix((0, tap(r, .003, 900, 6000), .35), (.002, string(r, .3, 196 * k, .945, 4200), .95), (.004, modes(tap(r, .004, 200, 2600), .14, 345 * k, WOOD), .6), (.0, thump(150 * k, 80, .03, .12), .4), (.012, fly, .5)), -4, 'near', 1.3)
for name, r, k in each(3, 'v_greatbow', 12):  # the same, as big as a door
    s = tt(.6); fly = air(r, .6, pass_by(1700 * k, 2600 * k, 520 * k, .07), .42, lambda q: np.minimum(q / .04, 1) * (1 - q) ** 1.6) * (1 + .5 * np.sin(2 * np.pi * (30 - 16 * s / .6) * s))
    put(name, mix((0, tap(r, .005, 500, 4500), .35), (.002, string(r, .5, 87 * k, .925, 2600), 1), (.004, modes(tap(r, .006, 100, 1600), .2, 185 * k, WOOD), .75), (0, thump(120 * k, 42, .1, .4), .85), (.015, fly, .6)), -3, 'mid', 1.6)
for name, r, k in each(4, 'v_crossbow', 13):  # trigger, latch, dead string thump, bolt gone
    put(name, mix((0, modes(tap(r, .0015, 1500, 9000), .05, 2900 * k, WOOD), .4), (.014, modes(tap(r, .003, 400, 5000), .1, 620 * k, WOOD), .85), (.015, string(r, .12, 262 * k, .93, 5000), .7), (.014, thump(190 * k, 85, .025, .1), .6), (.02, air(r, .2, pass_by(4600 * k, 5200 * k, 2200 * k, .06), .3, lambda q: (1 - q) ** 2), .45), (.075, modes(tap(r, .002, 800, 5000), .05, 1350 * k, WOOD), .14)), -5, 'near', 1.3)
r = np.random.default_rng(140)
put('v_pierce', mix((0, tap(r, .004, 700, 6000), .35), (.002, string(r, .45, 147, .95, 3800), .9), (.004, modes(tap(r, .005, 150, 2200), .16, 270, WOOD), .6), (.0, thump(150, 48, .08, .3), .7), (.01, air(r, .75, pass_by(5200, 6200, 900, .05), .3, lambda q: (1 - q) ** 1.7), .7), *[(.02 + a, s, .1 * g) for a, s, g in chimes(r, 7, 3, .04, 1, .5)]), -3, 'mid', 1.5)
put('v_volley', mix(*[(.02 * j, string(r, .2, 220 * (1 + .09 * j), .96, 4600), .5) for j in range(5)], *[(.02 * j, modes(tap(r, .003, 400, 5000), .1, 480 + 70 * j, WOOD), .4) for j in range(5)], (0, thump(200, 70, .05, .2), .6), (.03, air(r, .5, pass_by(4200, 5200, 1100, .08), .45, lambda q: (1 - q) ** 1.7), .8), (.05, grit(r, .35, 26, 2500, 7500, .008, 1.4), .3)), -3, 'mid', 1.4)
for name, r, k in each(2, 'v_songarrow', 15):  # a harp string in place of the bowstring
    f = [note(2, 0), note(4, 0)][int(name[-1]) - 1]
    put(name, mix((0, string(r, 1.1, f, .9985, 5200, .01), .8), (.055, string(r, 1., f * 1.5, .998, 5200, .01), .5), (.0, modes(tap(r, .004, 200, 2600), .12, 340, WOOD), .35), (.01, air(r, .4, pass_by(3000, 3800, 1300, .08), .36, lambda q: (1 - q) ** 1.8), .4), (.03, voice(f, .9, .08, .25, r=r), .16)), -4, 'wide')
put('v_swarm', mix((0, modes(tap(r, .003, 400, 5000), .1, 640, WOOD), .5), (.02, sum(unit(bp(np.sign(np.sin(2 * np.pi * np.cumsum(fr * (1 + .06 * np.sin(2 * np.pi * vr * tt(1.1) + vr))) / SR)), 300, 3200)) * np.exp(-((tt(1.1) - at) / wd) ** 2) for fr, vr, at, wd in ((188, 5.2, .25, .22), (214, 7.1, .45, .26), (243, 6.3, .62, .24), (171, 8.2, .8, .2))), .3), (0, air(r, .9, pass_by(900, 3600, 1300, .4), .45, hump(.35)), .6), (0, thump(190, 90, .05, .2), .5)), -6, 'mid')

# Magic: it gathers, then lets go ------------------------------------------------------------------------------------

for name, r, k in each(4, 'v_wand', 20):  # a flick of light: tiny gather, bright release, a comet tail
    n = [5, 7, 6, 8][int(name[-1]) - 1]; f = note(n, 0)
    s = tt(.3); zip_ = np.sin(2 * np.pi * np.cumsum(f * (1 + 1.6 * np.exp(-s / .028))) / SR + 1.3 * np.exp(-s / .05) * np.sin(2 * np.pi * f * 2.01 * s)) * decay(.3, .002, .07)
    put(name, mix((0, gather(r, .06, 700, 2600), .32), (.05, zip_, .7), (.05, modes(tap(r, .002, 2000, 12000), .8, f * 2, CRYSTAL), .26), (.05, air(r, .36, pass_by(2400, 5200 * k, 1600, .1), .42, lambda q: np.minimum(q / .05, 1) * (1 - q) ** 2), .45), (.05, thump(230 * k, 110, .03, .12), .4), (.09, grit(r, .28, 9, 5000, 11000, .008, 1.3), .1)), -5, 'mid')
for name, r, k in each(3, 'v_orb', 21):  # a round weight of magic: swell, deep "whomp", humming away
    f = [note(1, -1), note(2, -1), note(0, -1)][int(name[-1]) - 1]
    s = tt(.6); hum = (np.sin(2 * np.pi * np.cumsum(f * (1 + .7 * np.exp(-s / .05))) / SR) + .4 * np.sin(2 * np.pi * np.cumsum(f * 2.004 * (1 + .4 * np.exp(-s / .05))) / SR)) * (1 + .25 * np.sin(2 * np.pi * 11 * s)) * decay(.6, .008, .16)
    put(name, mix((0, gather(r, .1, 260, 900), .42), (.085, unit(hum), .8), (.085, thump(170 * k, 52, .08, .3), .7), (.085, air(r, .5, pass_by(700, 1900 * k, 420, .12), .5, lambda q: np.minimum(q / .08, 1) * (1 - q) ** 1.8), .55), (.1, modes(tap(r, .003, 1000, 8000), 1., f * 4, CRYSTAL), .16)), -4, 'mid', 1.4)
for name, r, k in each(3, 'v_splash', 22):  # the orb opens: soft burst, a ring of droplets
    put(name, mix((0, thump(150 * k, 46, .12, .45), .9), (0, air(r, .5, lambda q: 2600 * k * (.16) ** q, .6, lambda q: np.minimum(q / .02, 1) * (1 - q) ** 2.2), .8), (0, tap(r, .01, 500, 4500), .3), *[(.02 + a, s, .16 * g) for a, s, g in chimes(r, 8, 5, .035, 0, .6, up=False)]), -4, 'mid', 1.4)
r = np.random.default_rng(230)
put('v_burst_cast', mix((0, gather(r, .8, 200, 1300), .9), (0, voice(note(0, -1), .95, .4, .3, r=r, breath=.3), .3), *[(.12 + .13 * j, s, .12 + .02 * j) for j, (a, s, g) in enumerate(chimes(r, 2, 5, 0, 1, .5))]), -6, 'wide')
put('v_burst_land', mix((0, thump(140, 36, .2, .7), 1.1), (0, air(r, .9, lambda q: 3200 * (.09) ** q, .65, lambda q: np.minimum(q / .012, 1) * (1 - q) ** 2.4), 1), (0, tap(r, .014, 500, 6000), .4), *[(.01, voice(note(n, 0), 1.3, .006, .32, r=r), .13) for n in (0, 2, 3)], *[(.03 + a, s, .13 * g) for a, s, g in chimes(r, 5, 6, .05, 1, .8)], (.05, grit(r, .6, 26, 4000, 11000, .008, 1.6), .12)), -2, 'wide', 1.6)
s = tt(2.2); e = np.minimum(s / .16, 1) * np.clip((2.2 - s) / .4, 0, 1); fl = lp(r.standard_normal(len(s)), 9); fl = 1 + .35 * unit(fl)
fire = air(r, 2.2, lambda q: 520 + 260 * np.sin(q * 21), .7) * fl * e
put('v_beam', mix((0, gather(r, .16, 180, 700), .5), (.05, fire, .9), (.05, grit(r, 1.9, 90, 900, 5200, .008), .2), (.05, unit(sum(h * np.sin(2 * np.pi * 110 * m * s * 1.0 + 1.2 * np.sin(2 * np.pi * 3.1 * s)) for m, h in ((1, 1), (1.5, .5), (2.003, .4), (3, .16)))) * e, .3), (.08, thump(160, 52, .12, .4), .8)), -4, 'mid', 1.4)
for name, r, k in each(3, 'v_star', 24):  # falls in from above and rings where it lands
    f = note([4, 6, 5][int(name[-1]) - 1], 0)
    put(name, mix((0, thump(170 * k, 54, .08, .3), .9), (0, tap(r, .008, 700, 6000), .4), (0, modes(tap(r, .002, 1500, 12000), 1.2, f, CRYSTAL), .4), (.03, modes(tap(r, .002, 1500, 12000), .9, f * 1.5, CRYSTAL), .2), (0, air(r, .4, lambda q: 4200 * (.2) ** q, .5, lambda q: (1 - q) ** 2.2), .5), (.04, grit(r, .4, 14, 4500, 12000, .008, 1.5), .14)), -4, 'mid', 1.3)
s = tt(1.9); k_ = s / 1.9
put('v_vortex', mix((0, air(r, 1.9, lambda q: 500 * (1 + .75 * np.sin(2 * np.pi * (1.5 + 4 * q) * q)) + 350, .45, hump(.55, 1, 1.3)), .9), (0, voice(note(0, -2), 1.9, .5, .8, .02, r=r), .4), (.1, voice(note(3, -1), 1.7, .5, .6, .01, r=r), .16), *[(.2 + a, q, .09 * g) for a, q, g in chimes(r, 6, 7, .19, 1, .7, up=False)]), -4, 'wide')
put('v_sun', mix((0, gather(r, .35, 140, 600), .5), (.3, thump(100, 40, .4, 1.1), .8), (.3, air(r, 1.3, pass_by(350, 1500, 300, .2), .6, lambda q: np.minimum(q / .1, 1) * (1 - q) ** 1.5), .6), *[(.3 + .02 * j, voice(note(n, -1), 1.6, .12, .55, r=r), .2) for j, n in enumerate((0, 2, 3, 5))], *[(.36 + a, q, .1 * g) for a, q, g in chimes(r, 5, 6, .09, 0, .9)]), -4, 'wide')

def droplets(r, d, n):
    out = []
    for q in np.sort(r.random(n)) * d:
        f = note(int(r.integers(3, 11)), 0); s = tt(.16)
        out.append((q, np.sin(2 * np.pi * np.cumsum(f * (.55 + .45 * np.minimum(s / .02, 1) ** .5)) / SR) * decay(.16, .0015, .035), r.uniform(.15, .55)))
    return out
put('v_dew', mix(*droplets(r, 1.0, 17), (0, air(r, 1.1, pass_by(500, 1700, 700, .4), .5, hump(.35)), .35), (.05, voice(note(0, 0), 1.3, .25, .4, r=r, breath=.2), .2), (.2, voice(note(2, 0), 1.2, .25, .4, r=r), .13)), -5, 'wide')
put('v_spore', mix((0, air(r, .8, pass_by(300, 950, 260, .22), .6, lambda q: np.minimum(q / .06, 1) * (1 - q) ** 1.5), 1), (0, thump(150, 74, .1, .3), .6), (.03, modes(tap(r, .01, 100, 900), .2, 175, WOOD), .4), (.06, grit(r, .75, 46, 1800, 6500, .005), .25)), -4, 'mid', 1.3)
put('v_spore_burst', mix((0, thump(140, 38, .16, .6), 1), (0, air(r, .8, lambda q: 1900 * (.13) ** q, .65, lambda q: np.minimum(q / .012, 1) * (1 - q) ** 2), .95), (0, modes(tap(r, .012, 100, 1400), .2, 150, WOOD), .5), (.03, grit(r, .75, 60, 1800, 7000, .006, 1.4), .3)), -2, 'wide', 1.6)

# Big weapon abilities ------------------------------------------------------------------------------------------------

put('v_spin', mix(*[(.23 * j, air(r, .4, pass_by(170 + 20 * j, 1350 + 190 * j, 330, .48), .46, hump(.48)), .7 + .1 * j) for j in range(5)], (.0, air(r, 1.35, lambda q: 260 + 0 * q, .7, hump(.6, 1, 1)), .4), (.05, grit(r, 1.2, 40, 1800, 5500, .012), .2)), -3, 'mid', 1.4)
put('v_blink', mix((0, air(r, .15, lambda q: 700 * 9 ** q, .4, lambda q: q ** 2), .8), (.14, tap(r, .008, 1500, 9000), .5), (.14, air(r, .24, pass_by(5200, 6400, 1900, .08), .4, lambda q: (1 - q) ** 1.8), .9), (.14, thump(200, 70, .05, .2), .6), (.15, modes(tap(r, .002, 1500, 9000), .7, 1760, STEEL), .16), (.16, grit(r, .35, 18, 2500, 7500, .01, 1.5), .2)), -3, 'near', 1.3)
for name, r, k in each(3, 'v_root', 31):  # roots tearing up through soil
    put(name, mix((0, thump(130 * k, 42, .1, .35), .95), (0, bp(r.standard_normal(int(SR * .22)), 140, 1400) * decay(.22, .001, .05) * .3, 1), (.01, creak(r, .2, 300 * k, 9), .6), (.02, grit(r, .4, 30, 600, 3600, .01, 1.5), .45)), -3, 'mid', 1.7)
bell = modes(tap(r, .006, 200, 5000), 3.0, 220, BRONZE)
put('v_toll', mix((0, tap(r, .008, 400, 4000), .25), (0, bell, .9), (.004, modes(tap(r, .006, 200, 5000), 2.6, 221.3, BRONZE), .4), (0, thump(115, 40, .18, .6), .7), (.03, air(r, 1.1, pass_by(300, 1500, 350, .2), .55, hump(.2)), .3)), -3, 'wide')
put('v_dawn', mix((0, gather(r, .3, 330, 1300), .4), *[(.22 + .085 * j, modes(tap(r, .003, 1500, 9000), 1.2, note(3 + j, 0), STEEL), .2) for j in range(5)], (.22, air(r, .8, pass_by(900, 4600, 1500, .35), .45, hump(.3)), .5), (.24, voice(note(0, 0), 1.4, .15, .45, r=r), .22), (.24, voice(note(3, 0), 1.3, .15, .4, r=r), .13)), -4, 'wide')
put('v_bough', mix((0, creak(r, .85, 150, 24), .7), (.12, air(r, .8, pass_by(120, 750, 420, .85), .6, hump(.85, 2.4)), .9), (.25, grit(r, .6, 60, 2200, 7000, .012), .25), (.87, thump(105, 28, .28, .9), 1.5), (.87, bp(r.standard_normal(int(SR * .5)), 90, 1500) * decay(.5, .001, .1) * .3, 1.1), (.88, modes(tap(r, .012, 80, 1500), .3, 120, WOOD), .7), (.92, grit(r, .9, 80, 1500, 6500, .014, 1.7), .4)), -2, 'wide', 1.8)
put('v_sky', mix((0, tap(r, .02, 900, 9000), .7), (0, bp(r.standard_normal(int(SR * .7)), 60, 2600) * decay(.7, .001, .12) * .3, 1.1), (0, thump(105, 28, .32, 1.1), 1.3), (.015, creak(r, .3, 420, 12), .35), (.05, grit(r, .8, 40, 900, 5200, .014, 1.7), .3), (.02, modes(tap(r, .002, 1500, 12000), 1.3, note(5, 0), CRYSTAL), .16)), -2, 'wide', 1.8)

# Skulls: hollow bone and breath --------------------------------------------------------------------------------------

for name, r, k in each(3, 'v_skull', 40):  # a wisp leaves the skull
    f = note([0, 2, 1][int(name[-1]) - 1], 0); s = tt(.7)
    wisp = np.sin(2 * np.pi * np.cumsum(f * (.8 + .2 * np.minimum(s / .09, 1)) * (1 + .012 * np.sin(2 * np.pi * 7 * s))) / SR)
    put(name, mix((0, modes(tap(r, .004, 300, 3500), .16, 430 * k, BONE), .55), (.03, modes(tap(r, .003, 300, 3500), .12, 560 * k, BONE), .25), (.03, unit(wisp + 1.1 * unit(bp(r.standard_normal(len(s)), f * .92, f * 1.09)) + .5 * unit(bp(r.standard_normal(len(s)), f * 2.8, f * 3.3))) * decay(.7, .06, .16), .75), (.0, air(r, .5, pass_by(500, 1500 * k, 600, .3), .5, hump(.25)), .4)), -5, 'wide')
put('v_rally', mix((0, modes(tap(r, .006, 200, 2800), .2, 320, BONE), .5), (.05, thump(105, 52, .22, .6), .7), *[(.06 + .1 * j, voice(note(n, 0), 1.7, .16, .5, .006, .35, r), .26) for j, n in enumerate((0, 2, 3, 5))], (.0, air(r, 1.5, pass_by(300, 1700, 600, .35), .55, hump(.3)), .45), (.3, grit(r, .9, 14, 4500, 11000, .008), .08)), -4, 'wide')
put('v_moss_rally', mix((0, modes(tap(r, .008, 120, 1800), .25, 165, WOOD), .6), (.02, thump(92, 46, .28, .8), .8), *[(.05 + .11 * j, voice(note(n, -1), 1.7, .09, .5, .004, .25, r, (1, .55, .3, .16, .08)), .26) for j, n in enumerate((0, 3, 5))], (.05, grit(r, 1.2, 70, 1500, 5500, .012), .25), (0, air(r, 1.3, pass_by(250, 1100, 350, .35), .55, hump(.3)), .35)), -4, 'wide')
put('v_echo', mix(*[(.21 * j, voice(note(n, 0), 1.3, .03, .33, .005, .2, r), .4 * .72 ** j) for j, n in enumerate((3, 5, 3, 5))], (0, air(r, 1.2, pass_by(500, 2600, 800, .3), .5, hump(.3)), .35), *[(.1 + a, q, .1 * g) for a, q, g in chimes(r, 8, 4, .21, 1, .7)]), -5, 'wide')
for name, r, k in each(2, 'v_zap', 42):
    f = note([5, 7][int(name[-1]) - 1], 0); s = tt(.25)
    put(name, mix((0, np.sin(2 * np.pi * np.cumsum(f * (1.8 - .8 * np.minimum(s / .05, 1))) / SR) * decay(.25, .003, .05), .5), (0, air(r, .22, pass_by(2200, 3600, 1300, .15), .4, hump(.15)), .6), (0, modes(tap(r, .002, 400, 5000), .1, 900 * k, BONE), .3)), -6, 'near')

# Landing: a light layer over the one shared hit, so you hear what struck ----------------------------------------------

for name, r, k in each(3, 'v_on_blade', 50):
    put(name, mix((0, air(r, .09, lambda q: 3800 * (.35) ** q, .5, lambda q: (1 - q) ** 2), .8), (0, modes(tap(r, .002, 2000, 10000), .35, 1850 * k, tuple((a, b * .45, c) for a, b, c in STEEL)), .4)), -7, 'near')
for name, r, k in each(3, 'v_on_blunt', 51):
    put(name, mix((0, thump(150 * k, 52, .07, .25), 1), (0, modes(tap(r, .007, 120, 1500), .16, 210 * k, WOOD), .7)), -11, 'near', 1.5)
for name, r, k in each(3, 'v_on_arrow', 52):  # thock, and the shaft shivering
    s = tt(.22); put(name, mix((0, modes(tap(r, .003, 300, 5000), .12, 520 * k, WOOD), 1), (.006, string(r, .22, 118 * k, .93, 2600) * (1 + .7 * np.sin(2 * np.pi * 27 * s)), .4), (0, tap(r, .003, 1500, 7000), .3)), -6, 'near')
for name, r, k in each(3, 'v_on_magic', 53):
    f = note([6, 8, 7][int(name[-1]) - 1], 0)
    put(name, mix((0, modes(tap(r, .002, 2000, 12000), .7, f, CRYSTAL), .6), (0, air(r, .3, lambda q: 3200 * (.25) ** q, .5, lambda q: (1 - q) ** 2.4), .6), (.02, grit(r, .22, 9, 5000, 11000, .007, 1.5), .25)), -8, 'mid')
r = np.random.default_rng(540)
for i in (1, 2):
    put(f'v_crit_{i}', mix((0, tap(r, .004, 2500, 11000), .5), (0, modes(tap(r, .002, 2000, 12000), 1., note(8 + i, 0), STEEL), .4), (.045, modes(tap(r, .002, 2000, 12000), 1., note(10 + i, 0), CRYSTAL), .4), (0, air(r, .2, pass_by(3000, 7000, 3000, .2), .4, hump(.2)), .4)), -6, 'mid')

# Touches: what the weapon is made of, played quietly over its swings, shots and spells ---------------------------------

for name, r, k in each(4, 'v_t_leaf', 60): put(name, mix((0, grit(r, .32, 24, 1800, 6000, .013), .8), (0, air(r, .36, pass_by(1500, 3800 * k, 1700, .35), .5, hump(.35)), .5)), -6, 'near')
for name, r, k in each(4, 'v_t_petal', 61): put(name, mix((0, air(r, .32, pass_by(1800, 4600 * k, 2500, .4), .35, hump(.4)), .5), *[(.03 + a, s, .3 * g) for a, s, g in chimes(r, 7 + int(name[-1]) % 3, 2, .06, 1, .4)]), -8, 'mid')
for name, r, k in each(4, 'v_t_ember', 62): put(name, mix((0, grit(r, .4, 16, 1200, 6500, .005), .8), (0, air(r, .42, pass_by(260, 900 * k, 300, .3), .6, hump(.3)), .9)), -6, 'near')
for name, r, k in each(4, 'v_t_stone', 63): put(name, mix((0, grit(r, .34, 13, 500, 2600, .014, 1.4), 1), (0, thump(130 * k, 60, .05, .18), .4)), -6, 'near')
for name, r, k in each(4, 'v_t_light', 64): put(name, mix(*[(a, s, .4 * g) for a, s, g in chimes(r, 5 + int(name[-1]), 3, .045, 1, .55)], (0, air(r, .3, pass_by(3500, 7500, 4500, .3), .35, hump(.3)), .25)), -8, 'mid')
for name, r, k in each(4, 'v_t_moon', 65): put(name, mix((0, voice(note([3, 5, 4, 2][int(name[-1]) - 1], 0), .9, .05, .24, .006, .25, r), .7), (.05, modes(tap(r, .002, 1500, 12000), .9, note([5, 7, 6, 8][int(name[-1]) - 1], 1), CRYSTAL), .15)), -8, 'wide')
for name, r, k in each(4, 'v_t_spore', 66): put(name, mix((0, air(r, .3, pass_by(350, 1000 * k, 330, .25), .55, hump(.25)), .9), (.02, grit(r, .3, 20, 2500, 7500, .004), .35)), -7, 'near')
for name, r, k in each(4, 'v_t_feather', 67):
    s = tt(.34); put(name, air(r, .34, pass_by(900, 2400 * k, 1000, .35), .45, hump(.3)) * (1 + .8 * np.sin(2 * np.pi * (24 - 12 * s / .34) * s)), -7, 'near')

# Atlas ---------------------------------------------------------------------------------------------------------------

gap = np.zeros(int(SR * .25)); pos = 0; atlas = []; lines = []
for name in sorted(clips):
    s = clips[name]; wf.write(f"{OUT}/{name}.wav", SR, (s * 32767).astype(np.int16))
    lines.append(f'\t{name} = table.freeze({{ atlas = "voices", start = {round(pos / SR, 4)}, length = {round(len(s) / SR, 4)} }}),')
    atlas += [s, gap]; pos += len(s) + len(gap)
wf.write(f"{OUT}/atlas_voices.wav", SR, (np.concatenate(atlas) * 32767).astype(np.int16))
open(f"{OUT}/clips.txt", "w").write("\n".join(lines) + "\n")
print(len(clips), "clips,", round(pos / SR, 1), "s")
