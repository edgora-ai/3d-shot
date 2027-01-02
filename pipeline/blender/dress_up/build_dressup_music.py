#!/usr/bin/env python3
"""
Studio-quality 44.1 kHz -> 22.05 kHz Stereo Gapless Music & SFX Generator for Starlight Dress-Up.
Features:
- Circular steady-state 4-tap Schroeder stereo reverb (0 dB seam drop!)
- Sample-exact 0.00 ms loop boundaries (eliminates LAME MP3 encoder delay / beat-sync drift)
- Phone-speaker spectral clarity (55 Hz HPF, warm upper-bass harmonics, 3.5-8 kHz shimmer)
- 64-beat (8-bar / 16-bar) A/B chorus arrangements + authentic 3/4 Fairytale Waltz
- Zero-click fade-in/fade-out studio SFX replacing all GDScript runtime _synth() loops

Run:
  python3 -B pipeline/blender/dress_up/build_dressup_music.py
"""
import math
import os
import wave
import numpy as np
from scipy import signal

SR = 44100
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "dress_up", "audio")


def _lp(sig: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    wn = min(0.95, max(0.001, cutoff / (SR * 0.5)))
    b, a = signal.butter(order, wn, btype="low")
    return signal.lfilter(b, a, sig, axis=0)


def _hp(sig: np.ndarray, cutoff: float = 55.0, order: int = 2) -> np.ndarray:
    wn = min(0.95, max(0.001, cutoff / (SR * 0.5)))
    b, a = signal.butter(order, wn, btype="high")
    return signal.lfilter(b, a, sig, axis=0)


def _bp(sig: np.ndarray, lo: float, hi: float, order: int = 2) -> np.ndarray:
    nyq = SR * 0.5
    b, a = signal.butter(order, [max(0.001, lo / nyq), min(0.95, hi / nyq)], btype="band")
    return signal.lfilter(b, a, sig, axis=0)


def _stereo_reverb_circular(dry: np.ndarray, decay: float = 0.36, mix: float = 0.24) -> np.ndarray:
    """True circular steady-state stereo reverb: tiles 2 cycles so t=0 carries exact loop tail."""
    n = dry.shape[0]
    wet = np.concatenate([dry, dry], axis=0)
    m = wet.shape[0]
    combs_l = [1319, 1637, 1811, 1931]
    combs_r = [1381, 1709, 1867, 2003]
    out_l = np.zeros(m, dtype=np.float64)
    out_r = np.zeros(m, dtype=np.float64)
    src_l, src_r = wet[:, 0], wet[:, 1]
    for dl, dr in zip(combs_l, combs_r):
        bl = np.zeros(m, dtype=np.float64)
        br = np.zeros(m, dtype=np.float64)
        if dl < m:
            bl[dl:] = src_l[:-dl]
            bl = _lp(bl, 6000.0, 1)
            for k in range(1, 5):
                sh = dl * (k + 1)
                if sh < m:
                    bl[sh:] += src_l[:-sh] * (decay ** k) * 0.55
        if dr < m:
            br[dr:] = src_r[:-dr]
            br = _lp(br, 6000.0, 1)
            for k in range(1, 5):
                sh = dr * (k + 1)
                if sh < m:
                    br[sh:] += src_r[:-sh] * (decay ** k) * 0.55
        out_l += bl * 0.25
        out_r += br * 0.25
    rev = _lp(np.stack([out_l, out_r], axis=1), 7200.0, 1)
    steady = wet * (1.0 - mix * 0.30) + rev * mix
    return steady[n:2 * n]


def _stereo_reverb_oneshot(wet: np.ndarray, decay: float = 0.34, mix: float = 0.24) -> np.ndarray:
    n = wet.shape[0]
    combs_l = [1103, 1427, 1637]
    combs_r = [1151, 1481, 1709]
    out_l = np.zeros(n, dtype=np.float64)
    out_r = np.zeros(n, dtype=np.float64)
    for dl, dr in zip(combs_l, combs_r):
        bl = np.zeros(n, dtype=np.float64)
        br = np.zeros(n, dtype=np.float64)
        for k in range(4):
            sh_l = dl * (k + 1)
            sh_r = dr * (k + 1)
            if sh_l < n:
                bl[sh_l:] += wet[:-sh_l, 0] * (decay ** k) * 0.55
            if sh_r < n:
                br[sh_r:] += wet[:-sh_r, 1] * (decay ** k) * 0.55
        out_l += bl * 0.33
        out_r += br * 0.33
    rev = _lp(np.stack([out_l, out_r], axis=1), 6800.0, 1)
    return wet * (1.0 - mix * 0.30) + rev * mix


def _place(buf: np.ndarray, sig: np.ndarray, start_s: float, pan: float = 0.0, wrap: bool = True) -> None:
    idx = int(round(start_s * SR))
    m = len(sig)
    n = buf.shape[0]
    l_g = math.cos((pan + 1.0) * math.pi * 0.25)
    r_g = math.sin((pan + 1.0) * math.pi * 0.25)
    st = np.stack([sig * l_g, sig * r_g], axis=1) if sig.ndim == 1 else sig
    end = idx + m
    if end <= n:
        buf[idx:end] += st
    else:
        part = max(0, n - idx)
        if part > 0:
            buf[idx:n] += st[:part]
        if wrap and end - n > 0:
            tail = min(n, end - n)
            buf[:tail] += st[part:part + tail]


def _rhodes_voice(dur: float, freq: float, amp: float = 0.22) -> np.ndarray:
    t = np.arange(int(dur * SR), dtype=np.float64) / SR
    env = np.minimum(1.0, t / 0.008) * np.exp(-t * 2.6)
    rel = np.minimum(1.0, np.maximum(0.0, dur - t) / 0.045)
    body = (
        np.sin(2.0 * np.pi * freq * t) * 0.68
        + np.sin(2.0 * np.pi * (freq * 2.0) * t) * 0.20 * np.exp(-t * 4.2)
        + np.sin(2.0 * np.pi * (freq * 3.0) * t) * 0.09 * np.exp(-t * 7.5)
        + np.sin(2.0 * np.pi * (freq * 7.0) * t) * 0.09 * np.exp(-t * 24.0)
    )
    return _lp(body * env * rel * amp, min(5800.0, freq * 6.0 + 1400.0), 2)


def _celesta_voice(dur: float, freq: float, amp: float = 0.22) -> np.ndarray:
    t = np.arange(int(dur * SR), dtype=np.float64) / SR
    env = np.minimum(1.0, t / 0.005) * np.exp(-t * 4.8)
    rel = np.minimum(1.0, np.maximum(0.0, dur - t) / 0.035)
    vib = 1.0 + 0.0022 * np.sin(2.0 * np.pi * 5.2 * t) * np.minimum(1.0, t / 0.09)
    sig = (
        np.sin(2.0 * np.pi * freq * vib * t) * 0.68
        + np.sin(2.0 * np.pi * (freq * 2.0) * t) * 0.24 * np.exp(-t * 7.2)
        + np.sin(2.0 * np.pi * (freq * 4.0) * t) * 0.11 * np.exp(-t * 16.0)
    )
    return _lp(sig * env * rel * amp, 9200.0, 1)


def _harp_voice(dur: float, freq: float, amp: float = 0.20) -> np.ndarray:
    t = np.arange(int(dur * SR), dtype=np.float64) / SR
    env = np.minimum(1.0, t / 0.006) * np.exp(-t * 3.1)
    rel = np.minimum(1.0, np.maximum(0.0, dur - t) / 0.04)
    sig = (
        np.sin(2.0 * np.pi * freq * t) * 0.66
        + np.sin(2.0 * np.pi * (freq * 2.0) * t) * 0.24 * np.exp(-t * 5.5)
        + np.sin(2.0 * np.pi * (freq * 3.0) * t) * 0.10 * np.exp(-t * 10.0)
    )
    return _lp(sig * env * rel * amp, 7600.0, 1)


def _kawaii_lead(dur: float, freq: float, prev_freq: float = 0.0, amp: float = 0.24) -> np.ndarray:
    t = np.arange(int(dur * SR), dtype=np.float64) / SR
    env = np.minimum(1.0, t / 0.011) * np.exp(-t * 3.0) * (0.68 + 0.32 * np.exp(-t * 12.0))
    rel = np.minimum(1.0, np.maximum(0.0, dur - t) / 0.04)
    glide = freq + (prev_freq - freq) * np.exp(-t / 0.016) if prev_freq > 10.0 else np.full_like(t, freq)
    vib = 1.0 + 0.003 * np.sin(2.0 * np.pi * 5.6 * t) * np.minimum(1.0, np.maximum(0.0, (t - 0.08) / 0.12))
    ph_l = 2.0 * np.pi * np.cumsum(glide * vib * 0.997) / SR
    ph_r = 2.0 * np.pi * np.cumsum(glide * vib * 1.003) / SR
    l = np.sin(ph_l) * 0.66 + np.sin(2.0 * ph_l) * 0.24 + np.sin(3.0 * ph_l) * 0.10
    r = np.sin(ph_r) * 0.66 + np.sin(2.0 * ph_r) * 0.24 + np.sin(3.0 * ph_r) * 0.10
    st = np.stack([l, r], axis=1) * (env * rel * amp)[:, None]
    return _lp(st, 6800.0, 2)


def _pad_chord(dur: float, freqs: list, amp: float = 0.085) -> np.ndarray:
    ov = 0.12
    t = np.arange(int((dur + ov) * SR), dtype=np.float64) / SR
    env = np.minimum(1.0, t / 0.12) * np.minimum(1.0, np.maximum(0.0, (dur + ov) - t) / 0.14)
    l = np.zeros_like(t)
    r = np.zeros_like(t)
    for idx, f in enumerate(freqs):
        det = 1.0 + (idx - 1) * 0.0028
        l += np.sin(2.0 * np.pi * f * det * t) + 0.22 * np.sin(2.0 * np.pi * f * 2.0 * t)
        r += np.sin(2.0 * np.pi * f * (2.0 - det) * t) + 0.22 * np.sin(2.0 * np.pi * f * 2.0 * t)
    st = np.stack([l, r], axis=1) * (env * (amp / max(1, len(freqs))))[:, None]
    return _lp(st, 2400.0, 2)


def _pop_bass(dur: float, freq: float, amp: float = 0.25) -> np.ndarray:
    t = np.arange(int(dur * SR), dtype=np.float64) / SR
    env = np.minimum(1.0, t / 0.007) * np.exp(-t * 4.0)
    rel = np.minimum(1.0, np.maximum(0.0, dur - t) / 0.03)
    # Rich upper harmonics (2x & 3x) so bass groove still punches cleanly on tiny phone speakers!
    sub = np.sin(2.0 * np.pi * freq * t) * 0.62
    harm2 = np.sin(2.0 * np.pi * (freq * 2.0) * t) * 0.36 * np.exp(-t * 6.0)
    harm3 = np.sin(2.0 * np.pi * (freq * 3.0) * t) * 0.18 * np.exp(-t * 10.0)
    return _lp((sub + harm2 + harm3) * env * rel * amp, 1150.0, 2)


def _kick(amp: float = 0.30) -> np.ndarray:
    t = np.arange(int(0.22 * SR), dtype=np.float64) / SR
    f = 58.0 + 105.0 * np.exp(-t * 38.0)
    ph = 2.0 * np.pi * np.cumsum(f) / SR
    click = np.exp(-t * 130.0) * 0.30 * np.sin(2.0 * np.pi * 280.0 * t)
    body = np.sin(ph) * np.exp(-t * 15.0)
    att = np.minimum(1.0, t / 0.002)
    return _lp((body + click) * att * amp, 480.0, 2)


def _clap(rng: np.random.Generator, amp: float = 0.16) -> np.ndarray:
    n = int(0.18 * SR)
    t = np.arange(n, dtype=np.float64) / SR
    noise = rng.normal(0.0, 1.0, n)
    att = np.minimum(1.0, t / 0.0035)
    env = att * (
        np.exp(-t * 55.0) * 0.45
        + np.exp(-np.maximum(0.0, t - 0.011) * 48.0) * (t >= 0.011) * 0.50
        + np.exp(-np.maximum(0.0, t - 0.022) * 26.0) * (t >= 0.022) * 0.85
    )
    snap = np.sin(2.0 * np.pi * 1350.0 * t) * np.exp(-t * 68.0) * att * 0.18
    return _bp(noise * env + snap, 950.0, 6200.0, 2) * amp


def _shaker(rng: np.random.Generator, accent: float = 1.0) -> np.ndarray:
    n = int(0.075 * SR)
    t = np.arange(n, dtype=np.float64) / SR
    noise = rng.normal(0.0, 1.0, n)
    env = np.minimum(1.0, t / 0.005) * np.exp(-t * 44.0)
    return _bp(noise * env, 4500.0, 10200.0, 2) * (0.08 * accent)


def _add_chord_strum(buf: np.ndarray, freqs: list, start_s: float, dur_s: float, amp: float = 0.14) -> None:
    for ci, f in enumerate(freqs):
        pan = -0.32 + 0.64 * (ci / max(1, len(freqs) - 1))
        _place(buf, _rhodes_voice(dur_s, f, amp / max(1.0, len(freqs) ** 0.45)), start_s + ci * 0.014, pan=pan)


def _export_wav(stereo: np.ndarray, out_wav: str, norm_db: float = -2.0, is_loop: bool = False) -> None:
    # HPF 55Hz removes phone-speaker mud while preserving clean punch
    stereo = _hp(stereo, 52.0, 1)
    dec = signal.resample_poly(stereo, 1, 2, axis=0)
    if not is_loop:
        fade_in = min(66, len(dec) // 10)
        fade_n = min(330, len(dec) // 6)
        if fade_in > 0:
            dec[:fade_in, :] *= np.linspace(0.0, 1.0, fade_in)[:, None]
        if fade_n > 0:
            w_out = 0.5 + 0.5 * np.cos(np.linspace(0.0, math.pi, fade_n))
            dec[-fade_n:, :] *= w_out[:, None]
    dec = np.tanh(dec * 1.12) * 0.85
    peak = float(np.max(np.abs(dec))) + 1e-8
    target = 10.0 ** (norm_db / 20.0)
    dec = np.clip(dec * min(1.5, target / peak), -0.96, 0.96)
    pcm = (dec * 32767.0).astype(np.int16)
    with wave.open(out_wav, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR // 2)
        w.writeframes(pcm.tobytes())


N = {
    "C3": 130.81, "D3": 146.83, "E3": 164.81, "F3": 174.61, "G3": 196.00, "A3": 220.00, "B3": 246.94,
    "C4": 261.63, "D4": 293.66, "E4": 329.63, "F4": 349.23, "F#4": 369.99, "G4": 392.00, "A4": 440.00, "B4": 493.88,
    "C5": 523.25, "D5": 587.33, "E5": 659.25, "F5": 698.46, "F#5": 739.99, "G5": 783.99, "A5": 880.00, "B5": 987.77,
    "C6": 1046.50, "D6": 1174.66, "E6": 1318.51, "F6": 1396.91, "F#6": 1479.98, "G6": 1567.98,
}


def build_lobby() -> None:
    """Cozy Boutique Music Box & Rhodes (96 BPM, 32 beats = 20.0s gentle A+B phrase loop)."""
    beat = 60.0 / 96.0
    dur = beat * 32.0
    buf = np.zeros((int(round(dur * SR)), 2), dtype=np.float64)
    chords = [
        (0.0, ["F3", "C4", "E4", "A4"]), (4.0, ["G3", "D4", "E4", "B4"]),
        (8.0, ["E3", "B3", "D4", "G4"]), (12.0, ["A3", "E4", "G4", "C5"]),
        (16.0, ["D3", "A3", "C4", "F4"]), (20.0, ["G3", "D4", "F4", "B4"]),
        (24.0, ["C4", "E4", "G4", "B4"]), (28.0, ["G3", "D4", "F4", "B4"]),
    ]
    for b, ns in chords:
        freqs = [N[x] for x in ns]
        _add_chord_strum(buf, freqs, b * beat, beat * 3.8, amp=0.16)
        _place(buf, _pad_chord(beat * 4.0, freqs[1:], amp=0.07), b * beat)
    mel = [
        (0.0, "A5", 1.2), (1.5, "G5", 0.9), (2.5, "E5", 1.4),
        (4.0, "D5", 1.0), (5.0, "E5", 1.0), (6.0, "G5", 1.8),
        (8.0, "E5", 1.2), (9.5, "G5", 0.9), (10.5, "B5", 1.3),
        (12.0, "C6", 1.4), (14.0, "A5", 0.9), (15.0, "G5", 0.9),
        (16.0, "F5", 1.2), (17.5, "A5", 1.0), (18.5, "C6", 1.3),
        (20.0, "B5", 1.2), (21.5, "G5", 1.0), (22.5, "D5", 1.4),
        (24.0, "E5", 1.0), (25.0, "G5", 1.0), (26.0, "C6", 1.6),
        (28.0, "B5", 1.4), (29.5, "A5", 1.0), (30.5, "G5", 1.4),
    ]
    for b, nm, l_b in mel:
        _place(buf, _celesta_voice(l_b * beat * 1.15, N[nm], amp=0.22), b * beat, pan=0.12)
    out = _stereo_reverb_circular(buf, decay=0.38, mix=0.26)
    _export_wav(out, os.path.join(OUT_DIR, "bgm_lobby.wav"), norm_db=-3.0, is_loop=True)


def build_starlight_pop() -> None:
    """Track 0: 118 BPM Sunny Idol Pop (64 beats = 32.54s full Verse + Chorus!)."""
    rng = np.random.default_rng(101)
    beat = 60.0 / 118.0
    n_beats = 64
    dur = beat * n_beats
    n = int(round(dur * SR))
    buf = np.zeros((n, 2), dtype=np.float64)
    drums = np.zeros((n, 2), dtype=np.float64)

    prog_a = [
        (0, "F3", ["F4", "A4", "C5", "E5"]), (4, "G3", ["G4", "B4", "D5", "E5"]),
        (8, "E3", ["E4", "G4", "B4", "D5"]), (12, "A3", ["A4", "C5", "E5", "G5"]),
        (16, "F3", ["F4", "A4", "C5", "E5"]), (20, "G3", ["G4", "B4", "D5", "F5"]),
        (24, "E3", ["E4", "G4", "B4", "D5"]), (28, "G3", ["C4", "E4", "G4", "D5"]),
    ]
    for cycle_off in (0, 32):
        for b_rel, b_note, ch in prog_a:
            b = cycle_off + b_rel
            freqs = [N[x] for x in ch]
            _place(buf, _pad_chord(beat * 4.0, freqs, amp=0.075), b * beat)
            for stab in (0.0, 1.5, 2.5):
                _add_chord_strum(buf, freqs, (b + stab) * beat, beat * (1.2 if stab != 2.5 else 1.3), amp=0.14)
            bf = N[b_note] * 0.5
            for sub_b, oct_m in [(0.0, 1.0), (1.0, 2.0), (1.5, 1.0), (2.0, 1.0), (3.0, 2.0), (3.5, 1.5)]:
                _place(buf, _pop_bass(beat * 0.45, bf * oct_m, amp=0.22), (b + sub_b) * beat)

    melody = [
        # Verse A (0..31)
        (0.0, "E5", 0.75), (0.75, "G5", 0.75), (1.5, "A5", 1.0), (2.5, "C6", 1.2),
        (4.0, "B5", 0.75), (4.75, "G5", 0.75), (5.5, "E5", 1.8),
        (8.0, "D5", 0.75), (8.75, "E5", 0.75), (9.5, "G5", 1.0), (10.5, "B5", 1.1),
        (12.0, "A5", 1.6), (14.5, "G5", 0.75), (15.25, "A5", 0.75),
        (16.0, "C6", 0.75), (16.75, "D6", 0.75), (17.5, "E6", 1.0), (18.5, "C6", 1.1),
        (20.0, "D6", 0.75), (20.75, "B5", 0.75), (21.5, "G5", 1.7),
        (24.0, "A5", 0.75), (24.75, "B5", 0.75), (25.5, "C6", 0.9), (26.5, "D6", 1.0),
        (28.0, "E6", 1.5), (30.0, "D6", 0.9), (31.0, "C6", 0.95),
        # Chorus B (32..63) — brighter uplifting octave jumps!
        (32.0, "C6", 0.75), (32.75, "E6", 0.75), (33.5, "G6", 1.0), (34.5, "E6", 1.2),
        (36.0, "D6", 0.75), (36.75, "B5", 0.75), (37.5, "G5", 1.6),
        (40.0, "G5", 0.75), (40.75, "B5", 0.75), (41.5, "D6", 1.0), (42.5, "B5", 1.2),
        (44.0, "C6", 1.8), (46.5, "A5", 0.75), (47.25, "B5", 0.75),
        (48.0, "C6", 0.5), (48.5, "D6", 0.5), (49.0, "E6", 1.0), (50.0, "G6", 1.3),
        (52.0, "F6", 0.75), (52.75, "D6", 0.75), (53.5, "B5", 1.5),
        (56.0, "E6", 0.75), (56.75, "D6", 0.75), (57.5, "C6", 0.9), (58.5, "A5", 1.0),
        (60.0, "G5", 1.4), (61.5, "A5", 1.0), (62.5, "C6", 1.3),
    ]
    prev_f = 0.0
    for b, nm, l_b in melody:
        f = N[nm]
        _place(buf, _kawaii_lead(l_b * beat, f, prev_f, amp=0.25), b * beat)
        _place(buf, _celesta_voice(l_b * beat * 1.1, f, amp=0.14), b * beat, pan=-0.2)
        prev_f = f

    k_sig, c_sig = _kick(0.32), _clap(rng, 0.17)
    s_hi, s_lo = _shaker(rng, 1.0), _shaker(rng, 0.45)
    for b in range(n_beats):
        _place(drums, k_sig, b * beat)
        if b % 2 == 1:
            _place(drums, c_sig, b * beat, pan=0.05)
        _place(drums, s_lo, b * beat, pan=-0.22)
        _place(drums, s_hi, (b + 0.5) * beat, pan=0.22)

    out = _stereo_reverb_circular(buf, decay=0.34, mix=0.22) + drums
    _export_wav(out, os.path.join(OUT_DIR, "song_starlight.wav"), norm_db=-2.0, is_loop=True)


def build_candy_party() -> None:
    """Track 1: 124 BPM Pastel K-Pop / Disco Party (64 beats = 30.97s)."""
    rng = np.random.default_rng(202)
    beat = 60.0 / 124.0
    n_beats = 64
    dur = beat * n_beats
    n = int(round(dur * SR))
    buf = np.zeros((n, 2), dtype=np.float64)
    drums = np.zeros((n, 2), dtype=np.float64)

    prog_a = [
        (0, "A3", ["A4", "C5", "E5", "G5"]), (4, "F3", ["F4", "A4", "C5", "E5"]),
        (8, "C3", ["E4", "G4", "B4", "D5"]), (12, "G3", ["G4", "B4", "D5", "F5"]),
        (16, "A3", ["A4", "C5", "E5", "G5"]), (20, "F3", ["F4", "A4", "C5", "E5"]),
        (24, "D3", ["F4", "A4", "C5", "E5"]), (28, "G3", ["G4", "B4", "D5", "G5"]),
    ]
    for cycle_off in (0, 32):
        for b_rel, b_note, ch in prog_a:
            b = cycle_off + b_rel
            freqs = [N[x] for x in ch]
            _place(buf, _pad_chord(beat * 4.0, freqs, amp=0.075), b * beat)
            for off in (0.5, 1.5, 2.5, 3.5):
                _add_chord_strum(buf, freqs, (b + off) * beat, beat * 0.42, amp=0.14)
            bf = N[b_note] * 0.5
            for sub_b, mult in [(0.0, 1.0), (0.5, 2.0), (1.5, 1.0), (2.0, 1.0), (2.5, 2.0), (3.0, 1.5), (3.5, 2.0)]:
                _place(buf, _pop_bass(beat * 0.36, bf * mult, amp=0.23), (b + sub_b) * beat)

    melody = [
        (0.0, "E5", 0.5), (0.5, "A5", 0.5), (1.0, "C6", 0.75), (1.75, "B5", 0.75), (2.5, "A5", 1.2),
        (4.0, "G5", 0.5), (4.5, "A5", 0.5), (5.0, "C6", 1.0), (6.0, "E6", 1.6),
        (8.0, "D6", 0.75), (8.75, "C6", 0.75), (9.5, "B5", 1.0), (10.5, "G5", 1.2),
        (12.0, "A5", 0.75), (12.75, "B5", 0.75), (13.5, "D6", 1.8),
        (16.0, "E6", 0.75), (16.75, "D6", 0.75), (17.5, "C6", 0.75), (18.25, "A5", 1.2),
        (20.0, "C6", 0.5), (20.5, "D6", 0.5), (21.0, "E6", 1.2), (22.5, "C6", 1.1),
        (24.0, "A5", 0.75), (24.75, "C6", 0.75), (25.5, "D6", 1.0), (26.5, "E6", 1.2),
        (28.0, "D6", 1.2), (29.5, "B5", 1.0), (30.5, "G5", 1.2),
        # Section B sparkly chorus hook
        (32.0, "C6", 0.5), (32.5, "E6", 0.5), (33.0, "G6", 0.75), (33.75, "E6", 0.75), (34.5, "C6", 1.2),
        (36.0, "A5", 0.5), (36.5, "C6", 0.5), (37.0, "F6", 1.1), (38.5, "E6", 1.2),
        (40.0, "E6", 0.5), (40.5, "D6", 0.5), (41.0, "C6", 0.75), (41.75, "B5", 0.75), (42.5, "G5", 1.2),
        (44.0, "B5", 0.75), (44.75, "D6", 0.75), (45.5, "G6", 1.8),
        (48.0, "E6", 0.75), (48.75, "C6", 0.75), (49.5, "A5", 1.0), (50.5, "C6", 1.2),
        (52.0, "D6", 0.5), (52.5, "E6", 0.5), (53.0, "F6", 1.2), (54.5, "D6", 1.2),
        (56.0, "E6", 0.75), (56.75, "D6", 0.75), (57.5, "C6", 1.0), (58.5, "D6", 1.1),
        (60.0, "G6", 1.4), (61.5, "E6", 1.0), (62.5, "C6", 1.2),
    ]
    prev_f = 0.0
    for b, nm, l_b in melody:
        f = N[nm]
        _place(buf, _kawaii_lead(l_b * beat, f, prev_f, amp=0.25), b * beat)
        _place(buf, _celesta_voice(l_b * beat * 1.1, f, amp=0.14), b * beat, pan=0.22)
        prev_f = f

    k_sig, c_sig = _kick(0.34), _clap(rng, 0.18)
    for b in range(n_beats):
        _place(drums, k_sig, b * beat)
        if b % 2 == 1:
            _place(drums, c_sig, b * beat)
        for q in (0.25, 0.5, 0.75):
            _place(drums, _shaker(rng, 0.95 if q == 0.5 else 0.42), (b + q) * beat, pan=-0.25 if q == 0.25 else 0.25)

    out = _stereo_reverb_circular(buf, decay=0.33, mix=0.21) + drums
    _export_wav(out, os.path.join(OUT_DIR, "song_candy_party.wav"), norm_db=-2.0, is_loop=True)


def build_moonlight_waltz() -> None:
    """Track 2: TRUE 3/4 Fairytale Waltz at 108 BPM (48 beats = 16 waltz bars of 3 beats = 26.67s!)."""
    rng = np.random.default_rng(303)
    beat = 60.0 / 108.0
    n_beats = 48
    dur = beat * n_beats
    n = int(round(dur * SR))
    buf = np.zeros((n, 2), dtype=np.float64)
    drums = np.zeros((n, 2), dtype=np.float64)

    # True 3/4 Oom-Pah-Pah waltz cadence across 16 bars!
    prog_34 = [
        (0,  "G3", ["G4", "B4", "D5"]),    (3,  "D3", ["F#4", "A4", "D5"]),
        (6,  "E3", ["G4", "B4", "E5"]),    (9,  "B3", ["F#4", "B4", "D5"]),
        (12, "C3", ["E4", "G4", "C5"]),    (15, "G3", ["D4", "G4", "B4"]),
        (18, "A3", ["E4", "A4", "C5"]),    (21, "D3", ["F#4", "A4", "D5"]),
        (24, "G3", ["G4", "B4", "D5"]),    (27, "G3", ["G4", "B4", "E5"]),
        (30, "E3", ["E4", "G4", "B4"]),    (33, "C3", ["E4", "G4", "C5"]),
        (36, "A3", ["E4", "A4", "C5"]),    (39, "D3", ["F#4", "A4", "D5"]),
        (42, "C3", ["E4", "G4", "C5"]),    (45, "D3", ["F#4", "A4", "D5"]),
    ]
    for b, b_note, ch in prog_34:
        freqs = [N[x] for x in ch]
        _place(buf, _pad_chord(beat * 3.0, freqs, amp=0.075), b * beat)
        # Beat 1: deep warm bass; Beat 2 & 3: lilting harp + celesta oom-pah-pah!
        _place(buf, _pop_bass(beat * 1.4, N[b_note] * 0.5, amp=0.22), b * beat)
        _add_chord_strum(buf, freqs, (b + 1.0) * beat, beat * 0.85, amp=0.12)
        _add_chord_strum(buf, freqs, (b + 2.0) * beat, beat * 0.85, amp=0.10)
        for sub_ai in range(6):
            _place(buf, _harp_voice(beat * 0.7, freqs[sub_ai % 3], amp=0.11), (b + sub_ai * 0.5) * beat, pan=-0.35 + 0.7 * (sub_ai / 5.0))

    # Sweeping lyrical 3/4 fairytale waltz melody!
    melody = [
        (0.0,  "B5", 2.0), (2.0,  "D6", 1.0),
        (3.0,  "A5", 2.0), (5.0,  "F#5", 1.0),
        (6.0,  "G5", 1.5), (7.5,  "B5", 1.5),
        (9.0,  "D6", 2.0), (11.0, "B5", 1.0),
        (12.0, "C6", 1.5), (13.5, "E6", 1.5),
        (15.0, "D6", 2.0), (17.0, "B5", 1.0),
        (18.0, "C6", 1.0), (19.0, "A5", 1.0), (20.0, "E5", 1.0),
        (21.0, "F#5", 2.0), (23.0, "A5", 1.0),
        (24.0, "G5", 1.5), (25.5, "B5", 1.5),
        (27.0, "E6", 2.0), (29.0, "D6", 1.0),
        (30.0, "B5", 2.0), (32.0, "G5", 1.0),
        (33.0, "E6", 1.5), (34.5, "C6", 1.5),
        (36.0, "A5", 1.0), (37.0, "C6", 1.0), (38.0, "E6", 1.0),
        (39.0, "D6", 2.0), (41.0, "F#6", 1.0),
        (42.0, "G6", 1.5), (43.5, "E6", 1.5),
        (45.0, "D6", 1.5), (46.5, "B5", 0.75), (47.25, "A5", 0.75),
    ]
    prev_f = 0.0
    for b, nm, l_b in melody:
        f = N[nm]
        _place(buf, _kawaii_lead(l_b * beat, f, prev_f, amp=0.22), b * beat)
        _place(buf, _celesta_voice(l_b * beat * 1.25, f, amp=0.16), b * beat, pan=0.16)
        prev_f = f

    k_sig, c_sig = _kick(0.24), _clap(rng, 0.11)
    for bar_i in range(16):
        b0 = bar_i * 3
        _place(drums, k_sig, b0 * beat)
        _place(drums, _shaker(rng, 0.55), (b0 + 1.0) * beat, pan=-0.22)
        _place(drums, c_sig, (b0 + 2.0) * beat, pan=0.18)

    out = _stereo_reverb_circular(buf, decay=0.40, mix=0.26) + drums
    _export_wav(out, os.path.join(OUT_DIR, "song_moonlight_waltz.wav"), norm_db=-2.2, is_loop=True)


def _tone(dur: float, f0: float, f1: float = 0.0, dec: float = 10.0, amp: float = 0.28, overtone: float = 0.18) -> np.ndarray:
    t = np.arange(int(dur * SR), dtype=np.float64) / SR
    f = f0 if f1 <= 1.0 else (f0 + (f1 - f0) * (t / max(1e-4, dur)))
    ph = 2.0 * np.pi * np.cumsum(f) / SR
    env = np.minimum(1.0, t / 0.004) * np.exp(-t * dec)
    return (np.sin(ph) * (1.0 - overtone) + np.sin(2.0 * ph) * overtone) * env * amp


def build_sfx() -> None:
    """Clean fade-in/out 22.05 kHz Stereo SFX bank (eliminates all GDScript _synth() boot CPU loops!)."""
    rng = np.random.default_rng(777)
    scale = [523.25, 587.33, 659.25, 698.46, 783.99, 880.00, 987.77]
    for ni, f in enumerate(scale):
        buf = np.zeros((int(0.65 * SR), 2), dtype=np.float64)
        _place(buf, _celesta_voice(0.50, f, amp=0.34), 0.0, pan=-0.12, wrap=False)
        _place(buf, _rhodes_voice(0.45, f * 0.5, amp=0.16), 0.0, pan=0.12, wrap=False)
        _export_wav(_stereo_reverb_oneshot(buf, decay=0.30, mix=0.22), os.path.join(OUT_DIR, f"note_{ni}.wav"), -3.0)

    def _save(name: str, dur: float, builder, norm_db: float = -3.0) -> None:
        b = np.zeros((int(dur * SR), 2), dtype=np.float64)
        builder(b)
        _export_wav(_stereo_reverb_oneshot(b, decay=0.26, mix=0.18), os.path.join(OUT_DIR, f"{name}.wav"), norm_db)

    _save("clap", 0.24, lambda b: (
        _place(b, _clap(rng, 0.26), 0.0, wrap=False),
        _place(b, _celesta_voice(0.16, 1567.98, amp=0.12), 0.0, pan=0.2, wrap=False),
    ), -4.0)

    # Full 2.6s celebratory Showtime concert fanfare!
    _save("showtime", 2.60, lambda b: (
        [_place(b, _celesta_voice(0.85, f, amp=0.28), i * 0.065, pan=-0.4 + i * 0.12, wrap=False)
         for i, f in enumerate([523.25, 659.25, 783.99, 1046.50, 1318.51, 1567.98, 1318.51, 1567.98])],
        _add_chord_strum(b, [523.25, 659.25, 783.99, 987.77, 1318.51], 0.02, 2.2, amp=0.22),
        _place(b, _clap(rng, 0.20), 0.12, pan=-0.3, wrap=False),
        _place(b, _clap(rng, 0.18), 0.55, pan=0.3, wrap=False),
    ), -2.2)

    _save("tap", 0.09, lambda b: _place(b, _celesta_voice(0.08, 880.0, amp=0.28), 0.0, wrap=False), -5.0)
    _save("chime", 0.42, lambda b: (
        _place(b, _celesta_voice(0.32, 783.99, 0.26), 0.0, pan=-0.2, wrap=False),
        _place(b, _celesta_voice(0.34, 1046.50, 0.28), 0.06, pan=0.2, wrap=False),
    ), -3.5)
    _save("sparkle", 0.52, lambda b: [
        _place(b, _celesta_voice(0.34, f, 0.24), i * 0.055, pan=-0.3 + i * 0.2, wrap=False)
        for i, f in enumerate([659.25, 783.99, 987.77, 1318.51])
    ], -3.0)
    _save("transform", 0.72, lambda b: [
        _place(b, _celesta_voice(0.42, f, 0.26), i * 0.06, pan=-0.3 + i * 0.15, wrap=False)
        for i, f in enumerate([523.25, 659.25, 783.99, 1046.50, 1567.98])
    ], -2.8)
    _save("fanfare", 0.72, lambda b: [
        _place(b, _rhodes_voice(0.42, f, 0.26), i * 0.085, pan=-0.2 + i * 0.12, wrap=False)
        for i, f in enumerate([523.25, 659.25, 783.99, 1046.50])
    ], -2.8)
    _save("jump", 0.20, lambda b: _place(b, _tone(0.18, 360.0, 740.0, 11.0, 0.26, 0.12), 0.0, wrap=False), -4.0)
    _save("boing", 0.44, lambda b: _place(b, _tone(0.42, 260.0, 780.0, 5.5, 0.28, 0.18), 0.0, wrap=False), -3.5)
    _save("bubble", 0.16, lambda b: _place(b, _tone(0.14, 520.0, 1320.0, 15.0, 0.28, 0.10), 0.0, wrap=False), -4.0)
    _save("star", 0.40, lambda b: (
        _place(b, _celesta_voice(0.32, 987.77, 0.26), 0.0, pan=-0.15, wrap=False),
        _place(b, _celesta_voice(0.34, 1479.98, 0.28), 0.05, pan=0.15, wrap=False),
    ), -3.2)
    _save("gift", 0.58, lambda b: [
        _place(b, _celesta_voice(0.36, f, 0.24), i * 0.06, pan=-0.25 + i * 0.16, wrap=False)
        for i, f in enumerate([587.33, 739.99, 880.00, 1174.66])
    ], -3.0)
    _save("rainbow", 0.78, lambda b: [
        _place(b, _celesta_voice(0.38, f, 0.24), i * 0.055, pan=-0.4 + i * 0.16, wrap=False)
        for i, f in enumerate([523.25, 587.33, 659.25, 783.99, 880.00, 1046.50])
    ], -2.8)
    _save("step", 0.07, lambda b: _place(b, _tone(0.05, 190.0, 95.0, 48.0, 0.18, 0.08), 0.0, wrap=False), -6.0)
    # Distinct adorable giggle & pet sounds!
    _save("giggle", 0.36, lambda b: (
        _place(b, _tone(0.11, 860.0, 1280.0, 16.0, 0.24, 0.14), 0.00, pan=-0.1, wrap=False),
        _place(b, _tone(0.12, 980.0, 1480.0, 15.0, 0.26, 0.14), 0.11, pan=0.1, wrap=False),
    ), -3.5)
    _save("pet_bunny", 0.32, lambda b: (
        _place(b, _tone(0.09, 980.0, 1420.0, 18.0, 0.24, 0.12), 0.00, wrap=False),
        _place(b, _tone(0.11, 1140.0, 1620.0, 16.0, 0.26, 0.12), 0.10, wrap=False),
    ), -3.5)
    _save("pet_kitty", 0.38, lambda b: (
        _place(b, _tone(0.28, 740.0, 1080.0, 9.5, 0.25, 0.22), 0.02, wrap=False),
    ), -3.5)


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    # Remove old padded .mp3 assets if present so WAV sample-exact loops replace cleanly
    for fn in list(os.listdir(OUT_DIR)):
        if fn.endswith((".mp3", ".mp3.import")):
            os.remove(os.path.join(OUT_DIR, fn))
    build_lobby()
    build_starlight_pop()
    build_candy_party()
    build_moonlight_waltz()
    build_sfx()
    files = sorted(f for f in os.listdir(OUT_DIR) if f.endswith(".wav"))
    print(f"GENERATED {len(files)} GAPLESS STUDIO WAVs IN {OUT_DIR}")


if __name__ == "__main__":
    main()
