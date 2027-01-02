"""Генерирует все звуки, музыку, текстуры и иконку игры (оригинальные ресурсы)."""
import wave, os
import numpy as np
from PIL import Image, ImageDraw

SR = 22050
ROOT = os.path.join(os.path.dirname(__file__), "..")
rng = np.random.default_rng(7)

def save(name, x, peak=0.9):
    x = np.asarray(x, dtype=np.float64)
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    with wave.open(os.path.join(ROOT, "Audio", name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())

def t(d): return np.arange(int(SR * d)) / SR
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def lp(x, cut):
    a = np.exp(-2 * np.pi * cut / SR)
    y = np.empty_like(x); s = 0.0
    for i, v in enumerate(x):
        s = (1 - a) * v + a * s; y[i] = s
    return y
def env(d, k): return np.exp(-t(d) * k)
def sine(f, d): return np.sin(2 * np.pi * f * t(d))
def place(total, parts):
    out = np.zeros(int(SR * total))
    for at, x in parts:
        i = int(at * SR); n = min(len(x), len(out) - i)
        out[i:i+n] += x[:n]
    return out

def shot(d, cut, body, k):
    crack = noise(d) * env(d, k * 3)
    boom = lp(noise(d), cut) * env(d, k) * 3
    thump = sine(body, d) * env(d, k * 1.5)
    return crack * 0.6 + boom + thump * 0.8

save("shot_pistol", shot(0.35, 1500, 150, 14))
save("shot_rifle", shot(0.45, 1100, 95, 11))
save("shot_smg", shot(0.28, 2200, 180, 18))
save("shot_shotgun", shot(0.7, 700, 65, 7))
save("shot_dmr", shot(0.65, 900, 80, 8))
save("shot_sniper", place(1.4, [(0, shot(0.9, 600, 55, 5)), (0.22, shot(0.9, 400, 50, 6) * 0.25)]))
save("swing", lp(noise(0.3), 2500) * np.sin(np.pi * t(0.3) / 0.3) ** 2, 0.6)
def click(f, d=0.07): return (noise(d) * 0.5 + sine(f, d)) * env(d, 70)
save("mag_out", place(0.25, [(0, click(900)), (0.09, click(500))]), 0.6)
save("mag_in", place(0.25, [(0, click(600)), (0.08, click(1300))]), 0.7)
save("rack", place(0.35, [(0, click(1100)), (0.15, click(1700))]), 0.7)
save("shell", place(0.2, [(0, click(750, 0.1))]), 0.6)
save("dry", click(2000, 0.05), 0.4)
save("draw", lp(noise(0.3), 1800) * env(0.3, 9) + place(0.3, [(0.12, click(800))]), 0.5)
save("step_grass", lp(noise(0.18), 1400) * env(0.18, 22), 0.5)
save("step_road", lp(noise(0.12), 3200) * env(0.12, 38), 0.5)
save("splash", lp(noise(0.5), 2600) * env(0.5, 8), 0.6)
save("hit", click(220, 0.1), 0.6)
save("hurt", sine(110, 0.25) * env(0.25, 12) + lp(noise(0.25), 600) * env(0.25, 14), 0.8)
save("ui", sine(880, 0.06) * env(0.06, 50), 0.4)
save("pickup", place(0.3, [(0, sine(660, 0.15) * env(0.15, 18)), (0.08, sine(990, 0.2) * env(0.2, 14))]), 0.5)
save("quest", place(1.2, [(i * 0.14, sine(f, 0.8) * env(0.8, 4)) for i, f in enumerate([392, 494, 587, 784])]), 0.6)
save("radio", place(0.7, [(0, lp(noise(0.2), 4000) * env(0.2, 6)), (0.22, sine(1200, 0.08)), (0.34, sine(900, 0.08)), (0.46, lp(noise(0.2), 3000) * env(0.2, 12))]), 0.5)
save("growl", lp(noise(0.8), 300) * (1 + np.sin(2*np.pi*28*t(0.8))) * np.sin(np.pi*t(0.8)/0.8), 0.7)
save("explosion", shot(1.8, 350, 40, 2.6))

def looped(x, fade=0.5):
    n = int(SR * fade); a = np.linspace(0, 1, n)
    y = x[n:].copy(); y[-n:] = y[-n:] * (1 - a) + x[:n] * a
    return y
wind = lp(noise(8.5), 450) * (1 + 0.5 * np.sin(2 * np.pi * t(8.5) / 4))
save("amb_wind", looped(wind), 0.5)
birds = lp(noise(12.5), 300) * 0.6
for _ in range(22):
    d = rng.uniform(0.05, 0.16); f = rng.uniform(2200, 4200); at = rng.uniform(0.6, 11.8)
    i = int(at * SR); chirp = np.sin(2*np.pi*(f*t(d) + rng.uniform(-6000, 6000)*t(d)**2)) * np.sin(np.pi*t(d)/d)
    birds[i:i+len(chirp)] += chirp * rng.uniform(0.05, 0.2)
save("amb_day", looped(birds), 0.45)
x = t(8.5)
crick = sine(4300, 8.5) * (np.sin(2*np.pi*17*x) > 0.4) * (np.sin(2*np.pi*1.7*x) > 0) * 0.12 + lp(noise(8.5), 200)
save("amb_night", looped(crick), 0.4)
save("amb_rain", looped(lp(noise(6.5), 3500)), 0.45)
x = t(2.5)
saw = lambda f: 2 * ((f * x) % 1) - 1
save("engine", looped(lp(saw(48) + 0.5 * saw(96.4) + lp(noise(2.5), 500) * 2, 700), 0.25), 0.6)

def note(f, d, k=2.0):
    x = t(d)
    return (np.sin(2*np.pi*f*x) + 0.35*np.sin(4*np.pi*f*x) + 0.15*np.sin(6*np.pi*f*x)) * np.exp(-x*k) * np.minimum(1, x*40)
def midi(m): return 440 * 2 ** ((m - 69) / 12)
def music(name, chords, bar, arp, drum, peak):
    total = bar * len(chords); out = np.zeros(int(SR * (total + 2)))
    def add(at, s):
        i = int(at * SR); out[i:i+len(s)] += s[:len(out)-i]
    for b, ch in enumerate(chords):
        x = t(bar + 0.5); sw = np.minimum(1, x * 1.5) * np.minimum(1, (bar + 0.5 - x) * 2)
        for m in ch: add(b * bar, np.sin(2*np.pi*midi(m-12)*x) * sw * 0.18)
        for i, k in enumerate(arp):
            add(b * bar + i * bar / len(arp), note(midi(ch[k % 3] + 12 * (k // 3)), 1.2, 3.0) * 0.28)
        for at in drum:
            add(b * bar + at * bar, lp(noise(0.25), 180) * env(0.25, 14) * 2.2 + sine(55, 0.25) * env(0.25, 12) * 0.7)
    n = int(SR * total); out[:len(out)-n] += out[n:]
    save(name, out[:n], peak)
Dm, Bb, F, C, Gm, Am = [50,53,57], [46,50,53], [53,57,60], [48,52,55], [55,58,62], [57,60,64]
music("music_menu", [Dm, Bb, F, C, Dm, Bb, Gm, Am], 3.2, [0,1,2,3,2,1], [0, 0.5], 0.7)
music("music_world", [Dm, Dm, Gm, Dm, Bb, C], 4.8, [0, 2, 1, 4], [], 0.5)
music("music_combat", [Dm, Dm, Bb, C], 1.9, [0,0,3,0,2,0,3,1], [0, 0.25, 0.5, 0.625, 0.75], 0.75)

def tex(name, base, var, scales, size=256):
    acc = np.zeros((size, size)); tot = 0
    for s, w in scales:
        small = Image.fromarray((rng.uniform(0, 1, (s, s)) * 255).astype(np.uint8))
        tiled = Image.new("L", (s * 3, s * 3))
        for i in range(3):
            for j in range(3): tiled.paste(small, (i * s, j * s))
        big = tiled.resize((size * 3, size * 3), Image.BICUBIC).crop((size, size, size*2, size*2))
        acc += np.asarray(big, dtype=np.float64) / 255 * w; tot += w
    acc = acc / tot - 0.5
    rgb = np.clip(np.array(base) + acc[..., None] * var, 0, 255)
    Image.fromarray(rgb.astype(np.uint8)).save(os.path.join(ROOT, "Textures", name + ".png"))
tex("detail", (215, 215, 215), 150, [(8, 1), (32, 0.8), (128, 0.6)])
tex("grass", (205, 215, 195), 170, [(16, 0.6), (64, 1), (256, 0.7)])
tex("rock", (200, 200, 200), 210, [(6, 1), (24, 0.9), (96, 0.5)])
tex("dirt", (215, 205, 195), 130, [(12, 1), (96, 1)])

im = Image.new("RGB", (432, 432), (20, 24, 28)); d = ImageDraw.Draw(im)
d.ellipse((120, 70, 312, 262), fill=(232, 108, 48))
d.polygon([(0, 330), (130, 170), (205, 262), (285, 145), (432, 330), (432, 432), (0, 432)], fill=(52, 66, 66))
d.polygon([(0, 370), (150, 270), (260, 345), (340, 285), (432, 360), (432, 432), (0, 432)], fill=(30, 40, 40))
d.line((285, 145, 285, 60), fill=(240, 236, 220), width=7)
for r in (22, 42, 62): d.arc((285-r, 62-r, 285+r, 62+r), -50, 50, fill=(240, 236, 220), width=6)
im.save(os.path.join(ROOT, "UI", "icon.png"))
