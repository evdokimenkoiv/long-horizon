"""Original deterministic PCM motifs; no samples, speech, network or libraries.

Run from the repository root to reproduce art/audio. Loop layers share tempo
and harmony; foreground notifications are short and capped independently.
"""
from pathlib import Path
import math
import struct
import wave

RATE = 22050
OUT = Path(__file__).resolve().parents[1] / 'art' / 'audio'


def note(buf, start, duration, midi, gain=.1, soft=False):
    hz = 440 * 2 ** ((midi - 69) / 12)
    for j in range(int(duration * RATE)):
        idx = int(start * RATE) + j
        if idx >= len(buf):
            break
        t = j / RATE
        attack = min(1, t / (.22 if soft else .014))
        release = min(1, (duration - t) / .12)
        envelope = attack * release * math.exp(-t * (1 if soft else 5))
        voice = math.sin(math.tau * hz * t) + .17 * math.sin(math.tau * hz * 2 * t)
        buf[idx] += gain * envelope * voice


def write(name, buf):
    assert max(abs(x) for x in buf) < .95, name
    with wave.open(str(OUT / (name + '.wav')), 'wb') as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes(b''.join(struct.pack('<h', round(x * 32767)) for x in buf))


def main():
    OUT.mkdir(exist_ok=True, parents=True)
    for name, notes in {'confirm':[72,76], 'arrival':[67,72,76],
                        'power':[60,67,79], 'build':[64,67,72],
                        'goal':[60,64,67,72,79], 'warning':[64,62]}.items():
        buf = [0.] * int(RATE * (len(notes) * .14 + .6))
        for i, midi in enumerate(notes):
            note(buf, i * .14, .55, midi, .18)
        write(name, buf)
    for layer in range(3):
        buf = [0.] * (RATE * 16)
        for bar, chord in enumerate([(48,55,60),(45,52,60),(53,57,60),(55,59,62)]):
            if layer == 0:
                for midi in chord:
                    note(buf, bar * 4, 3.8, midi, .045, True)
            elif layer == 1:
                for i, midi in enumerate(chord + (chord[1],)):
                    note(buf, bar * 4 + i * .8, .8, midi + 12, .07)
            else:
                for i, midi in enumerate((chord[2]+12,chord[1]+12)):
                    note(buf, bar * 4 + 1 + i * 1.4, 1., midi, .06, True)
        write('island-' + str(layer), buf)
    print('9 original PCM assets; 3 synchronized 16-second layers')


if __name__ == '__main__':
    main()
