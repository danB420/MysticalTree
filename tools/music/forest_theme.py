"""Soundtrack draft 1 for the Enchanted Forest: harp, wooden flute, cello, strings, celesta, soft frame drum.
D major, 76 bpm, 40 bars, loops without a seam. Every weapon chime sits in A major pentatonic, so they fit this key.
Usage: python3 forest_theme.py <out.wav>"""
import sys
import numpy as np, scipy.signal as sg, scipy.io.wavfile as wf
SR = 44100; r = np.random.default_rng(12)
BEAT = 60 / 76; BAR = 4 * BEAT; BARS = 40; L = int(SR * BAR * BARS); BUF = L + SR * 9
f = lambda m: 440 * 2 ** ((m - 69) / 12)
T = lambda d: np.arange(int(SR * d)) / SR
unit = lambda s: s / (np.abs(s).max() + 1e-9)
def lp(x, c, o=2): return sg.sosfilt(sg.butter(o, c, fs=SR, output='sos'), x)
def bp(x, a, b): return sg.sosfilt(sg.butter(2, [a, b], 'band', fs=SR, output='sos'), x)

# instruments
def bow(m, d, voices=5, bright=1.75, att=.35, rel=.6, vib=.0045):
    x = T(d + rel); y = np.zeros(len(x)); fr = f(m)
    for v in range(voices):
        det = 1 + (v - (voices - 1) / 2) * .0013 + r.normal(0, .0003); ph0 = r.random() * 6.28
        ph = 2 * np.pi * np.cumsum(fr * det * (1 + vib * np.sin(2 * np.pi * r.uniform(4.6, 5.6) * x + ph0) * np.minimum(x / .7, 1))) / SR
        for h in range(1, int(min(16, 6500 / fr)) + 1): y += np.sin(h * ph + ph0 * h) / h ** bright
    y = unit(y) + .012 * bp(r.standard_normal(len(x)), 1500, 5000)
    return y * np.clip(x / att, 0, 1) ** 1.3 * np.clip((d + rel - x) / rel, 0, 1) ** 1.5
def flute(m, d):
    x = T(d + .28); fr = f(m); e = np.clip(x / .07, 0, 1) * np.clip((d + .28 - x) / .28, 0, 1) ** 1.4
    swell = .82 + .18 * np.sin(np.pi * np.clip(x / d, 0, 1))
    ph = 2 * np.pi * np.cumsum(fr * (1 - .012 * np.exp(-x / .03)) * (1 + .005 * np.sin(2 * np.pi * 5 * x) * np.clip((x - .25) / .5, 0, 1))) / SR
    air = unit(bp(r.standard_normal(len(x)), fr * .95, fr * 1.9))
    return (np.sin(ph) + .24 * np.sin(2 * ph) + .1 * np.sin(3 * ph) + .11 * air + .3 * air * np.exp(-x / .03)) * e * swell
def harp(m, d=2.8):
    fr = f(m); N = int(SR / fr); n = int(SR * d * 1.03); b = lp(r.uniform(-1, 1, N), 3200); x = np.zeros(n); x[:N] = b - b.mean()
    a = np.zeros(N + 2); a[0] = 1; a[N] = a[N + 1] = -.4985
    y = sg.lfilter([1], a, x); k = fr * (N + .5) / SR  # the loop is a whole number of samples: tune it by resampling
    y = np.interp(np.arange(int(SR * d)) * k, np.arange(n), y); return unit(y) * np.clip((d - T(d)) / .3, 0, 1)
def celesta(m, d=2.2):
    x = T(d); fr = f(m); return sum(w * np.sin(2 * np.pi * fr * h * x) * np.exp(-x / q) for h, w, q in ((1, 1, .7), (2, .3, .45), (4, .12, .15), (6.1, .04, .06))) * np.minimum(x / .002, 1)
def drum(g=1.):
    x = T(.9); return g * np.sin(2 * np.pi * np.cumsum(58 + 46 * np.exp(-x / .03)) / SR) * np.exp(-x / .2) * np.minimum(x / .004, 1) + .06 * g * lp(r.standard_normal(len(x)), 700) * np.exp(-x / .05)
def shake():
    x = T(.09); return bp(r.standard_normal(len(x)), 4500, 9500) * np.minimum(x / .02, 1) * np.exp(-x / .02)

CH = dict(D=(38, 57, 62, 66, 69), A=(45, 57, 61, 64, 69), Ac=(37, 57, 61, 64, 69), Bm=(47, 59, 62, 66, 71), G=(43, 59, 62, 67, 71), Fm=(42, 57, 61, 66, 69), Em=(40, 59, 64, 67, 71), As=(45, 57, 62, 64, 69))
SEC = dict(I=['D', 'G', 'D', 'As'], A=['D', 'Ac', 'Bm', 'G', 'D', 'Fm', 'G', 'A'], B=['Bm', 'G', 'D', 'A', 'Em', 'G', 'Bm', 'A'], C=['G', 'A', 'Fm', 'Bm', 'G', 'A', 'D', 'D'])
MEL = dict(A=[(78, 2), (76, .5), (74, .5), (69, 1), (76, 1.5), (74, .5), (73, 2), (74, 1), (78, 1), (83, 2), (81, 1), (79, .5), (78, .5), (74, 2), (81, 2), (78, 1), (74, 1), (73, 1), (76, 1), (81, 1), (78, 1), (79, 1.5), (78, .5), (76, 1), (74, 1), (76, 3), (0, 1)],
 B=[(59, 1), (62, 1), (66, 2), (67, 1.5), (66, .5), (62, 2), (66, 1), (69, 1), (74, 2), (73, 1), (71, 1), (69, 2), (67, 1), (71, 1), (76, 1.5), (74, .5), (74, 1), (71, 1), (67, 2), (66, 1), (67, .5), (66, .5), (62, 2), (64, 3), (0, 1)],
 C=[(83, 2), (81, 1), (79, 1), (81, 1.5), (79, .5), (76, 2), (81, 1), (85, 1), (81, 1), (78, 1), (78, 2), (74, 1), (76, 1), (79, 1), (81, 1), (83, 1), (86, 1), (85, 1.5), (83, .5), (81, 2), (78, 1), (81, 1), (86, 2), (86, 3), (0, 1)])
form = [('I', 4, 'intro'), ('A', 8, 'one'), ('B', 8, 'low'), ('C', 8, 'full'), ('A', 8, 'last'), ('I', 4, 'out')]

tr = {k: np.zeros((2, BUF)) for k in ('harp', 'strings', 'flute', 'cello', 'bells', 'bass', 'drum')}
def add(k, t, s, g, pan=0.):
    i = int(SR * max(0, t + r.normal(0, .006))); s = s[:BUF - i]
    tr[k][0, i:i + len(s)] += s * g * np.sqrt((1 - pan) / 2) * 1.41; tr[k][1, i:i + len(s)] += s * g * np.sqrt((1 + pan) / 2) * 1.41
bar0 = 0
for name, n, mood in form:
    for b in range(n):
        ch = CH[SEC[name][b]]; t0 = (bar0 + b) * BAR; full = mood in ('full', 'last')
        # harp: a flowing figure that changes direction, thinner under the cello
        fig = [0, 2, 3, 4, 3, 2, 3, 1] if b % 2 == 0 else [0, 1, 3, 4, 2, 4, 3, 2]
        for q, j in enumerate(fig):
            if mood == 'low' and q % 2: continue
            m = ch[j] + (12 if j == 0 and ch[0] < 43 else 0)
            add('harp', t0 + q * BEAT / 2, harp(m + (12 if full and q in (3, 5) else 0)), (.8 if q in (0, 4) else .56) * r.uniform(.88, 1.06), -.35 + .1 * j)
        if mood != 'intro' or b >= 2:
            g = dict(intro=.12, one=.2, low=.26, full=.36, last=.3, out=.16)[mood]
            for j, m in enumerate(ch[1:]): add('strings', t0, bow(m, BAR * .98, att=.7, rel=.9), g * .5, (-.6, -.2, .25, .6)[j])
            if full:
                add('strings', t0, bow(ch[3] + 12, BAR * .98, att=.8, rel=.9), g * .32, .4)
        if mood not in ('intro',): add('bass', t0, bow(ch[0], BAR * .95, 2, 2.1, .12, .5), .36 if full else .25, .1)
        if mood in ('low', 'full', 'last'):
            add('drum', t0, drum(), .55); add('drum', t0 + 2.5 * BEAT, drum(.6), .5)
            for q in range(8): add('drum', t0 + q * BEAT / 2, shake(), .05 if q % 2 else .09, .35)
        if r.random() < .5: add('bells', t0 + BEAT * int(r.integers(1, 8)) / 2, celesta(int(r.choice([86, 88, 90, 93, 95]))), .1, r.uniform(-.7, .7))
    if name in MEL:
        q = 0.
        for m, d in MEL[name]:
            t0 = bar0 * BAR + q * BEAT; q += d
            if not m: continue
            if name == 'B':
                add('cello', t0, bow(m, d * BEAT * .96, 3, 1.55, .09, .25, .006), .42, -.15)
                if d >= 2: add('bells', t0 + BEAT, celesta(m + 24), .14, .5); add('bells', t0 + 1.5 * BEAT, celesta(m + 19 if (m + 19) % 12 in (2, 4, 6, 7, 9, 11, 1) else m + 24), .1, .6)
            else:
                add('flute', t0, flute(m, d * BEAT * .95), .25, .12)
                if mood in ('full', 'last'): add('strings', t0, bow(m - (0 if mood == 'full' else 12), d * BEAT, 6, 1.7, .12, .4), .2, -.3)
                if mood == 'last' and d >= 1: add('bells', t0, celesta(m + 12), .15, .35)
    bar0 += n

# one room for everybody, then the tail is laid over the beginning so that the loop closes
n = int(SR * 3.2); x = np.arange(n) / SR
ir = np.stack([lp(r.standard_normal(n), 4200) * np.exp(-x / .75) * np.minimum(x / .02, 1) for _ in range(2)]); ir /= np.sqrt((ir ** 2).sum(1, keepdims=True))
wet = dict(harp=.3, strings=.42, flute=.38, cello=.32, bells=.6, bass=.12, drum=.3); mixd = np.zeros((2, BUF)); send = np.zeros((2, BUF))
for k, s in tr.items(): mixd += s; send += s * wet[k]
mixd += np.stack([sg.fftconvolve(send[c], ir[c])[:BUF] for c in (0, 1)]) * .55
loop = mixd[:, :L].copy(); loop[:, :BUF - L] += mixd[:, L:]
loop = sg.sosfilt(sg.butter(2, 32, 'high', fs=SR, output='sos'), np.concatenate([loop, loop], 1))[:, L:]
loop /= np.abs(loop).max(); loop = np.tanh(1.35 * loop) / np.tanh(1.35) * .8
wf.write(sys.argv[1], SR, (loop.T * 32767).astype(np.int16)); print(round(L / SR, 1), 's')
for k, s in tr.items(): print(k, round(20 * np.log10(np.sqrt((s ** 2).mean())), 1))
for i in range(0, BARS, 4): print(i, round(20 * np.log10(np.sqrt((loop[:, int(i * BAR * SR):int((i + 4) * BAR * SR)] ** 2).mean())), 1), end=' | ')
