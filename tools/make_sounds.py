#!/usr/bin/env python3
"""Makes the game's simple sound effects (assets/sounds/*.wav) by synthesis: noise, tones and envelopes.
Everything is generated here, no recordings. Usage: python3 tools/make_sounds.py (needs numpy)."""
import os
import wave

import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
rng = np.random.default_rng(1234)


def t_of(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def env(n, attack=0.005, decay=None, curve=4.0):
    """An envelope: quick rise, then an exponential-ish fall to zero at the end."""
    t = np.arange(n) / RATE
    length = n / RATE
    a = np.clip(t / max(attack, 1e-4), 0, 1)
    d = (1 - np.clip(t / (decay or length), 0, 1)) ** curve
    return a * d


def lowpass(x, cutoff):
    """One-pole low-pass; cutoff may be an array (a sweep)."""
    cutoff = np.broadcast_to(np.asarray(cutoff, dtype=float), x.shape)
    y = np.zeros_like(x)
    acc = 0.0
    for i in range(len(x)):
        k = 1 - np.exp(-2 * np.pi * cutoff[i] / RATE)
        acc += k * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, cutoff):
    return x - lowpass(x, cutoff)


def noise(seconds):
    return rng.uniform(-1, 1, int(RATE * seconds))


def tone(freq, seconds, kind="sine"):
    t = t_of(seconds)
    freq = np.broadcast_to(np.asarray(freq, dtype=float), t.shape)
    phase = 2 * np.pi * np.cumsum(freq) / RATE
    if kind == "square":
        return np.sign(np.sin(phase)) * 0.6
    if kind == "tri":
        return 2 / np.pi * np.arcsin(np.sin(phase))
    return np.sin(phase)


def whoosh(seconds, low, high, loud=0.7, peak=0.5):
    """Air rushing past: filtered noise rising to its loudest and brightest at `peak` (part of the length)."""
    n = int(RATE * seconds)
    m = max(1, int(n * peak))
    sweep = np.concatenate([np.linspace(low, high, m), np.linspace(high, low * 0.7, n - m)])
    x = highpass(lowpass(noise(seconds), sweep), low * 0.5)
    rise = np.sin(np.linspace(0, np.pi / 2, m)) ** 2.5
    fall = np.cos(np.linspace(0, np.pi / 2, n - m)) ** 1.5
    return x * np.concatenate([rise, fall]) * loud * 3.0


def thud(seconds, freq, loud=0.9):
    t = t_of(seconds)
    body = tone(freq * (1 + 1.5 * np.exp(-t * 40)), seconds) * env(len(t), 0.002, curve=3)
    click = lowpass(noise(seconds), 2500) * env(len(t), 0.001, 0.04, 2) * 1.5
    return (body + click) * loud


def chime(notes, step, ring, loud=0.4):
    total = step * (len(notes) - 1) + ring
    out = np.zeros(int(RATE * total) + int(RATE * ring) + 2)
    for i, f in enumerate(notes):
        x = (tone(f, ring) + 0.35 * tone(f * 2, ring) + 0.12 * tone(f * 3, ring)) * env(int(RATE * ring), 0.004, curve=3)
        start = int(RATE * step * i)
        out[start:start + len(x)] += x
    return np.trim_zeros(out, "b") * loud


def metal(seconds, base, loud=0.5):
    out = np.zeros(int(RATE * seconds))
    for ratio, amp in [(1.0, 1.0), (2.76, 0.6), (5.4, 0.4), (8.93, 0.25)]:
        out += tone(base * ratio, seconds) * amp * env(len(out), 0.001, curve=5 + ratio * 0.5)
    out += lowpass(noise(seconds), 6000) * env(len(out), 0.001, 0.03, 2) * 0.8
    return out * loud


def mix(*parts):
    n = max(len(p) for p in parts)
    out = np.zeros(n)
    for p in parts:
        out[:len(p)] += p
    return out


def save(name, x):
    x = np.asarray(x, dtype=float)
    peak = np.max(np.abs(x)) or 1.0
    if peak > 0.95:
        x = x * (0.95 / peak)
    fade = min(len(x), int(RATE * 0.01))
    x[-fade:] *= np.linspace(1, 0, fade)
    data = (x * 32767).astype("<i2").tobytes()
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data)
    print("saved", name)


def main():
    save("hit", mix(thud(0.16, 140, 0.8), lowpass(noise(0.08), 4000) * env(int(RATE * 0.08), 0.001, curve=3) * 0.5))
    save("hit_heavy", mix(thud(0.3, 85, 1.0), lowpass(noise(0.2), 1800) * env(int(RATE * 0.2), 0.001, curve=2.5) * 0.7))
    save("crit", mix(thud(0.18, 150, 0.8), chime([1568, 2349], 0.04, 0.3, 0.35)))
    save("block", metal(0.35, 520, 0.6))
    save("hurt", mix(thud(0.22, 110, 0.9), tone(np.linspace(420, 200, int(RATE * 0.18)), 0.18, "tri")
        * env(int(RATE * 0.18), 0.003, curve=2) * 0.35))
    shatter = np.zeros(int(RATE * 0.5))
    for k in range(9):
        start = int(RATE * (0.02 + 0.045 * k + rng.uniform(0, 0.02)))
        g = thud(0.06, rng.uniform(300, 700), 0.4 * (1 - k / 10))
        g = g[:len(shatter) - start]
        shatter[start:start + len(g)] += g
    save("shatter", mix(thud(0.2, 120, 0.7), shatter))
    save("pickup", chime([880, 1320], 0.07, 0.25, 0.45))
    save("level_up", chime([523, 659, 784, 1047, 1319], 0.09, 0.6, 0.4))
    save("shrine", chime([392, 587, 784], 0.14, 0.9, 0.35))
    save("legend", mix(chime([1047, 1397, 1760, 2093], 0.05, 0.5, 0.3),
        whoosh(0.4, 900, 4000, 0.3)))
    save("gather_ore", mix(metal(0.18, 1150, 0.35), thud(0.08, 220, 0.5)))
    save("gather_wood", mix(thud(0.14, 180, 0.8), lowpass(noise(0.06), 3000) * env(int(RATE * 0.06), 0.001, curve=2) * 0.6))
    rustle = highpass(lowpass(noise(0.25), 5000), 1500) * env(int(RATE * 0.25), 0.03, curve=2) * 0.6
    save("gather_herb", rustle)
    save("gathered", chime([660, 990], 0.06, 0.25, 0.4))
    save("step", lowpass(noise(0.07), 900) * env(int(RATE * 0.07), 0.003, curve=3) * 0.5)
    save("dodge", whoosh(0.28, 400, 2000, 0.45))
    save("click", mix(tone(1800, 0.03) * env(int(RATE * 0.03), 0.001, curve=4) * 0.4,
        lowpass(noise(0.02), 5000) * env(int(RATE * 0.02), 0.001, curve=4) * 0.3))
    save("throw", whoosh(0.25, 900, 2600, 0.4))
    save("enemy_attack", mix(tone(np.linspace(300, 220, int(RATE * 0.15)), 0.15, "square")
        * env(int(RATE * 0.15), 0.01, curve=2) * 0.15, whoosh(0.15, 500, 1500, 0.2)))
    # whooshes peak when the blow lands (the swing sound starts a little before the weapon speeds up)
    save("swish_light", whoosh(0.2, 1100, 5200, 0.5, peak=0.4))
    n = int(RATE * 0.4)
    rumble = lowpass(noise(0.4), 220) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 1.4
    save("swish_heavy", mix(whoosh(0.4, 200, 1300, 0.75, peak=0.6), rumble))
    # enchants: electric crackle, thunder, catching fire, a rushing flame
    n = int(RATE * 0.35)
    crackle = highpass(noise(0.35), 2500) * (rng.uniform(0, 1, n) > 0.82) * env(n, 0.002, curve=1.5)
    buzz = tone(np.linspace(180, 120, n), 0.35, "square") * env(n, 0.002, curve=2) * 0.12
    save("zap", mix(crackle * 0.9, buzz, highpass(noise(0.05), 3000) * env(int(RATE * 0.05), 0.001, curve=3) * 0.6))
    n = int(RATE * 1.4)
    clap = highpass(noise(0.12), 800) * env(int(RATE * 0.12), 0.001, curve=2) * 0.9
    roll = lowpass(noise(1.4), np.linspace(900, 120, n)) * env(n, 0.02, curve=1.6) * 2.2
    save("thunder", mix(clap, roll, thud(0.5, 55, 0.8)))
    n = int(RATE * 0.5)
    whump = lowpass(noise(0.5), np.linspace(2500, 400, n)) * env(n, 0.01, curve=2.5) * 1.4
    save("ignite", mix(whump, thud(0.2, 90, 0.5),
        highpass(noise(0.5), 3000) * (rng.uniform(0, 1, n) > 0.93) * env(n, 0.01, curve=1.2) * 0.5))
    n = int(RATE * 0.9)
    roar = lowpass(noise(0.9), 700) * np.sin(np.linspace(0, np.pi, n)) ** 1.5 * 1.6
    save("fire_whoosh", mix(whoosh(0.9, 300, 1800, 0.6, peak=0.35), roar,
        highpass(noise(0.9), 3500) * (rng.uniform(0, 1, n) > 0.95) * env(n, 0.05, curve=1.0) * 0.4))
    # blood: a wet tearing slash, a sucking drain, a bursting splash
    n = int(RATE * 0.3)
    tear = highpass(noise(0.3), np.linspace(1800, 600, n)) * env(n, 0.003, curve=2.2) * 0.8
    save("rend", mix(whoosh(0.18, 1400, 4800, 0.45, peak=0.3), tear, thud(0.12, 160, 0.4)))
    n = int(RATE * 0.7)
    slurp = lowpass(noise(0.7), np.linspace(300, 1600, n)) * np.sin(np.linspace(0, np.pi, n)) ** 2 * 1.3
    gurgle = tone(np.linspace(120, 260, n) + 30 * np.sin(np.linspace(0, 60, n)), 0.7, "tri") * env(n, 0.1, curve=1.2) * 0.18
    save("leech", mix(slurp, gurgle))
    n = int(RATE * 0.8)
    splash = lowpass(noise(0.8), np.linspace(3000, 300, n)) * env(n, 0.004, curve=2.0) * 1.3
    drips = highpass(noise(0.8), 1500) * (rng.uniform(0, 1, n) > 0.96) * env(n, 0.1, curve=1.0) * 0.5
    save("blood_burst", mix(thud(0.35, 70, 0.9), splash, drips))
    # ice: cracking spikes, rising crystals, howling wind, freezing solid
    spikes = np.zeros(int(RATE * 0.7))
    for k in range(7):
        start = int(RATE * (0.01 + 0.05 * k + rng.uniform(0, 0.015)))
        g = mix(metal(0.25, rng.uniform(1800, 3200), 0.25), thud(0.05, rng.uniform(250, 500), 0.4))
        g = g[:len(spikes) - start]
        spikes[start:start + len(g)] += g * (1 - k / 9)
    save("ice_spikes", mix(highpass(noise(0.15), 2000) * env(int(RATE * 0.15), 0.001, curve=2.5) * 0.6, spikes))
    save("crystal_wave", mix(chime([1760, 2217, 2637, 3136, 3520], 0.07, 0.45, 0.22),
        lowpass(noise(0.6), 1200) * env(int(RATE * 0.6), 0.05, curve=1.5) * 0.5))
    n = int(RATE * 1.6)
    howl = lowpass(highpass(noise(1.6), 300), 600 + 500 * np.sin(np.linspace(0, 7, n)) ** 2) * env(n, 0.3, curve=1.2) * 1.8
    save("blizzard", mix(howl, highpass(noise(1.6), 4000) * env(n, 0.2, curve=1.2) * 0.25))
    save("freeze", mix(metal(0.4, 2400, 0.35), highpass(noise(0.2), 2500) * env(int(RATE * 0.2), 0.001, curve=3) * 0.7,
        thud(0.1, 300, 0.4)))
    # nature: thorns bursting out, a healing gust of leaves, a flower opening, roots creaking up
    n = int(RATE * 0.5)
    rustle = highpass(lowpass(noise(0.5), 5000), 1200) * env(n, 0.005, curve=2.5) * 0.8
    stabs = np.zeros(n)
    for k in range(5):
        start = int(RATE * (0.01 + 0.035 * k))
        g = thud(0.06, rng.uniform(300, 520), 0.5)[:n - start]
        stabs[start:start + len(g)] += g
    save("thorns", mix(rustle, stabs, whoosh(0.25, 800, 3000, 0.3, peak=0.2)))
    save("second_wind", mix(whoosh(1.2, 300, 2200, 0.55, peak=0.4),
        chime([523, 659, 784, 1047, 1319], 0.12, 0.7, 0.25)))
    save("bloom", mix(whoosh(0.7, 200, 1400, 0.5, peak=0.3), thud(0.25, 90, 0.6),
        chime([784, 988, 1175], 0.06, 0.6, 0.2)))
    n = int(RATE * 0.6)
    creak = tone(140 + 40 * np.sin(np.linspace(0, 25, n)), 0.6, "tri") * env(n, 0.03, curve=1.5) * 0.35
    save("roots", mix(lowpass(creak, 900), thud(0.2, 70, 0.6), highpass(noise(0.4), 1500) * env(int(RATE * 0.4), 0.01, curve=2) * 0.3))
    # steel: a ghostly sword's cut, whirling blades, a blow bouncing off
    save("riposte", mix(metal(0.6, 1500, 0.35), whoosh(0.22, 1200, 5000, 0.6, peak=0.6), thud(0.15, 140, 0.5)))
    n = int(RATE * 0.8)
    whirr = whoosh(0.8, 900, 3500, 0.5, peak=0.5) * (0.6 + 0.4 * np.sin(np.linspace(0, 2 * np.pi * 14, n)))
    save("steel_whirl", mix(whirr, metal(0.5, 2100, 0.2)))
    save("deflect", mix(metal(0.7, 900, 0.6), thud(0.2, 110, 0.7), whoosh(0.35, 600, 2500, 0.4, peak=0.15)))
    # earth: the ground cracking, stone plates, pillars rising, a stunned enemy
    n = int(RATE * 0.9)
    rumble = lowpass(noise(0.9), 220) * env(n, 0.01, curve=1.6) * 3.0
    save("quake", mix(thud(0.5, 55, 1.0), rumble, lowpass(noise(0.3), 2500) * env(int(RATE * 0.3), 0.002, curve=3) * 0.8))
    n = int(RATE * 0.4)
    grind = lowpass(noise(0.4), 1200) * env(n, 0.005, curve=2.5) * 1.2
    save("stone_skin", mix(grind, thud(0.15, 180, 0.6), thud(0.12, 240, 0.4)))
    n = int(RATE * 1.4)
    rise = lowpass(noise(1.4), np.linspace(150, 500, n)) * env(n, 0.15, curve=1.3) * 3.0
    save("stone_circle", mix(rise, thud(0.6, 45, 1.0), chime([196, 294], 0.1, 0.8, 0.15)))
    save("stun", mix(chime([1568, 1319, 1568, 1319], 0.08, 0.25, 0.22), thud(0.1, 200, 0.3)))
    # light: a dome of light, a blinding flash, a shining copy, an enemy going blind
    save("light_barrier", mix(chime([659, 988, 1319, 1976], 0.05, 0.9, 0.25), whoosh(0.5, 1500, 5000, 0.25, peak=0.3)))
    save("blinding_flash", mix(chime([1319, 1760, 2637], 0.02, 0.6, 0.3), highpass(noise(0.3), 3000) * env(int(RATE * 0.3), 0.002, curve=2) * 0.6))
    save("light_trail", mix(chime([880, 1109, 1319, 1760], 0.07, 0.5, 0.2), whoosh(0.4, 2000, 6000, 0.2, peak=0.5)))
    save("blind", mix(tone(np.linspace(2600, 1200, int(RATE * 0.5)), 0.5) * env(int(RATE * 0.5), 0.01, curve=2) * 0.25,
        highpass(noise(0.2), 4000) * env(int(RATE * 0.2), 0.001, curve=2) * 0.3))
    # armour set bonuses: a stone plate shattering, angel wings unfolding, a feather of light
    save("stone_break", mix(thud(0.25, 120, 0.8), lowpass(noise(0.35), 3000) * env(int(RATE * 0.35), 0.001, curve=3) * 1.0,
        thud(0.08, 420, 0.4)))
    save("wings", mix(whoosh(0.9, 300, 2600, 0.5, peak=0.35), whoosh(0.9, 300, 2600, 0.4, peak=0.7),
        chime([523, 784, 1047, 1568, 2093], 0.09, 0.9, 0.2)))
    save("feather", mix(chime([2093, 2637], 0.03, 0.3, 0.2), whoosh(0.2, 2500, 7000, 0.25, peak=0.3)))
    # dungeons: a chest opening, a mimic's snap, a lit fuse, dynamite, falling rocks, the chief's roar, going in
    n = int(RATE * 0.5)
    hinge = tone(np.linspace(320, 520, n), 0.5, "tri") * env(n, 0.02, curve=1.5) * 0.2
    save("chest_open", mix(lowpass(hinge, 1500), thud(0.12, 160, 0.5), chime([784, 1047, 1319, 1568], 0.06, 0.7, 0.2)))
    n = int(RATE * 0.5)
    growl = lowpass(tone(np.linspace(110, 70, n), 0.5, "saw"), 600) * env(n, 0.01, curve=1.8) * 0.6
    save("mimic", mix(growl, thud(0.12, 220, 0.8), metal(0.2, 700, 0.3)))
    n = int(RATE * 0.9)
    hiss = highpass(noise(0.9), 3500) * env(n, 0.02, curve=0.6) * (0.6 + 0.4 * np.sin(np.linspace(0, 70, n))) * 0.5
    save("fuse", hiss)
    n = int(RATE * 1.2)
    boom = lowpass(noise(1.2), np.linspace(2500, 200, n)) * env(n, 0.002, curve=2.2) * 3.0
    save("explosion", mix(thud(0.7, 45, 1.0), boom))
    n = int(RATE * 0.6)
    save("rock_fall", mix(thud(0.35, 70, 1.0), lowpass(noise(0.6), 1800) * env(n, 0.002, curve=2.5) * 1.4, thud(0.1, 300, 0.4)))
    n = int(RATE * 1.0)
    roar = lowpass(tone(np.linspace(150, 95, n) + 8 * np.sin(np.linspace(0, 60, n)), 1.0, "saw"), 900) * env(n, 0.08, curve=1.4)
    save("roar", mix(roar * 0.7, lowpass(noise(1.0), 700) * env(n, 0.05, curve=1.4) * 0.8))
    n = int(RATE * 1.0)
    save("dungeon_enter", mix(lowpass(noise(1.0), 400) * env(n, 0.2, curve=1.5) * 1.6, thud(0.5, 60, 0.6), chime([220, 330], 0.25, 0.9, 0.12)))

    # the farm: digging under the ground, a worm bursting up, the barn breaking
    n = int(RATE * 0.9)
    rumble = lowpass(noise(0.9), 260) * env(n, 0.15, curve=1.2) * (0.7 + 0.3 * np.sin(np.linspace(0, 40, n))) * 2.4
    save("burrow", mix(rumble, thud(0.4, 50, 0.5)))
    n = int(RATE * 0.5)
    wet = lowpass(noise(0.5), np.linspace(3000, 400, n)) * env(n, 0.003, curve=2.0) * 1.6
    save("worm_burst", mix(thud(0.3, 75, 0.9), wet, lowpass(tone(np.linspace(260, 120, n), 0.5, "saw"), 900) * env(n, 0.01, curve=2.5) * 0.3))
    crack = np.zeros(int(RATE * 1.0))
    for k in range(7):
        start = int(RATE * (0.03 + 0.09 * k + rng.uniform(0, 0.04)))
        g = mix(thud(0.12, rng.uniform(140, 320), 0.6 * (1 - k / 9)), highpass(noise(0.08), 1500) * env(int(RATE * 0.08), 0.001, curve=3) * 0.4)
        g = g[:len(crack) - start]
        crack[start:start + len(g)] += g
    save("wood_break", mix(crack, thud(0.6, 55, 0.8)))

    # the graveyard: bones rattling (the Colossus falling apart and back), a ghoul's growl
    rattle = np.zeros(int(RATE * 0.8))
    for k in range(14):
        start = int(RATE * (0.02 + 0.05 * k + rng.uniform(0, 0.03)))
        g = mix(thud(0.05, rng.uniform(500, 900), 0.4 * (1 - k / 16)), highpass(noise(0.04), 2500) * env(int(RATE * 0.04), 0.001, curve=3) * 0.5)
        g = g[:len(rattle) - start]
        rattle[start:start + len(g)] += g
    save("bones", mix(rattle, thud(0.3, 80, 0.4)))
    n = int(RATE * 0.7)
    growl = lowpass(tone(np.linspace(120, 90, n) + 12 * np.sin(np.linspace(0, 90, n)), 0.7, "saw"), 700) * env(n, 0.05, curve=1.6)
    save("ghoul", mix(growl * 0.8, lowpass(noise(0.7), 1200) * env(n, 0.03, curve=1.8) * 0.5))


    # the sea: a cannon's boom, a splash, the ship's creaking wood, the kraken's call
    n = int(RATE * 1.0)
    boom = lowpass(noise(1.0), np.linspace(3800, 160, n)) * env(n, 0.001, curve=3.2) * 3.2
    save("cannon", mix(thud(0.6, 52, 1.0), boom))
    n = int(RATE * 0.7)
    spray = highpass(lowpass(noise(0.7), np.linspace(5200, 900, n)), 350) * env(n, 0.02, curve=2.4) * 1.7
    save("splash", mix(spray, thud(0.2, 90, 0.35)))
    n = int(RATE * 0.9)
    creak = lowpass(tone(np.linspace(88, 132, n) + 14 * np.sin(np.linspace(0, 30, n)), 0.9, "square"), 850)
    save("ship_creak", mix(creak * env(n, 0.25, curve=1.3) * (0.55 + 0.45 * np.sin(np.linspace(0, 85, n))) * 0.6))
    n = int(RATE * 1.8)
    call = lowpass(tone(np.linspace(92, 46, n) + 6 * np.sin(np.linspace(0, 55, n)), 1.8, "saw"), 620) * env(n, 0.25, curve=1.2)
    save("kraken", mix(call, lowpass(noise(1.8), 320) * env(n, 0.3, curve=1.3) * 1.5))


if __name__ == "__main__":
    main()
