#!/usr/bin/env python3
"""
Studio-quality 44.1 kHz Stereo Synth Music & Key-Sound Generator for Starlight Dress-Up.
Produces warm, melodic, reverb-glued .ogg tracks & chimes cleanly with numpy + scipy + ffmpeg
so Android/desktop runs zero heavy GDScript boot loops and sounds genuinely delightful!

Run:
  python3 -B pipeline/audio/build_dressup_music.py
"""
import math
import os
import subprocess
import tempfile
import wave
import numpy as np
from scipy import signal

SR = 44100
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(REPO_ROOT, "assets", "dress_up", "audio")


def _lp(sig: np.ndarray, cutoff: float, order: int = 2) -> np.ndarray:
    wn = min(0.95, max(0.001, cutoff / (SR * 0.5)))
    b, a = signal.butter(order, wn, btype="low")
    return signal.lfilter(b, a, sig, axis=0)


def _bp(sig: np.ndarray, lo: float, hi: float, order: int = 2) -> np.ndarray:
    nyq = SR * 0.5
    b, a = signal.butter(order, [max(0.001, lo / nyq), min(0.95, hi / nyq)], btype="band")
    return signal.lfilter(b, a, sig, axis=0)


def _stereo_reverb(wet: np.ndarray, decay: float = 0.36, mix: float = 0.22) -> np.ndarray:
    """Rich 4-tap Schroeder stereo reverb + warm HF damping."""
    n = wet.shape[0]
    combs_l = [1319, 1637, 1811, 1931]
    combs_r = [1381, 1709, 1867, 2003]
    out_l = np.zeros(n, dtype=np.float64)
    out_r = np.zeros(n, dtype=np.float64)
    src_l = wet[:, 0]
    src_r = wet[:, 1]
    for dl, dr in zip(combs_l, combs_r):
        buf_l = np.zeros(n, dtype=np.float64)
        buf_r = np.zeros(n, dtype=np.float64)
        if dl < n:
            buf_l[dl:] = src_l[:-dl]
            buf_l = _lp(buf_l, 5200.0, 1)
            for k in range(1, 5):
                sh = dl * (k + 1)
                if sh < n:
                    buf_l[sh:] += src_l[:-sh] * (decay ** k) * 0.55
        if dr < n:
            buf_r[dr:] = src_r[:-dr]
            buf_r = _lp(buf_r, 5200.0, 1)
            for k in range(1, 5):
                sh = dr * (k + 1)
                if sh < n:
                    buf_r[sh:] += src_r[:-sh] * (decay ** k) * 0.55
        out_l += buf_l * 0.25
        out_r += buf_r * 0.25
    rev = np.stack([out_l, out_r], axis=1)
    rev = _lp(rev, 6200.0, 1)
    return wet * (1.0 - mix * 0.35) + rev * mix


def _place(buf: np.ndarray, sig: np.ndarray, start_s: float, pan: float = 0.0, wrap: bool = True) -> None:
    idx = int(round(start_s * SR))
    m = len(sig)
    n = buf.shape[0]
    l_g = math.cos((pan + 1.0) * math.pi * 0.25)
    r_g = math.sin((pan + 1.0) * math.pi * 0.25)
    if sig.ndim == 1:
        st = np.stack([sig * l_g, sig * r_g], axis=1)
    else:
        st = sig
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
    env = np.minimum(1.0, t / 0.008) * np.exp(-t * 2.8)
    rel = np.minimum(1.0, np.maximum(0.0, dur - t) / 0.045)
    body = (
        np.sin(2.0 * np.pi * freq * t) * 0.72
        + np.sin(2.0 * np.pi * (freq * 2.0) * t) * 0.16 * np.exp(-t * 4.5)
        + np.sin(2.0 * np.pi * (freq * 3.0) * t) * 0.06 * np.exp(-t * 9.0)
        + np.sin(2.0 * np.pi * (freq * 7.0) * t) * 0.07 * np.exp(-t * 28.0)
    )
    out = body * env * rel * amp
    return _lp(out, min(4200.0, freq * 5.0 + 900.0), 2)


def _celesta_voice(dur: float, freq: float, amp: float = 0.22) -> np.ndarray:
    t = np.arange(int(dur * SR), dtype=np.float64) / SR
    env = np.minimum(1.0, t / 0.005) * np.exp(-t * 5.2)
    rel = np.minimum(1.0, np.maximum(0.0, dur - t) / 0.035)
    vib = 1.0 + 0.0022 * np.sin(2.0 * np.pi * 5.2 * t) * np.minimum(1.0, t / 0.09)
    sig = (
        np.sin(2.0 * np.pi * freq * vib * t) * 0.74
        + np.sin(2.0 * np.pi * (freq * 2.0) * t) * 0.20 * np.exp(-t * 8.5)
        + np.sin(2.0 * np.pi * (freq * 4.0) * t) * 0.06 * np.exp(-t * 20.0)
    )
    return _lp(sig * env * rel * amp, 6800.0, 1)


def _kawaii_lead(dur: float, freq: float, prev_freq: float = 0.0, amp: float = 0.24) -> np.ndarray:
    """Warm stereo flute/pluck synth lead with subtle pitch-glide & chorus."""
    t = np.arange(int(dur * SR), dtype=np.float64) / SR
    env = np.minimum(1.0, t / 0.012) * np.exp(-t * 3.4) * (0.65 + 0.35 * np.exp(-t * 14.0))
    rel = np.minimum(1.0, np.maximum(0.0, dur - t) / 0.04)
    if prev_freq > 10.0:
        glide = freq + (prev_freq - freq) * np.exp(-t / 0.016)
    else:
        glide = np.full_like(t, freq)
    vib = 1.0 + 0.003 * np.sin(2.0 * np.pi * 5.6 * t) * np.minimum(1.0, np.maximum(0.0, (t - 0.08) / 0.12))
    phase_l = 2.0 * np.pi * np.cumsum(glide * vib * 0.997) / SR
    phase_r = 2.0 * np.pi * np.cumsum(glide * vib * 1.003) / SR
    # Smooth triangle+sine blend (warm woodwind-synth hybrid, zero harsh sawtooth edge!)
    l = (np.sin(phase_l) * 0.72 + np.sin(2.0 * phase_l) * 0.22 + np.sin(3.0 * phase_l) * 0.06)
    r = (np.sin(phase_r) * 0.72 + np.sin(2.0 * phase_r) * 0.22 + np.sin(3.0 * phase_r) * 0.06)
    st = np.stack([l, r], axis=1) * (env * rel * amp)[:, None]
    return _lp(st, 3800.0, 2)


def _pad_chord(dur: float, freqs: list, amp: float = 0.085) -> np.ndarray:
    t = np.arange(int(dur * SR), dtype=np.float64) / SR
    env = np.minimum(1.0, t / 0.14) * np.minimum(1.0, np.maximum(0.0, dur - t) / 0.16)
    l = np.zeros_like(t)
    r = np.zeros_like(t)
    for idx, f in enumerate(freqs):
        det = 1.0 + (idx - 1) * 0.0028
        l += np.sin(2.0 * np.pi * f * det * t) + 0.22 * np.sin(2.0 * np.pi * f * 2.0 * t)
        r += np.sin(2.0 * np.pi * f * (2.0 - det) * t) + 0.22 * np.sin(2.0 * np.pi * f * 2.0 * t)
    st = np.stack([l, r], axis=1) * (env * (amp / max(1, len(freqs))))[:, None]
    return _lp(st, 1650.0, 2)


def _pop_bass(dur: float, freq: float, amp: float = 0.26) -> np.ndarray:
    t = np.arange(int(dur * SR), dtype=np.float64) / SR
    env = np.minimum(1.0, t / 0.008) * np.exp(-t * 4.2)
    rel = np.minimum(1.0, np.maximum(0.0, dur - t) / 0.03)
    sub = np.sin(2.0 * np.pi * freq * t) * 0.78
    harm = _lp(np.sin(2.0 * np.pi * (freq * 2.0) * t) * 0.34 * np.exp(-t * 9.0), 480.0, 2)
    return (sub + harm) * env * rel * amp


def _kick(amp: float = 0.34) -> np.ndarray:
    t = np.arange(int(0.24 * SR), dtype=np.float64) / SR
    f = 48.0 + 95.0 * np.exp(-t * 36.0)
    ph = 2.0 * np.pi * np.cumsum(f) / SR
    click = np.exp(-t * 140.0) * 0.28 * np.sin(2.0 * np.pi * 240.0 * t)
    body = np.sin(ph) * np.exp(-t * 13.0)
    return _lp((body + click) * amp, 320.0, 2)


def _clap(rng: np.random.Generator, amp: float = 0.16) -> np.ndarray:
    n = int(0.18 * SR)
    t = np.arange(n, dtype=np.float64) / SR
    noise = rng.normal(0.0, 1.0, n)
    env = (
        np.exp(-t * 55.0) * 0.45
        + np.exp(-np.maximum(0.0, t - 0.011) * 48.0) * (t >= 0.011) * 0.50
        + np.exp(-np.maximum(0.0, t - 0.022) * 26.0) * (t >= 0.022) * 0.85
    )
    snap = np.sin(2.0 * np.pi * 1250.0 * t) * np.exp(-t * 70.0) * 0.16
    return _bp(noise * env + snap, 900.0, 4600.0, 2) * amp


def _shaker(rng: np.random.Generator, accent: float = 1.0) -> np.ndarray:
    n = int(0.075 * SR)
    t = np.arange(n, dtype=np.float64) / SR
    noise = rng.normal(0.0, 1.0, n)
    env = np.minimum(1.0, t / 0.005) * np.exp(-t * 48.0)
    return _bp(noise * env, 4800.0, 10500.0, 2) * (0.065 * accent)


def _add_chord_strum(buf: np.ndarray, freqs: list, start_s: float, dur_s: float, amp: float = 0.14) -> None:
    for ci, f in enumerate(freqs):
        pan = -0.32 + 0.64 * (ci / max(1, len(freqs) - 1))
        _place(buf, _rhodes_voice(dur_s, f, amp / max(1.0, len(freqs) ** 0.45)), start_s + ci * 0.014, pan=pan)


def _export_mp3(stereo: np.ndarray, out_mp3: str, norm_db: float = -2.0) -> None:
    stereo = np.tanh(stereo * 1.12) * 0.84
    peak = float(np.max(np.abs(stereo))) + 1e-8
    target = 10.0 ** (norm_db / 20.0)
    stereo = np.clip(stereo * min(1.45, target / peak), -0.96, 0.96)
    pcm = (stereo * 32767.0).astype(np.int16)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        wav_p = tf.name
    try:
        with wave.open(wav_p, "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(pcm.tobytes())
        subprocess.run(
            ["ffmpeg", "-y", "-loglevel", "error", "-i", wav_p, "-c:a", "libmp3lame", "-b:a", "192k", out_mp3],
            check=True,
        )
    finally:
        if os.path.exists(wav_p):
            os.remove(wav_p)


def _export_wav(stereo: np.ndarray, out_wav: str, norm_db: float = -2.5) -> None:
    # Decimate to 22050 Hz 16-bit PCM stereo for tiny instant zero-latency Godot SFX chimes
    dec = signal.resample_poly(stereo, 1, 2, axis=0)
    fade_n = min(180, len(dec) // 8)
    if fade_n > 0:
        dec[-fade_n:, :] *= np.linspace(1.0, 0.0, fade_n)[:, None]
    dec = np.tanh(dec * 1.10) * 0.84
    peak = float(np.max(np.abs(dec))) + 1e-8
    target = 10.0 ** (norm_db / 20.0)
    dec = np.clip(dec * min(1.4, target / peak), -0.96, 0.96)
    pcm = (dec * 32767.0).astype(np.int16)
    with wave.open(out_wav, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR // 2)
        w.writeframes(pcm.tobytes())


# Note lookup table (Hz)
N = {
    "C3": 130.81, "D3": 146.83, "E3": 164.81, "F3": 174.61, "G3": 196.00, "A3": 220.00, "B3": 246.94,
    "C4": 261.63, "D4": 293.66, "E4": 329.63, "F4": 349.23, "F#4": 369.99, "G4": 392.00, "A4": 440.00, "B4": 493.88,
    "C5": 523.25, "D5": 587.33, "E5": 659.25, "F5": 698.46, "F#5": 739.99, "G5": 783.99, "A5": 880.00, "B5": 987.77,
    "C6": 1046.50, "D6": 1174.66, "E6": 1318.51, "F6": 1396.91, "F#6": 1479.98, "G6": 1567.98,
}


def build_lobby() -> None:
    """Cozy Boutique Celesta & Acoustic Rhodes (96 BPM, 16 beats = 10.0s)."""
    beat = 60.0 / 96.0
    dur = beat * 16.0
    buf = np.zeros((int(round(dur * SR)), 2), dtype=np.float64)
    chords = [
        (0.0, ["F3", "C4", "E4", "A4"]),
        (4.0, ["G3", "D4", "E4", "B4"]),
        (8.0, ["E3", "B3", "D4", "G4"]),
        (12.0, ["A3", "E4", "G4", "C5"]),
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
    ]
    for b, nm, l_b in mel:
        _place(buf, _celesta_voice(l_b * beat * 1.15, N[nm], amp=0.20), b * beat, pan=0.15)
    out = _stereo_reverb(buf, decay=0.40, mix=0.28)
    _export_mp3(out, os.path.join(OUT_DIR, "dressup_lobby.mp3"), norm_db=-3.5)


def build_starlight_pop() -> None:
    """Track 0: 118 BPM Sunny Idol Pop (Royal Road Fmaj7 -> G6 -> Em7 -> Am7, 32 beats)."""
    rng = np.random.default_rng(101)
    beat = 60.0 / 118.0
    dur = beat * 32.0
    n = int(round(dur * SR))
    buf = np.zeros((n, 2), dtype=np.float64)
    drums = np.zeros((n, 2), dtype=np.float64)

    prog = [
        (0, "F3", ["F4", "A4", "C5", "E5"]),
        (4, "G3", ["G4", "B4", "D5", "E5"]),
        (8, "E3", ["E4", "G4", "B4", "D5"]),
        (12, "A3", ["A4", "C5", "E5", "G5"]),
        (16, "F3", ["F4", "A4", "C5", "E5"]),
        (20, "G3", ["G4", "B4", "D5", "F5"]),
        (24, "E3", ["E4", "G4", "B4", "D5"]),
        (28, "G3", ["C4", "E4", "G4", "D5"]),
    ]
    for b, b_note, ch in prog:
        freqs = [N[x] for x in ch]
        _place(buf, _pad_chord(beat * 4.0, freqs, amp=0.075), b * beat)
        for stab in (0.0, 1.5, 2.5):
            _add_chord_strum(buf, freqs, (b + stab) * beat, beat * (1.2 if stab != 2.5 else 1.3), amp=0.14)
        bf = N[b_note] * 0.5
        for sub_b, oct_m in [(0.0, 1.0), (1.0, 2.0), (1.5, 1.0), (2.0, 1.0), (3.0, 2.0), (3.5, 1.5)]:
            _place(buf, _pop_bass(beat * 0.45, bf * oct_m, amp=0.22), (b + sub_b) * beat)

    # Catchy vocal-like Kawaii Idol Lead melody with real musical spacing & phrasing
    melody = [
        (0.0, "E5", 0.75), (0.75, "G5", 0.75), (1.5, "A5", 1.0), (2.5, "C6", 1.2),
        (4.0, "B5", 0.75), (4.75, "G5", 0.75), (5.5, "E5", 1.8),
        (8.0, "D5", 0.75), (8.75, "E5", 0.75), (9.5, "G5", 1.0), (10.5, "B5", 1.1),
        (12.0, "A5", 1.6), (14.5, "G5", 0.75), (15.25, "A5", 0.75),
        # Bar 5-8 uplifting chorus hook!
        (16.0, "C6", 0.75), (16.75, "D6", 0.75), (17.5, "E6", 1.0), (18.5, "C6", 1.1),
        (20.0, "D6", 0.75), (20.75, "B5", 0.75), (21.5, "G5", 1.7),
        (24.0, "A5", 0.75), (24.75, "B5", 0.75), (25.5, "C6", 0.9), (26.5, "D6", 1.0),
        (28.0, "E6", 1.5), (30.0, "D6", 0.9), (31.0, "C6", 0.95),
    ]
    prev_f = 0.0
    for b, nm, l_b in melody:
        f = N[nm]
        _place(buf, _kawaii_lead(l_b * beat, f, prev_f, amp=0.24), b * beat)
        _place(buf, _celesta_voice(l_b * beat * 1.1, f, amp=0.11), b * beat, pan=-0.2)
        prev_f = f

    k_sig = _kick(0.32)
    c_sig = _clap(rng, 0.16)
    s_hi = _shaker(rng, 1.0)
    s_lo = _shaker(rng, 0.45)
    for b in range(32):
        _place(drums, k_sig, b * beat, wrap=False)
        if b % 2 == 1:
            _place(drums, c_sig, b * beat, pan=0.05)
        _place(drums, s_lo, b * beat, pan=-0.22)
        _place(drums, s_hi, (b + 0.5) * beat, pan=0.22)

    out = _stereo_reverb(buf, decay=0.35, mix=0.22) + drums
    _export_mp3(out, os.path.join(OUT_DIR, "song_starlight.mp3"))


def build_candy_party() -> None:
    """Track 1: 124 BPM Pastel K-Pop / Disco Dance (Am7 -> Fmaj7 -> Cmaj7 -> G6, 32 beats)."""
    rng = np.random.default_rng(202)
    beat = 60.0 / 124.0
    dur = beat * 32.0
    n = int(round(dur * SR))
    buf = np.zeros((n, 2), dtype=np.float64)
    drums = np.zeros((n, 2), dtype=np.float64)

    prog = [
        (0, "A3", ["A4", "C5", "E5", "G5"]),
        (4, "F3", ["F4", "A4", "C5", "E5"]),
        (8, "C3", ["E4", "G4", "B4", "D5"]),
        (12, "G3", ["G4", "B4", "D5", "F5"]),
        (16, "A3", ["A4", "C5", "E5", "G5"]),
        (20, "F3", ["F4", "A4", "C5", "E5"]),
        (24, "D3", ["F4", "A4", "C5", "E5"]),
        (28, "G3", ["G4", "B4", "D5", "G5"]),
    ]
    for b, b_note, ch in prog:
        freqs = [N[x] for x in ch]
        _place(buf, _pad_chord(beat * 4.0, freqs, amp=0.08), b * beat)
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
    ]
    prev_f = 0.0
    for b, nm, l_b in melody:
        f = N[nm]
        _place(buf, _kawaii_lead(l_b * beat, f, prev_f, amp=0.25), b * beat)
        _place(buf, _celesta_voice(l_b * beat * 1.1, f, amp=0.12), b * beat, pan=0.22)
        prev_f = f

    k_sig = _kick(0.35)
    c_sig = _clap(rng, 0.18)
    s_hi = _shaker(rng, 1.1)
    for b in range(32):
        _place(drums, k_sig, b * beat, wrap=False)
        if b % 2 == 1:
            _place(drums, c_sig, b * beat)
        for q in (0.25, 0.5, 0.75):
            _place(drums, _shaker(rng, 0.9 if q == 0.5 else 0.4), (b + q) * beat, pan=-0.25 if q == 0.25 else 0.25)

    out = _stereo_reverb(buf, decay=0.33, mix=0.20) + drums
    _export_mp3(out, os.path.join(OUT_DIR, "song_candy_party.mp3"))


def build_moonlight_waltz() -> None:
    """Track 2: 108 BPM Dreamy Fantasy Harp & Glockenspiel Pop (G Major, 32 beats)."""
    rng = np.random.default_rng(303)
    beat = 60.0 / 108.0
    dur = beat * 32.0
    n = int(round(dur * SR))
    buf = np.zeros((n, 2), dtype=np.float64)
    drums = np.zeros((n, 2), dtype=np.float64)

    prog = [
        (0, "G3", ["G4", "B4", "D5", "F#5"]),
        (4, "E3", ["E4", "G4", "B4", "D5"]),
        (8, "C3", ["E4", "G4", "B4", "D5"]),
        (12, "D3", ["F#4", "A4", "C5", "E5"]),
        (16, "G3", ["G4", "B4", "D5", "F#5"]),
        (20, "E3", ["G4", "B4", "D5", "F#5"]),
        (24, "C3", ["C4", "E4", "G4", "D5"]),
        (28, "D3", ["D4", "F#4", "A4", "D5"]),
    ]
    for b, b_note, ch in prog:
        freqs = [N[x] for x in ch]
        _place(buf, _pad_chord(beat * 4.0, freqs, amp=0.09), b * beat)
        _place(buf, _pop_bass(beat * 1.8, N[b_note] * 0.5, amp=0.20), b * beat)
        _place(buf, _pop_bass(beat * 1.2, N[b_note], amp=0.14), (b + 2.0) * beat)
        # Dreamy flowing harp celesta arpeggio
        for ai in range(8):
            f_arp = freqs[ai % 4] * (1.0 if ai < 4 else 1.5 if ai == 7 else 1.0)
            _place(buf, _celesta_voice(beat * 0.85, f_arp, amp=0.10), (b + ai * 0.5) * beat, pan=-0.3 + 0.6 * (ai % 4) / 3.0)

    melody = [
        (0.0, "D5", 1.0), (1.0, "G5", 1.0), (2.0, "B5", 1.5), (3.5, "A5", 0.5),
        (4.0, "G5", 1.5), (5.5, "E5", 1.0), (6.5, "G5", 1.3),
        (8.0, "E5", 1.0), (9.0, "G5", 1.0), (10.0, "D6", 1.8),
        (12.0, "B5", 1.2), (13.2, "A5", 1.2), (14.5, "F#5", 1.3),
        (16.0, "G5", 0.8), (16.8, "B5", 0.8), (17.6, "D6", 1.4), (19.0, "B5", 0.9),
        (20.0, "G6", 1.6), (21.6, "F#6", 0.9), (22.5, "D6", 1.3),
        (24.0, "E6", 1.2), (25.2, "D6", 1.0), (26.2, "B5", 1.4),
        (28.0, "A5", 1.5), (29.5, "B5", 1.0), (30.5, "G5", 1.3),
    ]
    prev_f = 0.0
    for b, nm, l_b in melody:
        f = N[nm]
        _place(buf, _kawaii_lead(l_b * beat, f, prev_f, amp=0.22), b * beat)
        _place(buf, _celesta_voice(l_b * beat * 1.25, f, amp=0.14), b * beat, pan=0.15)
        prev_f = f

    k_sig = _kick(0.26)
    c_sig = _clap(rng, 0.13)
    for b in range(32):
        if b % 2 == 0:
            _place(drums, k_sig, b * beat, wrap=False)
        else:
            _place(drums, c_sig, b * beat, pan=0.12)
        _place(drums, _shaker(rng, 0.55), (b + 0.5) * beat, pan=-0.18)

    out = _stereo_reverb(buf, decay=0.42, mix=0.28) + drums
    _export_mp3(out, os.path.join(OUT_DIR, "song_moonlight_waltz.mp3"))


def build_sfx() -> None:
    """Warm stereo celesta note chimes, soft hand clap, and dreamy Showtime fanfare."""
    rng = np.random.default_rng(777)
    scale = [523.25, 587.33, 659.25, 698.46, 783.99, 880.00, 987.77]
    for ni, f in enumerate(scale):
        dur = 0.65
        buf = np.zeros((int(dur * SR), 2), dtype=np.float64)
        _place(buf, _celesta_voice(0.50, f, amp=0.32), 0.0, pan=-0.12, wrap=False)
        _place(buf, _rhodes_voice(0.45, f * 0.5, amp=0.16), 0.0, pan=0.12, wrap=False)
        _export_wav(_stereo_reverb(buf, decay=0.32, mix=0.24), os.path.join(OUT_DIR, f"note_{ni}.wav"), norm_db=-3.0)

    cbuf = np.zeros((int(0.24 * SR), 2), dtype=np.float64)
    c = _clap(rng, 0.24)
    cbuf[:len(c), 0] = c
    cbuf[:len(c), 1] = c
    _place(cbuf, _celesta_voice(0.18, 1567.98, amp=0.10), 0.0, pan=0.2, wrap=False)
    _export_wav(_stereo_reverb(cbuf, decay=0.26, mix=0.20), os.path.join(OUT_DIR, "clap.wav"), norm_db=-4.0)

    sbuf = np.zeros((int(1.25 * SR), 2), dtype=np.float64)
    for idx, f in enumerate([523.25, 659.25, 783.99, 1046.50, 1318.51, 1567.98]):
        _place(sbuf, _celesta_voice(0.75, f, amp=0.26), idx * 0.055, pan=-0.35 + idx * 0.14, wrap=False)
    _add_chord_strum(sbuf, [523.25, 659.25, 783.99, 987.77, 1174.66], 0.02, 1.05, amp=0.20)
    _export_wav(_stereo_reverb(sbuf, decay=0.40, mix=0.30), os.path.join(OUT_DIR, "showtime.wav"), norm_db=-2.5)


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    build_lobby()
    build_starlight_pop()
    build_candy_party()
    build_moonlight_waltz()
    build_sfx()
    files = sorted(os.listdir(OUT_DIR))
    print(f"GENERATED {len(files)} STUDIO OGG ASSETS IN {OUT_DIR}:", files)


if __name__ == "__main__":
    main()
