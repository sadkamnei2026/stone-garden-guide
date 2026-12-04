"""Генерация фоновых звуков из source_art/sound_recipes.json. Нужен Python 3."""

import json
import math
import random
import struct
import wave
from pathlib import Path
from zlib import crc32


ROOT = Path(__file__).resolve().parents[1]
RATE = 24000

# Вес низкого, среднего и высокого шума, воздуха и меняющегося слоя.
TEXTURES = {
    "grain": ((0.12, 0.29, 0.52, 0.072), (0.20, 0.38, 0.81, 0.13)),
    "grind": ((0.38, 0.67, 0.33, 0.036), (0.56, 0.96, 0.55, 0.05)),
    "breeze": ((0.54, 0.24, 0.11, 0.022), (1.02, 0.31, 0.19, 0.026)),
    "water": ((0.11, 0.48, 0.68, 0.07), (0.22, 0.48, 0.63, 0.12)),
    "pebbles": ((0.19, 0.39, 0.37, 0.035), (0.35, 0.58, 0.75, 0.11)),
    "ice": ((0.60, 0.18, 0.25, 0.045), (0.46, 0.55, 0.42, 0.049)),
    "wood": ((0.19, 0.44, 0.47, 0.045), (0.31, 0.79, 0.82, 0.12)),
    "stone": ((0.29, 0.41, 0.17, 0.023), (0.64, 0.54, 0.51, 0.072)),
    "draft": ((0.36, 0.50, 0.25, 0.025), (0.30, 0.91, 0.42, 0.038)),
    "wind": ((0.43, 0.24, 0.30, 0.041), (0.89, 0.43, 0.41, 0.086)),
}


def swell(time, center, width):
    return math.exp(-((time - center) / width) ** 2)


def noise_scene(style, randomizer, duration):
    if style == "mill":
        def mill(time, low, mid, high, air, rustle):
            # Сухой шелест колосьев переходит в мягкое трение при помоле.
            straw = swell(time, 1.13, 0.94) * (0.49 * high + 0.09 * air)
            turns = swell(time, 2.47, 0.66) + 0.85 * swell(time, 3.76, 0.74)
            return 0.12 * mid + rustle * straw + turns * (0.37 * low + 0.64 * mid + 0.26 * high)
        return mill

    if style == "surf":
        spread = randomizer.uniform(0.84, 1.12)

        def surf(time, low, mid, high, air, rustle):
            waves = swell(time, 1.45, spread) + 0.84 * swell(time, 3.42, spread)
            foam = swell(time, 1.97, 0.79) + 0.93 * swell(time, 3.98, 0.79)
            return (0.33 + waves) * (1.28 * low + 0.26 * mid) + foam * (0.31 * high + 0.045 * air) * rustle
        return surf

    bed, detail = TEXTURES[style]
    gains = [randomizer.uniform(0.78, 1.23) for _ in bed]
    lo, md, hi, ar = [weight * gain for weight, gain in zip(bed, gains)]
    dlo, dmd, dhi, dar = [weight * gain for weight, gain in zip(detail, gains)]
    first = duration * randomizer.uniform(0.24, 0.37)
    second = duration * randomizer.uniform(0.58, 0.77)
    width = randomizer.uniform(0.44, 0.83)

    def ambient(time, low, mid, high, air, rustle):
        gust = swell(time, first, width) + 0.74 * swell(time, second, width * 1.25)
        return (
            lo * low + md * mid + hi * high + ar * air
            + gust * rustle * (dlo * low + dmd * mid + dhi * high + dar * air)
        )

    return ambient


def render(name, style):
    randomizer = random.Random(crc32(name.encode("utf-8")))
    duration = 5.1 if style in {"mill", "surf"} else randomizer.uniform(4.12, 4.65)
    render_sample = noise_scene(style, randomizer, duration)
    length = round(RATE * duration)
    bass = low = mid = fast = rustle = 0.0
    samples = []
    for frame in range(length):
        time = frame / RATE
        noise = randomizer.uniform(-1, 1)
        bass += (noise - bass) * 0.004
        low += (noise - low) * 0.021
        mid += (noise - mid) * 0.082
        fast += (noise - fast) * 0.39
        rustle += (abs(noise) - 0.5 - rustle) * 0.013
        edge = min(time / 0.36, (length - 1 - frame) / (RATE * 0.64), 1.0)
        fade = edge * edge * (3 - 2 * edge)
        samples.append(fade * render_sample(
            time, (low - bass) * 3.8, (mid - low) * 2.4,
            fast - mid, noise - fast, 1.0 + 5.2 * rustle,
        ))

    peak = max(map(abs, samples))
    rms = math.sqrt(sum(value * value for value in samples) / length)
    gain = min(0.75 / peak, 0.093 / rms) * 32767
    pcm = struct.pack(f"<{length}h", *(round(value * gain) for value in samples))
    with wave.open(str(ROOT / "assets" / "audio" / f"{name}.wav"), "wb") as output:
        output.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        output.writeframes(pcm)


if __name__ == "__main__":
    recipes = json.loads((ROOT / "source_art" / "sound_recipes.json").read_text(encoding="utf-8"))
    for name, style in recipes.items():
        render(name, style)
    print(f"{len(recipes)} WAV")
