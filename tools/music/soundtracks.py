"""Music for the Enchanted Forest and the tree hub: medieval and ancient, never a children's song (dan 2026-12-23).
The hub is a safe place where adventure is waiting: a walking pulse and horn calls.
What keeps it old: modes without a leading note (forest E dorian, hub A mixolydian), open fifths and drones instead of
full chords, melodies in fourths and fifths, low registers, long lines, deep drums. No toy sounds (kalimba, marimba,
glockenspiel, ocarina), no bouncing bass, no shakers. Strings only as a soft low bed: dan dislikes harsh string chords.
Weapon chimes sit in A major pentatonic, which fits both modes.
Needs: apt install fluidsynth musescore-general-soundfont-lossless (MIT licence), pip install mido numpy scipy.
Usage: python3 soundtracks.py forest|hub <out.wav> [folder for the single instruments]"""
import os, subprocess, sys, tempfile, warnings
from concurrent.futures import ThreadPoolExecutor
import mido, numpy as np, scipy.io.wavfile as wf, scipy.signal as sg

warnings.filterwarnings("ignore", category=wf.WavFileWarning)
SR = 44100
FONT = "/usr/share/sounds/sf2/MuseScore_General_Full.sf2"
TPB = 480
rng = np.random.default_rng(7)

# part: bank, program, gain dB, pan -1..1, room 0..1, low cut Hz, high cut Hz
PARTS = {
    "whistle": (0, 73, -3, 0.05, 0.6, 180, 10000), "recorder": (0, 74, -9, -0.15, 0.55, 180, 6000),
    "reed": (0, 69, -5, -0.2, 0.55, 120, 7000), "horn": (0, 60, -4, 0.2, 0.6, 60, 4500), "horns": (0, 60, -8, -0.25, 0.65, 60, 4000),
    "lute": (0, 24, -5, -0.3, 0.35, 90, 10000), "dulcimer": (0, 15, -11, 0.35, 0.45, 120, 10000), "harp": (0, 46, -10, 0.4, 0.5, 90, 7500),
    "strings": (0, 49, -11, 0.1, 0.5, 45, 2600), "bass": (0, 43, -10, 0.0, 0.3, 32, 1200),
    "choir": (0, 52, -10, 0.0, 0.75, 80, 3500), "deep": (8, 116, -5, 0.0, 0.45, 28, 2500), "drum": (0, 116, -8, 0.12, 0.45, 40, 7000),
    "bell": (0, 14, -17, -0.4, 0.8, 100, 4000),
}

HELD = {"strings", "bass", "choir", "horns"}

class Song:
    def __init__(self, bpm, bars, beats):  # bpm and beats count quarter notes
        self.bpm, self.bars, self.beats = bpm, bars, beats
        self.notes, self.swells = {}, {}
    def add(self, part, bar, beat, note, length, vel, loose=0.008):
        if note:
            t = (bar * self.beats + beat) * 60 / self.bpm + rng.normal(0, loose)
            v = int(np.clip(vel + rng.normal(0, 4), 12, 122))
            self.notes.setdefault(part, []).append((max(0.0, t), length * 60 / self.bpm, note, v))
    def line(self, part, bar, tune, vel, shift=0, unit=1.0, legato=0.94):
        """A melody: the first beat of a bar and high notes are played a little stronger."""
        q = 0.0
        for note, d in tune:
            strong = 6 if q * unit % self.beats == 0 else 0
            self.add(part, bar, q * unit, note and note + shift, d * unit * legato, vel + strong + (note - 76) * 0.5 if note else 0)
            q += d
    def swell(self, part, bar, *db):
        """Loudness in dB at bar, bar + 1, ... : how a player leans into a phrase."""
        self.swells.setdefault(part, []).extend(((bar + i) * self.beats * 60 / self.bpm, d) for i, d in enumerate(db))
    def seconds(self):
        return self.bars * self.beats * 60 / self.bpm

def below(note, chord, scale):
    """The old way to sing in two voices: a fourth or a fifth below, whichever rests on the chord."""
    tones = {n % 12 for n in chord}
    def cost(n):
        clash = any((n - t) % 12 in (1, 11) for t in tones)
        return 4 * (n % 12 not in scale) + 2 * clash + ((n % 12) not in tones)
    return min((note - 5, note - 7), key=cost)

def sung(s, part, bar, tune, vel, shift=0, organum=None, chords=(), scale=()):
    s.line(part, bar, tune, vel, shift, 1.0, 0.98)
    if organum:
        second, q = [], 0.0
        for n, d in tune:
            second.append((below(n + shift, CH[chords[int(q // s.beats)]], scale), d)); q += d
        s.line(organum, bar, second, vel - 8, 0, 1.0, 0.98)

def graces(s, part, bar, tune, vel, shift, scale):
    """A quick upper note before some of the long ones, as on a low whistle."""
    q = 0.0
    for i, (n, d) in enumerate(tune):
        if n and d >= 2 and i and tune[i - 1][0] != n:
            up = next(n + shift + k for k in (1, 2, 3) if (n + shift + k) % 12 in scale)
            s.add(part, bar, q - 0.1, up, 0.1, vel - 14, 0.002)
        q += d

# ---------------------------------------------------------------- Enchanted Forest: E dorian, 80
# bass, then the open tones above it; the third is only touched by the lute
CH = dict(Em=(40, 47, 52, 59, 55), D=(38, 45, 50, 57, 54), G=(43, 50, 55, 62, 59), A=(45, 52, 57, 64, 61), Bm=(47, 54, 59, 66, 62), Fm=(42, 49, 54, 61, 57))
def forest():
    scale = {4, 6, 7, 9, 11, 1, 2}
    T = [(71, 2.5), (69, .5), (71, 1), (74, 1), (76, 3), (74, 1.5), (71, .5), (69, 2), (71, 4),
         (67, 1), (69, 1), (71, 1.5), (74, .5), (73, 2), (69, 2), (71, 1), (69, .5), (67, .5), (66, 2), (64, 4)]
    R = [(76, 3), (78, 1), (79, 2), (78, 1), (76, 1), (78, 2), (74, 1), (69, 1), (71, 4),
         (76, 2), (74, 1), (76, 1), (81, 1.5), (79, .5), (78, 2), (76, 1.5), (74, .5), (73, 2), (71, 4)]
    ct, cr = ["Em", "Em", "D", "Em", "G", "A", "D", "Em"], ["Em", "G", "D", "Bm", "Em", "D", "A", "Em"]
    form = [("dawn", ["Em"] * 4, 0), ("lone", ct, 1), ("two", ct, 2), ("rise", cr, 2), ("march", ["Em", "D", "Em", "G", "Em", "D", "A", "A"], 3),
            ("great", ct, 4), ("peak", cr, 4), ("fade", ["G", "A", "D", "Em", "Em", "Em"], 1)]
    s = Song(80, sum(len(c) for _, c, _ in form), 4)
    bar = 0
    for name, chords, e in form:
        for i, c in enumerate(chords):
            b, (r, f, o, hi, third) = bar + i, CH[c]
            # the drone stays on E while the lone whistle plays
            for n in ((40, 47) if e <= 1 and name != "fade" else (r, f)): s.add("strings", b, 0, n, 4.1, 58 + 5 * e)
            if e >= 2: s.add("strings", b, 0, o, 4.1, 56 + 5 * e)
            s.add("bass", b, 0, 28 + 12 * (r > 44) if e <= 1 and c == "Em" else r - 12 if r - 12 >= 28 else r, 4, 60 + 5 * e)
            # lute: slow broken fifths, later a steady walking figure; the dulcimer marks the bar
            if name != "dawn" or i >= 2:
                fig = ((0, r), (1, f), (1.5, o), (2, hi), (3, third), (3.5, o)) if e <= 2 else tuple((q / 2, n) for q, n in enumerate((r, o, f, o, hi, o, third, o)))
                for q, n in fig: s.add("lute", b, q, n if n >= 40 else n + 12, min(1.2, 4 - q), 74 if q == 0 else 58, .014)
            if e >= 2: s.add("dulcimer", b, 0, o, 2, 70); s.add("dulcimer", b, .06, hi, 2, 62)
            if e >= 3:
                for q, n in ((1.5, o), (2, hi), (3.5, o)): s.add("dulcimer", b, q, n, 1, 56)
            # drums: a heartbeat far away, then a slow march
            if e <= 1 and i % 2 == 0: s.add("deep", b, 0, 38, 3, 62); s.add("deep", b, .75, 38, 3, 46)
            if e >= 2: s.add("deep", b, 0, 36, 3, 74 + 6 * (e - 2)); s.add("deep", b, 2, 36, 3, 58 + 6 * (e - 2)); s.add("drum", b, 3.5, 43, 1, 54)
            if e >= 3:
                for q, n, v in ((0, 43, 88), (.75, 43, 60), (1, 48, 66), (1.5, 43, 74), (2, 43, 84), (2.75, 43, 58), (3, 48, 70), (3.5, 43, 72)): s.add("drum", b, q, n, 1, v)
                if i % 4 == 3:
                    for k in range(4): s.add("drum", b, 3 + k / 4, 45, 1, 62 + 9 * k)
            if e == 4 or name == "march" and i >= 4 or name == "rise" and i >= 4:
                for n in (o, hi): s.add("choir", b, 0, n, 4.05, 60 + 5 * e)
            if e == 4: s.add("horns", b, 0, o, 3.9, 66); s.add("horns", b, 0, f, 3.9, 62)
        if name == "dawn": s.add("bell", bar, 0, 52, 6, 60); s.swell("strings", 0, -10, -5, -2, 0)
        if name == "lone": sung(s, "whistle", bar, T, 84); graces(s, "whistle", bar, T, 84, 0, scale)
        if name == "two": sung(s, "reed", bar, T, 84, -12, "horn", ct, scale); s.swell("horn", bar - 1, -9, -9, -9, -8, -8, -7, -7, -7, -7, 0); s.line("whistle", bar, [(0, 12), (78, 1), (76, 1), (74, 2), (0, 12), (71, 4)], 66)
        if name == "rise": sung(s, "whistle", bar, R, 90); graces(s, "whistle", bar, R, 90, 0, scale); sung(s, "horn", bar, R, 74, -12)
        if name == "march": s.line("horn", bar, [(64, 3), (62, 1), (57, 4), (64, 2), (67, 2), (62, 4), (64, 3), (66, 1), (62, 2), (57, 2), (61, 4), (64, 2), (66, 2)], 88); s.add("bell", bar, 0, 52, 6, 70)
        if name == "great": sung(s, "horn", bar, T, 102, -12, "horns", ct, scale); s.line("whistle", bar, T, 88); s.line("reed", bar, T, 80, -12); s.add("bell", bar, 0, 52, 6, 84)
        if name == "peak": sung(s, "horn", bar, R, 106, -12, "horns", cr, scale); s.line("whistle", bar, R, 96); s.line("recorder", bar, R, 84); s.line("reed", bar, R, 84, -12); s.add("bell", bar, 0, 52, 6, 84)
        if name == "fade": s.line("whistle", bar, [(67, 1), (69, 1), (71, 1.5), (74, .5), (73, 2), (69, 2), (71, 1), (69, .5), (67, .5), (66, 2), (64, 6), (0, 6)], 74); s.swell("strings", bar, 0, 0, -1, -2, -5, -8)
        bar += len(chords)
    return s

# ---------------------------------------------------------------- tree hub: A mixolydian, 90 (dan: safe, but adventure is waiting)
def hub():
    scale = {9, 11, 1, 2, 4, 6, 7}
    T = [(69, 3), (71, 1), (73, 2), (76, 2), (74, 1.5), (73, .5), (71, 2), (69, 4), (66, 1), (69, 1), (74, 2), (73, 3), (69, 1), (71, 1.5), (69, .5), (67, 2), (69, 4)]
    R = [(78, 3), (76, 1), (74, 2), (78, 2), (76, 4), (71, 2), (74, 2), (78, 1.5), (76, .5), (74, 2), (73, 2), (76, 2), (74, 1), (73, 1), (71, 2), (69, 4)]
    ct, cr = ["A", "A", "G", "D", "Bm", "A", "G", "A"], ["Fm", "D", "A", "Em", "D", "A", "G", "A"]
    form = [("in", ["A", "G", "D", "A"], 0), ("one", ct, 1), ("two", ct, 2), ("rise", cr, 2), ("lute", ["Fm", "D", "A", "Em", "Fm", "D", "G", "A"], 1),
            ("great", ct, 3), ("peak", cr, 3), ("out", ["G", "D", "A", "A"], 0)]
    s = Song(90, sum(len(c) for _, c, _ in form), 4)
    bar = 0
    for name, chords, e in form:
        for i, c in enumerate(chords):
            b, (r, f, o, hi, third) = bar + i, CH[c]
            for n in (r, f) + ((o,) if e >= 2 else ()): s.add("strings", b, 0, n, 4.1, 58 + 6 * e)
            s.add("bass", b, 0, r - 12 if r - 12 >= 28 else r, 4, 58 + 6 * e)
            up = lambda n: n if n >= 45 else n + 12
            # the lute walks on: eighths with the weight on 1, 2+ and 4, like a road song heard from the hall
            for q, n in enumerate((r, o, f, hi, o, f, o if name == "lute" else third, o)):
                s.add("lute", b, q / 2, n if n >= 40 else n + 12, min(.9, 4 - q / 2), (82 if q in (0, 3, 6) else 54) + (6 if name == "lute" else 0), .01)
            if e >= 2 or name == "lute":
                for q, n in ((0, up(o)), (1, up(hi)), (2, up(o) + 12)): s.add("harp", b, q, n, 2, 60)
            # drums: they join halfway through the first verse and keep walking; full weight only at the end
            pulse = 0 if name == "in" or name == "one" and i < 4 else 1 if e <= 1 else e
            if pulse:
                s.add("deep", b, 0, 38, 2, 52 + 8 * pulse); s.add("deep", b, 1.5, 38, 2, 40 + 8 * pulse)
                for q, n, v in ((0, 45, 60), (1, 50, 34), (1.5, 45, 52), (2, 50, 36), (2.5, 50, 44), (3, 45, 56), (3.5, 50, 40)): s.add("drum", b, q, n, 1, v + 7 * pulse)
                if i % 4 == 3:
                    for k in range(4): s.add("drum", b, 3 + k / 4, 48, 1, 46 + 6 * k + 5 * pulse)
            if e >= 2:
                for q in (0, 1.5, 3): s.add("dulcimer", b, q, o, 1, 64 - 4 * q); s.add("dulcimer", b, q + .03, hi, 1, 58 - 4 * q)
            if e == 3:
                for n in (o, hi): s.add("choir", b, 0, n, 4.05, 72)
                s.add("horns", b, 0, f, 3.9, 58)
        if name == "in": s.add("bell", bar, 0, 57, 6, 56); s.line("horn", bar, [(0, 4), (57, 1), (64, 3), (0, 1), (62, 1), (69, 2), (71, 1), (69, 3)], 76)
        if name == "one": sung(s, "whistle", bar, T, 80); graces(s, "whistle", bar, T, 80, 0, scale)
        if name == "two": sung(s, "horn", bar, T, 86, -12); s.line("whistle", bar, [(0, 12), (69, 1), (74, 1), (76, 2), (0, 8), (0, 1), (71, 1), (74, 1), (79, 1), (76, 4)], 74)
        if name == "rise": sung(s, "reed", bar, R, 86, -12); s.line("whistle", bar, [(0, 8), (0, 1), (76, 1), (78, 1), (81, 1), (79, 4), (0, 8), (0, 1), (71, 1), (74, 2), (73, 2), (76, 2)], 66)
        if name == "lute": s.line("lute", bar, [(73, 1.5), (71, .5), (69, 2), (74, 1), (73, .5), (71, .5), (69, 2), (76, 2), (73, 2), (71, 3), (0, 1), (73, 1.5), (76, .5), (78, 2), (74, 2), (69, 2), (71, 1), (69, .5), (67, .5), (62, 2), (64, 4)], 100)
        if name == "great": sung(s, "horn", bar, T, 98, -12, "horns", ct, scale); s.line("whistle", bar, T, 84); s.add("bell", bar, 0, 57, 6, 76)
        if name == "peak": sung(s, "horn", bar, R, 98, -12); s.line("whistle", bar, R, 90); s.line("recorder", bar, R, 78); s.line("reed", bar, R, 76, -12); s.add("bell", bar, 0, 57, 6, 76)
        if name == "out": s.line("whistle", bar, [(71, 1.5), (69, .5), (67, 2), (66, 2), (62, 2), (64, 6), (0, 2)], 70); s.line("horn", bar, [(0, 9), (57, 1), (64, 6)], 66); s.swell("strings", bar, 0, -1, -3, -6)
        bar += len(chords)
    return s

# ---------------------------------------------------------------- playing and mixing
def play(part, notes, folder):
    bank, prog = PARTS[part][:2]
    ch = 9 if bank == 128 else 0
    # the same key twice in a row: held parts tie the notes, all others let go before they strike again
    last, clean = {}, []
    for t, d, n, v in sorted(notes):
        old = last.get(n)
        if old and old[0] + old[1] > t - 0.05:
            if part in HELD: old[1] = max(old[1], t + d - old[0]); continue
            old[1] = max(0.03, t - 0.015 - old[0])
        last[n] = [t, d, n, v]; clean.append(last[n])
    notes = clean
    ev = [(t, 1, n, v) for t, _, n, v in notes] + [(t + d, 0, n, 0) for t, d, n, _ in notes]
    ev.sort(key=lambda x: (x[0], x[1]))
    track = mido.MidiTrack()
    if ch == 0: track.append(mido.Message("control_change", control=0, value=bank)); track.append(mido.Message("program_change", program=prog))
    track.append(mido.MetaMessage("set_tempo", tempo=500000)); last = 0
    for t, on, n, v in ev:
        tick = round(t * 2 * TPB)
        track.append(mido.Message("note_on" if on else "note_off", channel=ch, note=n, velocity=v, time=tick - last)); last = tick
    mid = mido.MidiFile(ticks_per_beat=TPB); mid.tracks.append(track); mid.save(f"{folder}/{part}.mid")
    subprocess.run(["fluidsynth", "-ni", "-q", "-R", "0", "-C", "0", "-g", "0.5", "-r", str(SR), "-F", f"{folder}/{part}.wav", "-O", "float", "-T", "wav", FONT, f"{folder}/{part}.mid"], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return wf.read(f"{folder}/{part}.wav")[1].astype(np.float64).T

def render(song, stems=None):
    n = int(song.seconds() * SR); size = n + 9 * SR
    dry, send = np.zeros((2, size)), np.zeros((2, size))
    with tempfile.TemporaryDirectory() as tmp, ThreadPoolExecutor(4) as pool:
        played = dict(zip(song.notes, pool.map(lambda p: play(p, song.notes[p], tmp), song.notes)))
    for part, x in played.items():
        _, _, gain, pan, room, low, high = PARTS[part]
        x = x.mean(0)[:size]; x = np.pad(x, (0, size - len(x)))
        x = sg.sosfilt(sg.butter(2, [low, high], "band", fs=SR, output="sos"), x)
        # every part starts from the same loudness where it plays; the gain in PARTS is then the whole balance
        pw = np.add.reduceat(x ** 2, np.arange(0, size, 4410)) / 4410; x *= 0.1 / np.sqrt(pw[pw > pw.max() * 0.02].mean()) * 10 ** (gain / 20)
        if part in song.swells:
            points = sorted(song.swells[part])
            x *= 10 ** (np.interp(np.arange(size) / SR, *([p[0] for p in points], [p[1] for p in points]), left=0) / 20)
        st = np.stack([x * np.sqrt((1 - pan) / 2), x * np.sqrt((1 + pan) / 2)]) * 1.41
        dry += st; send += st * room
        if stems: os.makedirs(stems, exist_ok=True); wf.write(f"{stems}/{part}.wav", SR, x.astype(np.float32))
    k = np.arange(int(4.5 * SR)) / SR
    ir = np.stack([sg.sosfilt(sg.butter(1, [180, 5000], "band", fs=SR, output="sos"), rng.standard_normal(len(k))) * np.exp(-k / 0.62) * np.minimum(k / 0.03, 1) for _ in (0, 1)])
    ir /= np.sqrt((ir ** 2).sum(1, keepdims=True))
    mix = dry + 0.8 * np.stack([sg.fftconvolve(send[c], ir[c])[:size] for c in (0, 1)])
    loop = mix[:, :n].copy(); loop[:, :size - n] += mix[:, n:]  # the last notes ring into the beginning: no seam
    # gentle peak control on the wrapped loop, then the level
    env = np.sqrt(sg.fftconvolve(np.tile((loop ** 2).max(0), 3), np.ones(2205) / 2205, "same")[n:2 * n].clip(1e-12))
    loop *= (np.maximum(env, 0.18) / 0.18) ** -0.35
    return 0.89 * np.tanh(loop * 0.17 / np.sqrt((loop ** 2).mean()) / 0.89)  # both tracks equally loud

if __name__ == "__main__":
    song = dict(forest=forest, hub=hub)[sys.argv[1]]()
    out = render(song, sys.argv[3] if len(sys.argv) > 3 else None)
    wf.write(sys.argv[2], SR, (out.T * 32767).astype(np.int16)); print(sys.argv[1], round(song.seconds(), 1), "s")
