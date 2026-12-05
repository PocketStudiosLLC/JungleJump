#!/usr/bin/env python3
"""Procedural SFX for Jungle Jump (stdlib only). Writes assets/audio/sfx/*.wav.
Run: python3 tools/audio/gen_sfx.py"""
import math, random, struct, wave, os, sys

SR = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio", "sfx")
random.seed(7)


def write(name, samples, gain=0.9):
    peak = max(1e-6, max(abs(s) for s in samples))
    k = gain / peak
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s * k)) * 32767)) for s in samples))


def n(sec): return int(SR * sec)
def env_ad(i, total, a=0.01, curve=3.0):
    t = i / SR; at = a
    if t < at: return t / at
    return max(0.0, 1 - (i - n(at)) / max(1, total - n(at))) ** curve
def noise(): return random.uniform(-1, 1)


class LP:  # one-pole low-pass
    def __init__(self, a): self.a, self.y = a, 0.0
    def __call__(self, x, a=None):
        self.y += (a if a is not None else self.a) * (x - self.y); return self.y


def sweep(f0, f1, sec, wave_fn=math.sin, curve=1.0, a=0.005, c=2.0):
    tot = n(sec); ph = 0; out = []
    for i in range(tot):
        f = f0 + (f1 - f0) * (i / tot) ** curve
        ph += 2 * math.pi * f / SR
        out.append(wave_fn(ph) * env_ad(i, tot, a, c))
    return out


def sq(ph): return 1.0 if math.sin(ph) >= 0 else -1.0
def saw(ph): return ((ph / math.pi) % 2) - 1
def tri(ph): return 2 * abs(saw(ph)) - 1


def mix(*parts):
    L = max(len(p) for p in parts); out = [0.0] * L
    for p in parts:
        for i, s in enumerate(p): out[i] += s
    return out


def concat(*parts):
    out = []
    for p in parts: out += p
    return out


def silence(sec): return [0.0] * n(sec)


def filtered_noise(sec, a0, a1, a=0.005, c=2.0):
    tot = n(sec); lp = LP(a0); out = []
    for i in range(tot):
        cut = a0 + (a1 - a0) * i / tot
        out.append(lp(noise(), cut) * env_ad(i, tot, a, c))
    return out


def karplus(freq, sec, damp=0.996):
    period = int(SR / freq); buf = [noise() for _ in range(period)]; out = []
    for i in range(n(sec)):
        v = buf[i % period]; nxt = buf[(i + 1) % period]
        buf[i % period] = damp * 0.5 * (v + nxt); out.append(v)
    return out


def tone(f, sec, fn=math.sin, a=0.005, c=2.0):
    return sweep(f, f, sec, fn, 1, a, c)


def gen():
    write("jump", filtered_noise(0.16, 0.05, 0.4, 0.03, 1.5), 0.5)
    write("launch", mix(filtered_noise(0.3, 0.04, 0.5, 0.05, 1.2), [s * 0.3 for s in sweep(200, 500, 0.3, tri)]), 0.6)
    write("land", mix(sweep(140, 60, 0.09, math.sin, 1, 0.002, 3), [s * 0.3 for s in filtered_noise(0.04, 0.6, 0.3, 0.001, 2)]), 0.6)
    write("grab", mix(filtered_noise(0.12, 0.2, 0.1, 0.005, 2), [s * 0.6 for s in karplus(220, 0.18, 0.99)]), 0.55)
    boing = []
    tot = n(0.38); ph = 0
    for i in range(tot):
        t = i / tot; f = 180 + 420 * math.sin(math.pi * t) * (1 - t) + 30 * math.sin(i / SR * 2 * math.pi * 18)
        ph += 2 * math.pi * f / SR; boing.append(math.sin(ph) * env_ad(i, tot, 0.003, 1.5))
    write("boing", boing, 0.7)
    write("twang", karplus(165, 0.45, 0.995), 0.6)
    write("chirp", concat(sweep(2600, 4200, 0.07, math.sin, 1, 0.005, 1), silence(0.03), sweep(2800, 4600, 0.09, math.sin, 1, 0.005, 1)), 0.35)
    hp = []; prev = 0
    for s in filtered_noise(0.5, 0.9, 0.9, 0.08, 1.0):
        hp.append(s - prev); prev = s
    write("hiss", hp, 0.4)
    buzz = []; tot = n(1.0); ph = 0
    for i in range(tot):
        ph += 2 * math.pi * (190 + 8 * math.sin(i / SR * 2 * math.pi * 3)) / SR
        buzz.append(saw(ph) * (0.6 + 0.4 * math.sin(i / SR * 2 * math.pi * 23)))
    write("buzz", buzz, 0.25)
    write("spore", filtered_noise(0.25, 0.25, 0.03, 0.01, 1.8), 0.5)
    notes = [523.25, 659.25, 783.99, 1046.5]
    fan = concat(*[tone(f, 0.11, sq, 0.003, 0.8) for f in notes[:3]], tone(notes[3], 0.4, sq, 0.003, 1.5))
    write("fanfare", mix(fan, [s * 0.5 for s in concat(silence(0.33), tone(783.99, 0.4, tri, 0.003, 1.5))]), 0.35)
    write("coin", concat(tone(987.77, 0.06, sq, 0.002, 0.5), tone(1318.5, 0.22, sq, 0.002, 2)), 0.3)
    write("hit", mix(sweep(220, 50, 0.25, sq, 0.6, 0.002, 2), filtered_noise(0.15, 0.5, 0.05, 0.001, 2)), 0.55)
    write("snap", mix(filtered_noise(0.05, 0.9, 0.5, 0.001, 3), [s * 0.5 for s in karplus(600, 0.2, 0.98)]), 0.6)
    crum = filtered_noise(0.6, 0.08, 0.02, 0.01, 1.2)
    for _ in range(14):
        p = random.randint(0, len(crum) - 400)
        for j in range(300): crum[p + j] += noise() * (1 - j / 300) * 0.8
    write("crumble", crum, 0.55)
    beat = concat(sweep(70, 45, 0.12, math.sin, 1, 0.003, 2), silence(0.1), sweep(65, 40, 0.14, math.sin, 1, 0.003, 2), silence(0.44))
    write("heartbeat", beat, 0.8)
    write("click", tone(1800, 0.025, sq, 0.001, 3), 0.25)
    hoot = []
    for k, (f0, f1) in enumerate([(330, 520), (360, 600)]):
        hoot += sweep(f0, f1, 0.16, tri, 0.7, 0.01, 1.2) + silence(0.05)
    write("hoot", hoot, 0.45)
    honk = []; tot = n(0.4); ph = 0
    for i in range(tot):
        ph += 2 * math.pi * (310 + 25 * math.sin(i / SR * 2 * math.pi * 11)) / SR
        honk.append((saw(ph) * 0.7 + sq(ph * 0.5) * 0.3) * env_ad(i, tot, 0.02, 1.3))
    write("hornbill", honk, 0.35)
    write("powerup", concat(*[tone(f, 0.07, tri, 0.003, 0.6) for f in [440, 554, 659, 880, 1108]]), 0.4)
    strain = []; tot = n(0.5); ph = 0; lp = LP(0.1)
    for i in range(tot):
        ph += 2 * math.pi * (95 + 12 * math.sin(i / SR * 2 * math.pi * 7)) / SR
        strain.append(lp(saw(ph) + noise() * 0.4) * (0.5 + 0.5 * math.sin(math.pi * i / tot)))
    write("strain", strain, 0.35)
    write("warn", concat(tone(1250, 0.06, sq, 0.002, 1), silence(0.04), tone(1250, 0.06, sq, 0.002, 1)), 0.2)
    write("throw", filtered_noise(0.2, 0.1, 0.5, 0.08, 1.5), 0.5)
    flap = concat(*[filtered_noise(0.07, 0.15, 0.05, 0.005, 2) + silence(0.06) for _ in range(3)])
    write("flap", flap, 0.55)
    write("slowmo", sweep(900, 180, 0.6, tri, 0.5, 0.01, 1.2), 0.4)
    write("helmet_break", mix(karplus(320, 0.3, 0.97), filtered_noise(0.1, 0.6, 0.2, 0.001, 2)), 0.6)
    write("milestone", concat(*[tone(f, 0.09, sq, 0.002, 0.7) for f in [659.25, 783.99, 987.77]], tone(1318.5, 0.5, sq, 0.002, 1.6)), 0.32)
    write("revive", sweep(300, 1200, 0.5, tri, 0.6, 0.01, 1.0), 0.45)
    write("gameover", concat(tone(392, 0.18, tri, 0.005, 1), tone(330, 0.18, tri, 0.005, 1), tone(262, 0.5, tri, 0.005, 1.8)), 0.45)


if __name__ == "__main__":
    gen()
    print("wrote", len(os.listdir(OUT)), "files to", os.path.abspath(OUT))
