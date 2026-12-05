"""Генерация звуковых сцен из source_art/sound_recipes.json. Нужен Python 3."""

import json
import math
import random
import struct
import wave
from pathlib import Path
from zlib import crc32


ROOT = Path(__file__).resolve().parents[1]
RATE = 24000

# Длина и затухание соответствуют художественной сцене, а не измерениям породы.
# Событие записано в виде (время, приём, длительность, характер, громкость).
SCENES = {
    "mill": [(0.18, "grains", 0.82, 0.72, 0.53), (0.93, "grind", 3.76, 0.36, 0.94),
             (2.33, "grains", 0.57, 0.58, 0.25), (4.09, "grains", 0.74, 0.66, 0.37)],
    "grain_pour": [(0.21, "grains", 0.46, 0.72, 0.59), (1.01, "grains", 1.35, 0.86, 0.93),
                   (2.76, "grains", 0.98, 0.52, 0.51)],
    "sandstone": [(0.19, "scrape", 0.88, 0.68, 0.78), (1.35, "grains", 0.65, 0.82, 0.53),
                  (2.26, "scrape", 1.19, 0.82, 0.89), (3.45, "grains", 0.57, 0.61, 0.38)],
    "ridges": [(0.19, "scrape", 0.32, 0.68, 0.72), (0.67, "scrape", 0.31, 0.86, 0.65),
               (1.23, "scrape", 0.41, 0.53, 0.88), (2.00, "scrape", 1.25, 0.76, 0.77),
               (3.31, "grains", 0.65, 0.70, 0.43)],
    "layers": [(0.25, "scrape", 1.18, 0.48, 0.86), (1.82, "scrape", 0.93, 0.75, 0.67),
               (2.92, "grains", 0.91, 0.71, 0.47)],
    "limestone": [(0.22, "scrape", 0.55, 0.42, 0.58), (0.83, "crumbles", 0.92, 0.67, 0.78),
                  (2.11, "scrape", 0.64, 0.34, 0.47), (2.83, "crumbles", 1.05, 0.50, 0.69)],
    "contrast": [(0.25, "scrape", 1.13, 0.86, 0.93), (1.55, "grains", 0.46, 0.71, 0.35),
                 (2.28, "scrape", 0.57, 0.34, 0.54), (2.89, "crumbles", 1.14, 0.52, 0.71)],
    "shallows": [(0.15, "grains", 0.86, 0.48, 0.43), (0.71, "wash", 1.47, 0.26, 0.60),
                 (1.36, "water", 0.99, 0.40, 0.50), (2.59, "grains", 0.76, 0.55, 0.49),
                 (3.15, "wash", 1.07, 0.34, 0.39)],
    "backwash": [(0.15, "wash", 1.67, 0.45, 0.64), (1.20, "grains", 1.43, 0.56, 0.52),
                 (2.58, "water", 0.89, 0.47, 0.72), (3.55, "water", 0.66, 0.44, 0.37)],
    "ripples": [(0.21, "water", 0.64, 0.51, 0.69), (0.71, "grains", 0.57, 0.61, 0.44),
                (1.54, "wash", 0.92, 0.26, 0.53), (2.23, "water", 0.55, 0.58, 0.69),
                (2.96, "grains", 0.46, 0.68, 0.47), (3.58, "wash", 0.71, 0.27, 0.44)],
    "pool": [(0.20, "water", 0.64, 0.39, 0.78), (0.88, "wash", 0.66, 0.32, 0.40),
             (1.72, "water", 1.02, 0.48, 0.79), (3.12, "water", 0.91, 0.56, 0.58)],
    "surf": [(0.13, "wash", 2.39, 0.34, 0.96), (1.41, "water", 0.83, 0.42, 0.48),
             (2.32, "wash", 2.68, 0.58, 1.00), (3.80, "water", 1.24, 0.51, 0.53)],
    "hollow": [(0.25, "air", 1.15, 0.39, 0.60), (1.67, "air", 1.18, 0.53, 0.94),
               (3.11, "air", 1.06, 0.44, 0.47)],
    "glacier": [(0.19, "scrape", 1.48, 0.15, 0.79), (0.76, "fractures", 0.96, 0.65, 0.48),
                (1.88, "slide", 1.33, 0.14, 0.75), (2.98, "roll", 1.45, 0.28, 0.63)],
    "rolling": [(0.22, "roll", 1.25, 0.57, 0.80), (2.16, "roll", 1.59, 0.38, 0.84)],
    "stone_edge": [(0.29, "slide", 1.22, 0.47, 0.83), (1.88, "scrape", 0.72, 0.34, 0.71),
                   (2.92, "slide", 1.03, 0.42, 0.64)],
    "fracture": [(0.22, "slide", 0.89, 0.33, 0.53), (1.17, "fractures", 0.59, 0.52, 0.82),
                 (2.19, "fractures", 0.71, 0.68, 0.73), (3.06, "crumbles", 0.85, 0.59, 0.62)],
    "wood": [(0.23, "creak", 1.15, 0.37, 0.65), (1.49, "creak", 0.67, 0.48, 0.62),
             (2.27, "fractures", 0.78, 0.53, 0.66), (3.15, "grains", 1.08, 0.85, 0.58)],
    "serpentine": [(0.27, "slide", 1.42, 0.44, 0.87), (2.04, "slide", 1.17, 0.57, 0.80),
                   (3.34, "scrape", 0.71, 0.37, 0.40)],
    "leaves": [(0.19, "rustle", 0.86, 0.75, 0.73), (1.33, "rustle", 1.21, 0.53, 0.88),
               (3.02, "rustle", 0.86, 0.70, 0.60)],
    "concrete": [(0.21, "roll", 0.82, 0.44, 0.65), (1.36, "scrape", 0.80, 0.26, 0.78),
                 (2.45, "roll", 1.35, 0.31, 0.92)],
}


def shape(position, attack, release):
    edge = min(position / attack, (1 - position) / release, 1.0)
    return edge * edge * (3.0 - 2.0 * edge)


def friction(kind, length, color, rng):
    """Протяжённый жест. Случайные изменения контакта разбивают ровное шипение."""
    cutoff, separation, flutter, speed, texture = {
        "scrape": (0.017, 0.105, 0.33, 35, 0.56),
        "slide": (0.011, 0.057, 0.07, 12, 0.22),
        "grind": (0.012, 0.093, 0.21, 33, 0.46),
        "wash": (0.014, 0.095, 0.20, 17, 0.53),
        "rustle": (0.06, 0.35, 0.75, 39, 0.65),
        "air": (0.021, 0.10, 0.09, 10, 0.21),
        "creak": (0.013, 0.10, 0.34, 22, 0.26),
    }[kind]
    low = slow = bright = phase = 0.0
    period = RATE / speed
    position = 0.0
    contact = 0.85
    next_contact = rng.uniform(0.55, 1.0)
    duration = length / RATE
    for frame in range(length):
        progress = frame / length
        if position >= period:
            position = 0.0
            contact, next_contact = next_contact, rng.uniform(0.28, 1.0)
            period = RATE / speed * rng.uniform(0.56, 1.45)
        roughness = contact + (next_contact - contact) * (position / period)
        position += 1
        noise = rng.uniform(-1, 1)
        low += (noise - low) * cutoff
        slow += (noise - slow) * (cutoff * 0.20)
        bright += (noise - bright) * (separation * (0.65 + color))
        sound = (low - slow) * (3.65 - color) + (bright - low) * texture
        if kind == "creak":
            phase += math.tau / RATE * (150 + 260 * color) * (1.0 - 0.42 * progress + 0.25 * roughness)
            sound += 0.32 * (math.sin(phase) + 0.32 * math.sin(phase * 2.31)) * roughness
        elif kind == "air":
            phase += math.tau / RATE * (160 + 285 * color + 38 * roughness)
            sound += 0.07 * math.sin(phase)
        elif kind == "grind":
            rotation = frame / RATE / (0.82 + 0.21 * progress)
            sound *= 0.60 + 0.40 * math.sin(math.pi * rotation) ** 2
        elif kind == "wash":
            sound += 0.48 * color * (bright - low) * progress
            sound *= 0.76 + 0.24 * math.sin(math.pi * progress * 3.0) ** 2
        envelope = shape(progress, 0.34 if kind == "wash" else min(0.15 / duration, 0.30),
                         0.54 if kind == "wash" else 0.26)
        yield sound * envelope * (1.0 - flutter + flutter * roughness)


def particle(kind, length, color, rng):
    """Один короткий контакт или пузырёк с быстро затухающим хвостом."""
    base, scale, sweep, roughness = {
        "grains": (470, 1480, 0.17, 0.82),
        "crumbles": (380, 1090, 0.22, 0.86),
        "roll": (135, 380, 0.18, 0.40),
        "fractures": (250, 940, 0.25, 0.74),
        "water": (235, 1230, -0.64, 0.16),
    }[kind]
    frequency = (base + scale * color) * rng.uniform(0.73, 1.30)
    ratio = rng.uniform(2.53, 3.77)
    phase = low = 0.0
    for frame in range(length):
        progress = frame / length
        phase += math.tau * frequency / RATE * (1 - sweep * progress)
        noise = rng.uniform(-1, 1)
        low += (noise - low) * (0.22 + color * 0.21)
        resonance = math.sin(phase) + 0.23 * math.sin(phase * ratio) * (1 - progress)
        envelope = min(1.0, progress * 35) * (1 - progress) ** 3
        yield envelope * ((1 - roughness) * resonance + roughness * low * 2.2)


def scatter(output, start, length, kind, color, volume, rng):
    rate, min_ms, max_ms = {
        "grains": (72, 10, 32),
        "crumbles": (37, 13, 43),
        "roll": (18, 30, 101),
        "fractures": (13, 15, 62),
        "water": (12, 21, 115),
    }[kind]
    frame = rng.randrange(1, 24)
    while frame < length:
        progress = frame / length
        strength = shape(progress, 0.21, 0.37) * rng.uniform(0.36, 1.0)
        size = min(round(RATE / 1000 * rng.uniform(min_ms, max_ms)), length - frame)
        tint = max(0.04, min(0.98, color + rng.uniform(-0.25, 0.25) - 0.16 * progress))
        for i, value in enumerate(particle(kind, size, tint, rng), start + frame):
            output[i] += value * volume * strength
        pace = (0.56 + progress * 1.18) if kind == "roll" else (1.12 - 0.55 * math.sin(math.pi * progress))
        frame += max(1, round(RATE * pace / rate * rng.uniform(0.44, 1.79)))


def render(name, style):
    rng = random.Random(crc32(name.encode("utf-8")))
    time_scale = rng.uniform(0.94, 1.08)
    events = [
        (round(RATE * time * time_scale), kind, round(RATE * duration * time_scale),
         color * rng.uniform(0.84, 1.13), volume * rng.uniform(0.86, 1.11))
        for time, kind, duration, color, volume in SCENES[style]
    ]
    length = max(at + frames for at, _, frames, _, _ in events) + round(RATE * 0.27)
    output = [0.0] * length
    for at, kind, frames, color, volume in events:
        if kind in {"grains", "crumbles", "roll", "fractures", "water"}:
            scatter(output, at, frames, kind, color, volume, rng)
        else:
            for index, value in enumerate(friction(kind, frames, color, rng), at):
                output[index] += volume * value

    # Сохраняем заряд коротких контактов и оставляем запас до клиппинга.
    peak = max(map(abs, output))
    rms = math.sqrt(sum(value * value for value in output) / length)
    gain = min(0.74 / peak, 0.108 / rms) * 32767
    pcm = struct.pack(f"<{length}h", *(round(value * gain) for value in output))
    with wave.open(str(ROOT / "assets" / "audio" / f"{name}.wav"), "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        file.writeframes(pcm)


if __name__ == "__main__":
    recipes = json.loads((ROOT / "source_art" / "sound_recipes.json").read_text(encoding="utf-8"))
    unknown = set(recipes.values()) - SCENES.keys()
    if unknown:
        raise ValueError(f"Неизвестные звуковые сцены: {', '.join(sorted(unknown))}")
    for name, style in recipes.items():
        render(name, style)
    print(f"{len(recipes)} WAV, {len(set(recipes.values()))} типов сцен")
