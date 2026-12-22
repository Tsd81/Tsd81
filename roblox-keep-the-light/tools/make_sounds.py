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

s = 25.5; x = t(s)
swell = 0.3 + 0.7 * np.clip(np.sin(2*np.pi*x/8) , 0, 1)**1.5 + 0.4 * np.clip(np.sin(2*np.pi*x/6 + 2), 0, 1)**3
save("waves", loop(band(noise(s), 0, 420) * 2.4 * swell + band(noise(s), 700, 4500) * 0.7 * swell**2), 0.8)
gust = 0.55 + 0.25*np.sin(2*np.pi*x/12) + 0.2*np.sin(2*np.pi*x/4.8 + 1)
save("wind", loop(band(noise(s), 120, 600) * gust + band(noise(s), 620, 760) * 1.1 * gust**3), 0.75)
drops = noise(s) * (rng.random(len(x)) > 0.985) * 6
save("rain", loop(band(noise(s), 900, 9000) * 0.5 + band(drops, 1500, 7000)), 0.7)
x = t(5.5)
crack = band(noise(5.5), 200, 5000) * np.exp(-x*9)
rumble = band(noise(5.5), 0, 110) * np.exp(-x*0.8) * (0.6 + 0.4*np.sin(2*np.pi*1.7*x)**2) * 6
save("thunder", echo(crack + rumble, 2.5), 0.95)
x = t(3.2)
env = np.clip(x/0.25, 0, 1) * np.clip((3.2-x)/0.5, 0, 1)
horn = sum(np.sin(2*np.pi*f*x + 0.6*np.sin(2*np.pi*f*x)) * a for f, a in [(87, 1), (87.6, 0.8), (130.5, 0.5), (174, 0.35), (261, 0.15)])
save("horn", echo(horn * env, 3, 0.4), 0.9)
x = t(1.8)
pitch = 150 * np.exp(-x*0.9) * (1 + 0.06*np.sin(2*np.pi*23*x))
voice = np.sign(np.sin(2*np.pi*np.cumsum(pitch)/RATE)) * 0.4 + noise(1.8)*0.35
growl = band(voice, 180, 700) + band(voice, 900, 1500)*0.6
save("creature", echo(growl * np.clip(x/0.05,0,1) * np.exp(-x*1.7), 1.6, 0.35), 0.85)
x = t(0.5)
save("hit", np.sin(2*np.pi*np.cumsum(120*np.exp(-x*9)+45)/RATE)*np.exp(-x*11) + band(noise(0.5), 300, 2500)*np.exp(-x*30), 0.95)
x = t(0.9)
save("generator", sum(np.sin(2*np.pi*f*x)*np.exp(-x*d)*a for f,d,a in [(312,6,1),(517,7,.8),(841,9,.6),(1377,12,.4),(2210,16,.3)]) + band(noise(0.9),500,6000)*np.exp(-x*45), 0.9)
