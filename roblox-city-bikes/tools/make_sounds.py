"""Makes the game's sounds from scratch (no samples, so no copyright questions). python3 tools/make_sounds.py"""
import subprocess, sys, tempfile, wave, os
import numpy as np
from scipy.signal import butter, sosfilt

RATE = 44100
rng = np.random.default_rng(7)
out = os.path.join(os.path.dirname(__file__), "..", "sounds")

def t(sec): return np.arange(int(RATE * sec)) / RATE
def noise(sec): return rng.standard_normal(int(RATE * sec))
def band(x, low, high):
    if low <= 0: sos = butter(2, high, "lowpass", fs=RATE, output="sos")
    else: sos = butter(2, [low, high], "bandpass", fs=RATE, output="sos")
    return sosfilt(sos, x)
def norm(x): return x / (np.abs(x).max() + 1e-9)
def loop(x, fade=1.5):
    n = int(RATE * fade); ramp = np.linspace(0, 1, n)
    body = x[n:].copy()
    body[-n:] = body[-n:] * np.sqrt(1 - ramp) + x[:n] * np.sqrt(ramp)
    return body
def echo(x, tail=2.0, amount=0.35):
    n = int(RATE * tail)
    ir = rng.standard_normal(n) * np.exp(-np.linspace(0, 7, n))
    size = len(x) + n
    wet = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)
    dry = np.concatenate([x, np.zeros(n)])
    return norm(dry) * (1 - amount) + norm(band(wet, 60, 3500)) * amount
def save(name, x, level):
    data = (norm(x) * level * 32767).astype("<i2")
    with tempfile.NamedTemporaryFile(suffix=".wav") as f:
        with wave.open(f.name, "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE); w.writeframes(data.tobytes())
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", f.name, "-c:a", "libvorbis", "-q:a", "5", os.path.join(out, name + ".ogg")], check=True)
    print(name, round(len(x) / RATE, 1), "s")


def saw(phase, n=14): return sum(np.sin(2*np.pi*k*phase)/k for k in range(1, n))
# Electric motor: a whine with gear tones. The game raises the pitch with speed.
s = 5.5; x = t(s)
save("electric", loop(sum(np.sin(2*np.pi*f*x + 0.4*np.sin(2*np.pi*7*x))*a for f, a in [(180,.7),(362,1),(724,.45),(1090,.3),(1810,.12)]) + band(noise(s), 300, 2600)*0.25), 0.7)
# Petrol engine: single cylinder pulses through a pipe
fire = 46 * (1 + 0.012*np.sin(2*np.pi*3*x)); phase = np.cumsum(fire)/RATE
pulse = np.exp(-(phase % 1)*7) * (1 + 0.15*rng.standard_normal(len(x)))
save("petrol", loop(band(pulse - pulse.mean(), 40, 900) + 0.5*band(saw(phase*2), 90, 1800) + band(noise(s), 200, 3000)*0.12*np.exp(-(phase % 1)*5)), 0.85)
# Siren: slow rise and fall, both ends meet
s = 6.0; x = t(s)
pitch = 950 - 420*np.cos(2*np.pi*x/3)
p = np.cumsum(pitch)/RATE
save("siren", band(saw(p, 8), 400, 3600), 0.6)
s = 3.5; x = t(s)
save("scrape", loop(band(noise(s), 1800, 8000)*(0.7+0.3*np.abs(np.sin(2*np.pi*31*x))) + sum(np.sin(2*np.pi*f*x)*0.12 for f in (2310, 3170, 4480)), 0.5), 0.6)
x = t(1.4)
clank = sum(np.sin(2*np.pi*f*x)*np.exp(-x*d)*a for f, d, a in [(210,7,1),(433,9,.7),(987,14,.5),(1730,18,.35)])
save("crash", echo(clank + band(noise(1.4), 100, 5000)*np.exp(-x*8)*2, 0.9, 0.25), 0.95)
x = t(0.55)
save("cash", sum(np.sin(2*np.pi*f*np.clip(x-d, 0, None))*np.exp(-np.clip(x-d, 0, None)*9)*(x >= d) for f, d in [(1319, 0), (1976, 0.09), (2637, 0.09)]), 0.6)
s = 4.5; x = t(s); beat = (x*11) % 1
save("heli", loop(band(noise(s), 40, 420)*np.exp(-beat*6)*3 + band(noise(s), 500, 1800)*0.15, 0.5), 0.8)
