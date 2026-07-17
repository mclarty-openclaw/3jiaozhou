#!/usr/bin/env python3
"""Compose the three original remaster music loops without external samples."""

from __future__ import annotations

import argparse
import json
import math
import pathlib
import subprocess
import tempfile
import wave

import numpy as np


ROOT = pathlib.Path(__file__).resolve().parents[2]
OUTPUT_DIR = ROOT / "assets/generated/approved/audio/music"
SAMPLE_RATE = 22050
TRACKS = {
    "bgm_base_loop": {"duration": 90.0, "bpm": 80.0, "seed": 4319, "style": "base"},
    "bgm_raid_explore_loop": {"duration": 120.0, "bpm": 88.0, "seed": 8723, "style": "explore"},
    "bgm_raid_combat_layer": {"duration": 60.0, "bpm": 112.0, "seed": 15101, "style": "combat"},
}


def midi_frequency(note: float) -> float:
    return 440.0 * 2.0 ** ((note - 69.0) / 12.0)


def envelope(length: int, duration: float, attack: float, release: float, decay: float = 0.0) -> np.ndarray:
    t = np.arange(length, dtype=np.float32) / SAMPLE_RATE
    result = np.ones(length, dtype=np.float32)
    if attack > 0.0:
        result *= np.minimum(1.0, t / attack)
    if release > 0.0:
        result *= np.minimum(1.0, np.maximum(0.0, (duration - t) / release))
    if decay > 0.0:
        result *= np.exp(-t * decay)
    return result


def synth_wave(frequency: float, length: int, kind: str) -> np.ndarray:
    t = np.arange(length, dtype=np.float32) / SAMPLE_RATE
    phase = 2.0 * np.pi * frequency * t
    if kind == "pad":
        vibrato = 0.018 * np.sin(2.0 * np.pi * 0.22 * t)
        return (
            0.68 * np.sin(phase + vibrato)
            + 0.21 * np.sin(phase * 2.0 + 0.3)
            + 0.11 * np.sin(phase * 3.0 + 0.7)
        )
    if kind == "bass":
        return np.tanh(1.35 * (np.sin(phase) + 0.28 * np.sin(phase * 2.0)))
    if kind == "pluck":
        return (
            0.58 * np.sin(phase)
            + 0.25 * np.sin(phase * 2.0 + 0.2)
            + 0.11 * np.sin(phase * 3.0)
            + 0.06 * np.sin(phase * 5.0 + 0.5)
        )
    if kind == "brass":
        harmonics = sum(np.sin(phase * harmonic) / harmonic for harmonic in range(1, 7))
        return np.tanh(harmonics * 0.9)
    if kind == "metal":
        return (
            0.55 * np.sin(phase)
            + 0.27 * np.sin(phase * 1.414)
            + 0.18 * np.sin(phase * 2.73)
        )
    raise ValueError(f"unknown synth kind: {kind}")


def add_tone(
    audio: np.ndarray,
    start: float,
    duration: float,
    midi_note: float,
    amplitude: float,
    kind: str,
    pan: float,
    attack: float = 0.01,
    release: float = 0.12,
    decay: float = 0.0,
) -> None:
    start_frame = max(0, int(round(start * SAMPLE_RATE)))
    end_frame = min(len(audio), start_frame + int(round(duration * SAMPLE_RATE)))
    length = end_frame - start_frame
    if length <= 0:
        return
    wave_data = synth_wave(midi_frequency(midi_note), length, kind)
    wave_data *= envelope(length, length / SAMPLE_RATE, attack, release, decay) * amplitude
    pan = float(np.clip(pan, -1.0, 1.0))
    left = math.cos((pan + 1.0) * math.pi * 0.25)
    right = math.sin((pan + 1.0) * math.pi * 0.25)
    audio[start_frame:end_frame, 0] += wave_data * left
    audio[start_frame:end_frame, 1] += wave_data * right


def add_kick(audio: np.ndarray, start: float, amplitude: float) -> None:
    duration = 0.45
    start_frame = int(round(start * SAMPLE_RATE))
    end_frame = min(len(audio), start_frame + int(duration * SAMPLE_RATE))
    length = end_frame - start_frame
    if length <= 0:
        return
    t = np.arange(length, dtype=np.float32) / SAMPLE_RATE
    phase = 2.0 * np.pi * (52.0 * t + 48.0 * (1.0 - np.exp(-t * 22.0)) / 22.0)
    body = np.sin(phase) * np.exp(-t * 10.0)
    click = np.sin(2.0 * np.pi * 1800.0 * t) * np.exp(-t * 75.0)
    signal = (body + click * 0.12) * amplitude
    audio[start_frame:end_frame, 0] += signal * 0.72
    audio[start_frame:end_frame, 1] += signal * 0.72


def add_noise_hit(
    audio: np.ndarray,
    rng: np.random.Generator,
    start: float,
    duration: float,
    amplitude: float,
    pan: float,
    tone_note: float | None = None,
) -> None:
    start_frame = int(round(start * SAMPLE_RATE))
    end_frame = min(len(audio), start_frame + int(duration * SAMPLE_RATE))
    length = end_frame - start_frame
    if length <= 0:
        return
    t = np.arange(length, dtype=np.float32) / SAMPLE_RATE
    noise = rng.normal(0.0, 1.0, length).astype(np.float32)
    smooth = np.convolve(noise, np.ones(28, dtype=np.float32) / 28.0, mode="same")
    signal = (noise - smooth) * np.exp(-t * (18.0 if duration < 0.2 else 8.0))
    if tone_note is not None:
        signal += 0.45 * synth_wave(midi_frequency(tone_note), length, "metal") * np.exp(-t * 7.0)
    signal *= amplitude
    left = math.cos((pan + 1.0) * math.pi * 0.25)
    right = math.sin((pan + 1.0) * math.pi * 0.25)
    audio[start_frame:end_frame, 0] += signal * left
    audio[start_frame:end_frame, 1] += signal * right


def section_gain(bar: int, style: str) -> float:
    patterns = {
        "base": (0.58, 0.82, 0.68, 0.96, 0.72, 0.88),
        "explore": (0.54, 0.74, 0.92, 0.66, 1.0, 0.79),
        "combat": (0.68, 0.94, 0.78, 1.06, 0.86, 1.0),
    }
    return patterns[style][(bar // 4) % len(patterns[style])]


def compose_harmony(audio: np.ndarray, style: str, bpm: float, bars: int) -> None:
    beat = 60.0 / bpm
    bar_duration = beat * 4.0
    progressions = {
        "base": ((50, 57, 62, 65), (46, 53, 58, 62), (48, 55, 60, 64), (45, 52, 57, 60)),
        "explore": ((45, 52, 57, 60), (41, 48, 53, 57), (43, 50, 55, 59), (40, 47, 52, 56)),
        "combat": ((38, 45, 50, 53), (39, 46, 51, 55), (36, 43, 48, 51), (38, 45, 50, 53)),
    }
    for bar in range(0, bars, 2):
        chord = progressions[style][(bar // 2) % 4]
        gain = section_gain(bar, style)
        for index, note in enumerate(chord):
            pan = (-0.72, -0.22, 0.28, 0.7)[index]
            add_tone(
                audio,
                bar * bar_duration,
                min(bar_duration * 2.05, len(audio) / SAMPLE_RATE - bar * bar_duration),
                note,
                (0.052 if style != "combat" else 0.038) * gain,
                "pad",
                pan,
                attack=0.5,
                release=0.8,
            )


def compose_base(audio: np.ndarray, bpm: float, bars: int, rng: np.random.Generator) -> None:
    beat = 60.0 / bpm
    bar_duration = beat * 4.0
    bass_roots = (38, 34, 36, 33)
    melody = (0, 3, 7, 10, 7, 5, 3, -2)
    for bar in range(bars):
        gain = section_gain(bar, "base")
        start = bar * bar_duration
        root = bass_roots[(bar // 2) % 4]
        add_tone(audio, start, bar_duration * 0.95, root, 0.115 * gain, "bass", -0.08, 0.04, 0.3, 0.22)
        add_kick(audio, start, 0.15 * gain)
        add_noise_hit(audio, rng, start + beat * 2.0, 0.16, 0.035 * gain, 0.35, tone_note=74)
        for eighth in range(8):
            add_noise_hit(audio, rng, start + eighth * beat * 0.5, 0.055, 0.010 * gain, -0.65 if eighth % 2 == 0 else 0.65)
        if bar % 2 == 1:
            for step in range(4):
                note = 62 + melody[(bar * 2 + step) % len(melody)]
                add_tone(audio, start + step * beat, beat * 0.78, note, 0.052 * gain, "pluck", 0.55 - step * 0.3, 0.005, 0.15, 3.3)
        if bar % 4 == 3:
            add_tone(audio, start + beat * 3.0, beat * 1.8, 81, 0.032 * gain, "metal", 0.7, 0.002, 0.8, 1.8)


def compose_explore(audio: np.ndarray, bpm: float, bars: int, rng: np.random.Generator) -> None:
    beat = 60.0 / bpm
    bar_duration = beat * 4.0
    roots = (33, 29, 31, 28)
    scale = (0, 3, 5, 7, 10, 12, 15, 17)
    for bar in range(bars):
        gain = section_gain(bar, "explore")
        start = bar * bar_duration
        root = roots[(bar // 2) % 4]
        for beat_index in range(4):
            add_tone(audio, start + beat * beat_index, beat * 0.72, root + (7 if beat_index == 3 else 0), 0.10 * gain, "bass", -0.18, 0.01, 0.16, 1.0)
        for kick_beat in (0.0, 2.5):
            add_kick(audio, start + beat * kick_beat, 0.19 * gain)
        add_noise_hit(audio, rng, start + beat, 0.24, 0.05 * gain, -0.28, tone_note=69)
        add_noise_hit(audio, rng, start + beat * 3.0, 0.24, 0.065 * gain, 0.28, tone_note=72)
        for eighth in range(8):
            add_noise_hit(audio, rng, start + eighth * beat * 0.5, 0.07, 0.016 * gain, -0.75 if eighth % 2 == 0 else 0.75)
        density = 4 if (bar // 4) % 2 == 0 else 8
        for step in range(density):
            time = start + step * bar_duration / density
            note = 57 + scale[(bar * 3 + step * 2) % len(scale)]
            add_tone(audio, time, beat * 0.52, note, 0.045 * gain, "pluck", math.sin(step * 1.7) * 0.72, 0.003, 0.1, 4.0)
        if bar % 4 == 3:
            add_tone(audio, start + beat * 2.5, beat * 1.35, 76, 0.042 * gain, "metal", 0.8, 0.002, 0.6, 2.2)


def compose_combat(audio: np.ndarray, bpm: float, bars: int, rng: np.random.Generator) -> None:
    beat = 60.0 / bpm
    bar_duration = beat * 4.0
    roots = (38, 39, 36, 38)
    ostinato = (0, 0, 7, 1, 0, 10, 7, 1)
    for bar in range(bars):
        gain = section_gain(bar, "combat")
        start = bar * bar_duration
        root = roots[(bar // 2) % 4]
        for eighth in range(8):
            add_tone(audio, start + eighth * beat * 0.5, beat * 0.42, root + ostinato[eighth], 0.082 * gain, "bass", -0.12, 0.004, 0.08, 2.7)
            add_noise_hit(audio, rng, start + eighth * beat * 0.5, 0.055, 0.022 * gain, -0.78 if eighth % 2 == 0 else 0.78)
        for kick_beat in (0.0, 1.5, 2.5):
            add_kick(audio, start + beat * kick_beat, 0.25 * gain)
        for snare_beat in (1.0, 3.0):
            add_noise_hit(audio, rng, start + beat * snare_beat, 0.28, 0.10 * gain, 0.15 if snare_beat == 1.0 else -0.15, tone_note=62)
        if bar % 2 == 0:
            for note_index, note in enumerate((root + 12, root + 19, root + 25)):
                add_tone(audio, start, beat * 1.25, note, 0.055 * gain, "brass", (-0.5, 0.0, 0.5)[note_index], 0.035, 0.18, 0.7)
        if bar % 4 == 3:
            for step in range(4):
                add_tone(audio, start + beat * (2.0 + step * 0.5), beat * 0.44, 74 + (0, 1, 7, 10)[step], 0.055 * gain, "metal", -0.6 + step * 0.4, 0.002, 0.08, 4.5)


def add_atmosphere(audio: np.ndarray, rng: np.random.Generator, style: str) -> None:
    noise_left = rng.normal(0.0, 1.0, len(audio)).astype(np.float32)
    noise_right = rng.normal(0.0, 1.0, len(audio)).astype(np.float32)
    high_left = noise_left - np.roll(noise_left, 37)
    high_right = noise_right - np.roll(noise_right, 53)
    level = 0.0025 if style == "base" else 0.0035
    audio[:, 0] += high_left * level
    audio[:, 1] += high_right * level


def master(audio: np.ndarray) -> np.ndarray:
    dry = audio.copy()
    for delay_seconds, gain in ((0.13, 0.10), (0.29, 0.075), (0.47, 0.045)):
        delay = int(delay_seconds * SAMPLE_RATE)
        audio[delay:, 0] += dry[:-delay, 1] * gain
        audio[delay:, 1] += dry[:-delay, 0] * gain
    audio = np.tanh(audio * 1.45)
    fade = int(0.06 * SAMPLE_RATE)
    blend = np.linspace(0.0, 1.0, fade, dtype=np.float32)[:, None]
    audio[-fade:] = audio[-fade:] * (1.0 - blend) + audio[0:1] * blend
    peak = float(np.max(np.abs(audio)))
    if peak > 0.0:
        audio *= 0.91 / peak
    return audio.astype(np.float32)


def write_ogg(audio: np.ndarray, output: pathlib.Path, title: str) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    pcm = np.clip(audio, -1.0, 1.0)
    pcm = (pcm * 32767.0).astype("<i2")
    with tempfile.TemporaryDirectory(prefix="3jiaozhou-remaster-music-") as temporary:
        wav_path = pathlib.Path(temporary) / f"{title}.wav"
        with wave.open(str(wav_path), "wb") as handle:
            handle.setnchannels(2)
            handle.setsampwidth(2)
            handle.setframerate(SAMPLE_RATE)
            handle.writeframes(pcm.tobytes())
        subprocess.run(
            [
                "ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-y",
                "-i", str(wav_path), "-ar", "44100", "-ac", "2",
                "-c:a", "vorbis", "-strict", "experimental", "-q:a", "6",
                "-metadata", f"title={title}", str(output),
            ],
            check=True,
        )


def compose_asset(asset_id: str, output: pathlib.Path | None = None) -> pathlib.Path:
    settings = TRACKS[asset_id]
    duration = float(settings["duration"])
    bpm = float(settings["bpm"])
    style = str(settings["style"])
    rng = np.random.default_rng(int(settings["seed"]))
    audio = np.zeros((int(round(duration * SAMPLE_RATE)), 2), dtype=np.float32)
    bars = int(round(duration / (60.0 / bpm * 4.0)))
    compose_harmony(audio, style, bpm, bars)
    if style == "base":
        compose_base(audio, bpm, bars, rng)
    elif style == "explore":
        compose_explore(audio, bpm, bars, rng)
    else:
        compose_combat(audio, bpm, bars, rng)
    add_atmosphere(audio, rng, style)
    output = output or OUTPUT_DIR / f"{asset_id}.ogg"
    write_ogg(master(audio), output, asset_id)
    return output


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("asset_ids", nargs="*")
    args = parser.parse_args()
    requested = args.asset_ids or list(TRACKS)
    for asset_id in requested:
        if asset_id not in TRACKS:
            parser.error(f"unknown asset id: {asset_id}")
        output = compose_asset(asset_id)
        print(f"composed {asset_id}: {output.relative_to(ROOT)}")
    provenance = {
        "generator": "tools/assets/compose_remaster_music.py",
        "license_basis": "original_project_asset",
        "redistributable": True,
        "tracks": TRACKS,
        "arrangement": "multi-layer pads, bass, melodic plucks, found-metal percussion, stereo ambience and section dynamics",
    }
    provenance_path = ROOT / "assets/generated/approved/remaster/music_provenance.json"
    provenance_path.write_text(json.dumps(provenance, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
