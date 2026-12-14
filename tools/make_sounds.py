#!/usr/bin/env python3
"""Generates every sound the game uses into assets/sfx/ as 22.05 kHz mono WAV files.
Nothing is sampled or downloaded: each sound is built from sine waves and filtered noise below,
so there is nothing to license. Run:  python3 tools/make_sounds.py
"""
import os, wave
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sfx")
rng = np.random.default_rng(1969)

def t(sec): return np.arange(int(SR * sec)) / SR
def env(n, attack, decay):      # fast rise, exponential fall
    x = np.arange(n) / SR
    return np.minimum(1.0, x / max(attack, 1e-5)) * np.exp(-x / decay)
def band(noise, lo, hi):        # keep only lo..hi Hz (FFT brick wall with soft edges); output loops seamlessly
    f = np.fft.rfft(noise); hz = np.fft.rfftfreq(len(noise), 1 / SR)
    w = np.clip((hz - lo) / max(lo * 0.25, 20), 0, 1) * np.clip((hi - hz) / max(hi * 0.25, 20), 0, 1)
    return np.fft.irfft(f * w, len(noise))
def noise(n): return rng.standard_normal(n)
def norm(x, peak=0.9): return x / max(1e-9, np.abs(x).max()) * peak
def fade(x, ms=4):
    n = int(SR * ms / 1000); x = x.copy(); x[:n] *= np.linspace(0, 1, n); x[-n:] *= np.linspace(1, 0, n); return x
def save(name, x, peak=0.9):
    x = norm(x, peak)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
    return len(x) / SR

def engine():                   # one second of big-block idle that loops: 55 Hz firing, uneven like a V8, plus intake hiss
    x = t(1.0); f0 = 55.0
    lope = 1.0 + 0.35 * np.sin(2 * np.pi * f0 / 4 * x) + 0.2 * np.sin(2 * np.pi * f0 / 2 * x + 1.3)
    y = sum(np.sin(2 * np.pi * f0 * k * x + k * 0.7) / k ** 1.15 for k in range(1, 15)) * lope
    y += 0.5 * np.sin(2 * np.pi * f0 / 2 * x) + 0.22 * band(noise(len(x)), 300, 2400) * (0.6 + 0.4 * lope)
    return np.tanh(y * 0.55)
def shot(length, thump_hz, lo, hi, decay, crack):
    n = int(SR * length); x = np.arange(n) / SR
    y = band(noise(n), lo, hi) * env(n, 0.0008, decay) + 0.9 * np.sin(2 * np.pi * thump_hz * x * np.exp(-x * 9)) * env(n, 0.001, decay * 1.6)
    y[:int(SR * 0.002)] += crack * noise(int(SR * 0.002))
    return fade(np.tanh(y * 1.6), 2)
def thud():
    n = int(SR * 0.22); x = np.arange(n) / SR
    return fade(np.sin(2 * np.pi * (75 - 140 * x) * x) * env(n, 0.002, 0.07) + 0.5 * band(noise(n), 200, 1400) * env(n, 0.001, 0.035), 3)
def crash():
    n = int(SR * 0.6); x = np.arange(n) / SR
    y = band(noise(n), 150, 6000) * env(n, 0.001, 0.09)
    for hz, d in ((420, 0.25), (910, 0.2), (1370, 0.16), (2230, 0.12), (3150, 0.08)):
        y += 0.35 * np.sin(2 * np.pi * hz * x + rng.uniform(0, 6)) * env(n, 0.002, d)
    return fade(np.tanh(y * 1.4), 3)
def groan(base, length, slide):
    n = int(SR * length); x = np.arange(n) / SR
    f = base * (1 + slide * x / length) * (1 + 0.04 * np.sin(2 * np.pi * 5.5 * x))
    ph = 2 * np.pi * np.cumsum(f) / SR
    voice = sum(np.sin(ph * k) / k for k in range(1, 24))
    voice = 0.8 * band(voice, 380, 900) + 0.5 * band(voice, 1000, 1500) + 0.15 * band(noise(n), 500, 2500)
    return fade(voice * np.sin(np.pi * x / length) ** 0.6, 20)
def tone(hz, length, decay, harmonics=(1.0,)):
    n = int(SR * length); x = np.arange(n) / SR
    return sum(a * np.sin(2 * np.pi * hz * (k + 1) * x) for k, a in enumerate(harmonics)) * env(n, 0.003, decay)
def seq(parts, gap=0.0):
    out = []
    for p in parts:
        out.append(p); out.append(np.zeros(int(SR * gap)))
    return fade(np.concatenate(out), 3)
def screech():
    n = int(SR * 0.45); x = np.arange(n) / SR
    y = band(noise(n), 1500, 2600) * (0.7 + 0.3 * np.sin(2 * np.pi * 23 * x)) + 0.25 * np.sin(2 * np.pi * (1900 + 200 * np.sin(2 * np.pi * 7 * x)) * x)
    return fade(y * np.sin(np.pi * x / 0.45) ** 0.5, 15)
def horn(length=0.22):
    n = int(SR * length); x = np.arange(n) / SR
    y = sum(np.sin(2 * np.pi * hz * k * x) / k for hz in (392, 494) for k in (1, 2, 3, 4))
    return fade(np.tanh(y * 0.8), 8)

def boost():                    # a rising rush of noise with a whine on top
    n = int(SR * 0.9); x = np.arange(n) / SR
    sweep = np.sin(2 * np.pi * np.cumsum(300 + 900 * (x / 0.9) ** 1.5) / SR)
    return fade((band(noise(n), 400, 5000) * (0.3 + 0.7 * x / 0.9) + 0.4 * sweep) * np.sin(np.pi * x / 0.9) ** 0.4, 20)

def glass():                    # a crack and a spray of high tinkles
    n = int(SR * 0.5); x = np.arange(n) / SR
    y = band(noise(n), 2500, 9000) * env(n, 0.001, 0.05)
    for k in range(14):
        t0 = rng.uniform(0.01, 0.3); hz = rng.uniform(3000, 7500); m = x > t0
        y[m] += 0.25 * np.sin(2 * np.pi * hz * (x[m] - t0)) * np.exp(-(x[m] - t0) / 0.03)
    return fade(y, 3)

def ricochet():                 # a sharp tick and a falling whine, like a round glancing off steel
    n = int(SR * 0.32); x = np.arange(n) / SR
    hz = 3600 * np.exp(-x / 0.16) + 900
    whine = np.sin(2 * np.pi * np.cumsum(hz) / SR) * np.exp(-x / 0.09)
    tick = band(noise(n), 2000, 9000) * env(n, 0.0005, 0.006)
    return fade(0.7 * whine + tick, 3)

os.makedirs(OUT, exist_ok=True)
made = {
    "engine": save("engine", engine(), 0.8),
    "mg": save("mg", shot(0.16, 95, 300, 5000, 0.035, 0.6)),
    "pistol": save("pistol", shot(0.2, 170, 700, 7000, 0.03, 0.9)),
    "hit": save("hit", thud()),
    "crash": save("crash", crash()),
    "groan1": save("groan1", groan(92, 0.8, -0.25), 0.8),
    "groan2": save("groan2", groan(118, 0.6, 0.18), 0.8),
    "groan3": save("groan3", groan(74, 1.0, -0.35), 0.8),
    "grab": save("grab", fade(band(noise(int(SR * 0.28)), 250, 1800) * env(int(SR * 0.28), 0.01, 0.08) + 0.6 * tone(60, 0.28, 0.06), 4)),
    "pickup": save("pickup", seq([tone(880, 0.09, 0.05, (1, 0.3)), tone(1320, 0.16, 0.07, (1, 0.3))])),
    "cash": save("cash", seq([tone(1568, 0.08, 0.06, (1, 0.4, 0.2)), tone(2093, 0.08, 0.06, (1, 0.4, 0.2)), tone(2637, 0.3, 0.12, (1, 0.4, 0.2))])),
    "click": save("click", fade(band(noise(int(SR * 0.03)), 1500, 6000) * env(int(SR * 0.03), 0.0005, 0.006), 1), 0.7),
    "screech": save("screech", screech(), 0.7),
    "beep": save("beep", tone(880, 0.16, 0.2, (1, 0.25))),
    "win": save("win", seq([tone(659, 0.11, 0.1, (1, 0.3)), tone(784, 0.11, 0.1, (1, 0.3)), tone(1047, 0.4, 0.2, (1, 0.3))])),
    "lose": save("lose", seq([tone(392, 0.2, 0.15, (1, 0.5, 0.25)), tone(294, 0.5, 0.25, (1, 0.5, 0.25))])),
    "empty": save("empty", fade(band(noise(int(SR * 0.05)), 2500, 8000) * env(int(SR * 0.05), 0.0005, 0.008), 1), 0.6),
    "horn": save("horn", seq([horn(), horn(0.3)], 0.07)),
    "boost": save("boost", boost(), 0.8),
    "glass": save("glass", glass(), 0.8),
    "ricochet": save("ricochet", ricochet(), 0.7),
}
for k, v in made.items():
    print("%-8s %.2f s" % (k, v))
