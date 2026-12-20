"""Renders the game's sounds offline, as the one_note addon would play them, and measures them.

    python tools/render_sounds.py [OUT_DIR] [--only NAME,NAME]
    python tools/render_sounds.py [OUT_DIR] --music [SECONDS]

With --music it renders the battle theme (audio/battle_theme.tres, a MusicTheme) instead, once
per mood (calm, plan, heroes, and plan with danger), SECONDS long (default 88, one pass of its
chord chart), as music_<mood>.wav and .png with the same numbers, plus "voices": the most notes
ringing at once, against the kit's voice pool. Fades between moods are not rendered.

Reads data/sounds.tres (SoundBook) and the sample in audio/sound_kit.tres, and writes to OUT_DIR
(default .sound_renders/):

  <name>.wav       the sound, 44.1 kHz mono (cluster pitches are random: one take)
  <name>.png       its spectrogram, 0-8 kHz, log frequency, with a line at 300 Hz
  report.html      every sound: a player, its spectrogram and its numbers
  report.md        the numbers as a table

The numbers, per sound:
  length   seconds until it falls silent
  peak     loudest sample, dBFS (above 0 clips)
  loud     RMS loudness while it sounds, dBFS
  phone    the same after cutting everything under 300 Hz, roughly what a phone speaker plays
  low      share of its energy under 300 Hz (high: it mostly vanishes on a phone)

It models what the addon does: each note plays the sample repitched (resampled), cut off by a
50 ms fade; a glide tweens pitch_scale linearly, fades in over its attack from -40 dB, then fades
out over 100 ms. It does not model the browser's mixing, so trust the comparisons more than the
absolute levels. Needs only numpy.
"""

import json
import pathlib
import re
import struct
import sys
import wave
import zlib

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parent.parent
RATE = 44100
FLOOR_DB = -60.0


def load_book() -> dict:
    text = (ROOT / "data" / "sounds.tres").read_text(encoding="utf-8")
    body = text.split("sounds = ", 1)[1]
    body = body[: body.rindex("}") + 1]
    return json.loads(body)


def load_kit() -> tuple[np.ndarray, int]:
    kit = (ROOT / "audio" / "sound_kit.tres").read_text(encoding="utf-8")
    path = re.search(r'type="AudioStream" path="res://([^"]+)"', kit).group(1)
    base = int(re.search(r"base_note = (\d+)", kit).group(1))
    with wave.open(str(ROOT / path)) as w:
        frames = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2").astype(np.float64) / 32768.0
        if w.getnchannels() == 2:
            frames = frames.reshape(-1, 2).mean(axis=1)
        assert w.getframerate() == RATE, "the renderer assumes a 44.1 kHz sample"
    return frames, base


class Mixer:
    def __init__(self, sample: np.ndarray, base: int, seconds: float = 6.0) -> None:
        self.sample = sample
        self.base = base
        self.out = np.zeros(int(RATE * seconds))

    def pitch(self, note: float) -> float:
        return 2.0 ** ((note - self.base) / 12.0)

    def _voice(self, start: float, pitch_curve, gain_db_curve, length: float) -> None:
        n = int(length * RATE)
        t = np.arange(n) / RATE
        position = np.cumsum(pitch_curve(t)) - pitch_curve(t)[0]  # source sample index per frame
        alive = position < len(self.sample) - 1
        position = position[alive]
        t = t[alive]
        i = position.astype(int)
        frac = position - i
        signal = self.sample[i] * (1 - frac) + self.sample[i + 1] * frac
        signal *= 10.0 ** (gain_db_curve(t) / 20.0)
        s = int(start * RATE)
        end = min(s + len(signal), len(self.out))
        self.out[s:end] += signal[: end - s]

    def note(self, delay: float, note: float, duration: float, db: float) -> None:
        hold = max(duration - 0.05, 0.0)
        p = self.pitch(note)

        def gain(t: np.ndarray) -> np.ndarray:
            return np.where(t < hold, db, db + (FLOOR_DB - db) * np.clip((t - hold) / 0.05, 0, 1))

        self._voice(delay, lambda t: np.full_like(t, p), gain, hold + 0.05)

    def glide(self, delay: float, start: float, end: float, duration: float, db: float, attack: float) -> None:
        p0, p1 = self.pitch(start), self.pitch(end)
        body = max(duration, attack)

        def pitch(t: np.ndarray) -> np.ndarray:
            return np.where(t < duration, p0 + (p1 - p0) * np.clip(t / duration, 0, 1), p1)

        def gain(t: np.ndarray) -> np.ndarray:
            rising = -40.0 + (db + 40.0) * np.clip(t / attack, 0, 1) if attack > 0 else np.full_like(t, db)
            fading = db + (FLOOR_DB - db) * np.clip((t - body) / 0.1, 0, 1)
            return np.where(t < body, rising, fading)

        self._voice(delay, pitch, gain, body + 0.1)

    def play(self, sound: dict, rng: np.random.Generator) -> None:
        loud = float(sound.get("volume", 0.0))
        shift = 0.0  # a sound's jitter shifts each play at random; this renders the centre pitch
        for step in sound["steps"]:
            kind, delay = step[0], float(step[1])
            if kind == "note":
                self.note(delay, step[2] + shift, step[3], step[4] + loud)
            elif kind == "glide":
                self.glide(delay, step[2] + shift, step[3] + shift, step[4], step[5] + loud, step[6])
            elif kind == "cluster":
                _, _, count, flo, fhi, tlo, thi, duration, db, attack = step
                for _ in range(int(count)):
                    self.glide(delay, rng.uniform(flo, fhi) + shift, rng.uniform(tlo, thi) + shift,
                               duration, db + loud, attack)
            else:
                raise ValueError(f"unknown step {kind}")

    def take(self) -> np.ndarray:
        audible = np.nonzero(np.abs(self.out) > 10 ** (FLOOR_DB / 20))[0]
        return self.out[: audible[-1] + 1] if len(audible) else self.out[:1]


def db(x: float) -> float:
    return 20.0 * np.log10(max(x, 1e-9))


def high_passed(signal: np.ndarray, cutoff: float = 300.0) -> np.ndarray:
    spectrum = np.fft.rfft(signal)
    freqs = np.fft.rfftfreq(len(signal), 1 / RATE)
    spectrum[freqs < cutoff] = 0
    return np.fft.irfft(spectrum, len(signal))


def measure(signal: np.ndarray) -> dict:
    sounding = signal[np.abs(signal) > 10 ** (-40 / 20)]
    rms = np.sqrt(np.mean(sounding ** 2)) if len(sounding) else 0.0
    phone = high_passed(signal)
    phone_sounding = phone[np.abs(signal) > 10 ** (-40 / 20)]
    phone_rms = np.sqrt(np.mean(phone_sounding ** 2)) if len(phone_sounding) else 0.0
    total = np.sum(signal ** 2)
    return {
        "length": len(signal) / RATE,
        "peak": db(float(np.max(np.abs(signal)))),
        "loud": db(rms),
        "phone": db(phone_rms),
        "low": 1.0 - (np.sum(phone ** 2) / total if total > 0 else 0.0),
    }


def spectrogram_png(signal: np.ndarray, path: pathlib.Path) -> None:
    window, hop, height = 2048, 256, 160
    padded = np.concatenate([signal, np.zeros(window)])
    frames = max(1, (len(padded) - window) // hop)
    columns = np.stack([np.abs(np.fft.rfft(padded[k * hop:k * hop + window] * np.hanning(window)))
                        for k in range(frames)], axis=1)
    freqs = np.fft.rfftfreq(window, 1 / RATE)
    edges = np.geomspace(30.0, 8000.0, height + 1)  # log frequency, low at the bottom
    rows = []
    for lo, hi in zip(edges[:-1], edges[1:]):
        band = (freqs >= lo) & (freqs < hi)
        rows.append(columns[band].max(axis=0) if band.any() else columns[np.argmin(np.abs(freqs - lo))])
    image = 20 * np.log10(np.maximum(np.array(rows[::-1]), 1e-6))
    image = np.clip((image - image.max() + 60) / 60, 0, 1)  # the top 60 dB of this sound
    cutoff_row = height - 1 - int(np.searchsorted(edges, 300.0))
    pixels = np.zeros((height, frames, 3), dtype=np.uint8)
    pixels[..., 0] = (np.clip(image * 1.6, 0, 1) * 255).astype(np.uint8)
    pixels[..., 1] = (np.clip(image * 1.6 - 0.6, 0, 1) * 255).astype(np.uint8)
    pixels[..., 2] = (np.clip(0.4 - image, 0, 0.4) * 255 + np.clip(image * 2 - 1.4, 0, 1) * 155).astype(np.uint8)
    pixels[cutoff_row, :, :] = (90, 200, 255)
    write_png(path, pixels)


def write_png(path: pathlib.Path, pixels: np.ndarray) -> None:
    height, width, _ = pixels.shape
    raw = b"".join(b"\x00" + pixels[y].tobytes() for y in range(height))

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    path.write_bytes(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0))
                     + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def write_wav(path: pathlib.Path, signal: np.ndarray) -> None:
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(signal, -1, 1) * 32767).astype("<i2").tobytes())


LETTERS = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
MOODS = {"calm": ("calm", False), "plan": ("plan", False), "heroes": ("heroes", False),
         "danger": ("plan", True)}


def load_theme() -> tuple[dict, float]:
    text = (ROOT / "audio" / "battle_theme.tres").read_text(encoding="utf-8")
    body = text.split("layers = ", 1)[1]
    step = 60.0 / float(re.search(r"bpm = ([\d.]+)", text).group(1)) \
        / int(re.search(r"steps_per_beat = (\d+)", text).group(1))
    return json.loads(body[: body.rindex("}") + 1]), step


def note_number(token: str) -> int | None:
    """MusicTheme.note_number: "C4" -> 60. None for a rest or hold."""
    if token in (".", "-"):
        return None
    semitone = LETTERS[token[0]]
    octave = token[1:]
    if octave.startswith("#"):
        semitone, octave = semitone + 1, octave[1:]
    elif octave.startswith("b"):
        semitone, octave = semitone - 1, octave[1:]
    return semitone + (int(octave) + 1) * 12


def render_music(sample: np.ndarray, base: int, mood: str, seconds: float) -> tuple[np.ndarray, int]:
    """The theme as LayeredMusic plays it with `mood` settled; and the most notes ringing at once."""
    layers, step = load_theme()
    name, danger = MOODS[mood]
    mixer = Mixer(sample, base, seconds + 5.0)
    spans = []
    for layer in layers.values():
        if not (name in layer["moods"] or (danger and "danger" in layer["moods"])):
            continue
        tokens = layer["track"].split()
        for k in range(int(seconds / step)):
            note = note_number(tokens[k % len(tokens)])
            if note is None:
                continue
            held = 1
            while held < len(tokens) and tokens[(k + held) % len(tokens)] == "-":
                held += 1
            mixer.note(k * step, note, held * step, float(layer["volume"]))
            ring = min(held * step, len(sample) / RATE / mixer.pitch(note))
            spans.append((k * step, k * step + ring))
    edges = sorted([(a, 1) for a, _ in spans] + [(b, -1) for _, b in spans])
    voices = most = 0
    for _, change in edges:
        voices += change
        most = max(most, voices)
    return mixer.out[: int(seconds * RATE)], most


def main_music(out: pathlib.Path, seconds: float) -> None:
    sample, base = load_kit()
    pool = int(re.search(r"voices = (\d+)", (ROOT / "audio" / "sound_kit.tres").read_text(encoding="utf-8"))
               .group(1)) if "voices = " in (ROOT / "audio" / "sound_kit.tres").read_text(encoding="utf-8") else 32
    table = ["| mood | peak dB | loud dB | phone dB | low % | voices |", "|---|---|---|---|---|---|"]
    html = ["<!doctype html><meta charset=utf-8><title>Battle theme</title><style>body{font:14px sans-serif;"
            "background:#16121f;color:#ddd}div{margin:12px 0}img{display:block;height:160px;max-width:100%}"
            "b{color:#fc6}</style><h1>Battle theme</h1>"]
    for mood in MOODS:
        signal, most = render_music(sample, base, mood, seconds)
        write_wav(out / f"music_{mood}.wav", signal)
        spectrogram_png(signal[: RATE * 20], out / f"music_{mood}.png")
        m = measure(signal)
        table.append(f"| {mood} | {m['peak']:.1f} | {m['loud']:.1f} | {m['phone']:.1f} | {m['low'] * 100:.0f} | "
                     f"{most} of {pool} |")
        html.append(f"<div><b>{mood}</b>: peak {m['peak']:.1f} dB, loud {m['loud']:.1f} dB, on a phone "
                    f"{m['phone']:.1f} dB, {m['low'] * 100:.0f}% under 300 Hz, up to {most} notes at once"
                    f"<audio controls src='music_{mood}.wav'></audio><img src='music_{mood}.png'></div>")
    (out / "music.md").write_text("\n".join(table) + "\n", encoding="utf-8")
    (out / "music.html").write_text("\n".join(html), encoding="utf-8")
    print("\n".join(table))
    print(f"\nwrote {len(MOODS)} renders of {seconds:.0f} s to {out} (music.html)")


def main() -> None:
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    out = pathlib.Path(args[0]) if args and not args[0].replace(".", "").isdigit() else ROOT / ".sound_renders"
    if "--music" in sys.argv:
        out.mkdir(parents=True, exist_ok=True)
        after = sys.argv[sys.argv.index("--music") + 1:]
        main_music(out, float(after[0]) if after and after[0].replace(".", "").isdigit() else 88.0)
        return
    only = None
    if "--only" in sys.argv:
        only = set(sys.argv[sys.argv.index("--only") + 1].split(","))
    out.mkdir(parents=True, exist_ok=True)
    sample, base = load_kit()
    book = load_book()
    rng = np.random.default_rng(1)
    rows = []
    for name, sound in book.items():
        if only and name not in only:
            continue
        mixer = Mixer(sample, base)
        mixer.play(sound, rng)
        signal = mixer.take()
        write_wav(out / f"{name}.wav", signal)
        spectrogram_png(signal, out / f"{name}.png")
        rows.append((name, sound.get("group", ""), measure(signal)))
    table = ["| sound | group | length s | peak dB | loud dB | phone dB | low % |", "|---|---|---|---|---|---|---|"]
    html = ["<!doctype html><meta charset=utf-8><title>Sounds</title><style>body{font:14px sans-serif;"
            "background:#16121f;color:#ddd}div{margin:12px 0}img{display:block;height:160px;"
            "image-rendering:pixelated}b{color:#fc6}</style><h1>Sounds</h1>"
            "<p>Spectrograms: 30 Hz to 8 kHz, log scale; the blue line is 300 Hz (phone speakers "
            "play little under it).</p>"]
    for name, group, m in rows:
        table.append(f"| {name} | {group} | {m['length']:.2f} | {m['peak']:.1f} | {m['loud']:.1f} | "
                     f"{m['phone']:.1f} | {m['low'] * 100:.0f} |")
        html.append(f"<div><b>{name}</b> ({group}): {m['length']:.2f} s, peak {m['peak']:.1f} dB, loud "
                    f"{m['loud']:.1f} dB, on a phone {m['phone']:.1f} dB, {m['low'] * 100:.0f}% under 300 Hz"
                    f"<audio controls src='{name}.wav'></audio><img src='{name}.png'></div>")
    (out / "report.md").write_text("\n".join(table) + "\n", encoding="utf-8")
    (out / "report.html").write_text("\n".join(html), encoding="utf-8")
    print("\n".join(table))
    print(f"\nwrote {len(rows)} sounds to {out}")


if __name__ == "__main__":
    main()
