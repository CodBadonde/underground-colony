"""Generate placeholder sound effects into game/audio/sfx/.

These are synthesized stand-ins (pick clinks on rock, hammer knocks) until Conor supplies
real audio. Deterministic: same seed, same files. Run from the repo root:
    python3 tools/make_sfx.py
"""
import os
import wave

import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "game", "audio", "sfx")


def envelope(n, decay):
    t = np.arange(n) / RATE
    return np.exp(-t * decay)


def save(name, x):
    x = x / max(1e-6, np.max(np.abs(x))) * 0.8
    data = (x * 32767).astype("<i2")
    with wave.open(os.path.join(OUT, name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def clink(rng, f0):
    """Metal pick striking rock: inharmonic ringing partials plus a gritty crumble."""
    n = int(RATE * 0.35)
    t = np.arange(n) / RATE
    x = np.zeros(n)
    for ratio, amp, decay in [(1.0, 1.0, 18), (2.76, 0.6, 26), (5.40, 0.35, 40), (8.93, 0.2, 60)]:
        f = f0 * ratio * rng.uniform(0.99, 1.01)
        x += amp * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * envelope(n, decay)
    grit = rng.normal(0, 1, n) * envelope(n, 35)
    grit = np.convolve(grit, np.ones(6) / 6, mode="same")  # soften the noise a little
    x = x * 0.7 + grit * 0.5
    x[: int(RATE * 0.002)] *= np.linspace(0, 1, int(RATE * 0.002))  # no click at the start
    return x


def knock(rng, f0):
    """Hammer on wood/metal frame: short low thump with a little ring."""
    n = int(RATE * 0.25)
    t = np.arange(n) / RATE
    x = np.sin(2 * np.pi * f0 * t) * envelope(n, 30)
    x += 0.5 * np.sin(2 * np.pi * f0 * 2.3 * t) * envelope(n, 45)
    x += 0.4 * rng.normal(0, 1, n) * envelope(n, 90)
    x[: int(RATE * 0.002)] *= np.linspace(0, 1, int(RATE * 0.002))
    return x


def smooth(x, k):
    return np.convolve(x, np.ones(k) / k, mode="same")


def loop_fade(x):
    """Short fades at both ends so the loop can repeat without a click."""
    f = int(RATE * 0.02)
    x[:f] *= np.linspace(0, 1, f)
    x[-f:] *= np.linspace(1, 0, f)
    return x


def crank(rng):
    """Hand crank: a ratchet click train with a low wooden creak, 1.2 s."""
    n = int(RATE * 1.2)
    x = np.zeros(n)
    for k in range(8):
        s = int(k * n / 8)
        m = int(RATE * 0.04)
        x[s:s + m] += rng.normal(0, 1, m) * envelope(m, 120)
    t = np.arange(n) / RATE
    x += 0.25 * np.sin(2 * np.pi * (90 + 20 * np.sin(2 * np.pi * t / 1.2)) * t)
    return loop_fade(x)


def sizzle(rng):
    """Grill: bright hiss with random fat pops, 2 s."""
    n = int(RATE * 2.0)
    x = rng.normal(0, 1, n)
    x = x - smooth(x, 3)  # keep the high hiss
    x *= 0.5 + 0.2 * np.sin(np.arange(n) / RATE * 7)
    for _ in range(14):
        s = rng.integers(0, n - 800)
        x[s:s + 800] += rng.normal(0, 1.5, 800) * envelope(800, 160)
    return loop_fade(x)


def furnace(rng):
    """Furnace: low roar with crackles, 2 s."""
    n = int(RATE * 2.0)
    x = smooth(rng.normal(0, 1, n), 60) * 6
    for _ in range(10):
        s = rng.integers(0, n - 400)
        x[s:s + 400] += rng.normal(0, 1, 400) * envelope(400, 200)
    return loop_fade(x)


def pump(rng):
    """Hand pump: squeak up, thunk down, 1.0 s."""
    n = int(RATE * 1.0)
    t = np.arange(n) / RATE
    x = np.zeros(n)
    m = int(RATE * 0.3)
    tt = np.arange(m) / RATE
    x[:m] += 0.4 * np.sin(2 * np.pi * (700 + 500 * tt / 0.3) * tt) * envelope(m, 8)
    s = int(RATE * 0.5)
    x[s:s + m] += np.sin(2 * np.pi * 110 * tt) * envelope(m, 25) + 0.3 * rng.normal(0, 1, m) * envelope(m, 60)
    return loop_fade(x)


def hum(rng):
    """Coal generator: engine chug over a mains-like hum, 1.6 s."""
    n = int(RATE * 1.6)
    t = np.arange(n) / RATE
    x = 0.5 * np.sin(2 * np.pi * 55 * t) + 0.25 * np.sin(2 * np.pi * 110 * t)
    for k in range(8):
        s = int(k * n / 8)
        m = int(RATE * 0.08)
        x[s:s + m] += smooth(rng.normal(0, 1, m), 8) * envelope(m, 40) * 2
    return loop_fade(x)


def main():
    os.makedirs(OUT, exist_ok=True)
    rng = np.random.default_rng(42)
    for i, f0 in enumerate([1180, 1320, 1050], start=1):
        save(f"pick_clink_{i}.wav", clink(rng, f0))
    for i, f0 in enumerate([170, 205], start=1):
        save(f"hammer_knock_{i}.wav", knock(rng, f0))
    for name, fn in [("machine_crank", crank), ("machine_sizzle", sizzle), ("machine_furnace", furnace),
                     ("machine_pump", pump), ("machine_hum", hum)]:
        save(f"{name}.wav", fn(rng))
    print("wrote", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
