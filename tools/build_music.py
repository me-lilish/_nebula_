"""
Composes the game's music (six looping tracks) from notes and maths.

    python tools/build_music.py

Writes assets/audio/music_*.ogg (stereo, 44.1 kHz). Everything is original and
generated here, so no outside samples or licences are needed. Every track is
in C major / A minor, so the game can cross-fade between any two of them, and
notes and echoes that pass the end wrap round to the start: no gap or click.

    menu     the "Space Mission" theme: cheerful, 104 bpm
    ambient  life in the station: calm, soft marimba, 80 bpm
    moon     outside: slow bells with long echoes, 66 bpm
    puzzle   mini-games: playful plucks, 116 bpm
    tension  something needs help: curious rather than scary, 96 bpm
    crisis   the solar storm: a brave adventure, 132 bpm

Needs numpy, and libsndfile to write .ogg (path in LIBSNDFILE if it is not
found by itself).
"""
import ctypes
import ctypes.util
import os
import sys

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio")
rng = np.random.default_rng(11)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def adsr(n, a, r, hold=None):
    """attack a, exponential release r (seconds); `hold` = length before the release"""
    t = np.arange(n) / SR
    e = np.minimum(1, t / max(a, 1e-4))
    if hold is not None:
        e = e * np.where(t < hold, 1, np.exp(-(t - hold) / r))
    else:
        e = e * np.exp(-t / r)
    fade = min(n, int(0.01 * SR))
    e[-fade:] *= np.linspace(1, 0, fade)
    return e


def tt(sec):
    return np.arange(int(sec * SR)) / SR


# ---------------------------------------------------------------- instruments
def marimba(m, dur, v=1):
    t = tt(1.1); f = hz(m)
    x = np.sin(2 * np.pi * f * t) * np.exp(-t / .30) + .28 * np.sin(2 * np.pi * f * 3.93 * t) * np.exp(-t / .06)
    x += .10 * np.sin(2 * np.pi * f * 9.5 * t) * np.exp(-t / .02)
    return v * x * adsr(len(t), .002, 2)


def bell(m, dur, v=1):
    t = tt(2.6); f = hz(m)
    mod = 1.6 * np.exp(-t / .5) * np.sin(2 * np.pi * f * 3.5 * t)
    x = np.sin(2 * np.pi * f * t + mod) * np.exp(-t / .75) + .35 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t / .4)
    return v * .8 * x * adsr(len(t), .003, 3)


def pluck(m, dur, v=1):
    t = tt(.7); f = hz(m)
    x = sum(np.sin(2 * np.pi * f * k * t) / k ** 1.25 * np.exp(-t * (5 + 3.2 * k)) for k in range(1, 9) if f * k < 9000)
    return v * x * adsr(len(t), .002, 2)


def lead(m, dur, v=1):
    """a soft whistle / ocarina: round, with a little vibrato"""
    n = dur * .92; t = tt(n + .25); f = hz(m)
    vib = 1 + .0035 * np.sin(2 * np.pi * 5.3 * t) * np.clip((t - .18) / .25, 0, 1)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    x = np.sin(ph) + .22 * np.sin(2 * ph) + .08 * np.sin(3 * ph)
    return v * .7 * x * adsr(len(t), .035, .09, n)


def brass(m, dur, v=1):
    n = dur * .9; t = tt(n + .2); f = hz(m)
    bright = np.clip(t / .09, 0, 1) * (.55 + .45 * np.exp(-t / .5))
    x = sum(np.sin(2 * np.pi * f * k * (1 + .0012 * (k % 2)) * t) / k * bright ** (k * .45) for k in range(1, 9) if f * k < 8000)
    return v * .55 * x * adsr(len(t), .03, .07, n)


def pad(m, dur, v=1):
    t = tt(dur + 1.2); f = hz(m); x = 0
    for d, p in ((-.0028, .3), (0, 1.7), (.0031, 2.9)):
        for k, a in ((1, 1), (2, .30), (3, .12), (4, .05)):
            x = x + a * np.sin(2 * np.pi * f * k * (1 + d) * t + p * k)
    return v * .3 * x * np.clip(t / .7, 0, 1) * np.where(t < dur, 1, np.exp(-(t - dur) / .35))


def bass(m, dur, v=1):
    n = dur * .85; t = tt(n + .15); f = hz(m)
    x = np.sin(2 * np.pi * f * t) + .35 * np.sin(4 * np.pi * f * t) + .12 * np.sin(6 * np.pi * f * t)
    return v * x * adsr(len(t), .008, .06, n) * (.6 + .4 * np.exp(-t / .25))


def _noise(n, lo, hi):
    X = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR)
    return np.fft.irfft(X * ((f > lo) & (f < hi)), n)


def shaker(v=1):
    n = int(.09 * SR); x = _noise(n, 5000, 11000)
    return v * .5 * x / np.abs(x).max() * adsr(n, .012, .022)


def kick(v=1):
    t = tt(.28); return v * np.sin(2 * np.pi * (48 * t + 26 * (1 - np.exp(-t / .035)) * .16 * 6)) * adsr(len(t), .002, .085)


def tom(m, v=1):
    t = tt(.4); f = hz(m); return v * np.sin(2 * np.pi * (f * t + f * .02 * (1 - np.exp(-t / .03)))) * adsr(len(t), .002, .12)


def clap(v=1):
    n = int(.16 * SR); x = _noise(n, 900, 4200); x /= np.abs(x).max()
    return v * .6 * x * adsr(n, .002, .035)


def block(m=84, v=1):
    t = tt(.09); return v * np.sin(2 * np.pi * hz(m) * t) * adsr(len(t), .001, .016)


# ---------------------------------------------------------------- the mixer
class Track:
    def __init__(self, bpm, bars):
        self.beat, self.bars = 60 / bpm, bars
        self.n = int(round(bars * 4 * self.beat * SR))
        self.dry, self.wet = np.zeros((self.n, 2)), np.zeros((self.n, 2))

    def add(self, x, at, pan=0., send=.25):
        """at = beats from the start; pan -1 .. 1; send = how much echo / room"""
        i = (np.arange(len(x)) + int(round(at * self.beat * SR))) % self.n
        s = np.stack([x * np.cos((pan + 1) * np.pi / 4), x * np.sin((pan + 1) * np.pi / 4)], 1)
        np.add.at(self.dry, i, s); np.add.at(self.wet, i, s * send)

    def play(self, inst, notes, v=1, pan=0., send=.25, shift=0, human=.012):
        """notes: list of bars, each a list of (beat, midi, beats [, loudness])"""
        for b, bar in enumerate(notes):
            for ev in bar:
                k = (ev[3] if len(ev) > 3 else 1) * v * rng.uniform(.92, 1.04)
                self.add(inst(ev[1] + shift, ev[2] * self.beat, k), b * 4 + ev[0] + rng.uniform(0, human), pan, send)

    def finish(self, room=1.6, echo=0., echo_beats=.75, level=-19.):
        n = self.n; wet = self.wet
        if echo:                                             # ping-pong echo, wrapping round
            src = wet.copy()
            for k in range(1, 6):
                d = np.roll(src, int(round(k * echo_beats * self.beat * SR)), 0) * echo ** k
                wet = wet + (d[:, ::-1] if k % 2 else d)
        L = min(n, int(SR * room * 1.5)); t = np.arange(L) / SR
        out = self.dry.copy()
        for c in (0, 1):                                     # a room: circular convolution
            ir = np.zeros(n); h = rng.standard_normal(L) * np.exp(-t / (room / 5)); h[: int(.012 * SR)] = 0
            ir[:L] = h / np.sqrt((h ** 2).sum())
            H = np.fft.rfft(ir); f = np.fft.rfftfreq(n, 1 / SR)
            H *= 1 / (1 + (f / 4200) ** 2) * np.clip(f / 180, 0, 1)
            out[:, c] += np.fft.irfft(np.fft.rfft(wet[:, c]) * H, n) + .5 * wet[:, c] * (1 if echo else 0)
        X = np.fft.rfft(out, axis=0); f = np.fft.rfftfreq(n, 1 / SR)
        out = np.fft.irfft(X * (np.clip(f / 35, 0, 1) ** 2 * 1 / (1 + (f / 13000) ** 4))[:, None], n, axis=0)
        out *= 10 ** (level / 20) / np.sqrt((out ** 2).mean())
        return np.tanh(out * 1.1) / 1.1                      # gentle limiter


class SfInfo(ctypes.Structure):
    _fields_ = [("frames", ctypes.c_int64)] + [(k, ctypes.c_int) for k in ("samplerate", "channels", "format", "sections", "seekable")]


def write_ogg(path, x):
    """Ogg Vorbis through libsndfile itself: its sndfile-convert tool would
    turn every track up to full volume."""
    dll = os.environ.get("LIBSNDFILE") or ctypes.util.find_library("sndfile") or r"C:\msys64\mingw64\bin\libsndfile-1.dll"
    if os.name == "nt" and os.path.dirname(dll):
        os.add_dll_directory(os.path.dirname(dll))
    lib = ctypes.CDLL(dll)
    lib.sf_open.restype = ctypes.c_void_p
    lib.sf_writef_float.argtypes = [ctypes.c_void_p, ctypes.c_void_p, ctypes.c_int64]
    lib.sf_writef_float.restype = ctypes.c_int64
    lib.sf_command.argtypes = [ctypes.c_void_p, ctypes.c_int, ctypes.c_void_p, ctypes.c_int]
    lib.sf_close.argtypes = [ctypes.c_void_p]
    info = SfInfo(0, SR, 2, 0x200000 | 0x60, 0, 0)       # OGG | VORBIS
    f = lib.sf_open(path.encode(), 0x20, ctypes.byref(info))
    assert f, "libsndfile cannot write " + path
    lib.sf_command(f, 0x1300, ctypes.byref(ctypes.c_double(0.45)), 8)   # quality
    d = np.ascontiguousarray(x, dtype=np.float32)
    for i in range(0, len(d), 4096):
        part = np.ascontiguousarray(d[i:i + 4096])
        assert lib.sf_writef_float(f, part.ctypes.data, len(part)) == len(part)
    lib.sf_close(f)


def save(name, x):
    out = os.path.normpath(os.path.join(OUT, name + ".ogg"))
    write_ogg(out, x)
    print(f"{name:14s} {len(x) / SR:5.1f} s  peak {np.abs(x).max():.2f}  {os.path.getsize(out) // 1024} KB")


CH = {  # chords as notes around middle C
    "C": (60, 64, 67), "G": (59, 62, 67), "Am": (60, 64, 69), "F": (60, 65, 69), "Dm": (62, 65, 69), "Em": (59, 64, 67), "E": (59, 64, 68),
    "Cmaj7": (59, 64, 67, 72), "Am7": (60, 64, 67, 69), "Fmaj7": (60, 64, 65, 69), "G6": (59, 62, 64, 67), "Dm7": (60, 62, 65, 69),
}
ROOT = {"C": 48, "G": 43, "A": 45, "F": 41, "D": 50, "E": 40}


def chords(names): return names.split()


# the "Space Mission" theme (also quoted, slower, in the other tracks)
THEME_A = [
    [(0, 76, 1), (1, 79, .5), (1.5, 76, .5), (2, 72, 1), (3, 74, 1)], [(0, 74, 1.5), (1.5, 71, .5), (2, 67, 2)],
    [(0, 72, 1), (1, 76, .5), (1.5, 72, .5), (2, 69, 1), (3, 72, 1)], [(0, 69, 1), (1, 72, 1), (2, 77, 1.5), (3.5, 76, .5)],
    [(0, 76, 1), (1, 79, .5), (1.5, 76, .5), (2, 84, 1), (3, 83, 1)], [(0, 79, 1.5), (1.5, 74, .5), (2, 79, 2)],
    [(0, 77, 1), (1, 76, 1), (2, 74, 1), (3, 72, 1)], [(0, 74, 1), (1, 71, 1), (2, 74, 2)],
]
THEME_B = [
    [(0, 81, 1.5), (1.5, 79, .5), (2, 76, 2)], [(0, 77, 1.5), (1.5, 76, .5), (2, 72, 2)],
    [(0, 79, 1), (1, 76, 1), (2, 79, 1), (3, 84, 1)], [(0, 83, 3), (3, 79, 1)],
    [(0, 81, 1), (1, 84, 1), (2, 81, 1), (3, 76, 1)], [(0, 77, 1), (1, 81, 1), (2, 77, 1), (3, 72, 1)],
    [(0, 74, 1), (1, 79, 1), (2, 83, 1), (3, 86, 1)], [(0, 83, 1.5), (1.5, 79, .5), (2, 74, 2)],
]


def menu():
    T = Track(104, 16); prog = chords("C G Am F C G F G Am F C G Am F G G")
    T.play(lead, THEME_A + THEME_B, .50, -.05, .35)
    T.play(bell, THEME_A + [[] for _ in range(8)], .16, .3, .5)
    T.play(bell, [[] for _ in range(8)] + THEME_B, .20, .3, .5, shift=0)
    for b, c in enumerate(prog):
        for m in CH[c]: T.add(pad(m, 3.9 * T.beat, .17), b * 4, (m % 3 - 1) * .4, .3)
        arp = (*CH[c], CH[c][0] + 12, CH[c][2], CH[c][1])
        for k in range(8): T.add(pluck(arp[k % 6] + 12, .5, .17 * (1.15 if k % 4 == 0 else .9)), b * 4 + k * .5, .45 if k % 2 else -.45, .3)
        r = ROOT[c[0]]
        for at, m, d in ((0, r, 1.4), (1.5, r, .5), (2, r + 7 if c != "F" else r + 12, 1), (3, r, .9)): T.add(bass(m, d * T.beat, .42), b * 4 + at, 0, .03)
        for at in (0, 2): T.add(kick(.40), b * 4 + at, 0, 0)
        for at in (1, 3): T.add(clap(.13), b * 4 + at, .1, .3)
        for k in range(8): T.add(shaker(.075 if k % 2 else .045), b * 4 + k * .5, .35, .1)
    return T.finish(1.5, level=-18.5)


def ambient():
    T = Track(80, 16); prog = chords("Cmaj7 Am7 Fmaj7 G6 Cmaj7 Em Fmaj7 G6 Am7 Fmaj7 Cmaj7 G6 Dm7 Am7 Fmaj7 G6")
    mel = [[(0, 76, 1), (1, 79, .5), (1.5, 76, .5), (2, 72, 2)], [(2.5, 69, .5), (3, 72, 1)], [(0, 69, 1), (1.5, 72, .5), (2, 77, 2)], [],
           [(0, 76, 1), (1, 79, .5), (1.5, 76, .5), (2, 83, 2)], [(1, 79, 1), (2.5, 76, 1)], [(0, 77, .5), (.5, 76, .5), (1, 74, 1), (2, 72, 2)], [(2, 74, 1), (3, 71, 1)],
           [(0, 72, 1), (1, 76, 1), (2, 81, 2)], [(1.5, 77, .5), (2, 76, 1), (3, 72, 1)], [(0, 79, 1.5), (1.5, 76, .5), (2, 72, 2)], [(1, 74, 1), (2, 79, 2)],
           [(0, 77, 1), (1, 74, 1), (2, 69, 2)], [(1, 72, .5), (1.5, 76, .5), (2, 72, 2)], [(0, 69, 1), (1, 72, 1), (2, 76, 1), (3, 77, 1)], [(0, 74, 3)]]
    T.play(marimba, mel, .40, -.15, .5)
    for b, c in enumerate(prog):
        for i, m in enumerate(CH[c]): T.add(pad(m, 3.8 * T.beat, .24), b * 4, (i - 1.5) * .4, .4)
        r = ROOT[c[0]]
        T.add(bass(r, 2.6 * T.beat, .36), b * 4, 0, .05); T.add(bass(r + (12 if r < 45 else 0), .9 * T.beat, .22), b * 4 + 3, 0, .05)
        n = CH[c]
        for k, at in enumerate((.5, 1.5, 2.5, 3.5)): T.add(pluck(n[(k + b) % len(n)] + 12, .4, .10), b * 4 + at, .5 if k % 2 else -.5, .5)
        if b % 2 == 0: T.add(kick(.20), b * 4, 0, 0)
        for k in range(4): T.add(shaker(.03), b * 4 + k + .5, -.3, .2)
    return T.finish(2.4, .32, .75, -21.5)


def moon():
    T = Track(66, 12); prog = chords("Fmaj7 Cmaj7 Fmaj7 Cmaj7 Am7 Em Fmaj7 G6 Dm7 Am7 Fmaj7 G6")
    mel = [[(0, 84, 2), (2.5, 79, 1)], [(1, 76, 2)], [(0, 81, 2), (2.5, 77, 1)], [(1, 79, 2)], [(0, 76, 1), (1, 79, 1), (2, 84, 2)], [(1.5, 83, 1), (2.5, 79, 1)],
           [(0, 81, 1.5), (2, 84, 1.5)], [(0, 86, 2), (2.5, 83, 1)], [(0, 81, 2), (3, 77, 1)], [(0, 76, 2)], [(0, 72, 1), (1, 76, 1), (2, 81, 1), (3, 84, 1)], [(0, 79, 3)]]
    T.play(bell, mel, .34, .1, .8)
    for b, c in enumerate(prog):
        for i, m in enumerate(CH[c]):
            T.add(pad(m, 3.9 * T.beat, .30), b * 4, (i - 1.5) * .5, .6); T.add(pad(m + 12, 3.9 * T.beat, .07), b * 4, (1.5 - i) * .5, .8)
        T.add(bass(ROOT[c[0]], 3.4 * T.beat, .34), b * 4, 0, .1)
        for k, at in enumerate((1.5, 3.25)): T.add(marimba(CH[c][(b + k) % 3] + 24, .3, .07), b * 4 + at, -.6 if k else .6, .9)
    return T.finish(3.6, .45, .75, -21.5)


def puzzle():
    T = Track(116, 16); prog = chords("C C F G C Am F G Am Em F C Dm G C G")
    mel = [[(0, 72, .5), (.5, 76, .5), (1, 79, .5), (2, 76, .5), (3, 79, .5)], [(0, 84, .5), (1, 79, .5), (1.5, 76, .5), (2, 72, 1)],
           [(0, 77, .5), (.5, 81, .5), (1, 77, .5), (2, 72, .5), (3, 77, .5)], [(0, 74, .5), (1, 79, .5), (2, 83, 1)],
           [(0, 72, .5), (.5, 76, .5), (1, 79, .5), (2, 76, .5), (3, 79, .5)], [(0, 81, .5), (1, 76, .5), (1.5, 72, .5), (2, 69, 1)],
           [(0, 77, .5), (1, 76, .5), (2, 74, .5), (3, 72, .5)], [(0, 71, .5), (1, 74, .5), (2, 79, 1)],
           [(0, 76, .5), (.5, 72, .5), (1, 76, .5), (2, 81, 1)], [(0, 79, .5), (.5, 76, .5), (1, 79, .5), (2, 71, 1)],
           [(0, 77, .5), (.5, 72, .5), (1, 77, .5), (2, 81, .5), (3, 77, .5)], [(0, 79, .5), (1, 76, .5), (2, 72, 1)],
           [(0, 74, .5), (.5, 77, .5), (1, 81, .5), (2, 77, .5), (3, 74, .5)], [(0, 79, .5), (1, 83, .5), (2, 86, 1)],
           [(0, 84, .5), (1, 79, .5), (2, 76, .5), (3, 72, .5)], [(0, 74, .5), (1, 71, .5), (2, 67, 1)]]
    T.play(marimba, mel, .46, -.1, .3)
    T.play(pluck, mel, .16, .25, .3, shift=12)
    for b, c in enumerate(prog):
        r = ROOT[c[0]]
        T.add(bass(r, .6 * T.beat, .42), b * 4, 0, .03); T.add(bass(r + 7 if r + 7 < 55 else r - 5, .6 * T.beat, .36), b * 4 + 2, 0, .03)
        for at in (1, 3):
            for i, m in enumerate(CH[c]): T.add(pluck(m, .3, .17), b * 4 + at, (i - 1) * .5, .3)
        for k in range(8): T.add(shaker(.06 if k % 2 else .03), b * 4 + k * .5, .4, .1)
        T.add(block(84, .07), b * 4 + 1.5, -.5, .3); T.add(block(79, .06), b * 4 + 3.5, -.5, .3); T.add(kick(.26), b * 4, 0, 0)
    return T.finish(1.0, level=-21.5)


def tension():
    T = Track(96, 8); prog = chords("Am F Dm E Am F G E")
    mel = [[(0, 76, 1), (1, 72, 1), (2, 69, 2)], [(1, 69, .5), (1.5, 72, .5), (2, 77, 2)], [(0, 74, 1), (1, 77, 1), (2, 81, 2)], [(0, 80, 2), (2, 76, 2)],
           [(0, 81, 1), (1, 76, 1), (2, 72, 2)], [(1, 72, .5), (1.5, 77, .5), (2, 81, 2)], [(0, 79, 1), (1, 74, 1), (2, 71, 2)], [(0, 71, 1), (1, 76, 1), (2, 80, 2)]]
    T.play(marimba, mel, .38, .1, .45)
    for b, c in enumerate(prog):
        r = ROOT[c[0]]
        for k in range(8): T.add(pluck((r + 12, r + 19, r + 24, r + 19)[k % 4], .3, .24), b * 4 + k * .5, .4 if k % 2 else -.4, .25)
        for i, m in enumerate(CH[c]): T.add(pad(m, 3.8 * T.beat, .19), b * 4, (i - 1) * .5, .4)
        for at in (0, 1.5, 2.5): T.add(bass(r, .8 * T.beat, .36), b * 4 + at, 0, .03)
        for at in range(4): T.add(block(88 if at % 2 else 83, .06), b * 4 + at, .5, .3)
        T.add(kick(.30), b * 4, 0, 0); T.add(kick(.22), b * 4 + 2.5, 0, 0)
    return T.finish(1.8, .25, .75, -20.5)


def crisis():
    T = Track(132, 16); prog = chords("Am F C G Am F G E Am F C G Dm F G E")
    mel = [[(0, 69, 1.5), (1.5, 72, .5), (2, 76, 2)], [(0, 77, 1.5), (1.5, 76, .5), (2, 72, 2)], [(0, 79, 1.5), (1.5, 76, .5), (2, 72, 2)], [(0, 74, 1), (1, 71, 1), (2, 74, 2)],
           [(0, 69, 1.5), (1.5, 72, .5), (2, 76, 2)], [(0, 77, 1), (1, 81, 1), (2, 77, 2)], [(0, 79, 1.5), (1.5, 77, .5), (2, 74, 2)], [(0, 76, 3)],
           [(0, 81, 1.5), (1.5, 79, .5), (2, 76, 2)], [(0, 77, 1.5), (1.5, 76, .5), (2, 72, 2)], [(0, 76, 1), (1, 79, 1), (2, 84, 2)], [(0, 83, 1.5), (1.5, 79, .5), (2, 74, 2)],
           [(0, 77, 1), (1, 74, 1), (2, 77, 1), (3, 81, 1)], [(0, 81, 1.5), (1.5, 77, .5), (2, 72, 2)], [(0, 74, 1), (1, 79, 1), (2, 83, 2)], [(0, 80, 3)]]
    T.play(brass, mel, .40, -.05, .35, shift=-12)
    T.play(lead, [[] for _ in range(8)] + mel[8:], .20, .2, .4)
    for b, c in enumerate(prog):
        r = ROOT[c[0]]
        for k in range(8): T.add(bass(r + (12 if k % 4 == 3 else 0), .42 * T.beat, .40), b * 4 + k * .5, 0, .02)
        for k in range(16): T.add(pluck(CH[c][k % 3] + (12 if k % 6 > 2 else 0), .2, .12 * (1.3 if k % 4 == 0 else .85)), b * 4 + k * .25, .5 if k % 2 else -.5, .2)
        for i, m in enumerate(CH[c]): T.add(pad(m, 3.8 * T.beat, .16), b * 4, (i - 1) * .5, .35)
        for at in (0, 1, 2, 3): T.add(kick(.42), b * 4 + at, 0, 0)
        for at in (1, 3): T.add(clap(.22), b * 4 + at, 0, .3)
        for k in range(8): T.add(shaker(.07 if k % 2 else .035), b * 4 + k * .5, .35, .1)
        if b % 4 == 3:
            for k, m in enumerate((55, 52, 48, 43)): T.add(tom(m, .30), b * 4 + 3 + k * .25, .4 - k * .25, .3)
    return T.finish(1.3, level=-19.5)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, make in (("menu", menu), ("ambient", ambient), ("moon", moon), ("puzzle", puzzle), ("tension", tension), ("crisis", crisis)):
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue                                         # python tools/build_music.py moon crisis
        save("music_" + name, make())
