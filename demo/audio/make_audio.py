"""Generates every sound in the demo. Needs only Python's standard library.

    python demo/audio/make_audio.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 22050
HERE = Path(__file__).parent
random.seed(7)


def silence(seconds):
    return [0.0] * int(seconds * RATE)


def add_note(out, start, freq, length, volume, partials=((1, 1.0),), attack=0.004, decay=5.0, loop=False):
    first = int(start * RATE)
    for i in range(int(length * RATE)):
        t = i / RATE
        k = first + i
        if loop:
            k %= len(out)
        elif k >= len(out):
            break
        fade = min(1.0, t / attack) * math.exp(-decay * t / length) * min(1.0, (length - t) / 0.02)
        out[k] += volume * fade * sum(a * math.sin(2 * math.pi * freq * p * t) for p, a in partials)


def save(name, samples, peak):
    top = max(abs(s) for s in samples)
    data = b"".join(struct.pack("<h", int(32767 * peak * s / top)) for s in samples)
    with wave.open(str(HERE / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(data)


BELL = ((1, 1.0), (2.01, 0.35), (3.9, 0.12))
SOFT = ((1, 1.0), (2, 0.2))

catch = silence(0.35)
add_note(catch, 0.0, 988, 0.2, 0.7, BELL)
add_note(catch, 0.05, 1480, 0.3, 1.0, BELL)
save("catch", catch, 0.5)

moth = silence(0.5)
smooth = 0.0
for i in range(len(moth)):
    t = i / RATE
    smooth += 0.12 * (random.uniform(-1, 1) - smooth)
    flutter = 0.5 + 0.5 * math.sin(2 * math.pi * 26 * t)
    moth[i] = (1.8 * smooth * flutter + 0.9 * math.sin(2 * math.pi * (150 - 120 * t) * t)) * math.exp(-7 * t)
save("moth", moth, 0.65)

tick = silence(0.12)
add_note(tick, 0.0, 660, 0.12, 1.0, SOFT)
save("tick", tick, 0.35)

go = silence(0.5)
add_note(go, 0.0, 660, 0.45, 0.8, BELL)
add_note(go, 0.0, 990, 0.5, 0.8, BELL)
save("go", go, 0.45)

click = silence(0.08)
add_note(click, 0.0, 440, 0.08, 1.0, SOFT, decay=7)
save("click", click, 0.3)

win = silence(1.6)
for i, note in enumerate([523.25, 659.25, 783.99, 1046.5]):
    add_note(win, i * 0.11, note, 1.2, 0.8, BELL)
save("win", win, 0.5)

lose = silence(1.1)
for i, note in enumerate([440.0, 392.0, 329.63]):
    add_note(lose, i * 0.18, note, 0.7, 0.8, SOFT)
save("lose", lose, 0.4)

owned = silence(2.6)
for i, note in enumerate([392.0, 523.25, 659.25, 783.99, 1046.5, 1318.5]):
    add_note(owned, i * 0.09, note, 1.9, 0.7, BELL)
for note in (261.63, 329.63, 392.0):
    add_note(owned, 0.55, note, 2.0, 0.6, SOFT, attack=0.05, decay=3)
save("owned", owned, 0.55)

# A 19.2 second loop: soft chords, a music-box melody and distant crickets.
BEAT = 0.6
music = silence(32 * BEAT)
chords = [(220.0, 261.63, 329.63), (174.61, 220.0, 261.63), (261.63, 329.63, 392.0), (196.0, 246.94, 293.66)] * 2
for bar, chord in enumerate(chords):
    for note in chord:
        for detune in (0.998, 1.003):
            add_note(music, bar * 4 * BEAT, note * detune / 2, 3.0, 0.1, SOFT, attack=0.6, decay=1.6, loop=True)
melody = {
    0: 659.25, 1.5: 783.99, 2: 880.0, 4: 659.25, 5.5: 587.33, 6: 523.25, 8: 659.25, 9: 783.99, 10.5: 1046.5,
    12: 987.77, 14: 783.99, 16: 880.0, 17.5: 1046.5, 18: 880.0, 20: 698.46, 21.5: 659.25, 22: 523.25,
    24: 587.33, 25: 659.25, 26.5: 783.99, 28: 587.33, 30: 493.88,
}
for beat, note in melody.items():
    add_note(music, beat * BEAT, note, 1.8, 0.24, BELL, loop=True)
for chirp in range(12):
    start = chirp * 1.6 + 0.3
    for pulse in range(4):
        add_note(music, start + pulse * 0.05, 4150, 0.035, 0.035, attack=0.01, decay=1, loop=True)
save("music", music, 0.4)
