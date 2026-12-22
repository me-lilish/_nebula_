"""
Synthesises the game's sound effects (buttons, rewards, footsteps, machines).
The music is made by tools/build_music.py.

    python tools/build_audio.py

Writes assets/audio/*.wav (32000 Hz, 16-bit mono). Everything is generated
from maths, so no outside samples or licences are needed. Loops are built
"circularly" (every frequency fits a whole number of cycles in the loop and
event tails wrap around), so they repeat without a click.

To use real recordings / AI-generated tracks instead, just drop a file with
the same name (.wav or .ogg) into assets/audio/ - src/audio.lua loads by name.

Needs numpy (pip install numpy).
"""
import os
import wave

import numpy as np

SR = 32000
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "assets", "audio")
rng = np.random.default_rng(7)


# ---------------------------------------------------------------- helpers
def t_axis(seconds):
    return np.arange(int(SR * seconds)) / SR


def fit(f, length):
    """Nearest frequency with a whole number of cycles in the loop."""
    n = len(length) if hasattr(length, "__len__") else length
    cycles = max(1, round(f * n / SR))
    return cycles * SR / n


def sine(f, t, loop=True):
    if loop:
        f = fit(f, t)
    return np.sin(2 * np.pi * f * t)


def band(x, lo, hi, soft=0.15):
    """Circular FFT band-pass (keeps loops seamless)."""
    X = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / SR)
    m = np.ones_like(f)
    if lo > 0:
        m *= 1 / (1 + np.exp(-(f - lo) / max(1.0, lo * soft)))
    if hi < SR / 2:
        m *= 1 / (1 + np.exp((f - hi) / max(1.0, hi * soft)))
    return np.fft.irfft(X * m, len(x))


def noise(n):
    return rng.standard_normal(n)


def env(n, attack, decay):
    """Attack (s) + exponential decay (time constant, s) envelope of n samples."""
    t = np.arange(n) / SR
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    return a * np.exp(-t / max(decay, 1e-4))


def place(buf, sound, at, wrap=True):
    """Adds `sound` into `buf` starting at time `at` (wraps for loops)."""
    i = int(at * SR)
    n = len(sound)
    if wrap:
        idx = (np.arange(n) + i) % len(buf)
        np.add.at(buf, idx, sound)
    else:
        end = min(len(buf), i + n)
        buf[i:end] += sound[: end - i]


def norm(x, peak=0.8):
    m = np.max(np.abs(x))
    return x * (peak / m) if m > 0 else x


def save(name, x, peak=0.8):
    x = norm(x, peak)
    data = (np.clip(x, -1, 1) * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(data.tobytes())
    print(f"{name:16s} {len(x) / SR:5.2f} s")


def note(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def tone(f, seconds, attack=0.005, decay=0.2, harmonics=(1.0,)):
    t = np.arange(int(SR * seconds)) / SR
    s = sum(a * np.sin(2 * np.pi * f * (k + 1) * t) for k, a in enumerate(harmonics))
    return s * env(len(t), attack, decay)


# ---------------------------------------------------------------- footsteps
def _lowpass(x, cutoff):
    return band(np.concatenate([x, np.zeros(len(x))]), 0, cutoff)[: len(x)]


def step_metal(seed):
    """Boot on a steel deck: a short, dull 'tonk' with a quiet hollow echo
    (no long high ring - kids hear this hundreds of times)."""
    r = np.random.default_rng(seed)
    n = int(SR * 0.28)
    tt = np.arange(n) / SR
    f = 260 + r.integers(-25, 25)
    x = 0.8 * np.sin(2 * np.pi * f * tt) * env(n, 0.002, 0.035)
    x += 0.35 * np.sin(2 * np.pi * f * 2.7 * tt) * env(n, 0.001, 0.015)
    x += 0.45 * _lowpass(r.standard_normal(n), 2200) * env(n, 0.001, 0.012)
    x += 0.5 * np.sin(2 * np.pi * 95 * tt) * env(n, 0.003, 0.03)        # heel weight
    echo = np.zeros(n)
    d = int(SR * 0.06)
    echo[d:] = x[:-d] * 0.18
    return _lowpass(x + echo, 3500)


def step_rubber(seed):
    """Boot on thick rubber matting: soft, padded thud."""
    r = np.random.default_rng(seed)
    n = int(SR * 0.22)
    tt = np.arange(n) / SR
    x = np.sin(2 * np.pi * (85 + r.integers(-8, 8)) * tt) * env(n, 0.006, 0.04)
    x += 0.35 * _lowpass(r.standard_normal(n), 700) * env(n, 0.004, 0.025)
    return _lowpass(x, 900)


def step_regolith(seed):
    """Boot in fine moon dust: a soft, muffled crunch plus a quiet suit whirr."""
    r = np.random.default_rng(seed)
    n = int(SR * 0.32)
    grains = np.zeros(n)
    for _ in range(45):
        i = int(abs(r.normal(0.05, 0.035)) * SR)
        if i < n - 160:
            grains[i:i + 160] += r.standard_normal(160) * np.exp(-np.arange(160) / 30) * r.uniform(0.2, 1)
    x = band(grains, 400, 2600) * 0.8
    x += 0.5 * _lowpass(r.standard_normal(n), 500) * env(n, 0.01, 0.05)
    tt = np.arange(n) / SR
    x += 0.04 * np.sin(2 * np.pi * (300 + 200 * tt) * tt) * env(n, 0.05, 0.1)
    return _lowpass(x, 3000)


# ---------------------------------------------------------------- machine loops
def loop_air():
    L = 4.0
    t = t_axis(L)
    fan = band(noise(len(t)), 80, 900) * (0.7 + 0.3 * sine(24, t))
    hiss = band(noise(len(t)), 2000, 5000) * 0.07
    hum = 0.25 * sine(98, t) + 0.1 * sine(196, t)
    return fan + hiss + hum


def loop_air_broken():
    L = 4.0
    t = t_axis(L)
    x = np.zeros_like(t)
    hiss = band(noise(len(t)), 2500, 9000)
    gate = np.zeros_like(t)
    for at, dur in ((0.1, 0.5), (0.8, 0.15), (1.2, 0.9), (2.5, 0.2), (2.9, 0.6), (3.7, 0.15)):
        i, n = int(at * SR), int(dur * SR)
        gate[i:i + n] = np.hanning(n) if n > 1 else 0
    x += hiss * gate * 0.8
    cough = band(noise(int(SR * 0.25)), 150, 1200) * env(int(SR * 0.25), 0.01, 0.06)
    for at in (0.65, 2.3, 3.45):
        place(x, 1.1 * cough, at)
    x += 0.15 * band(noise(len(t)), 80, 500) * (0.5 + 0.5 * sine(3, t))
    return x


def loop_water():
    L = 4.0
    t = t_axis(L)
    x = 0.3 * sine(100, t) + 0.12 * sine(200, t) + 0.06 * sine(300, t)
    x += 0.35 * band(noise(len(t)), 120, 700) * (0.6 + 0.4 * sine(0.5, t))
    for _ in range(46):                                # bubbles: quick rising blips
        f0 = rng.uniform(350, 900)
        n = int(SR * rng.uniform(0.03, 0.07))
        tt = np.arange(n) / SR
        b = np.sin(2 * np.pi * (f0 * tt + f0 * 6 * tt * tt)) * np.hanning(n)
        place(x, 0.35 * b, rng.uniform(0, L))
    return x


def loop_water_broken():
    L = 4.0
    t = t_axis(L)
    grind = band(noise(len(t)), 40, 400) * (0.5 + 0.5 * np.abs(sine(7, t))) * 0.6
    x = grind + 0.2 * sine(55, t)
    for at in (0.3, 1.1, 1.7, 2.6, 3.3):               # drips
        d = tone(rng.uniform(1300, 1700), 0.25, 0.001, 0.05)
        place(x, 0.7 * d, at)
    return x


def loop_power():
    L = 4.0
    t = t_axis(L)
    x = 0.55 * sine(60, t) + 0.35 * sine(120, t) + 0.2 * sine(180, t) + 0.08 * sine(240, t)
    x += 0.02 * band(noise(len(t)), 1500, 5000)
    for _ in range(9):                                 # static crackles
        n = int(SR * rng.uniform(0.02, 0.08))
        c = band(noise(n), 1500, 9000) * env(n, 0.001, 0.015)
        place(x, 0.22 * c, rng.uniform(0, L))
    return x


def loop_hopper():
    L = 4.0
    t = t_axis(L)
    x = 0.45 * sine(45, t) + 0.2 * sine(90, t)
    x += 0.5 * band(noise(len(t)), 300, 3000) * (0.4 + 0.6 * np.abs(sine(6, t)))
    return x


def loop_siren():
    """Storm alarm: a round two-note horn. Clear, but not frightening."""
    L = 2.4
    t = t_axis(L)
    x = np.zeros_like(t)
    for at, m in ((0.0, 72), (0.6, 67)):
        n = int(SR * 0.55)
        tt = np.arange(n) / SR
        horn = sum(a * np.sin(2 * np.pi * note(m) * k * tt) for k, a in ((1, 1), (2, 0.35), (3, 0.12)))
        place(x, horn * np.clip(tt / 0.05, 0, 1) * np.clip((0.55 - tt) / 0.12, 0, 1), at)
        place(x, 0.22 * horn * np.clip(tt / 0.05, 0, 1) * np.clip((0.55 - tt) / 0.12, 0, 1), at + 0.28)
    return x


# ---------------------------------------------------------------- one-shots
def mallet(m, seconds=0.5, v=1.0):
    """toy xylophone: the family sound of all rewards"""
    t = np.arange(int(SR * seconds)) / SR
    f = note(m)
    x = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.16) + 0.3 * np.sin(2 * np.pi * f * 4 * t) * np.exp(-t / 0.035)
    return v * x * np.clip(t / 0.002, 0, 1) * np.clip((seconds - t) / 0.02, 0, 1)


def glock(m, seconds=0.9, v=1.0):
    """little bell with a shimmer"""
    t = np.arange(int(SR * seconds)) / SR
    f = note(m)
    x = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.28) + 0.35 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t / 0.1)
    return v * x * np.clip(t / 0.002, 0, 1) * np.clip((seconds - t) / 0.03, 0, 1)


def seq(length, events, echo=0.0):
    """events: (time, sound); echo = a soft repeat after 0.13 s"""
    x = np.zeros(int(SR * length))
    for at, snd in events:
        place(x, snd, at, wrap=False)
        if echo:
            place(x, snd * echo, at + 0.13, wrap=False)
    x[-int(0.02 * SR):] *= np.linspace(1, 0, int(0.02 * SR))
    return x


def glide(f0, f1, seconds, curve=1.0, harmonics=(1, 0.2)):
    t = np.arange(int(SR * seconds)) / SR
    f = f0 * (f1 / f0) ** ((t / seconds) ** curve)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return sum(a * np.sin((k + 1) * ph) for k, a in enumerate(harmonics)), t


def sfx_click():
    """button: a soft bubble pop"""
    x, t = glide(520, 980, 0.07)
    return x * np.clip(t / 0.003, 0, 1) * np.exp(-t / 0.022)


def sfx_hover():
    x, t = glide(900, 1050, 0.035)
    return x * np.sin(np.pi * t / t[-1])


def sfx_tap():
    """touching something in a mini-game: a small wooden tick"""
    return mallet(84, 0.09) * np.exp(-np.arange(int(SR * 0.09)) / SR / 0.03)


def sfx_ok():
    return seq(0.6, [(0, mallet(76)), (0.09, mallet(83))], 0.25)


def sfx_good():
    """one step further in a mini-game (the game plays it higher each time)"""
    return seq(0.42, [(0, mallet(72, 0.35)), (0.06, mallet(79, 0.35))])


def sfx_oops():
    """a small mistake: two soft wooden notes, never a harsh buzzer"""
    return seq(0.45, [(0, mallet(64, 0.3)), (0.11, mallet(60, 0.33))])


def sfx_error():
    """not now / not possible: a friendly 'nuh-uh'"""
    x, t = glide(262, 220, 0.11, 1, (1, 0.4, 0.15))
    y, u = glide(220, 175, 0.16, 1, (1, 0.4, 0.15))
    return seq(0.36, [(0, x * np.sin(np.pi * t / t[-1]) ** 0.6), (0.15, y * np.sin(np.pi * u / u[-1]) ** 0.6)])


def sfx_lose():
    """try again: a cartoon 'aww' that slides down and ends on a hopeful note"""
    x, t = glide(note(67), note(60), 0.5, 1.6, (1, 0.35, 0.12))
    return seq(1.25, [(0, 0.8 * x * np.clip(t / 0.03, 0, 1) * np.clip((0.5 - t) / 0.1, 0, 1)), (0.6, mallet(67, 0.4, 0.7)), (0.74, mallet(72, 0.5, 0.8))])


def sfx_cheer():
    """mini-game won: a quick run up and a sparkling chord"""
    ev = [(k * 0.075, mallet(m, 0.4)) for k, m in enumerate((72, 76, 79, 84))]
    ev += [(0.32, glock(m, 1.1, 0.5)) for m in (84, 88, 91)] + [(0.45 + k * 0.05, glock(m, 0.5, 0.16)) for k, m in enumerate((96, 100, 103, 108))]
    return seq(1.6, ev, 0.2)


def sfx_win():
    """MISSION COMPLETE: the first bars of the Space Mission theme"""
    b = 0.24
    ev = []
    for at, m, v in ((0, 76, 1), (1, 79, 1), (1.5, 76, 0.8), (2, 72, 1), (3, 74, 1), (4, 79, 1), (5, 83, 1), (6, 84, 1.2)):
        ev += [(at * b, mallet(m, 0.6, v)), (at * b, glock(m + 12, 0.7, 0.25 * v)), (at * b, tone(note(m - 12), 0.35, 0.01, 0.16, (1, 0.5, 0.25)) * 0.35)]
    ev += [(6 * b, glock(m, 1.6, 0.4)) for m in (72, 76, 79, 88)] + [(6.5 * b + k * 0.06, glock(m, 0.6, 0.16)) for k, m in enumerate((96, 100, 103, 108, 112))]
    return seq(3.4, ev, 0.2)


def sfx_unlock():
    """a new day / a new room"""
    return seq(1.5, [(0, glock(67, 0.8, 0.7)), (0.13, glock(72, 0.8, 0.8)), (0.26, glock(76, 0.8, 0.9)), (0.42, glock(79, 1.0)), (0.42, glock(84, 1.0, 0.6))], 0.3)


def sfx_sticker():
    """a new sticker: 'pop' and stardust"""
    pop, t = glide(300, 1200, 0.09)
    ev = [(0, 0.7 * pop * np.exp(-t / 0.03))] + [(0.1 + k * 0.055, glock(m, 0.7, 0.6)) for k, m in enumerate((79, 84, 88, 91, 96))]
    return seq(1.3, ev, 0.3)


def sfx_rock():
    """found a Moon rock: a stony knock, then a glint"""
    n = int(SR * 0.05)
    knock = band(noise(n), 700, 2600) * env(n, 0.001, 0.012)
    return seq(1.0, [(0, 0.7 * norm(knock, 1)), (0.03, 0.5 * mallet(62, 0.15)), (0.1, glock(83, 0.6, 0.7)), (0.2, glock(88, 0.8, 0.8))], 0.25)


def sfx_jump():
    """a slow Moon jump: a rubbery upward swoop"""
    x, t = glide(210, 640, 0.42, 0.7, (1, 0.25, 0.08))
    air = band(noise(len(t)), 500, 2500) * 0.12
    return (x + air) * np.clip(t / 0.02, 0, 1) * np.exp(-t / 0.17)


def sfx_land():
    """boots in Moon dust"""
    n = int(SR * 0.3)
    tt = np.arange(n) / SR
    return 0.9 * np.sin(2 * np.pi * (70 + 40 * np.exp(-tt / 0.03)) * tt) * env(n, 0.003, 0.06) + 0.9 * band(noise(n), 200, 1500) * env(n, 0.01, 0.07)


def sfx_tablet():
    """the tablet slides in: a short swish and a beep"""
    n = int(SR * 0.16)
    tt = np.arange(n) / SR
    swish = norm(band(noise(n), 900, 4500), 1) * np.sin(np.pi * tt / tt[-1]) ** 2
    return seq(0.4, [(0, 0.35 * swish), (0.1, mallet(88, 0.2, 0.5)), (0.17, mallet(91, 0.22, 0.6))])


def sfx_time():
    """the clock moves on: a spinning ticking clock that ends with a ding"""
    ev = [(0.09 * k - 0.0022 * k * k, mallet(91 if k % 2 else 86, 0.06, 0.35)) for k in range(12)]
    return seq(1.7, ev + [(0.86, glock(84, 0.8, 0.8))], 0.2)


def sfx_alert():
    """Mission Control calls: a radio crackle and 'ding-dong'"""
    n = int(SR * 0.12)
    return seq(1.3, [(0, 0.25 * norm(band(noise(n), 800, 3000), 1) * env(n, 0.005, 0.05)), (0.12, glock(79, 0.8, 0.9)), (0.4, glock(74, 0.9, 0.9))], 0.2)


def sfx_door():
    """airlock: a hiss of air, then a soft clunk"""
    n = int(SR * 0.5)
    tt = np.arange(n) / SR
    hiss = norm(band(noise(n), 500, 3800), 1) * np.clip(tt / 0.05, 0, 1) * np.exp(-tt / 0.18)
    m = int(SR * 0.2)
    u = np.arange(m) / SR
    clunk = np.sin(2 * np.pi * 110 * u) * env(m, 0.002, 0.045) + 0.4 * np.sin(2 * np.pi * 287 * u) * env(m, 0.001, 0.02)
    return seq(0.75, [(0, 0.55 * hiss), (0.42, 0.9 * clunk)])


def main():
    os.makedirs(OUT, exist_ok=True)
    for i in range(3):
        save(f"step_metal{i + 1}", step_metal(10 + i), 0.55)
        save(f"step_rubber{i + 1}", step_rubber(20 + i), 0.6)
        save(f"step_regolith{i + 1}", step_regolith(30 + i), 0.5)
    save("loop_air", loop_air(), 0.6)
    save("loop_air_broken", loop_air_broken(), 0.6)
    save("loop_water", loop_water(), 0.6)
    save("loop_water_broken", loop_water_broken(), 0.6)
    save("loop_power", loop_power(), 0.6)
    save("loop_hopper", loop_hopper(), 0.6)
    save("loop_siren", loop_siren(), 0.4)
    # (peak levels: rewards stand out, things heard all the time stay soft)
    for name, peak in (("click", .42), ("hover", .18), ("tap", .34), ("ok", .5), ("good", .46), ("oops", .5), ("error", .42), ("lose", .5),
                       ("cheer", .62), ("win", .7), ("unlock", .55), ("sticker", .58), ("rock", .55), ("jump", .42), ("land", .5),
                       ("tablet", .4), ("time", .45), ("alert", .55), ("door", .5)):
        x = globals()["sfx_" + name]()
        x[-int(0.006 * SR):] *= np.linspace(1, 0, int(0.006 * SR))    # never ends with a click
        save("sfx_" + name, x, peak)


if __name__ == "__main__":
    main()
