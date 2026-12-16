#!/usr/bin/env python3
"""ambiances.py — V573 : boucles d'ambiance sonore des Nations, synthétisées (aucun échantillon externe,
donc aucun souci de licence).

Chaque Nation reçoit une boucle de 24 s, raccordée (fondu enchaîné fin -> début), en OGG mono 22 kHz :
  assets/audio/ambiance/<clé>.ogg
Clés : foret, brasier, brumes, arenes, montagne, aimants, vents, ombres, desert, marees, cristaux, rouages, donjon.

Usage (depuis prototype/zimut) : python3 tools/ambiances.py [clé ...]
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np
from scipy.signal import lfilter

SR = 22050
DUR = 24.0
N = int(SR * DUR)
OUT = "assets/audio/ambiance"


def rng_for(key):
    return np.random.default_rng(sum(map(ord, key)) * 7919)


# ── briques ────────────────────────────────────────────────────────────────
def lowpass(x, cutoff):
    """Passe-bas à un pôle (cutoff en Hz), appliqué deux fois pour adoucir."""
    a = np.exp(-2.0 * np.pi * cutoff / SR)
    for _ in range(2):
        x = lfilter([1.0 - a], [1.0, -a], x)
    return x


def bandpass(x, lo, hi):
    return lowpass(x, hi) - lowpass(x, lo)


def slow(r, rate, depth=1.0, base=0.0):
    """Modulation lente (somme de sinus à phases aléatoires), dans [base, base+depth]."""
    t = np.arange(N) / SR
    m = np.zeros(N)
    for f in (rate, rate * 1.7, rate * 0.43):
        # fréquences arrondies pour que la boucle raccorde
        f = max(1.0 / DUR, round(f * DUR) / DUR)
        m += np.sin(2 * np.pi * f * t + r.uniform(0, 6.28))
    m = (m / 3.0 + 1.0) * 0.5
    return base + depth * m


def noise(r):
    return r.standard_normal(N)


def events(r, rate_per_s, make, gain=1.0):
    """Sème des sons courts (oiseau, goutte…) au hasard sur la boucle."""
    out = np.zeros(N)
    t = 0.0
    while True:
        t += r.exponential(1.0 / rate_per_s)
        if t >= DUR - 0.05:
            break
        s = make(r) * gain
        i = int(t * SR)
        j = min(N, i + len(s))
        out[i:j] += s[:j - i]
        if i + len(s) > N:             # déborde : on enroule au début (boucle sans couture)
            rest = s[j - i:]
            out[:len(rest)] += rest
    return out


def env(n, a=0.01, d=0.2):
    t = np.arange(n) / SR
    return np.minimum(1.0, t / max(a, 1e-4)) * np.exp(-t / d)


def chirp(r):
    n = int(SR * r.uniform(0.06, 0.16))
    t = np.arange(n) / SR
    f0 = r.uniform(2600, 4200)
    f1 = f0 * r.uniform(0.7, 1.35)
    f = np.linspace(f0, f1, n) + 220 * np.sin(2 * np.pi * r.uniform(18, 34) * t)
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.005, 0.06)
    reps = r.integers(1, 4)
    return np.concatenate([np.concatenate([s, np.zeros(int(SR * r.uniform(0.03, 0.09)))]) for _ in range(reps)])


def crackle(r):
    n = int(SR * r.uniform(0.004, 0.02))
    return r.standard_normal(n) * env(n, 0.0005, 0.004) * r.uniform(0.3, 1.0)


def drip(r):
    n = int(SR * 0.5)
    t = np.arange(n) / SR
    f = r.uniform(900, 1800) * (1 + 0.6 * np.exp(-t * 40))
    s = np.sin(2 * np.pi * np.cumsum(f) / SR) * env(n, 0.001, 0.08)
    echo = np.zeros(n)
    k = int(SR * 0.11)
    echo[k:] = s[:-k] * 0.35
    return s + echo


def clank(r):
    n = int(SR * 0.9)
    t = np.arange(n) / SR
    base = r.uniform(380, 900)
    s = sum(np.sin(2 * np.pi * base * m * t) / (i + 1) for i, m in enumerate((1.0, 2.76, 5.4, 8.9)))
    return s * env(n, 0.001, 0.18) * 0.5


def croak(r):
    n = int(SR * r.uniform(0.12, 0.22))
    t = np.arange(n) / SR
    f = r.uniform(110, 190)
    s = np.sign(np.sin(2 * np.pi * f * t)) * (0.5 + 0.5 * np.sin(2 * np.pi * r.uniform(25, 40) * t))
    return lowpass(s, 900)[:n] * env(n, 0.01, 0.08) * 0.6


def cheer(r):
    n = int(SR * r.uniform(1.2, 2.4))
    x = r.standard_normal(n)
    x = lowpass(x, 1800) - lowpass(x, 300)
    e = np.sin(np.linspace(0, np.pi, n)) ** 1.5
    return x * e * 0.9


def zap(r):
    n = int(SR * r.uniform(0.05, 0.14))
    x = r.standard_normal(n) * (r.random(n) > 0.6)
    return x * env(n, 0.001, 0.03) * 0.7


def bell(r):
    n = int(SR * 1.6)
    t = np.arange(n) / SR
    f = r.choice([1320, 1480, 1760, 1980, 2217])
    s = np.sin(2 * np.pi * f * t) + 0.4 * np.sin(2 * np.pi * f * 2.01 * t)
    return s * env(n, 0.002, 0.5) * 0.35


def wave_swell(r):
    n = int(SR * r.uniform(3.0, 5.0))
    x = lowpass(r.standard_normal(n), 1400)
    e = np.sin(np.linspace(0, np.pi, n)) ** 2
    return x * e


def wind(r, gain=1.0, cut=700):
    return lowpass(noise(r), cut) * slow(r, 0.09, 0.8, 0.2) * gain


# ── ambiances des Nations ─────────────────────────────────────────────────
def amb(key):
    r = rng_for(key)
    t = np.arange(N) / SR
    if key == "foret":
        x = wind(r, 0.5, 500) + events(r, 1.3, chirp, 0.22) + bandpass(noise(r), 2000, 5000) * 0.05 * slow(r, 0.2, 1.0)
    elif key == "brasier":
        rumble = lowpass(noise(r), 120) * 1.6
        x = rumble + events(r, 22, crackle, 0.5) + wind(r, 0.2, 400)
    elif key == "brumes":
        x = wind(r, 0.35, 350) + events(r, 0.5, croak, 0.6) + events(r, 0.25, drip, 0.25)
    elif key == "arenes":
        crowd = bandpass(noise(r), 250, 1500) * slow(r, 0.06, 0.6, 0.35) * 0.5
        x = crowd + events(r, 0.12, cheer, 0.9) + wind(r, 0.2, 500)
    elif key == "montagne":
        x = wind(r, 1.1, 900) + bandpass(noise(r), 1500, 3500) * 0.08 * slow(r, 0.15, 1.0)
    elif key == "aimants":
        hum = (np.sin(2 * np.pi * 60 * t) + 0.5 * np.sin(2 * np.pi * 120 * t) + 0.25 * np.sin(2 * np.pi * 181 * t)) * 0.10 * slow(r, 0.1, 0.5, 0.5)
        x = hum + events(r, 0.6, zap, 0.6) + events(r, 0.3, drip, 0.2) + wind(r, 0.25, 300)
    elif key == "vents":
        x = wind(r, 1.5, 1300) + bandpass(noise(r), 600, 2400) * 0.25 * slow(r, 0.3, 1.0) + events(r, 0.4, chirp, 0.08)
    elif key == "ombres":
        drone = (np.sin(2 * np.pi * 55 * t) + 0.6 * np.sin(2 * np.pi * 82.5 * t)) * 0.12 * slow(r, 0.05, 0.6, 0.4)
        x = drone + wind(r, 0.45, 300) + events(r, 0.15, bell, 0.25)
    elif key == "desert":
        x = wind(r, 0.8, 600) + bandpass(noise(r), 3000, 7000) * 0.10 * slow(r, 0.12, 1.0)
    elif key == "marees":
        x = events(r, 0.32, wave_swell, 0.9) + wind(r, 0.3, 500) + events(r, 0.25, chirp, 0.05)
    elif key == "cristaux":
        x = events(r, 0.9, drip, 0.35) + events(r, 0.25, bell, 0.25) + lowpass(noise(r), 200) * 0.3
    elif key == "rouages":
        x = events(r, 0.7, clank, 0.5) + lowpass(noise(r), 150) * 0.9 + bandpass(noise(r), 3000, 6000) * 0.05 * (np.sin(2 * np.pi * 0.5 * t) > 0.6)
    elif key == "donjon":
        x = events(r, 0.6, drip, 0.4) + lowpass(noise(r), 180) * 0.5 + wind(r, 0.25, 250)
    else:
        raise SystemExit("clé inconnue : " + key)
    # raccord : fondu enchaîné de 1,5 s entre la fin et le début
    f = int(SR * 1.5)
    ramp = np.linspace(0, 1, f)
    x[:f] = x[:f] * ramp + x[-f:] * (1 - ramp)
    x = x[:N - f]
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.55
    return x


KEYS = ["foret", "brasier", "brumes", "arenes", "montagne", "aimants", "vents", "ombres", "desert", "marees", "cristaux", "rouages", "donjon"]


def write_ogg(x, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        wav = tmp.name
    with wave.open(wav, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-c:a", "libvorbis", "-q:a", "2", path], check=True)
    os.unlink(wav)


if __name__ == "__main__":
    keys = sys.argv[1:] or KEYS
    for k in keys:
        write_ogg(amb(k), os.path.join(OUT, k + ".ogg"))
        print("ambiance", k)
