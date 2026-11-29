# Musica del gioco, sintetizzata qui (niente campioni esterni): arpa e liuto pizzicati, flauto, tappeto d'archi
# morbido, tamburo a cornice, campanelle di cristallo. Un giro per bioma + il titolo, in loop senza giunte.
# uv run --with numpy python tools/music.py   (poi ffmpeg -> assets/audio/*.ogg)
import subprocess
import wave
import numpy as np

SR = 32000
rng = np.random.default_rng(7)

NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8,
        "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def hz(n):
    """'A4' -> 440"""
    name, octv = n[:-1], int(n[-1])
    m = NOTE[name] + 12 * (octv + 1)
    return 440.0 * 2 ** ((m - 69) / 12)


def midi_hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def env(n, a, d_rate):
    t = np.arange(n) / SR
    return np.minimum(1, t / max(a, 1e-4)) * np.exp(-t * d_rate)


def pluck(f, dur, bright=0.6, decay=2.5):
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for h in range(1, 7):
        amp = (bright ** (h - 1)) / h
        out += amp * np.sin(2 * np.pi * f * h * t + rng.random()) * np.exp(-t * decay * (1 + 0.6 * (h - 1)))
    out *= np.minimum(1, t / 0.004)
    return out * 0.5


def flute(f, dur, vib=5.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    v = 1 + 0.006 * np.sin(2 * np.pi * vib * t) * np.minimum(1, t / 0.4)
    ph = 2 * np.pi * f * np.cumsum(v) / SR
    tone = np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph)
    breath = np.convolve(rng.standard_normal(n), np.ones(12) / 12, "same") * 0.05
    e = np.minimum(1, t / 0.07) * np.minimum(1, (dur - t) / 0.12).clip(0, 1)
    return (tone + breath) * e * 0.32


def pad(freqs, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for f in freqs:
        for det in (-0.3, 0.3):
            out += np.sin(2 * np.pi * (f + det) * t) + 0.25 * np.sin(2 * np.pi * 2 * (f + det) * t)
    e = np.minimum(1, t / 0.6) * np.minimum(1, (dur - t) / 0.6).clip(0, 1)
    return out * e * 0.05


def drum(dur=0.4, low=70.0):
    n = int(dur * SR)
    t = np.arange(n) / SR
    f = low * (1 + 1.5 * np.exp(-t * 30))
    body = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 9)
    skin = np.convolve(rng.standard_normal(n), np.ones(6) / 6, "same") * np.exp(-t * 40) * 0.3
    return (body + skin) * 0.35


def shaker(dur=0.08):
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = rng.standard_normal(n)
    x = x - np.convolve(x, np.ones(4) / 4, "same")
    return x * np.exp(-t * 50) * 0.08


def bell(f, dur=2.5):
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = np.sin(2 * np.pi * f * t) * np.exp(-t * 1.5) + 0.4 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t * 3) \
        + 0.2 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t * 5)
    return out * np.minimum(1, t / 0.002) * 0.18


def add(buf, x, at):
    i = int(at * SR)
    j = min(len(buf), i + len(x))
    buf[i:j] += x[: j - i]
    # coda oltre la fine: torna all'inizio (loop senza giunta)
    if i + len(x) > len(buf):
        rest = x[j - i:]
        buf[: len(rest)] += rest[: len(buf)]


def reverb(x, amt=0.3, delays=(0.031, 0.047, 0.071, 0.113, 0.163), fb=0.55):
    y = x.copy()
    for d in delays:
        k = int(d * SR)
        tmp = np.zeros_like(x)
        tmp[k:] = x[:-k]
        # più passaggi = coda più lunga, circolare per il loop
        acc = np.zeros_like(x)
        g = 1.0
        for _ in range(6):
            acc += np.roll(x, k) * g
            k += int(d * SR)
            g *= fb
        y += acc * amt / len(delays)
    return y


def chord_notes(root, kind):
    base = {"maj": [0, 4, 7], "min": [0, 3, 7], "sus": [0, 5, 7], "add9": [0, 4, 7, 14]}[kind]
    return [root + b for b in base]


def song(name, bpm, prog, scale, bars=16, mel_oct=74, arp="up", drums=True, bells=False, flute_rate=0.7,
         pad_on=True, lute=False, swing=0.0):
    beat = 60.0 / bpm
    bar = beat * 4
    total = bars * bar
    buf = np.zeros(int(total * SR) + 1)
    mel = np.zeros_like(buf)
    last = mel_oct
    for b in range(bars):
        root, kind = prog[b % len(prog)]
        notes = chord_notes(root, kind)
        t0 = b * bar
        if pad_on:
            add(buf, pad([midi_hz(n - 12) for n in notes], bar + 0.4), t0)
        add(buf, pluck(midi_hz(root - 24), bar, 0.4, 1.0) * 0.8, t0)
        # arpeggio di arpa a ottavi
        pat = notes + [notes[1] + 12, notes[0] + 12, notes[2]] if arp == "up" else [notes[0], notes[2], notes[1] + 12, notes[2], notes[0] + 12, notes[2], notes[1] + 12, notes[2]]
        for k in range(8):
            if arp == "sparse" and k % 2 == 1:
                continue
            nt = pat[k % len(pat)]
            off = (swing * beat * 0.5) if k % 2 == 1 else 0
            add(buf, pluck(midi_hz(nt), 1.6, 0.55 if not lute else 0.75, 2.2 if not lute else 3.5) * (0.55 if k % 2 else 0.7), t0 + k * beat * 0.5 + off)
        if drums:
            add(buf, drum(), t0)
            add(buf, drum(0.3, 90) * 0.5, t0 + beat * 2.5)
            for k in range(8):
                add(buf, shaker() * (1.0 if k % 2 else 0.5), t0 + k * beat * 0.5)
        if bells and b % 2 == 0:
            for k in range(2):
                add(buf, bell(midi_hz(notes[rng.integers(0, 3)] + 24)), t0 + rng.choice([0.0, 1.5, 2.5, 3.0]) * beat)
        # melodia di flauto: passeggiata sulle note della scala, si ferma sulle note dell'accordo
        if b >= 2 and (b % 8) not in (7,):
            k = 0.0
            while k < 4.0:
                dur = rng.choice([0.5, 1.0, 1.0, 1.5, 2.0]) if rng.random() < flute_rate else 1.0
                dur = min(dur, 4.0 - k)
                if rng.random() < 0.82:
                    cands = [n for n in range(mel_oct - 5, mel_oct + 10) if n % 12 in scale]
                    near = sorted(cands, key=lambda n: abs(n - last) + (0 if n % 12 in [x % 12 for x in notes] else 2) + rng.random() * 3)
                    nt = near[0] if rng.random() < 0.5 else near[min(len(near) - 1, 1 + rng.integers(0, 3))]
                    last = nt
                    add(mel, flute(midi_hz(nt), dur * beat * 0.97), t0 + k * beat)
                k += dur
    mix = buf + mel * 0.9
    mix = reverb(mix, 0.55 if bells else 0.35)
    mix = mix / (np.abs(mix).max() + 1e-6) * 0.8
    pcm = (mix * 32000).astype(np.int16)
    wav = f"build/{name}.wav"
    with wave.open(wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "vorbis", "-strict", "-2", "-ac", "2", "-q:a", "4",
                    f"assets/audio/{name}.ogg"], check=True)
    print(name, round(total, 1), "s")


D, E, F, G, A, B, C = 62, 64, 65, 67, 69, 71, 60
MAJ = lambda r: [(r + x) % 12 for x in (0, 2, 4, 5, 7, 9, 11)]
DOR = lambda r: [(r + x) % 12 for x in (0, 2, 3, 5, 7, 9, 10)]
LYD = lambda r: [(r + x) % 12 for x in (0, 2, 4, 6, 7, 9, 11)]
MIX = lambda r: [(r + x) % 12 for x in (0, 2, 4, 5, 7, 9, 10)]

song("valle", 96, [(D - 12, "maj"), (B - 24, "min"), (G - 12, "maj"), (A - 12, "sus"), (D - 12, "add9"), (B - 24, "min"), (G - 12, "maj"), (A - 12, "maj")], MAJ(2))
song("montagna", 84, [(A - 12, "sus"), (G - 12, "maj"), (D - 12, "maj"), (A - 12, "maj")], MIX(9), mel_oct=76, arp="sparse", drums=False, lute=True, flute_rate=0.4)
song("caverna", 66, [(D - 12, "min"), (C - 12, "maj"), (D - 12, "min"), (A - 12, "min")], DOR(2), mel_oct=72, arp="sparse", drums=False, bells=True, flute_rate=0.3)
song("ponti", 104, [(G - 12, "maj"), (A - 12, "maj"), (E - 12, "min"), (D - 12, "maj")], LYD(7), mel_oct=76, swing=0.15)
song("titolo", 72, [(D - 12, "maj"), (A - 12, "maj"), (B - 24, "min"), (G - 12, "maj")], MAJ(2), bars=8, drums=False, flute_rate=0.5)
