"""Weapon sound set 2 (2026-12-23): a voice per weapon type and per ability, on the same palette as SoundPack_v1.
Usage: python3 arms.py <out folder>. Writes the clips, atlas_arms.wav and clips.txt (lines for Config/SoundPack)."""
import os, sys
out_dir = sys.argv[1]
os.environ['OUT'] = out_dir
os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from lib import *
P = PENTA
clips = []
def put(name, s, peak=-3.0, room=(0.5, 0.12, 0.1)):
    s = reverb(N(np.asarray(s, float)), *room)
    s = trim(s, 4e-3); s = fade(s / np.abs(s).max() * 10 ** (peak / 20), 25)
    wf.write(f"{out_dir}/{name}.wav", SR, (s * 32767).astype(np.int16)); clips.append((name, s))
def ring(f, d, dec, amp=1): return bell(f, d, dec, amp, inh=(1, 2.32, 4.25, 6.63), w=(1, .5, .25, .12))
def gust(d, f0, f1, peak=0.45, q=0.45):
    x = t(d) / d; e = np.where(x < peak, (x / peak) ** 2, np.clip((1 - x) / (1 - peak), 0, 1) ** 1.6)
    return sweep_noise(d, f0, f1, q) * e
def grains(d, n, lo, hi, dec=0.012, seed=1):
    r = np.random.default_rng(seed); o = np.zeros(int(SR * d))
    for q in np.sort(r.random(n)) * d * 0.8:
        g = bp(noise(0.05), lo, hi) * env(0.05, 0.0005, dec) * r.uniform(0.4, 1); i = int(q * SR); m = min(len(g), len(o) - i); o[i:i + m] += g[:m]
    return o
# --- swings: each type has its own weight -------------------------------------------------------------------
for i in range(3):
    k = [1, 1.09, 0.93][i]
    put(f"dagger_{i+1}", mix((0, gust(0.13, 2600 * k, 7000 * k, 0.4), 1), (0.03, ring(3100 * k, 0.12, 0.03), 0.05), (0, snap(0.008, 3000, 8000), 0.12)), -6, (0.3, 0.08, 0.06))
    put(f"cleave_{i+1}", sat(mix((0, gust(0.42, 260 * k, 1500 * k, 0.5), 1), (0.05, gust(0.3, 1300 * k, 3400 * k, 0.5), 0.4), (0.12, sub(150 * k, 80, 0.06, 0.2), 0.22), (0.17, ring(620 * k, 0.4, 0.1), 0.035)), 1.5), -3, (0.6, 0.14, 0.14))
for i in range(2):
    k = [1, 0.92][i]
    put(f"crush_{i+1}", sat(mix((0, gust(0.36, 260 * k, 1500 * k, 0.55, 0.6), 1), (0.12, sub(130 * k, 65, 0.07, 0.22), 0.25), (0.05, gust(0.25, 700, 1700, 0.6), 0.3)), 1.6), -3, (0.6, 0.14, 0.14))
    put(f"finisher_{i+1}", sat(mix((0, gust(0.26, 900 * k, 4800 * k, 0.55), 1), (0.10, crunch(0.1, 500, 3500, 0.03), 0.4), (0.10, sub(170 * k, 60, 0.06, 0.25), 0.6), (0.11, ring(1180 * k, 0.5, 0.14), 0.05), (0.12, shimmer(0.4, P[3] * k, 0.09), 0.07)), 1.7), -3, (0.7, 0.15, 0.14))
    put(f"ground_slam_{i+1}", sat(mix((0, sub(125 * k, 34, 0.16, 0.55), 1.3), (0, crunch(0.2, 120, 1500, 0.05), 1), (0, snap(0.014, 1500, 5000), 0.35), (0.04, grains(0.5, 26, 500, 3000, 0.012, 4 + i), 0.4)), 2.2), -2, (0.9, 0.18, 0.2))
# --- shots ----------------------------------------------------------------------------------------------------
for i in range(3):
    f = [P[1], P[2], P[0]][i] / 2; d = 0.42; x = t(d)
    orb = np.sin(2 * np.pi * np.cumsum(f * (1 + 0.9 * np.exp(-x / 0.05))) / SR + 1.6 * np.exp(-x / 0.08) * np.sin(2 * np.pi * f * 1.5 * x)) * env(d, 0.004, 0.11)
    put(f"orb_launch_{i+1}", sat(mix((0, orb, 0.8), (0, gust(0.3, 400, 1800, 0.25), 0.8), (0, sub(180, 70, 0.06, 0.22), 0.8), (0.03, shimmer(0.4, f * 4, 0.09), 0.1)), 1.7), -3, (0.7, 0.16, 0.14))
    k = [1, 1.06, 0.95][i]
    put(f"crossbow_{i+1}", sat(mix((0, snap(0.01, 1200, 4500), 0.7), (0, pluck(330 * k, 0.12, 0.98) * np.exp(-t(0.12) / 0.03), 0.9), (0, sub(240 * k, 110, 0.02, 0.08), 0.8), (0.004, gust(0.12, 5200 * k, 2200, 0.15), 0.7), (0.045, snap(0.006, 2500, 6000), 0.2)), 2), -4, (0.35, 0.08, 0.06))
for i in range(2):
    f = [110, 104][i]
    put(f"orb_splash_{i+1}", sat(mix((0, sub(150, 48, 0.11, 0.4), 1.1), (0, crunch(0.12, 250, 2200, 0.035), 0.7), (0, gust(0.4, 2600, 500, 0.1), 0.7), *[(0.01 + 0.025 * j, shimmer(0.45, P[6 - j - i], 0.11), 0.1) for j in range(4)]), 1.8), -3, (0.9, 0.22, 0.2))
    put(f"greatbow_{i+1}", sat(mix((0, snap(0.014, 900, 3500), 0.6), (0, pluck(f, 0.5, 0.99) * np.exp(-t(0.5) / 0.12), 1.1), (0, sub(150, 48, 0.09, 0.32), 1.1), (0.01, gust(0.35, 5200, 1000, 0.12, 0.35), 0.8), (0, crunch(0.07, 300, 2200, 0.02), 0.5)), 2), -3, (0.8, 0.15, 0.16))
put("crit", mix((0, snap(0.008, 3500, 9000), 0.5), (0, ring(P[5], 0.5, 0.1), 0.5), (0.03, shimmer(0.5, P[9], 0.12), 0.35)), -6, (0.7, 0.2, 0.16))
# --- abilities --------------------------------------------------------------------------------------------------
put("sig_spin", sat(mix(*[(0.24 * j, gust(0.32, 350 + 60 * j, 2100 + 260 * j, 0.5), 0.75 + 0.1 * j) for j in range(4)], (0, lp(noise(1.1), 260) * np.sin(np.pi * t(1.1) / 1.1), 0.8)), 1.4), -3, (0.7, 0.14, 0.14))
put("sig_blink", sat(mix((0, gust(0.14, 900, 6500, 0.9), 0.9), (0.12, snap(0.012, 2500, 8000), 0.6), (0.12, gust(0.16, 6000, 2400, 0.1), 0.9), (0.12, sub(210, 80, 0.04, 0.16), 0.7), (0.13, ring(P[4], 0.4, 0.08), 0.12)), 1.6), -3, (0.6, 0.16, 0.12))
for i in range(2):
    k = [1, 1.12][i]
    put(f"root_burst_{i+1}", sat(mix((0, crunch(0.16, 160 * k, 1300 * k, 0.045), 1), (0, sub(140 * k, 46, 0.08, 0.28), 1.1), (0.0, grains(0.32, 20, 700, 3600, 0.008, 9 + i), 0.8), (0.03, gust(0.2, 400, 1500, 0.3), 0.4)), 2), -3, (0.6, 0.14, 0.14))
bell_d = 2.2
put("sig_toll", mix((0, bell(220, bell_d, 0.75, 1, (1, 2.0, 2.4, 3.0, 4.5), (1, .6, .45, .3, .18)), 0.8), (0, bell(110, bell_d, 0.9, 1, (1, 2.0), (1, .3)), 0.5), (0, sub(120, 45, 0.14, 0.5), 0.9), (0, snap(0.01, 1200, 4000), 0.25), (0.02, gust(0.7, 300, 1200, 0.2), 0.35)), -3, (1.2, 0.22, 0.4))
put("sig_dawn", mix((0, gust(0.6, 700, 4200, 0.6), 0.5), *[(0.09 * j, ring(P[1 + j], 0.9, 0.22), 0.22) for j in range(5)], (0.0, sub(120, 70, 0.2, 0.5), 0.4)), -4, (1.2, 0.26, 0.35))
put("sig_bough", sat(mix((0, grains(0.8, 26, 250, 1500, 0.03, 3), 0.7), (0.1, gust(0.75, 220, 900, 0.85, 0.6), 0.9), (0.86, sub(110, 30, 0.22, 0.7), 1.5), (0.86, crunch(0.3, 110, 1500, 0.08), 1.1), (0.9, grains(0.6, 40, 1200, 5000, 0.012, 6), 0.5)), 1.9), -2, (1.1, 0.2, 0.28))
def drops(n, lo, d, seed):
    r = np.random.default_rng(seed); parts = []
    for j in range(n):
        f = P[r.integers(lo, 10)]; x = t(0.18); parts.append((j * d / n + r.uniform(0, 0.04), np.sin(2 * np.pi * np.cumsum(f * (0.6 + 0.4 * np.minimum(x / 0.03, 1))) / SR) * env(0.18, 0.002, 0.04), r.uniform(0.4, 0.9)))
    return parts
put("sig_dew", mix(*drops(9, 3, 0.8, 2), (0, gust(0.9, 500, 1600, 0.4), 0.35)), -5, (1.2, 0.3, 0.35))
put("sig_spore", mix((0, gust(0.7, 350, 900, 0.2, 0.6), 1), (0, sub(160, 90, 0.08, 0.3), 0.6), (0.05, grains(0.6, 34, 1500, 5000, 0.006, 8), 0.35)), -4, (0.8, 0.2, 0.2))
put("sig_spore_burst", sat(mix((0, sub(150, 40, 0.13, 0.5), 1.2), (0, crunch(0.22, 200, 1600, 0.06), 0.9), (0, gust(0.6, 1800, 350, 0.08), 0.8), (0.03, grains(0.6, 40, 1800, 6000, 0.006, 12), 0.6)), 1.8), -2, (0.9, 0.2, 0.22))
x = t(1.5); wob = np.sin(2 * np.pi * np.cumsum(70 + 50 * x) / SR) * np.sin(np.pi * x / 1.5) ** 0.7
put("sig_vortex", mix((0, wob, 0.28), (0, 3 * sweep_noise(1.5, 1700, 420, 0.4) * np.sin(np.pi * x / 1.5) * (0.7 + 0.3 * np.sin(2 * np.pi * 6 * x)), 0.9), (0.05, shimmer(1.0, P[0], 0.3), 0.12)), -4, (1.1, 0.25, 0.3))
x = t(2.1); fl = lp(noise(2.1), 14); fl = 0.7 + 0.3 * fl / np.abs(fl).max()
e = np.minimum(x / 0.12, 1) * np.minimum((2.1 - x) / 0.35, 1)
put("sig_beam", sat(mix((0, bp(noise(2.1), 250, 1900) * fl * e, 0.9), (0, (np.sin(2 * np.pi * 110 * x) + 0.5 * np.sin(2 * np.pi * 220.7 * x) + 0.3 * np.sin(2 * np.pi * 331 * x)) * e, 0.32), (0, sub(170, 60, 0.12, 0.4), 0.8)), 1.4), -4, (0.7, 0.14, 0.15))
for i in range(2):
    k = [1, 1.122][i]
    put(f"star_land_{i+1}", sat(mix((0, sub(170 * k, 60, 0.07, 0.25), 1), (0, crunch(0.08, 400, 2600, 0.025), 0.5), (0, ring(P[4] * k, 0.6, 0.14), 0.22), (0.03, shimmer(0.5, P[7] * k, 0.12), 0.14)), 1.6), -4, (0.9, 0.24, 0.2))
    f = [P[2], P[4]][i]
    put(f"sig_note_{i+1}", mix((0, tone(f, 0.7, 0.004, 0.2, (1, .25, .08)), 0.6), (0.07, tone(f * 1.5, 0.7, 0.004, 0.2, (1, .2)), 0.4), (0, pluck(f / 2, 0.4, 0.99) * np.exp(-t(0.4) / 0.12), 0.5), (0, gust(0.2, 4000, 1800, 0.15), 0.35)), -4, (1.0, 0.25, 0.28))
x = t(1.1); rise = (x / 1.1) ** 2
put("sig_sun", mix((0, sub(90, 60, 0.4, 1.0), 0.8), (0, sweep_noise(1.1, 300, 1800, 0.4) * np.sin(np.pi * x / 1.1), 0.6), *[(0.12 * j, ring(P[j] / 2, 1.2, 0.35), 0.16) for j in range(5)]), -4, (1.3, 0.28, 0.4))
put("sig_volley", sat(mix(*[(0.018 * j, snap(0.01, 1300, 5000), 0.5) for j in range(5)], *[(0.018 * j, pluck(260 + 25 * j, 0.2, 0.985) * np.exp(-t(0.2) / 0.05), 0.5) for j in range(5)], (0, sub(230, 80, 0.05, 0.2), 0.9), (0.02, gust(0.35, 5500, 1500, 0.15), 0.9)), 1.9), -3, (0.6, 0.12, 0.12))
r_ = np.random.default_rng(5); x = t(1.0); buzz = sum(np.sign(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.05 * np.sin(2 * np.pi * r_.uniform(5, 11) * x + r_.uniform(0, 6)))) / SR)) for f in (190, 212, 247))
put("sig_swarm", mix((0, bp(buzz, 350, 2600) * np.sin(np.pi * x) ** 0.6, 0.55), (0, gust(0.4, 1500, 4500, 0.4), 0.7), (0, sub(210, 100, 0.05, 0.2), 0.7)), -6, (0.6, 0.15, 0.14))
put("sig_echo", mix((0, ring(P[1], 1.0, 0.28), 0.4), (0.13, ring(P[1] * 1.498, 1.0, 0.26), 0.35), (0.26, ring(P[1] * 1.498, 0.9, 0.22), 0.14), (0, gust(0.7, 600, 3000, 0.5), 0.45)), -5, (1.3, 0.32, 0.4))
put("sky_strike", sat(mix((0, snap(0.02, 1800, 8000), 0.9), (0, crunch(0.3, 90, 2600, 0.07), 1.1), (0, sub(110, 30, 0.25, 0.8), 1.4), (0.03, grains(0.5, 24, 900, 4500, 0.014, 15), 0.5), (0.02, shimmer(0.6, P[2], 0.18), 0.1)), 2.2), -2, (1.3, 0.24, 0.35))
put("moss_rally", mix((0, sub(95, 50, 0.25, 0.7), 0.9), (0, grains(0.9, 40, 600, 3000, 0.01, 18), 0.4), (0.05, gust(0.9, 300, 1300, 0.4), 0.7), *[(0.18 + 0.09 * j, bell(P[[0, 2, 4, 5][j]] / 2, 1.2, 0.4), 0.2) for j in range(4)]), -4, (1.3, 0.28, 0.4))
gap = np.zeros(int(SR * 0.3)); pos = 0; atlas = []; lines = []
for name, s in sorted(clips, key=lambda c: c[0]):
    lines.append(f'\t{name} = table.freeze({{ atlas = "arms", start = {round(pos / SR, 4)}, length = {round(len(s) / SR, 4)} }}),')
    atlas += [s, gap]; pos += len(s) + len(gap)
a = np.concatenate(atlas); wf.write(f"{out_dir}/atlas_arms.wav", SR, (a * 32767).astype(np.int16))
open(f"{out_dir}/clips.txt", "w").write("\n".join(lines) + "\n")
print(len(clips), "clips", round(pos / SR, 1), "s; longest", max((len(s) / SR, n) for n, s in clips))
