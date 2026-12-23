"""Music for the Enchanted Forest and the tree hub, played on recorded instruments (dan 2026-12-23: the forest must not
sound like a lullaby, no harsh string chords). One motif for both: 1-2-3-5, in B minor for the forest, in D major for the
hub. Weapon chimes sit in A major pentatonic, which fits both keys. No bowed strings, no voices.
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
    "guitar": (0, 24, -8, -0.35, 0.22, 110, 9000), "harp": (0, 46, -9, 0.4, 0.35, 120, 9000),
    "pizz": (0, 45, -6, 0.15, 0.3, 90, 8000), "bass": (0, 32, -6, 0.0, 0.08, 38, 3500),
    "flute": (0, 73, -3, 0.08, 0.4, 200, 9000), "recorder": (0, 74, -5, -0.1, 0.4, 200, 8500),
    "ocarina": (0, 79, -5, 0.12, 0.4, 200, 8000), "clarinet": (0, 71, -7, -0.25, 0.35, 120, 7000),
    "horn": (0, 60, -8, 0.25, 0.45, 80, 5000), "kalimba": (0, 108, -1, 0.3, 0.4, 150, 9000),
    "marimba": (0, 12, -7, -0.3, 0.3, 90, 8000), "glock": (0, 9, -17, 0.45, 0.6, 400, 9000),
    "taiko": (0, 116, -7, 0.0, 0.3, 35, 4000), "hands": (128, 0, -3, 0.1, 0.22, 90, 5000),
    "shaker": (128, 0, -14, -0.3, 0.2, 500, 9000),
}
CONGA_LOW, CONGA_OPEN, CONGA_MUTE, SHAKER, TAMB = 64, 63, 63, 70, 54  # the real muted conga (62) clicks at 900 Hz on every beat

class Song:
    def __init__(self, bpm, bars, beats):  # bpm and beats count quarter notes
        self.bpm, self.bars, self.beats = bpm, bars, beats
        self.notes = {}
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
    def seconds(self):
        return self.bars * self.beats * 60 / self.bpm

# ---------------------------------------------------------------- Enchanted Forest: B minor, 112, a 3+3+2 pulse
CH = dict(Bm=(47, 59, 62, 66), G=(43, 59, 62, 67), A=(45, 57, 61, 64), D=(50, 57, 62, 66), Em=(40, 59, 64, 67),
          Fm=(42, 57, 61, 66), Ac=(49, 57, 61, 64), D2=(38, 57, 62, 66))
def forest():
    A = [(71, 1.5), (73, .5), (74, 1), (78, 1), (76, 1.5), (74, .5), (73, 1), (71, 1), (74, 1.5), (76, .5), (74, 1), (71, 1), (73, 3), (0, .5), (69, .5),
         (71, 1.5), (73, .5), (74, 1), (78, 1), (81, 1.5), (79, .5), (78, 1), (74, 1), (76, 1.5), (78, .5), (79, 1), (76, 1), (78, 3), (0, 1)]
    A2 = A[:-10] + [(81, 1.5), (79, .5), (78, 1), (74, 1), (76, 1), (74, 1), (73, 1), (69, 1), (71, 3), (0, 1)]
    B = [(83, 2), (81, 1), (79, 1), (81, 1.5), (79, .5), (76, 2), (78, 1), (79, 1), (81, 1), (74, 1), (78, 3), (76, .5), (74, .5),
         (79, 1.5), (78, .5), (79, 1), (83, 1), (85, 1.5), (83, .5), (81, 2), (79, 1), (78, 1), (76, 1), (79, 1), (78, 3), (0, 1)]
    ca, ca2 = ["Bm", "Bm", "G", "A", "Bm", "D", "Em", "Fm"], ["Bm", "Bm", "G", "A", "Bm", "D", "A", "Bm"]
    cb = ["G", "A", "D", "Bm", "G", "A", "Em", "Fm"]
    low = [(66, 2), (62, 2), (59, 2), (62, 2), (62, 3), (59, 1), (61, 4), (66, 2), (62, 2), (66, 2), (69, 2), (64, 2), (61, 2), (62, 4)]
    call = [(0, 1), (78, .5), (76, .5), (78, 1), (74, 1), (0, 4), (0, 1), (79, .5), (78, .5), (76, 1), (73, 1), (0, 4)]
    # name, chords, energy 0..4
    form = [("in", ["Bm", "Bm", "G", "A"], 1), ("a", ca, 2), ("a2", ca2, 3), ("b", cb, 3), ("rest", ["Bm", "G", "Em", "A"] * 2, 1),
            ("low", ca, 2), ("b2", cb, 4), ("last", ca2, 4), ("out", ["G", "A", "Bm", "Bm"], 1)]
    s = Song(112, sum(len(c) for _, c, _ in form), 4)
    bar = 0
    for name, chords, e in form:
        for i, c in enumerate(chords):
            b, ch, fill = bar + i, CH[c], i % 8 == 7
            pat = (1, 2, 3, 2, 3, 2, 3, 2) if i % 2 == 0 else (1, 3, 2, 3, 2, 3, 2, 1)
            for q, j in enumerate(pat):  # guitar: running eighths, the 3+3+2 accents carry the drive
                s.add("guitar", b, q / 2, ch[j], .55, 84 if q in (0, 3, 6) else 58)
            if e >= 2 or name == "in" and i >= 2:
                for q, j in ((0, 1), (1.5, 2), (3, 3)): s.add("pizz", b, q, ch[j], .4, 74 + 4 * e)
            bass = ch[0] if ch[0] >= 40 else ch[0] + 12
            if e >= 2 or name in ("rest", "out"):
                s.add("bass", b, 0, bass, 1.3, 88); s.add("bass", b, 1.5, bass, .9, 74)
                s.add("bass", b, 3, bass + (12 if fill and bass < 45 else 7), .8, 78)
            # hand drums, taiko under the full parts, shaker on the off-beats
            if name != "in" or i >= 2:
                for q, d, v in ((0, CONGA_LOW, 82), (1, CONGA_MUTE, 34), (1.5, CONGA_OPEN, 74), (2.5, CONGA_MUTE, 34), (3, CONGA_OPEN, 76), (3.5, CONGA_MUTE, 40)):
                    s.add("hands", b, q, d, .3, v - (14 if e == 1 else 0))
                if fill:
                    for q, d in ((2, CONGA_OPEN), (2.25, CONGA_OPEN), (2.75, CONGA_LOW), (3.25, CONGA_LOW)): s.add("hands", b, q, d, .3, 78)
                for q in range(8): s.add("shaker", b, q / 2, SHAKER, .2, 62 if q % 2 else 40)
            if e >= 2:
                s.add("taiko", b, 0, 45, 1, 70 + 6 * e)
                if e >= 3: s.add("taiko", b, 1.5, 50, 1, 62 + 4 * e); s.add("taiko", b, 3, 45, 1, 60 + 4 * e)
                if e >= 3: s.add("shaker", b, 1, TAMB, .2, 58); s.add("shaker", b, 3, TAMB, .2, 64)
            if e >= 3 or name == "rest":  # harp runs on the second half of every other bar
                if i % 2:
                    for q, n in enumerate((ch[1] + 12, ch[2] + 12, ch[3] + 12, ch[1] + 24)): s.add("harp", b, 2 + q / 2, n, 1, 66 + 5 * q)
                else: s.add("harp", b, 0, ch[1] + 12, 2, 66)
            if e == 4: s.add("horn", b, 0, ch[1], 3.6, 60); s.add("horn", b, 0, ch[2], 3.6, 56)
        if name == "a": s.line("recorder", bar, A, 88)
        if name == "a2": s.line("flute", bar, A2, 86); s.line("clarinet", bar, low, 58)
        if name == "b": s.line("flute", bar, B, 90); s.line("marimba", bar, B, 66, -12)
        if name == "rest": s.line("kalimba", bar, call + [(0, 1), (78, .5), (79, .5), (81, 1), (78, 1), (0, 4), (79, 1), (76, 1), (74, 1), (71, 1), (73, 3), (0, 1)], 88)
        if name == "low": s.line("clarinet", bar, A, 92, -12); s.line("horn", bar, A, 54, -12); s.line("kalimba", bar, [(0, 12), (81, .5), (79, .5), (76, 1), (73, 2), (0, 12), (78, .5), (79, .5), (81, 1), (0, 2)][:10], 74)
        if name == "b2": s.line("flute", bar, B, 96); s.line("recorder", bar, B, 74, -12); s.line("glock", bar, B, 62)
        if name == "last": s.line("flute", bar, A2, 98); s.line("horn", bar, A2, 80, -12); s.line("marimba", bar, A2, 72, -12)
        if name == "out": s.line("recorder", bar, [(74, 1.5), (76, .5), (74, 1), (71, 1), (73, 3), (69, 1), (71, 4), (0, 4)], 76)
        bar += len(chords)
    return s

# ---------------------------------------------------------------- tree hub: D major, 6/8 lilt
def hub():
    A = [(74, 2), (76, 1), (78, 2), (81, 1), (76, 3), (73, 2), (69, 1), (74, 2), (73, 1), (71, 2), (74, 1), (71, 2), (69, 1), (67, 3)]
    A1 = A + [(69, 1), (74, 1), (76, 1), (78, 2), (76, 1), (79, 2), (78, 1), (76, 2), (74, 1), (76, 3), (78, 1), (76, 1), (73, 1), (76, 4), (0, 2)]
    A2 = A + [(67, 1), (71, 1), (76, 1), (79, 2), (78, 1), (76, 2), (74, 1), (73, 2), (76, 1), (74, 5), (0, 1), (0, 6)]
    B = [(83, 3), (81, 2), (79, 1), (81, 3), (76, 2), (79, 1), (78, 2), (76, 1), (73, 2), (76, 1), (74, 4), (0, 1), (74, 1),
         (79, 2), (78, 1), (79, 2), (83, 1), (81, 3), (78, 2), (74, 1), (76, 2), (78, 1), (79, 2), (76, 1), (81, 3), (79, 1), (78, 1), (76, 1)]
    ca, ca2 = ["D", "Ac", "Bm", "G", "D", "Em", "A", "A"], ["D", "Ac", "Bm", "G", "Em", "A", "D", "D"]
    cb = ["G", "A", "Fm", "Bm", "G", "D", "Em", "A"]
    under = [(66, 6), (64, 6), (66, 6), (62, 6), (67, 6), (64, 6), (66, 6), (66, 6)]
    form = [("in", ["D", "G", "D", "A"], 1), ("a", ca, 1), ("a2", ca2, 2), ("b", cb, 2), ("a3", ca2, 3), ("play", ["Bm", "G", "D", "A", "Bm", "G", "Em", "A"], 1),
            ("b2", cb, 3), ("last", ca2, 3), ("out", ["G", "A", "D", "D"], 1)]
    s = Song(126, sum(len(c) for _, c, _ in form), 3)  # quarter = 126: two swaying beats of 84 in every bar
    bar = 0
    for name, chords, e in form:
        for i, c in enumerate(chords):
            b, ch, fill = bar + i, CH[c], i % 8 == 7
            for q, j in enumerate((1, 2, 3, 2, 3, 2) if i % 2 == 0 else (1, 3, 2, 3, 2, 3)):
                s.add("guitar", b, q / 2, ch[j], .8, 80 if q == 0 else 68 if q == 3 else 52)
            bass = ch[0] if ch[0] >= 40 else ch[0] + 12
            if name != "in" or i >= 2:
                s.add("bass", b, 0, bass, 1.2, 82); s.add("bass", b, 1.5, 45 if c in ("D", "Ac") else bass + 7, 1, 68)
            if e >= 2:
                for q in (1, 2.5): s.add("pizz", b, q, ch[2], .35, 66); s.add("pizz", b, q, ch[3], .35, 62)
            if name != "in":
                for q, d, v in ((0, CONGA_LOW, 62), (1, CONGA_MUTE, 30), (1.5, CONGA_OPEN, 56), (2.5, CONGA_MUTE, 36)): s.add("hands", b, q, d, .3, v + 5 * (e - 1))
                for q in range(6): s.add("shaker", b, q / 2, SHAKER, .2, 52 if q in (2, 5) else 34)
                if e == 3: s.add("shaker", b, 1.5, TAMB, .2, 50)
                if fill and e >= 2:
                    for q in (1.5, 2, 2.5): s.add("hands", b, q, CONGA_OPEN, .3, 66)
            if e == 3:
                for q, n in enumerate((ch[1] + 12, ch[2] + 12, ch[3] + 12)): s.add("harp", b, (q + 3 * (i % 2)) / 2, n, 1.2, 62)
                s.add("horn", b, 0, ch[2], 2.8, 46)
        if name == "in": s.line("kalimba", bar, [(0, 6), (0, 3), (79, 1), (78, 1), (76, 1), (78, 3), (74, 3), (76, 5), (0, 1)], 80, 0, .5)
        if name == "a": s.line("ocarina", bar, A1, 86, 0, .5)
        if name == "a2": s.line("ocarina", bar, A2, 88, 0, .5); s.line("clarinet", bar, under, 56, 0, .5)
        if name == "b": s.line("flute", bar, B, 88, 0, .5); s.line("clarinet", bar, B, 62, -12, .5)
        if name == "a3": s.line("clarinet", bar, A2, 90, 0, .5); s.line("kalimba", bar, A2, 74, 0, .5)
        if name == "play":  # kalimba and marimba answer each other
            s.line("kalimba", bar, [(78, 1), (76, 1), (74, 1), (78, 3), (0, 6), (81, 1), (78, 1), (76, 1), (74, 3), (0, 6), (78, 1), (76, 1), (74, 1), (83, 3), (0, 6), (79, 1), (78, 1), (76, 1), (71, 3), (0, 6)], 90, 0, .5)
            s.line("marimba", bar, [(0, 6), (71, 1), (74, 1), (76, 1), (79, 3), (0, 6), (73, 1), (76, 1), (78, 1), (76, 3), (0, 6), (74, 1), (76, 1), (79, 1), (83, 3), (0, 6), (76, 1), (73, 1), (76, 1), (81, 3)], 82, 0, .5)
        if name == "b2": s.line("flute", bar, B, 94, 0, .5); s.line("ocarina", bar, B, 66, -12, .5); s.line("glock", bar, B, 54, 0, .5)
        if name == "last": s.line("flute", bar, A2, 92, 0, .5); s.line("ocarina", bar, A2, 76, 0, .5); s.line("clarinet", bar, under, 58, 0, .5); s.line("marimba", bar, A2, 64, -12, .5)
        if name == "out": s.line("kalimba", bar, [(83, 2), (81, 1), (79, 3), (76, 2), (78, 1), (76, 3), (74, 5), (0, 1), (0, 6)], 80, 0, .5)
        bar += len(chords)
    return s

# ---------------------------------------------------------------- playing and mixing
def play(part, notes, folder):
    bank, prog = PARTS[part][:2]
    ch = 9 if bank == 128 else 0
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
    n = int(song.seconds() * SR); size = n + 7 * SR
    dry, send = np.zeros((2, size)), np.zeros((2, size))
    with tempfile.TemporaryDirectory() as tmp, ThreadPoolExecutor(4) as pool:
        played = dict(zip(song.notes, pool.map(lambda p: play(p, song.notes[p], tmp), song.notes)))
    for part, x in played.items():
        _, _, gain, pan, room, low, high = PARTS[part]
        x = x.mean(0)[:size]; x = np.pad(x, (0, size - len(x)))
        x = sg.sosfilt(sg.butter(2, [low, high], "band", fs=SR, output="sos"), x)
        # every part starts from the same loudness where it plays; the gain in PARTS is then the whole balance
        pw = np.add.reduceat(x ** 2, np.arange(0, size, 4410)) / 4410; x *= 0.1 / np.sqrt(pw[pw > pw.max() * 0.02].mean()) * 10 ** (gain / 20)
        st = np.stack([x * np.sqrt((1 - pan) / 2), x * np.sqrt((1 + pan) / 2)]) * 1.41
        dry += st; send += st * room
        if stems: os.makedirs(stems, exist_ok=True); wf.write(f"{stems}/{part}.wav", SR, x.astype(np.float32))
    k = np.arange(int(2.4 * SR)) / SR
    ir = np.stack([sg.sosfilt(sg.butter(1, [250, 5000], "band", fs=SR, output="sos"), rng.standard_normal(len(k))) * np.exp(-k / 0.42) * np.minimum(k / 0.012, 1) for _ in (0, 1)])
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
