"""Composes the game's background music. Run: python3 tool/make_music.py [track ...]

Every note is written below and every sound is made here, so the music is the
game's own: no samples and nothing to license. Needs only Python and ffmpeg.

Each track is a loop with no seam: a note that rings past the end carries on at
the start, and so do the echoes. A melody is one string per bar, eight eighths
to a bar: a note name, "-" to hold it, "." to rest.
"""
import array
import math
import os
import random
import subprocess
import sys
import tempfile
import wave

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "music")
RATE = 32000
LOUDNESS = -18  # LUFS of every track, so that a scene change keeps the level
STEPS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def hz(name):
    """C4, F#5, Bb3 ..."""
    n = STEPS[name[0]] + name.count("#") - name[1:].count("b") + 12 * (int(name[-1]) + 1)
    return 440 * 2 ** ((n - 69) / 12)


# ── Instruments: one note each, as a list of samples ──────────────────────

def mallet(f, secs):
    """A thumb piano: a round tone with a short bright start."""
    n = int(RATE * min(1.5, secs + .7))
    w = 2 * math.pi * f / RATE
    out = []
    for i in range(n):
        t = i / RATE
        s = math.sin(w * i) * math.exp(-3.6 * t)
        if t < .5:
            s += .32 * math.sin(2 * w * i) * math.exp(-8 * t) + .16 * math.sin(5.4 * w * i) * math.exp(-28 * t)
        out.append(s * min(1, i / 60) * min(1, (n - i) / 900))
    return out


def lead(f, secs):
    """A soft game console voice: a pulse with only its low harmonics."""
    hold = secs * .92
    n = int(RATE * (hold + .12))
    parts = [(k, math.sin(math.pi * k * .25) / k * math.exp(-.16 * k)) for k in range(1, 9) if k * f < RATE * .42]
    out, phase = [], 0.0
    for i in range(n):
        t = i / RATE
        phase += 2 * math.pi * f * (1 + .0035 * min(1, t * 3) * math.sin(2 * math.pi * 5.2 * t)) / RATE
        env = min(1, t / .012) * (.55 + .45 * math.exp(-4 * t))
        if t > hold:
            env *= max(0, 1 - (t - hold) / .12)
        out.append(env * sum(a * math.sin(k * phase) for k, a in parts))
    return out


def bass(f, secs):
    n = int(RATE * (secs * .9 + .06))
    w = 2 * math.pi * f / RATE
    return [(math.sin(w * i) - .11 * math.sin(3 * w * i) + .04 * math.sin(5 * w * i) + .22 * math.sin(2 * w * i))
            * min(1, i / 200) * min(1, (n - i) / 1800) * (.5 + .5 * math.exp(-2.5 * i / RATE)) for i in range(n)]


def pizz(f, secs):
    """A plucked string, short and curious."""
    n = int(RATE * .42)
    w = 2 * math.pi * f / RATE
    return [sum(math.sin(k * w * i) * math.exp(-(9 + 5 * k) * i / RATE) / k for k in (1, 2, 3, 4))
            * min(1, i / 50) * min(1, (n - i) / 900) for i in range(n)]


def pad(f, secs):
    """Slow and wide, under everything."""
    rise, fall = .5, .9
    n = int(RATE * (secs + fall))
    a, b = 2 * math.pi * f * .9985 / RATE, 2 * math.pi * f * 1.0015 / RATE
    return [(math.sin(a * i) + math.sin(b * i) + .18 * math.sin(2 * a * i)) * .5
            * min(1, i / RATE / rise) * min(1, (n - i) / RATE / fall) for i in range(n)]


def bell(f, secs):
    n = int(RATE * 2.4)
    w = 2 * math.pi * f / RATE
    return [(math.sin(w * i) * math.exp(-1.9 * i / RATE) + .3 * math.sin(2.76 * w * i) * math.exp(-5 * i / RATE))
            * min(1, i / 90) * min(1, (n - i) / 3000) for i in range(n)]


def kick(_, __):
    n = int(RATE * .2)
    return [math.sin(2 * math.pi * (46 * i / RATE + 3.2 * (1 - math.exp(-28 * i / RATE)))) * math.exp(-17 * i / RATE)
            * min(1, i / 40) * min(1, (n - i) / 600) for i in range(n)]


def shaker(_, __):
    rnd, last, out = random.Random(4), 0.0, []
    n = int(RATE * .07)
    for i in range(n):
        x = rnd.uniform(-1, 1)
        out.append((x - last) * .5 * min(1, i / 260) * math.exp(-48 * i / RATE))
        last = x
    return out


def block(f, _):
    """A wood block: the ticking of a watch."""
    n = int(RATE * .09)
    return [math.sin(2 * math.pi * f * i / RATE) * math.exp(-62 * i / RATE) * min(1, i / 25) for i in range(n)]


# ── A track ───────────────────────────────────────────────────────────────

class Track:
    def __init__(self, bars, seconds):
        self.size = round(RATE * seconds)
        self.eighth = seconds / (bars * 8)
        self.left, self.right = [0.0] * self.size, [0.0] * self.size
        self.notes = {}

    def put(self, voice, note, at, eighths=1, vol=.2, pan=0.0):
        """[note] on [voice], [at] eighths from the start."""
        f = note if isinstance(note, (int, float)) else hz(note)
        key = (voice, f, eighths)
        if key not in self.notes:
            self.notes[key] = voice(f, eighths * self.eighth)
        gl, gr = vol * math.cos((pan + 1) * math.pi / 4) * 1.414, vol * math.sin((pan + 1) * math.pi / 4) * 1.414
        i, left, right, size = round(at * self.eighth * RATE) % self.size, self.left, self.right, self.size
        for s in self.notes[key]:
            left[i] += s * gl
            right[i] += s * gr
            i += 1
            if i == size:
                i = 0

    def tune(self, voice, bars, vol, pan=0.0, start=0):
        """A melody, one string for each bar."""
        steps = [s for bar in bars for s in bar.split()]
        assert len(steps) == 8 * len(bars), "a bar without eight eighths"
        for i, s in enumerate(steps):
            if s in "-.":
                continue
            held = 1
            while i + held < len(steps) and steps[i + held] == "-":
                held += 1
            self.put(voice, s, start + i, held, vol, pan)

    def echo(self, eighths, level, again):
        """Echoes from side to side, that carry on over the loop's end."""
        d = round(eighths * self.eighth * RATE)
        dry_l, dry_r = self.left[:], self.right[:]
        for turn in range(1, 5):
            g = level * again ** (turn - 1)
            a, b = (dry_r, dry_l) if turn % 2 else (dry_l, dry_r)
            shift = d * turn % self.size
            for out, dry in ((self.left, a), (self.right, b)):
                late = dry[-shift:] + dry[:-shift]
                for i, s in enumerate(late):
                    out[i] += g * s

    def save(self, name):
        peak = max(max(map(abs, self.left)), max(map(abs, self.right)))
        data = array.array("h")
        for l, r in zip(self.left, self.right):
            data.append(round(l / peak * 26000))
            data.append(round(r / peak * 26000))
        seconds = self.size / RATE
        os.makedirs(OUT, exist_ok=True)
        out = os.path.join(OUT, name + ".ogg")
        with tempfile.TemporaryDirectory() as tmp:
            path = os.path.join(tmp, "loops.wav")
            with wave.open(path, "wb") as w:
                w.setnchannels(2)
                w.setsampwidth(2)
                w.setframerate(RATE)
                w.writeframes(data.tobytes() * 3)
            gain = LOUDNESS - loudness(path)
            # The middle one of three, so that both its ends were filtered
            # with their neighbours: the loop has no seam at 48 kHz either.
            subprocess.run([
                "ffmpeg", "-v", "error", "-y", "-i", path, "-af",
                f"volume={gain:.2f}dB,aresample=48000,atrim=start_sample={round(seconds * 48000)}"
                f":end_sample={2 * round(seconds * 48000)},asetpts=PTS-STARTPTS",
                "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                "-c:a", "libvorbis", "-q:a", "3", out], check=True)
        print(f"{name}: {seconds:.1f} s, {os.path.getsize(out) // 1024} KB")


def loudness(path):
    text = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", path, "-af", "ebur128", "-f", "null", "-"],
                          capture_output=True, text=True, check=True).stderr
    return float(text.rsplit("I:", 1)[1].split("LUFS")[0])


# ── The music ─────────────────────────────────────────────────────────────

def village():
    """A sunny morning, going door to door. C major."""
    t = Track(16, 38.4)
    t.tune(mallet, [
        "E5 G5 . A5 G5 - E5 .", "D5 G5 . A5 G5 - D5 .", "C5 E5 . G5 E5 - D5 C5", "A4 C5 - D5 C5 - . .",
        "E5 G5 . A5 G5 - C6 .", "B5 A5 G5 - D5 - . .", "A5 . G5 . F5 . E5 F5", "D5 - - . . G4 A4 B4",
    ], .30, .12)
    t.tune(lead, [
        "C5 - E5 - A5 - G5 E5", "G5 - - E5 B4 - . .", "A4 - C5 - F5 - E5 C5", "E5 - - . G4 - . .",
        "D5 F5 A5 . F5 . D5 .", "B4 D5 G5 . D5 . B4 .", "C5 A4 C5 F5 E5 - D5 C5", "D5 - - - . . . .",
    ], .17, .08, 64)
    chords = [("C3", "E4 G4 C5"), ("B2", "D4 G4 B4"), ("A2", "E4 A4 C5"), ("F2", "F4 A4 C5"),
              ("C3", "E4 G4 C5"), ("G2", "D4 G4 B4"), ("F2", "F4 A4 C5"), ("G2", "D4 G4 B4"),
              ("A2", "E4 A4 C5"), ("E2", "E4 G4 B4"), ("F2", "F4 A4 C5"), ("C3", "E4 G4 C5"),
              ("D3", "F4 A4 D5"), ("G2", "D4 G4 B4"), ("F2", "F4 A4 C5"), ("G2", "D4 G4 B4")]
    for b, (root, notes) in enumerate(chords):
        at, notes = b * 8, notes.split()
        for x, n in ((0, 3), (3, 1), (4, 2), (6, 2)):
            t.put(bass, root, at + x, n, .26)
        for x, k in ((1, 0), (2, 1), (3, 2), (5, 1), (6, 2), (7, 1)):
            t.put(mallet, notes[k], at + x, 1, .085, -.45)
        for x in range(8):
            t.put(shaker, 1, at + x, 1, .10 if x % 2 else .05, .5)
        t.put(kick, 1, at, 1, .30)
        t.put(kick, 1, at + 4, 1, .22)
    t.echo(3, .20, .4)
    return t


def check():
    """Looking for the reason behind a flag: curious, never alarming. A minor."""
    t = Track(16, 40)
    t.tune(pizz, [
        "A4 . C5 . E5 . D#5 E5", ". . C5 . A4 - . .", "D5 . F5 . A5 . G#5 A5", ". . F5 . D5 - . .",
        "C5 . A4 . F4 . A4 C5", "B4 . D5 . G5 . D5 .", "E5 - - C5 A4 - . .", "G#4 - B4 - E5 - . .",
    ], .40, .1)
    t.tune(mallet, [
        "A5 . E5 . C5 . E5 .", "G5 . E5 . C5 . E5 .", "F5 . C5 . A4 . C5 .", "F5 E5 D5 . A4 - . .",
        "D5 . . A4 F5 . . D5", "E5 . . B4 G#4 . . B4", "A4 C5 E5 . A5 - . .", "G#5 - E5 - B4 - . .",
    ], .24, .1, 64)
    chords = [("A2", "A3 C4 E4"), ("A2", "A3 C4 E4"), ("D3", "A3 D4 F4"), ("D3", "A3 D4 F4"),
              ("F2", "A3 C4 F4"), ("G2", "B3 D4 G4"), ("A2", "A3 C4 E4"), ("E2", "G#3 B3 E4"),
              ("A2", "A3 C4 E4"), ("C3", "G3 C4 E4"), ("F2", "A3 C4 F4"), ("D3", "A3 D4 F4"),
              ("D3", "A3 D4 F4"), ("E2", "G#3 B3 E4"), ("A2", "A3 C4 E4"), ("E2", "G#3 B3 E4")]
    for b, (root, notes) in enumerate(chords):
        at, notes = b * 8, notes.split()
        for x in (0, 3, 4):
            t.put(bass, root, at + x, 1, .27)
        for n, p in zip(notes, (-.5, 0, .5)):
            t.put(pad, n, at, 8, .055, p)
            for x in (2, 6):
                t.put(pizz, n, at + x, 1, .075, -.3)
        for x in range(0, 8, 2):  # tick, tock
            t.put(block, 1250 if x % 4 else 1650, at + x, 1, .075, .35)
        t.put(kick, 1, at, 1, .16)
    t.echo(3, .22, .45)
    return t


def calm():
    """The hills, and the village at night: far from any network. F major."""
    t = Track(12, 40)
    chords = [("F2", "F4 A4 C5 E5"), ("C3", "E4 G4 C5 D5"), ("D3", "F4 A4 C5 D5"), ("Bb2", "D4 F4 Bb4 C5"),
              ("F2", "F4 A4 C5 E5"), ("C3", "E4 G4 C5 D5"), ("Bb2", "D4 F4 Bb4 D5"), ("C3", "E4 G4 C5 D5"),
              ("D3", "F4 A4 C5 F5"), ("A2", "E4 A4 C5 E5"), ("Bb2", "D4 F4 Bb4 D5"), ("C3", "E4 G4 Bb4 C5")]
    for b, (root, notes) in enumerate(chords):
        at, notes = b * 8, notes.split()
        t.put(bass, root, at, 7, .20)
        for n, p in zip(notes[:3], (-.6, 0, .6)):
            t.put(pad, n, at, 8, .10, p)
        for x, k in enumerate((0, 1, 2, 3, 2, 1, 2, 1)):
            t.put(mallet, notes[k], at + x, 1, .115 if x % 4 == 0 else .08, -.35 + x * .1)
    t.tune(bell, [
        "C6 - - - A5 - - -", "G5 - - - - - . .", "A5 - - - F5 - - -", "D5 - - - - - . .",
        ". . . . E5 - A5 -", "G5 - - - C6 - - -", "Bb5 - - - F5 - - -", "G5 - - - - - . .",
        "A5 - - - D6 - - -", "C6 - - - - - . .", "Bb5 - - - D5 - F5 -", "E5 - - - - - . .",
    ], .12, .2)
    t.echo(3, .30, .5)
    return t


def campaign():
    """The control room and the endings: warm and hopeful. G major."""
    t = Track(16, 36)
    t.tune(lead, [
        "B4 D5 . E5 D5 - G5 .", "F#5 E5 D5 - A4 - . .", "G5 F#5 E5 - B4 - E5 .", "G5 - E5 - C5 - . .",
        "B4 D5 . E5 D5 - B5 .", "A5 G5 F#5 - D5 - . .", "E5 - G5 - E5 - C5 -", "D5 - - - . A4 B4 C5",
    ], .17, .08)
    t.tune(mallet, [
        "B5 - G5 - E5 - G5 -", "E5 - - G5 E5 - . .", "D5 - B4 - D5 - G5 -", "A5 - - F#5 D5 - . .",
        "E5 F#5 G5 . B5 . G5 .", "C6 - B5 G5 E5 - . .", "A5 - F#5 - D5 - E5 F#5", "A5 - - - . . . .",
    ], .30, .08, 64)
    chords = [("G2", "D4 G4 B4"), ("D3", "D4 F#4 A4"), ("E2", "E4 G4 B4"), ("C3", "E4 G4 C5"),
              ("G2", "D4 G4 B4"), ("D3", "D4 F#4 A4"), ("C3", "E4 G4 C5"), ("D3", "D4 F#4 A4"),
              ("E2", "E4 G4 B4"), ("C3", "E4 G4 C5"), ("G2", "D4 G4 B4"), ("D3", "D4 F#4 A4"),
              ("E2", "E4 G4 B4"), ("C3", "E4 G4 C5"), ("D3", "D4 F#4 A4"), ("D3", "D4 F#4 A4")]
    for b, (root, notes) in enumerate(chords):
        at, notes = b * 8, notes.split()
        for x, n in ((0, 2), (2, 1), (3, 1), (4, 2), (6, 1), (7, 1)):
            t.put(bass, root, at + x, n, .23)
        for n, p in zip(notes, (-.5, 0, .5)):
            t.put(pad, n, at, 8, .06, p)
        for x, k in enumerate((0, 1, 2, 1, 0, 1, 2, 1)):
            t.put(mallet, notes[k], at + x, 1, .065, -.45)
        for x in range(8):
            t.put(shaker, 1, at + x, 1, .10 if x % 2 else .05, .5)
        for x, v in ((0, .32), (3, .14), (4, .24)):
            t.put(kick, 1, at + x, 1, v)
    t.echo(3, .20, .4)
    return t


if __name__ == "__main__":
    names = sys.argv[1:]
    for track in (village, check, calm, campaign):
        if not names or track.__name__ in names:
            track().save(track.__name__)
