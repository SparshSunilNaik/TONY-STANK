#!/usr/bin/env python3
"""Synthesizes every sound in the game from scratch. Standard library only.

Usage: python3 tools/synth_audio.py   (writes assets/audio/*.wav)
Loops are cross-faded so the end meets the start.
"""
import math, os, random, struct, sys, wave
from concurrent.futures import ProcessPoolExecutor

SR = 32000
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
TAU = 2 * math.pi


def noise(n, rng): return [rng.uniform(-1, 1) for _ in range(n)]

def lowpass(x, fc):
    """One-pole low-pass; fc may be a number or a function of time 0..1."""
    y, out, n = 0.0, [], len(x)
    fn = fc if callable(fc) else None
    a = 0 if fn else 1 - math.exp(-TAU * fc / SR)
    for i, v in enumerate(x):
        if fn and i % 32 == 0: a = 1 - math.exp(-TAU * fn(i / n) / SR)
        y += a * (v - y); out.append(y)
    return out

def highpass(x, fc): return [a - b for a, b in zip(x, lowpass(x, fc))]

def osc(n, freq, shape="sin"):
    ph, out = 0.0, []
    for i in range(n):
        ph += (freq(i / n) if callable(freq) else freq) / SR
        p = ph % 1.0
        out.append(math.sin(TAU * p) if shape == "sin" else (2 * p - 1 if shape == "saw" else (4 * abs(p - .5) - 1)))
    return out

def env(x, fn): n = len(x); return [v * fn(i / n) for i, v in enumerate(x)]
def mix(*tracks):
    n = max(len(t) for t, _ in tracks); out = [0.0] * n
    for t, g in tracks:
        for i, v in enumerate(t): out[i] += v * g
    return out
def drive(x, k): return [math.tanh(v * k) for v in x]
def loop(x, fade):
    f = int(fade * SR); body = x[:len(x) - f]; tail = x[len(x) - f:]
    for i in range(f):
        k = i / f; body[i] = body[i] * math.sqrt(k) + tail[i] * math.sqrt(1 - k)
    return body
def write(name, x, peak):
    m = max(1e-9, max(abs(v) for v in x))
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(struct.pack("<%dh" % len(x), *(int(max(-1, min(1, v / m * peak)) * 32767) for v in x)))

S = lambda t: int(t * SR)
ad = lambda a, d: (lambda t: min(t / a, 1.0) * math.exp(-t * d))   # attack, decay

def reactor(r):
    n = S(4.0); return loop(mix((osc(n, 55), .5), (osc(n, 110.25), .3), (osc(n, 165.5), .12), (osc(n, 220.5, "tri"), .05), (lowpass(noise(n, r), 300), .5)), .5)
def thruster(r):
    n = S(4.0); a = lowpass(lowpass(noise(n, r), 520), 900); b = highpass(lowpass(noise(n, r), 3200), 700)
    return loop(drive(mix((a, 5), (b, .5), (osc(n, 62, "tri"), .25)), 1.1), .6)
def roar(r):
    n = S(4.0); a = lowpass(noise(n, r), 170); b = lowpass(noise(n, r), 1400); w = osc(n, 7.0)
    return loop(drive([x * 7 + y * 1.3 * (1 + .25 * z) for x, y, z in zip(a, b, w)], 1.6), .6)
def wind(r):
    n = S(6.0); a = highpass(lowpass(lowpass(noise(n, r), 1500), 2200), 240); g = lowpass(noise(n, r), .9); m = max(map(abs, g))
    return loop([x * (.75 + .5 * y / m) for x, y in zip(a, g)], 1.0)
def city(r):
    n = S(9.0); a = lowpass(lowpass(noise(n, r), 210), 320); t = [0.0] * n
    for _ in range(7):   # far-off horns
        s = r.randrange(0, n - S(1.6)); f = r.choice([311, 349, 392, 440]); d = S(r.uniform(.25, .8))
        for i in range(d):
            e = math.sin(math.pi * i / d) ** .5; t[s + i] += e * (math.sin(TAU * f * i / SR) + .7 * math.sin(TAU * f * 1.26 * i / SR)) * .012
    return loop(mix((a, 1.0), (lowpass(t, 700), 1.6)), 1.4)
def rain(r):
    n = S(5.0); a = highpass(noise(n, r), 1500); d = [v if r.random() < .004 else 0 for v in noise(n, r)]
    return loop(mix((lowpass(a, 6000), .5), (lowpass(d, 3000), 3.0)), .8)
def ignition(r):
    n = S(1.3); a = lowpass(noise(n, r), lambda t: 200 + 4200 * min(t * 5, 1) * math.exp(-t * 2.6))
    return drive(mix((env(a, lambda t: min(t * 9, 1) * math.exp(-t * 3)), 5), (env(osc(n, lambda t: 50 + 150 * min(t * 5, 1)), ad(.06, 4)), .7)), 1.4)
def boom(r):
    n = S(2.4); a = env(lowpass(noise(n, r), lambda t: 2600 * math.exp(-t * 7) + 70), ad(.004, 5)); b = env(osc(n, lambda t: 92 * math.exp(-t * 3) + 27), ad(.004, 4))
    return drive(mix((a, 4), (b, 1.3)), 1.8)
def pulse(r):
    n = S(.30); a = env(osc(n, lambda t: 1250 * math.exp(-t * 5) + 140, "tri"), ad(.01, 7)); b = env(highpass(noise(n, r), 1800), ad(.004, 20))
    return drive(mix((a, 1), (b, .55), (env(osc(n, lambda t: 190 * math.exp(-t * 4) + 50), ad(.01, 6)), .9)), 1.5)
def charge(r):
    n = S(1.2); f = lambda t: 130 + 560 * t * t
    return mix((env(osc(n, f, "saw"), lambda t: .15 + .4 * t), .4), (env(osc(n, lambda t: f(t) * 1.503), lambda t: t), .5), (env(osc(n, lambda t: 2 * f(t)), lambda t: t * t * .5), .4))
def lance(r):
    n = S(1.1); a = env(osc(n, lambda t: 900 * math.exp(-t * 6) + 55, "saw"), ad(.004, 5)); b = env(lowpass(noise(n, r), lambda t: 7000 * math.exp(-t * 5) + 120), ad(.003, 5))
    return drive(mix((a, .8), (b, 2.2), (env(osc(n, 48), ad(.01, 3)), .8)), 2.0)
def impact(r):
    n = S(.35); return mix((env(highpass(noise(n, r), 900), ad(.004, 16)), .8), (env(osc(n, lambda t: 420 * math.exp(-t * 7) + 80), ad(.004, 9)), .8))
def clang(r):
    n = S(.9); return drive(mix(*[(env(osc(n, f), ad(.002, d)), g) for f, d, g in ((183, 7, .8), (437, 9, .5), (741, 12, .35), (1190, 16, .2))], (env(lowpass(noise(n, r), 900), ad(.002, 12)), 2.5)), 1.4)
def land_soft(r):
    n = S(.5); return mix((env(lowpass(noise(n, r), 420), ad(.01, 9)), 3.2), (env(osc(n, lambda t: 95 * math.exp(-t * 2) + 34), ad(.01, 7)), .9), (env(osc(n, 610), ad(.004, 26)), .10))
def land_hard(r):
    n = S(1.5); return drive(mix((env(lowpass(noise(n, r), lambda t: 1700 * math.exp(-t * 7) + 90), ad(.003, 6)), 4.5), (env(osc(n, lambda t: 78 * math.exp(-t * 2.5) + 26), ad(.004, 5)), 1.4), (env(osc(n, 338), ad(.002, 13)), .22)), 1.7)
def explode(r):
    n = S(1.8); return drive(mix((env(lowpass(noise(n, r), lambda t: 3600 * math.exp(-t * 5) + 110), ad(.004, 5)), 4), (env(osc(n, lambda t: 130 * math.exp(-t * 4) + 32), ad(.004, 5)), 1)), 2.0)
def startup(r):
    n = S(2.6); a = env(osc(n, lambda t: 55 + 165 * t ** 1.6, "saw"), lambda t: min(t * 4, 1) * (1 - t) ** .8); out = mix((lowpass(a, 900), .7), (env(osc(n, lambda t: 110 + 330 * t ** 1.6), lambda t: t * (1 - t) * 3), .35))
    for k, (at, f) in enumerate(((.55, 660), (.85, 880), (1.15, 990), (1.6, 1320))):
        for i in range(S(.22)): out[S(at) + i] += .22 * math.exp(-i / SR * 16) * math.sin(TAU * f * i / SR)
    return out
def servo(r):
    n = S(.24); return env(lowpass(osc(n, lambda t: 240 + 170 * math.sin(math.pi * t), "saw"), 1500), lambda t: math.sin(math.pi * t))
def step(r):
    n = S(.20); return mix((env(lowpass(noise(n, r), 700), ad(.02, 11)), 2.2), (env(osc(n, 112), ad(.01, 9)), .6), (env(osc(n, 920), ad(.004, 22)), .08))
def ui_move(r): n = S(.07); return env(osc(n, 720), ad(.05, 6))
def ui_ok(r): n = S(.26); return mix((env(osc(n, 587), ad(.01, 7)), .6), ([0.0] * S(.07) + env(osc(S(.19), 880), ad(.01, 6)), .6))
def lock(r): n = S(.18); return mix((env(osc(n, 1180), ad(.01, 11)), .6), ([0.0] * S(.08) + env(osc(S(.1), 1570), ad(.01, 7)), .6))
def hit(r): n = S(.09); return env(osc(n, lambda t: 1500 - 500 * t, "tri"), ad(.02, 7))
def thunder(r):
    n = S(4.5); a = lowpass(noise(n, r), lambda t: 1000 * math.exp(-t * 6) + 60); g = lowpass(noise(n, r), 5); m = max(map(abs, g))
    return drive([x * 6 * (.45 + .55 * abs(y) / m) * min(i / n * 40, 1) * math.exp(-i / n * 3.6) for i, (x, y) in enumerate(zip(a, g))], 1.4)
def music(r):
    """Slow original pad: four open chords, soft bell notes over the top."""
    bar = 6.0; chords = ((98.0, 146.83, 220.0, 293.66), (87.31, 130.81, 196.0, 329.63), (73.42, 146.83, 174.61, 261.63), (82.41, 123.47, 196.0, 293.66))
    n = S(bar * 4 + 2); out = [0.0] * n
    for c, ch in enumerate(chords):
        s0 = S(c * bar); d = S(bar + 2)
        for f in ch:
            for det in (-.35, .3):
                w = TAU * (f + det) / SR; p = r.random() * TAU
                for i in range(min(d, n - s0)):
                    t = i / d; out[s0 + i] += math.sin(math.pi * t) ** 1.2 * (math.sin(w * i + p) + .22 * math.sin(2 * w * i)) * .1
        for k in range(3):
            f = r.choice(ch[1:]) * 4; s = s0 + S(.8 + k * 1.7 + r.random() * .5)
            for i in range(min(S(2.4), n - s)): out[s + i] += math.exp(-i / SR * 2.2) * min(i / 200, 1) * math.sin(TAU * f * i / SR) * .035
    return loop(lowpass(out, 2400), 2.0)

SOUNDS = {f.__name__: (f, p) for f, p in ((reactor, .5), (thruster, .6), (roar, .75), (wind, .7), (city, .5), (rain, .5), (ignition, .85), (boom, .95), (pulse, .7), (charge, .5), (lance, .9),
    (impact, .6), (clang, .75), (land_soft, .7), (land_hard, .95), (explode, .9), (startup, .6), (servo, .3), (step, .5), (ui_move, .25), (ui_ok, .4), (lock, .4), (hit, .4), (thunder, .85), (music, .5))}

def make(name):
    f, p = SOUNDS[name]; write(name, f(random.Random(name)), p); return name

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(6) as ex:
        for n in ex.map(make, SOUNDS): print("wrote", n)
