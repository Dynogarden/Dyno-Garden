"""Placeholder music, composed and played by code (no samples).

    python3 tools/make_music.py            # writes godot/audio/music_<id>.wav

One looping track per garden plus the Fortune Teller's tent, the races and the
Colosseum, and short tunes for how a race went. The mood
follows the brief: breezy, jazzy garden tunes (marimba, soft keys, a
light shuffle) with each garden its own instruments and tempo, and a
brighter, heroic one for the Temple Garden. Every melody is generated
from a seed over its own chord progression, so the tunes are original.

Each track is 32 bars: a 4-bar idea, its answer, a contrasting phrase,
and the idea again, twice over, the second time with a few changes (a
countermelody, a busier beat, new phrases), so the loop doesn't feel
short. The loop is seamless (notes ringing past the end wrap round).
"""
import math
import os
import struct
import sys

import numpy as np

RATE = 22050
OUT = os.path.join(os.path.dirname(__file__), "..", "audio")

# ---- Instruments (each returns samples for one note) ----


def env_exp(n, decay):
    t = np.arange(n) / RATE
    return np.exp(-t * decay)


def attack(n, secs):
    a = np.ones(n)
    k = min(n, max(1, int(secs * RATE)))
    a[:k] = np.linspace(0, 1, k)
    return a


def release(sig, secs=0.03):
    k = min(len(sig), int(secs * RATE))
    if k > 0:
        sig[-k:] *= np.linspace(1, 0, k)
    return sig


def partials(f, n, parts, vib=0.0, vib_rate=5.0):
    """parts: (ratio, amp, decay per second)."""
    t = np.arange(n) / RATE
    ph = 2 * np.pi * f * t
    if vib:
        ph = ph + vib * np.sin(2 * np.pi * vib_rate * t) * (1 - np.exp(-t * 3))
    out = np.zeros(n)
    for ratio, amp, dec in parts:
        if f * ratio > RATE / 2.2:
            continue
        out += amp * np.sin(ph * ratio) * np.exp(-t * dec)
    return out


def marimba(f, dur):
    n = int((dur + 0.6) * RATE)
    s = partials(f, n, [(1, 1.0, 5.5), (3.93, 0.28, 22), (9.2, 0.07, 45)])
    return s * attack(n, 0.002)


def steelpan(f, dur):
    n = int((dur + 0.5) * RATE)
    s = partials(f, n, [(1, 1.0, 3.2), (2.0, 0.55, 4.5), (3.01, 0.22, 7), (4.02, 0.12, 10)], vib=0.0)
    return s * attack(n, 0.004)


def celesta(f, dur):
    n = int((dur + 1.2) * RATE)
    s = partials(f, n, [(1, 1.0, 2.4), (2.0, 0.3, 4), (3.0, 0.12, 7), (5.4, 0.06, 14)])
    return s * attack(n, 0.002)


def epiano(f, dur):
    n = int((dur + 0.35) * RATE)
    s = partials(f, n, [(1, 1.0, 1.4), (2.0, 0.25, 3.0), (7.0, 0.05, 25)])
    t = np.arange(n) / RATE
    s *= 1 + 0.12 * np.sin(2 * np.pi * 4.5 * t)   # a little tremolo
    s *= attack(n, 0.004)
    hold = int(dur * RATE)
    s[hold:] *= np.linspace(1, 0, n - hold)
    return s


_PLUCKS = {}


def pluck(f, dur, bright=0.5):
    """Karplus-Strong: a nylon guitar / harp (each pitch and length made once)."""
    key = (round(f, 2), round(dur, 2))
    if key not in _PLUCKS:
        _PLUCKS[key] = _pluck(f, dur, bright)
    return _PLUCKS[key]


def _pluck(f, dur, bright):
    n = int((dur + 0.8) * RATE)
    period = max(2, int(RATE / f))
    rng = np.random.default_rng(int(f * 100))
    buf = rng.uniform(-1, 1, period)
    out = np.zeros(n)
    damp = 0.996 if f < 300 else 0.993
    for i in range(n):
        j = i % period
        out[i] = buf[j]
        nxt = buf[(j + 1) % period]
        buf[j] = damp * ((1 - bright * 0.5) * buf[j] + bright * 0.5 * nxt)
    return out * attack(n, 0.002)


def brass(f, dur):
    n = int((dur + 0.12) * RATE)
    parts = [(k, 1.0 / k ** 1.15, 0.4 + 0.25 * k) for k in range(1, 9)]
    s = partials(f, n, parts, vib=0.012, vib_rate=5.5)
    t = np.arange(n) / RATE
    # brighter as it swells in
    s *= np.minimum(1.0, t / 0.04)
    hold = int(dur * RATE)
    s[hold:] *= np.linspace(1, 0, n - hold)
    return s * 0.6


def pad(f, dur):
    n = int((dur + 0.4) * RATE)
    t = np.arange(n) / RATE
    s = (np.sin(2 * np.pi * f * 1.003 * t) + np.sin(2 * np.pi * f * 0.997 * t)
         + 0.3 * np.sin(2 * np.pi * f * 2.0 * t))
    a = np.minimum(1.0, t / 0.35)
    hold = int(dur * RATE)
    a[hold:] *= np.linspace(1, 0, n - hold)
    return s * a * 0.4


def strings(f, dur):
    n = int((dur + 0.3) * RATE)
    t = np.arange(n) / RATE
    ph = 2 * np.pi * f * t + 0.004 * f * np.sin(2 * np.pi * 5.2 * t) / 5.2
    s = sum(np.sin(ph * k * (1 + d)) / k for k in range(1, 6) for d in (-0.002, 0.002))
    a = np.minimum(1.0, t / 0.15)
    hold = int(dur * RATE)
    a[hold:] *= np.linspace(1, 0, n - hold)
    return s * a * 0.25


def bass(f, dur):
    n = int((dur + 0.15) * RATE)
    s = partials(f, n, [(1, 1.0, 2.2), (2, 0.35, 4), (3, 0.15, 7)])
    s *= attack(n, 0.006)
    hold = int(dur * RATE)
    s[hold:] *= np.linspace(1, 0, n - hold)
    return s


def flute(f, dur):
    n = int((dur + 0.1) * RATE)
    t = np.arange(n) / RATE
    s = partials(f, n, [(1, 1.0, 0.3), (2, 0.18, 0.6), (3, 0.06, 1)], vib=0.006, vib_rate=5.0)
    breath = np.random.default_rng(int(f)).normal(0, 0.03, n)
    a = np.minimum(1.0, t / 0.05)
    hold = int(dur * RATE)
    a[hold:] *= np.linspace(1, 0, n - hold)
    return (s + breath) * a * 0.7


def _saw(f, t, parts=10, detune=0.0):
    out = np.zeros(len(t))
    for k in range(1, parts + 1):
        if f * k > RATE / 2.4:
            break
        out += np.sin(2 * np.pi * f * k * (1 + detune) * t) / k
    return out


def synth_lead(f, dur):
    """A soft, dreamy synth lead: two detuned saws, mellowed (few partials), gentle vibrato."""
    n = int((dur + 0.35) * RATE)
    t = np.arange(n) / RATE
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.0 * t) * np.minimum(1, t / 0.3)
    s = _saw(f, t * vib, 6, -0.003) + _saw(f, t * vib, 6, 0.003)
    a = np.minimum(1.0, t / 0.03)
    hold = int(dur * RATE)
    a[hold:] *= np.exp(-np.arange(n - hold) / RATE * 9)
    return s * a * 0.22


def dream_lead(f, dur):
    """A soft, glassy synth for slow dreamy melodies: a gentle swell, a
    mellow tone (sine plus a little of its octave and fifth), slow vibrato,
    and a long fade."""
    n = int((dur + 1.4) * RATE)
    t = np.arange(n) / RATE
    vib = 0.003 * np.sin(2 * np.pi * 4.2 * t) * np.minimum(1, t / 0.6)
    ph = 2 * np.pi * f * (t + vib / (2 * np.pi * 4.2))
    s = np.sin(ph) + 0.18 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph) + 0.5 * np.sin(ph * 1.004)
    a = np.minimum(1.0, t / 0.07)
    hold = int(dur * RATE)
    a[hold:] *= np.exp(-np.arange(n - hold) / RATE * 2.6)
    a[:hold] *= np.exp(-t[:hold] * 0.35)
    return s * a * 0.28


def synth_arp(f, dur):
    """A short glassy synth pluck for arpeggios."""
    n = int(0.45 * RATE)
    t = np.arange(n) / RATE
    s = (_saw(f, t, 5) * np.exp(-t * 9) + 0.5 * np.sin(2 * np.pi * f * 2 * t) * np.exp(-t * 14))
    return s * attack(n, 0.004) * 0.25


def synth_bass(f, dur):
    """A round analog-style bass: saw with few partials, quick decay."""
    n = int((dur + 0.08) * RATE)
    t = np.arange(n) / RATE
    s = _saw(f, t, 5) * np.exp(-t * 3.5)
    s *= attack(n, 0.004)
    hold = int(dur * RATE)
    s[hold:] *= np.linspace(1, 0, n - hold)
    return s * 0.8


def gated_snare(vel=1.0):
    """The 80s snare: a snap plus a short burst of 'room' cut off sharply."""
    n = int(0.32 * RATE)
    t = np.arange(n) / RATE
    room = noise(n, 9) * (t < 0.24) * 0.32 * np.exp(-t * 3)
    snap = snare(1.0)
    snap = np.pad(snap, (0, max(0, n - len(snap))))[:n]
    return (snap * 0.8 + room) * vel


INSTR = {"marimba": marimba, "steelpan": steelpan, "celesta": celesta, "epiano": epiano,
         "pluck": pluck, "brass": brass, "pad": pad, "strings": strings, "bass": bass, "flute": flute,
         "synth_lead": synth_lead, "synth_arp": synth_arp, "synth_bass": synth_bass, "dream_lead": dream_lead}

# ---- Drums ----


def noise(n, seed):
    return np.random.default_rng(seed).uniform(-1, 1, n)


def kick(vel=1.0):
    n = int(0.3 * RATE)
    t = np.arange(n) / RATE
    f = 45 + 80 * np.exp(-t * 30)
    ph = 2 * np.pi * np.cumsum(f) / RATE
    return np.sin(ph) * np.exp(-t * 11) * vel


def snare(vel=1.0, seed=1):
    n = int(0.22 * RATE)
    t = np.arange(n) / RATE
    nz = noise(n, seed)
    nz = nz - np.concatenate([[0], nz[:-1]]) * 0.6
    return (nz * np.exp(-t * 18) * 0.6 + np.sin(2 * np.pi * 190 * t) * np.exp(-t * 25) * 0.5) * vel


def hat(vel=1.0, seed=2, open_=False):
    n = int((0.25 if open_ else 0.05) * RATE)
    t = np.arange(n) / RATE
    nz = noise(n, seed)
    nz = nz - np.concatenate([[0], nz[:-1]])   # thin and high
    return nz * np.exp(-t * (12 if open_ else 70)) * 0.25 * vel


def shaker(vel=1.0, seed=3):
    n = int(0.09 * RATE)
    t = np.arange(n) / RATE
    nz = noise(n, seed)
    nz = nz - np.concatenate([[0], nz[:-1]])
    e = np.minimum(1, t / 0.02) * np.exp(-t * 45)
    return nz * e * 0.22 * vel


def rim(vel=1.0):
    n = int(0.06 * RATE)
    t = np.arange(n) / RATE
    return (np.sin(2 * np.pi * 1700 * t) * 0.5 + np.sin(2 * np.pi * 820 * t)) * np.exp(-t * 80) * 0.35 * vel


def conga(vel=1.0, high=False):
    n = int(0.3 * RATE)
    t = np.arange(n) / RATE
    f0 = 330 if high else 220
    f = f0 * (1 + 0.25 * np.exp(-t * 40))
    ph = 2 * np.pi * np.cumsum(f) / RATE
    return np.sin(ph) * np.exp(-t * 14) * 0.55 * vel


def sleigh(vel=1.0, seed=4):
    n = int(0.2 * RATE)
    t = np.arange(n) / RATE
    s = sum(np.sin(2 * np.pi * f * t) for f in (5200, 6300, 7400, 8100)) * 0.25
    return (s + 0.3 * noise(n, seed)) * np.exp(-t * 22) * 0.18 * vel


def tubular_bell(f, vel=1.0):
    n = int(3.0 * RATE)
    s = partials(f, n, [(0.5, 0.4, 1.0), (1, 0.7, 1.4), (1.19, 0.35, 2.4), (1.5, 0.3, 2.8),
                        (2.0, 0.4, 3.2), (2.76, 0.2, 5.0)])
    return s * attack(n, 0.002) * 0.5 * vel


# ---- Theory ----

NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6,
        "G": 7, "G#": 8, "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
QUAL = {"maj7": [0, 4, 7, 11], "m7": [0, 3, 7, 10], "7": [0, 4, 7, 10], "": [0, 4, 7], "m": [0, 3, 7],
        "sus": [0, 5, 7, 10], "m7b5": [0, 3, 6, 10], "6": [0, 4, 7, 9], "add9": [0, 4, 7, 14]}
MAJOR = [0, 2, 4, 5, 7, 9, 11]
MINOR = [0, 2, 3, 5, 7, 8, 10]


def chord(name):
    root = name[:2] if len(name) > 1 and name[1] in "#b" else name[:1]
    return NOTE[root], QUAL[name[len(root):]]


def mfreq(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def pcs_of(ch):
    r, q = chord(ch)
    return sorted({(r + i) % 12 for i in q})


def scale_for(key_pc, mode, ch):
    """The key's scale, bent to fit the chord (E7 in A minor brings G#)."""
    sc = {(key_pc + i) % 12 for i in (MAJOR if mode == "major" else MINOR)}
    ct = set(pcs_of(ch))
    for c in ct:
        for d in (-1, 1):
            if (c + d) % 12 in sc and (c + d) % 12 not in ct:
                sc.discard((c + d) % 12)
        sc.add(c)
    return sorted(sc)


def snap(m, allowed):
    best = None
    for d in range(0, 7):
        for s in (d, -d):
            if (m + s) % 12 in allowed:
                return m + s
    return m


# ---- Composing ----

RHYTHMS4 = [[2, 2, 2, 2], [3, 1, 2, 2], [1, 1, 2, 2, 2], [2, 1, 1, 4], [3, 3, 2], [2, 2, 1, 3],
            [-2, 2, 2, 2], [2, -1, 1, 2, 2], [1, 1, 1, 1, 4], [4, 2, 2], [3, 1, -2, 2]]
ENDS4 = [[2, 2, 4], [4, 4], [2, 6], [3, 5], [-2, 2, 4]]
RHYTHMS3 = [[2, 2, 2], [3, 1, 2], [1, 1, 2, 2], [2, 4], [4, 2], [-2, 2, 2]]
ENDS3 = [[6], [2, 4], [4, 2]]


class Composer:
    def __init__(self, spec):
        self.s = spec
        self.rng = np.random.default_rng(spec["seed"])
        self.key = NOTE[spec["key"]]
        self.beats = spec.get("beats", 4)
        self.eighths = self.beats * 2

    def phrase(self, chords, center, end_on_tonic=False):
        """A 4-bar melody over 4 chords: list of (bar, start eighth, length eighths, midi)."""
        rng = self.rng
        notes = []
        m = center
        R = self.s.get("rhythms") or (RHYTHMS4 if self.beats == 4 else RHYTHMS3)
        E = self.s.get("ends") or (ENDS4 if self.beats == 4 else ENDS3)
        for b, ch in enumerate(chords):
            rhythm = list(E[rng.integers(len(E))] if b == 3 else R[rng.integers(len(R))])
            pos = 0
            for L in rhythm:
                if L < 0:
                    pos += -L
                    continue
                strong = pos % 4 == 0 if self.beats == 4 else pos % 2 == 0
                step = rng.choice([-2, -1, -1, 1, 1, 2, 0, 3, -3, 4, -4],
                                  p=[.14, .17, .1, .17, .1, .14, .04, .05, .05, .02, .02])
                m += int(step) * 2   # (about a scale step each; fit() snaps it into the scale)
                m = int(np.clip(m, center - 7, center + 9))
                if m > center + 6 and rng.random() < 0.5:
                    m -= 3
                if m < center - 5 and rng.random() < 0.5:
                    m += 3
                notes.append([b, pos, L, m, strong])
                pos += L
        if end_on_tonic:
            notes[-1][3] = self.nearest_tonic(notes[-1][3])
        return notes

    def nearest_tonic(self, m):
        k = self.key
        cands = [m + d for d in range(-6, 7) if (m + d) % 12 == k]
        return min(cands, key=lambda x: abs(x - m))

    def fit(self, phrase, chords, shift=0, vary=0.0):
        """Fits a phrase to (other) chords: chord tones on strong beats,
        scale tones elsewhere. vary: chance to nudge a note."""
        out = []
        for b, pos, L, m, strong in phrase:
            ch = chords[b]
            m2 = m + shift
            if vary and self.rng.random() < vary:
                m2 += int(self.rng.choice([-2, -1, 1, 2]))
            allowed = pcs_of(ch) if strong else scale_for(self.key, self.s["mode"], ch)
            out.append((b, pos, L, snap(m2, allowed), strong))
        return out


def render(spec):
    c = Composer(spec)
    beats = c.beats
    bpm = spec["bpm"]
    beat = 60.0 / bpm
    swing = spec.get("swing", 0.5)
    prog = spec["prog"]                # 8 chords, one per bar
    bars = 32
    total = int(bars * beats * beat * RATE)
    mix = np.zeros(total + int(4 * RATE))
    rng = np.random.default_rng(spec["seed"] + 99)

    def eighth_time(bar, e):
        """Seconds from the start for eighth e of bar (with swing)."""
        b, half = divmod(e, 2)
        t = (bar * beats + b) * beat
        return t + (beat * swing if half else 0.0)

    def add(sig, t, gain):
        i = int(t * RATE)
        mix[i:i + len(sig)] += sig[: len(mix) - i] * gain

    def dur_of(bar, e, L):
        return max(0.05, eighth_time(bar, e + L) - eighth_time(bar, e) - 0.02) if e + L <= c.eighths \
            else L * beat / 2

    # Melody: chorus 1 = a a' b a'', chorus 2 = b' c a a''' (new phrases, a countermelody).
    P1, P2 = prog[:4], prog[4:]
    center = spec["center"]
    a = c.phrase(P1, center)
    b = c.phrase(P1, center + 4)
    cc = c.phrase(P2, center + 2)
    plan = [(a, P1, 0, 0.0), (a, P2, 0, 0.15), (b, P1, 0, 0.0), (c.fit(a, P2), P2, 0, 0.1),
            (b, P1, 0, 0.2), (cc, P2, 0, 0.0), (a, P1, 0, 0.1), (a, P2, 0, 0.25)]
    lead = INSTR[spec["lead"]]
    counter = INSTR[spec.get("counter", spec["lead"])]
    for i, (ph, chords, shift, vary) in enumerate(plan):
        notes = c.fit(ph, chords, shift, vary)
        if i in (3, 7):   # ends of each 16 bars: land home
            b_, pos, L, m, st = notes[-1]
            notes[-1] = (b_, pos, L, c.nearest_tonic(m), st)
        for b_, pos, L, m, st in notes:
            bar = i * 4 + b_
            t = eighth_time(bar, pos)
            vel = (1.0 if st else 0.8) * rng.uniform(0.9, 1.05)
            sig = lead(mfreq(m), dur_of(bar, pos, L))
            add(sig, t + rng.uniform(0, 0.006), spec["lead_gain"] * vel)
            for d, g in spec.get("echo", []):   # (soft repeats, like a big room)
                add(sig, t + d * beat, spec["lead_gain"] * vel * g)
            # The second time round a countermelody joins, a third or sixth below.
            if i >= 4 and spec.get("counter_gain", 0) and st:
                low = snap(m - (3 if rng.random() < 0.6 else 8), pcs_of(chords[b_]))
                add(counter(mfreq(low), dur_of(bar, pos, L) * 1.5), t + 0.01, spec["counter_gain"] * vel)

    # Chords and bass, every bar.
    comp = INSTR[spec["comp"]]
    for bar in range(bars):
        ch = prog[bar % 8]
        nxt = prog[(bar + 1) % 8]
        r, q = chord(ch)
        root = 36 + r if r >= 4 else 48 + r   # the bass root, E2 up to D#3
        voicing = [snap(spec["comp_center"] + i, pcs_of(ch)) for i in (-5, -1, 3, 7)]
        voicing = sorted(set(voicing))
        later = bar >= 16
        for e, L, g in spec["comp_rhythm"](bar, later, beats):
            for k, m in enumerate(voicing):
                add(comp(mfreq(m), dur_of(bar, e, L)), eighth_time(bar, e) + k * spec.get("strum", 0.0),
                    spec["comp_gain"] * g)
        # Bass: root on 1, fifth halfway, a walk-up note into the next chord.
        nr, _ = chord(nxt)
        nroot = 36 + nr if nr >= 4 else 48 + nr
        bn = spec["bass_line"](root, nroot, q, bar, later, beats)
        for e, L, m in bn:
            add(INSTR[spec.get("bass_instr", "bass")](mfreq(m), dur_of(bar, e, L)), eighth_time(bar, e), spec["bass_gain"])
        if spec.get("pad_gain"):
            for m in voicing[:3]:
                add(pad(mfreq(m + 12), beats * beat), bar * beats * beat, spec["pad_gain"])

    # Drums.
    for bar in range(bars):
        later = bar >= 16
        fill = bar % 8 == 7
        for e, kind, g in spec["drums"](bar, later, fill, beats):
            t = eighth_time(bar, e)
            add(DRUMS[kind](), t, g * spec.get("drum_gain", 1.0))

    for t, m, g in spec.get("bells", []):
        add(tubular_bell(mfreq(m)), t * beat * beats, g)

    # Wrap the tail round to the start (a seamless loop), then soften peaks.
    tail = mix[total:]
    mix = mix[:total].copy()
    mix[: len(tail)] += tail
    mix /= max(1e-6, np.percentile(np.abs(mix), 99.7)) * 1.25
    mix = np.tanh(mix * 1.1) * 0.82
    return mix


DRUMS = {"kick": kick, "snare": lambda: snare(), "softsnare": lambda: snare(0.45), "hat": lambda: hat(),
         "softhat": lambda: hat(0.5), "openhat": lambda: hat(0.8, open_=True), "shaker": lambda: shaker(),
         "softshaker": lambda: shaker(0.55), "rim": lambda: rim(), "conga": lambda: conga(),
         "congahi": lambda: conga(0.9, True), "sleigh": lambda: sleigh(), "softkick": lambda: kick(0.6),
         "gated": lambda: gated_snare(0.75)}

# ---- The tracks ----


def comp_shuffle(bar, later, beats):
    """Laid-back stabs: on 1, the and of 2, and 4 (busier the second time)."""
    hits = [(0, 2, 1.0), (3, 1, 0.7), (6, 2, 0.8)]
    if later and bar % 2:
        hits.append((5, 1, 0.5))
    return hits


def bass_walk(root, nroot, q, bar, later, beats):
    fifth = root + 7
    third = root + q[1]
    out = [(0, 3, root), (3, 1, root), (4, 2, fifth if not later else third)]
    approach = nroot - 1 if nroot > root else nroot + 1
    out.append((6, 2, approach if bar % 2 else fifth))
    return out


def drums_shuffle(bar, later, fill, beats):
    d = [(0, "kick", 0.9), (4, "kick", 0.7), (2, "rim", 0.6), (6, "rim", 0.6)]
    d += [(e, "softshaker" if e % 2 else "shaker", 0.8) for e in range(8)]
    if later:
        d.append((7, "kick", 0.4))
    if fill:
        d += [(5, "rim", 0.5), (7, "rim", 0.7)]
    return d


def comp_bossa(bar, later, beats):
    """Guitar: a bossa / calypso pattern."""
    pat = [(0, 2, 1.0), (3, 1, 0.7), (5, 1, 0.75), (6, 2, 0.8)] if bar % 2 == 0 else \
          [(1, 2, 0.8), (3, 1, 0.7), (4, 2, 0.9), (7, 1, 0.6)]
    return pat


def bass_bossa(root, nroot, q, bar, later, beats):
    return [(0, 3, root), (3, 1, root + 7), (4, 3, root + 7 if bar % 2 else root + 12), (7, 1, root + 7)]


def drums_beach(bar, later, fill, beats):
    d = [(0, "kick", 0.8), (3, "softkick", 0.6), (4, "kick", 0.8), (7, "softkick", 0.5)]
    d += [(e, "shaker", 0.7 if e % 2 else 0.9) for e in range(8)]
    d += [(2, "conga", 0.8), (3, "congahi", 0.6), (6, "conga", 0.7), (7, "congahi", 0.7)]
    if later:
        d += [(1, "rim", 0.4), (5, "rim", 0.4)]
    if fill:
        d += [(5, "congahi", 0.8), (6, "congahi", 0.8)]
    return d


def comp_waltz(bar, later, beats):
    return [(0, 2, 0.8), (2, 2, 0.5), (4, 2, 0.5)]


def bass_waltz(root, nroot, q, bar, later, beats):
    return [(0, 6, root)] if not later else [(0, 4, root), (4, 2, root + 7)]


def drums_frost(bar, later, fill, beats):
    d = [(0, "softkick", 0.6)]
    d += [(e, "sleigh", 0.7 if e % 2 else 1.0) for e in (0, 2, 4)]
    if later:
        d += [(e, "sleigh", 0.5) for e in (1, 3, 5)]
    if fill:
        d += [(4, "softsnare", 0.5), (5, "softsnare", 0.6)]
    return d


def comp_march(bar, later, beats):
    return [(0, 3, 1.0), (3, 1, 0.6), (4, 2, 0.8), (6, 2, 0.7)] if not later else \
           [(0, 2, 1.0), (2, 2, 0.6), (4, 2, 0.8), (6, 1, 0.6), (7, 1, 0.7)]


def bass_drive(root, nroot, q, bar, later, beats):
    out = [(e, 1, root if e % 4 != 3 else root + 7) for e in range(8)]
    out[-1] = (7, 1, nroot - 1 if nroot > root else root + 7)
    return out


def drums_hero(bar, later, fill, beats):
    d = [(0, "kick", 1.0), (3, "kick", 0.6), (4, "kick", 0.9), (2, "snare", 0.8), (6, "snare", 0.85)]
    d += [(e, "hat", 0.8 if e % 2 == 0 else 0.55) for e in range(8)]
    if later:
        d.append((7, "openhat", 0.6))
    if fill:
        d += [(5, "snare", 0.5), (6, "snare", 0.8), (7, "snare", 0.95)]
    return d


def comp_harp(bar, later, beats):
    return [(e, 1, 0.5 + 0.1 * (e == 0)) for e in range(6)]


def bass_slow(root, nroot, q, bar, later, beats):
    return [(0, 6, root)]


def drums_tent(bar, later, fill, beats):
    d = [(0, "softkick", 0.5), (3, "congahi", 0.35)]
    if later:
        d += [(e, "softshaker", 0.5) for e in (1, 2, 4, 5)]
    return d


def comp_calm(bar, later, beats):
    """Soft electric-piano chords held long: twice a bar, a little busier later."""
    return [(0, 4, 0.9), (4, 4, 0.65)] if not later else [(0, 3, 0.9), (3, 2, 0.55), (6, 2, 0.65)]


def bass_calm(root, nroot, q, bar, later, beats):
    """A round, unhurried bass: the root, its fifth, and (later) up an octave."""
    return [(0, 3, root), (3, 3, root + 7), (6, 2, root + 12 if later else root)]


def drums_calm(bar, later, fill, beats):
    """Barely there: a soft kick, a rim tap on 2 and 4, a quiet shaker the second time round."""
    d = [(0, "softkick", 0.6), (5, "softkick", 0.35), (2, "rim", 0.25), (6, "rim", 0.25)]
    if later:
        d += [(e, "softshaker", 0.32 if e % 2 else 0.22) for e in range(8)]
    return d


def comp_race(bar, later, beats):
    """Off-beat stabs, one after every step of the bass; busier later."""
    return [(2, 1, 1.0), (6, 1, 0.95)] if not later else [(2, 1, 1.0), (6, 1, 0.9), (7, 1, 0.55)]


def bass_race(root, nroot, q, bar, later, beats):
    """Oom-pah: the root and its fifth, with a run up into every other bar."""
    low = root + 7 if root + 7 < 50 else root - 5
    if bar % 2:
        return [(0, 2, root), (4, 1, low), (5, 1, low + 2), (6, 1, nroot - 2 if nroot > root else nroot + 2), (7, 1, nroot - 1 if nroot > root else nroot + 1)]
    return [(0, 2, root), (4, 2, low)]


def drums_race(bar, later, fill, beats):
    d = [(0, "kick", 1.0), (4, "kick", 0.95), (2, "snare", 0.62), (6, "snare", 0.68)]
    d += [(e, "hat", 0.55) for e in (1, 3, 5, 7)] + [(e, "shaker", 0.4) for e in range(8)]
    if later:
        d += [(3, "congahi", 0.4), (5, "conga", 0.45), (7, "congahi", 0.35)]
    if fill:
        d += [(e, "snare", 0.35 + 0.09 * e) for e in range(3, 8)]
    return d


def comp_arena(bar, later, beats):
    return [(0, 3, 1.0), (3, 3, 0.8), (6, 2, 0.9)]


def bass_arena(root, nroot, q, bar, later, beats):
    return [(0, 1, root), (1, 1, root), (3, 1, root), (4, 1, root + 12), (6, 1, root + 7), (7, 1, root + 10 if 10 in q else root + 7)]


def drums_arena(bar, later, fill, beats):
    """Big drums, like a crowd stamping: boom, boom-boom, clack."""
    d = [(0, "kick", 1.1), (3, "kick", 0.9), (4, "kick", 1.0), (0, "conga", 0.9), (3, "conga", 0.7), (4, "congahi", 0.6), (6, "gated", 0.8)]
    d += [(e, "rim", 0.35) for e in (1, 2, 5, 7)]
    if later:
        d += [(2, "gated", 0.55), (7, "conga", 0.7)] + [(e, "softhat", 0.5) for e in range(8)]
    if fill:
        d += [(e, "conga" if e % 2 else "congahi", 0.6 + 0.06 * e) for e in range(8)]
    return d


TRACKS = {
    # Raceway island: a quick, bouncing two-step. Two beats (0.6 s) are one swim
    # stroke (Tune.RACE_SKILL.BEAT_S), so keep the tempo and that together.
    "race": {"seed": 118, "key": "D", "mode": "major", "bpm": 200, "swing": 0.5,
             "prog": ["D", "G", "Bm7", "A7", "D", "Em7", "G", "A7"],
             "rhythms": [[2, 2, 4], [4, 2, 2], [2, 2, 2, 2], [3, 3, 2], [4, 4], [2, 4, 2], [-2, 2, 4], [6, 2]],
             "ends": [[8], [4, 4], [6, 2]],
             "lead": "steelpan", "lead_gain": 0.44, "center": 74, "counter": "brass", "counter_gain": 0.2,
             "comp": "epiano", "comp_gain": 0.13, "comp_center": 64, "comp_rhythm": comp_race,
             "bass_line": bass_race, "bass_gain": 0.5, "drums": drums_race, "drum_gain": 0.72},
    # The Colosseum: stamping drums and low brass, a bit grand, a bit silly.
    "colosseum": {"seed": 140, "key": "E", "mode": "minor", "bpm": 126, "swing": 0.5,
                  "prog": ["Em", "C", "D", "Em", "Am", "C", "Bm7", "D"],
                  "rhythms": [[3, 3, 2], [2, 2, 4], [4, 2, 2], [1, 1, 2, 4], [3, 1, 4], [-2, 2, 2, 2]],
                  "lead": "brass", "lead_gain": 0.42, "center": 67, "counter": "strings", "counter_gain": 0.18,
                  "comp": "strings", "comp_gain": 0.11, "comp_center": 59, "comp_rhythm": comp_arena,
                  "bass_line": bass_arena, "bass_gain": 0.5, "drums": drums_arena, "drum_gain": 0.85},
    # Lazy, sunny and jazzy: marimba over soft electric piano, a swung shuffle.
    "orchard": {"seed": 11, "key": "F", "mode": "major", "bpm": 102, "swing": 0.62,
                "prog": ["Fmaj7", "Dm7", "Gm7", "C7", "Am7", "D7", "Gm7", "Csus"],
                "lead": "marimba", "lead_gain": 0.5, "center": 72, "counter": "flute", "counter_gain": 0.14,
                "comp": "epiano", "comp_gain": 0.11, "comp_center": 62, "comp_rhythm": comp_shuffle,
                "bass_line": bass_walk, "bass_gain": 0.45, "drums": drums_shuffle, "drum_gain": 0.8},
    # Steel drums, nylon guitar and congas.
    "beach": {"seed": 23, "key": "G", "mode": "major", "bpm": 110, "swing": 0.52,
              "prog": ["Gmaj7", "Em7", "Am7", "D7", "Bm7", "E7", "Am7", "D7"],
              "lead": "steelpan", "lead_gain": 0.42, "center": 74, "counter": "marimba", "counter_gain": 0.2,
              "comp": "pluck", "comp_gain": 0.16, "comp_center": 60, "comp_rhythm": comp_bossa, "strum": 0.012,
              "bass_line": bass_bossa, "bass_gain": 0.45, "drums": drums_beach, "drum_gain": 0.8},
    # A gentle music-box waltz: celesta, a soft pad and sleigh bells.
    "frost": {"seed": 37, "key": "D", "mode": "major", "bpm": 132, "swing": 0.5, "beats": 3,
              "prog": ["Dmaj7", "Bm7", "Gmaj7", "A7", "F#m7", "Bm7", "Em7", "A7"],
              "lead": "celesta", "lead_gain": 0.45, "center": 79, "counter": "flute", "counter_gain": 0.13,
              "comp": "epiano", "comp_gain": 0.07, "comp_center": 62, "comp_rhythm": comp_waltz,
              "bass_line": bass_waltz, "bass_gain": 0.35, "pad_gain": 0.05, "drums": drums_frost, "drum_gain": 0.7},
    # Bright and heroic: brass over strings, a marching beat, the temple bell.
    "hero": {"seed": 51, "key": "C", "mode": "major", "bpm": 124, "swing": 0.5,
             "prog": ["C", "Bb", "F", "G", "Am", "F", "Dm7", "G7"],
             "lead": "brass", "lead_gain": 0.42, "center": 72, "counter": "strings", "counter_gain": 0.16,
             "comp": "strings", "comp_gain": 0.1, "comp_center": 62, "comp_rhythm": comp_march,
             "bass_line": bass_drive, "bass_gain": 0.4, "drums": drums_hero, "drum_gain": 0.75,
             "bells": [(0, 60, 0.35), (16, 60, 0.35)]},
    # Neon Night: slow and dreamy, a calm night-time lounge feel. Long,
    # sparse melody notes on a soft glassy synth with gentle echoes, jazzy
    # major-7 chords on electric piano and a warm pad, a round bass, and
    # barely-there drums.
    "neon": {"seed": 91, "key": "C", "mode": "major", "bpm": 72, "swing": 0.56,
             "prog": ["Fmaj7", "Em7", "Dm7", "Cmaj7", "Bbmaj7", "Am7", "Dm7", "Gsus"],
             "rhythms": [[4, 4], [6, 2], [2, 6], [8], [-2, 6], [3, 5], [4, 2, 2], [-4, 4]],
             "ends": [[8], [4, 4], [-2, 6]],
             "lead": "dream_lead", "lead_gain": 0.42, "center": 69, "counter": "celesta", "counter_gain": 0.1,
             "echo": [(0.75, 0.3), (1.5, 0.14)],
             "comp": "epiano", "comp_gain": 0.09, "comp_center": 62, "comp_rhythm": comp_calm,
             "bass_line": bass_calm, "bass_gain": 0.36, "pad_gain": 0.1,
             "drums": drums_calm, "drum_gain": 0.7},
    # The Fortune Teller's tent: a mysterious minor waltz on harp and celesta.
    "fortune": {"seed": 67, "key": "A", "mode": "minor", "bpm": 96, "swing": 0.5, "beats": 3,
                "prog": ["Am", "Fmaj7", "Dm7", "E7", "Am", "Dm7", "Bm7b5", "E7"],
                "lead": "celesta", "lead_gain": 0.42, "center": 76, "counter": "flute", "counter_gain": 0.15,
                "comp": "pluck", "comp_gain": 0.12, "comp_center": 60, "comp_rhythm": comp_harp,
                "bass_line": bass_slow, "bass_gain": 0.3, "pad_gain": 0.06, "drums": drums_tent, "drum_gain": 0.8},
}


# ---- Dino Storage: the parking garage ----
# Smooth, funky waiting-for-you-to-pick music: a chopped-up drum break, a
# popping bass, electric piano and a glassy lead with echoes, all ringing off
# concrete. Written out by hand on a grid of 16ths (the garden tracks
# above are made up by the Composer), and just as seamless a loop.
GARAGE_BPM = 112
GARAGE_CHORDS = [(41, [56, 60, 63, 67]), (37, [56, 60, 63, 65]), (34, [56, 60, 61, 65]), (36, [55, 58, 61, 64])]   # Fm9, Dbmaj9, Bbm9, C7b9: bass, then what the piano plays
# The tune: four bars of [16th, how long, note], and an answer to it.
GARAGE_TUNE = [[(2, 2, 72), (4, 3, 75), (8, 5, 77), (14, 2, 75)], [(0, 4, 72), (6, 2, 70), (8, 6, 68)],
               [(2, 2, 70), (4, 3, 73), (8, 3, 75), (11, 2, 77), (14, 2, 80)], [(0, 6, 79), (8, 3, 76), (12, 4, 73)]]
GARAGE_ANSWER = [[(0, 6, 72), (10, 2, 75), (12, 4, 79)], [(0, 3, 77), (3, 3, 75), (6, 6, 72)],
                 [(2, 2, 73), (4, 2, 72), (6, 5, 68), (12, 4, 70)], [(0, 4, 67), (6, 2, 70), (8, 7, 72)]]


def pop_bass(f, dur):
    """A slapped bass: a bright pluck that closes down to a round note."""
    n = int((dur + 0.06) * RATE)
    t = np.arange(n) / RATE
    s = sum(np.sin(2 * np.pi * f * k * t) / k * np.exp(-t * (1.5 + 3.2 * (k - 1))) for k in range(1, 11))
    s = np.tanh(s * 1.3) * attack(n, 0.003)
    s[: int(0.006 * RATE)] += noise(int(0.006 * RATE), 7) * 0.12
    return release(s, 0.05) * 0.6


def chick(f, dur):
    """A muted clavinet scratch, quacking a little."""
    n = int((dur + 0.02) * RATE)
    t = np.arange(n) / RATE
    q = 900 + 1500 * np.exp(-t * 22)
    s = sum(np.sin(2 * np.pi * f * k * t) * np.exp(-((f * k - q) / 700) ** 2) for k in range(1, 14))
    return release(s * np.exp(-t * 26) * attack(n, 0.002), 0.01) * 0.5


def render_garage():
    s16 = 60.0 / GARAGE_BPM / 4
    bars = 32
    total = int(bars * 16 * s16 * RATE)
    dry, wet = np.zeros(total), np.zeros(total)   # (wet: how much of each goes to the echoing concrete)
    rng = np.random.default_rng(8)

    def add(sig, bar, step, gain, ring=0.2):
        late = 0.055 * s16 * 4 if step % 2 else 0.0   # (a touch of swing on the off 16ths)
        i = (int((bar * 16 + step) * s16 * RATE + late * RATE)) % total
        idx = (i + np.arange(len(sig))) % total       # (rings on past the end into the start)
        np.add.at(dry, idx, sig * gain)
        np.add.at(wet, idx, sig * gain * ring)

    for bar in range(bars):
        root, voicing = GARAGE_CHORDS[bar % 4]
        part = bar // 8             # 0: just the groove, 1: the tune, 2: the answer, 3: both
        turn = bar % 8 == 7         # the drums turn round at the end of each eight
        # Drums: a chopped break. The first two bars start with only the hats and kick.
        for st in ([0, 7, 10] if bar % 2 == 0 else [0, 3, 10, 13]):
            add(kick(1.0), bar, st, 0.62, 0.05)
        for st in (4, 12):
            add(snare(0.85), bar, st, 0.42 if bar >= 2 else 0.2, 0.55)
        for st in ((7, 9, 15) if bar % 2 else (9, 14)):   # quiet little ghost notes
            add(snare(0.4, seed=5), bar, st, 0.13, 0.4)
        if turn:
            for k, st in enumerate((10, 11, 13, 14, 15)):
                add(snare(0.6, seed=6), bar, st, 0.16 + 0.05 * k, 0.5)
        for st in range(16):
            if st % 2 == 0 or part in (1, 3):
                add(hat(0.8), bar, st, (0.16 if st % 4 == 2 else 0.1) * (1.0 if st % 2 == 0 else 0.5) * rng.uniform(0.8, 1.1), 0.15)
        add(hat(0.7, open_=True), bar, 14, 0.12, 0.3)
        # Bass: busy, with pops up the octave.
        low = root if root >= 36 else root + 12 * (root < 33)
        line = [(0, 3, low), (3, 1, low + 12), (6, 2, low + 10), (8, 2, low), (11, 1, low + 12), (12, 2, low + 7), (14, 2, GARAGE_CHORDS[(bar + 1) % 4][0] + (1 if bar % 2 else -1))] \
            if bar % 2 == 0 else [(0, 3, low), (3, 2, low + 7), (6, 1, low + 12), (7, 1, low + 10), (10, 2, low), (13, 1, low + 12), (14, 2, GARAGE_CHORDS[(bar + 1) % 4][0] - 1)]
        for st, L, m in line:
            add(pop_bass(mfreq(m), L * s16 * 0.9), bar, st, 0.5, 0.06)
        # Electric piano: a held chord, then a stab off the beat.
        for st, L, g in ([(0, 6, 1.0), (7, 2, 0.6), (10, 5, 0.8)] if bar % 2 == 0 else [(0, 3, 0.9), (3, 8, 0.85), (14, 2, 0.5)]):
            for k, m in enumerate(voicing):
                add(epiano(mfreq(m), L * s16), bar, st + k * 0.05, 0.115 * g, 0.4)
        for m in voicing[1:]:   # a warm haze behind it all
            add(pad(mfreq(m), 16 * s16), bar, 0, 0.035, 0.6)
        if part >= 1:   # scratches
            for st in (2, 5, 6, 9, 13, 15):
                add(chick(mfreq(voicing[2]), s16 * 0.6), bar, st, 0.10 if st % 2 else 0.14, 0.3)
        tune = {1: GARAGE_TUNE, 2: GARAGE_ANSWER, 3: GARAGE_TUNE}.get(part)
        if tune:
            for st, L, m in tune[bar % 4]:
                sig = dream_lead(mfreq(m), L * s16)
                add(sig, bar, st, 0.30, 0.5)
                add(sig, bar, st + 3, 0.10, 0.8)   # (echoes, three 16ths apart)
                add(sig, bar, st + 6, 0.045, 1.0)
        if part == 3:
            for st, L, m in GARAGE_ANSWER[bar % 4]:
                add(celesta(mfreq(m + 12), L * s16), bar, st, 0.07, 0.9)

    # The concrete: two seconds of soft, darkening echo, wrapped round the loop.
    n = int(2.2 * RATE)
    t = np.arange(n) / RATE
    room = np.random.default_rng(3).standard_normal(n) * np.exp(-t * 2.9)
    room = np.convolve(room, np.ones(5) / 5, "same")
    room = np.concatenate([np.zeros(int(0.03 * RATE)), room])
    room /= np.sqrt((room ** 2).sum())
    ring = np.fft.irfft(np.fft.rfft(wet) * np.fft.rfft(room, total), total)
    mix = dry + ring * 0.85
    mix /= max(1e-6, np.percentile(np.abs(mix), 99.7)) * 1.25
    return np.tanh(mix * 1.1) * 0.82


def write_wav(path, samples, loop=True):
    """16-bit mono WAV with a 'smpl' loop chunk (Godot loops it on import)."""
    data = (np.clip(samples, -1, 1) * 32000).astype("<i2").tobytes()
    n = len(samples)
    fmt = struct.pack("<HHIIHH", 1, 1, RATE, RATE * 2, 2, 16)
    smpl = struct.pack("<9I", 0, 0, int(1e9 / RATE), 60, 0, 0, 0, 1, 0) + struct.pack("<6I", 0, 0, 0, n - 1, 0, 0)
    body = b"WAVE" + b"fmt " + struct.pack("<I", len(fmt)) + fmt + (b"smpl" + struct.pack("<I", len(smpl)) + smpl if loop else b"") \
        + b"data" + struct.pack("<I", len(data)) + data
    with open(path, "wb") as fh:
        fh.write(b"RIFF" + struct.pack("<I", len(body)) + body)


# Short tunes for the end of a race or a bout (Music.sting): notes as
# [beat, beats long, [midi notes]], at 100 beats a minute.
STINGS = {
    "win": [(0, .25, [62, 66]), (.25, .25, [62, 66]), (.5, .25, [62, 66]), (.75, .75, [67, 71]), (1.5, .5, [69, 73]), (2, 2.4, [74, 78, 81, 62])],
    "well_done": [(0, .3, [62, 66]), (.35, .3, [66, 69]), (.7, .3, [69, 73]), (1.05, 1.6, [74, 78, 66])],
    # A birthday tune of our own (not the famous one).
    "birthday": [(0, .7, [67, 64]), (.75, .25, [69]), (1, .9, [71, 67]), (2, .9, [74, 71]), (3, .7, [72, 69]), (3.75, .25, [71]), (4, .9, [69, 66]), (5, .9, [74, 66]),
                 (6, .45, [71, 67]), (6.5, .45, [72, 69]), (7, .45, [74, 71]), (7.5, .45, [76, 72]), (8, 1.8, [79, 74, 71, 67])],
    "next_time": [(0, .45, [69, 66]), (.5, .45, [67, 64]), (1, .45, [66, 62]), (1.5, .4, [64, 61]), (2, 1.6, [62, 57, 66])],
}


def sting(tid):
    notes = STINGS[tid]
    beat = 0.6
    end = max(b + d for b, d, _ in notes) * beat + 1.2
    mix = np.zeros(int(end * RATE))
    for b, d, ms in notes:
        for k, m in enumerate(ms):
            for name, g in ((("brass", .5), ("steelpan", .3)) if tid not in ("next_time", "birthday") else (("marimba", .6), ("flute", .22))):
                s = INSTR[name](mfreq(m), d * beat)
                i = int(b * beat * RATE)
                mix[i:i + len(s)] += s[:len(mix) - i] * g / (1 + .35 * k)
    if tid == "win":
        for b in (0, .25, .5, .75, 2):
            for s, g in ((kick(), .6), (snare(.6), .4)):
                i = int(b * beat * RATE)
                mix[i:i + len(s)] += s[:len(mix) - i] * g
    mix *= np.minimum(1, np.linspace(6, 0, len(mix)))
    return np.tanh(mix / max(1e-6, np.abs(mix).max()) * 1.15) * .8


def main():
    os.makedirs(OUT, exist_ok=True)
    only = sys.argv[1:] or list(TRACKS) + list(STINGS) + ["garage"]
    for tid in [t for t in only if t in STINGS]:
        write_wav(os.path.join(OUT, "sting_%s.wav" % tid), sting(tid), loop=False)
        print("wrote sting", tid)
    only = [t for t in only if t in TRACKS or t == "garage"]
    for tid in only:
        s = render_garage() if tid == "garage" else render(TRACKS[tid])
        path = os.path.join(OUT, "music_%s.wav" % tid)
        write_wav(path, s)
        print("wrote %s (%.0f s)" % (path, len(s) / RATE))


if __name__ == "__main__":
    main()
