"""Writes audio/battle_theme.tres, the game's layered battle theme (a MusicTheme), from the score below.

    python tools/compose_theme.py

A 32-bar chord chart (88 bpm, eighth-note steps, 8 steps a bar, 87 s) drives the bass, pulse,
glow and march layers; the melody runs 64 bars (two different passes over the chart), so the
piece lasts about 175 s before it repeats. The dread layer is 5 bars, so it drifts against the
bar. Edit here, rerun, then check levels with `python tools/render_sounds.py --music`.
"""
import json
import pathlib

OUT = pathlib.Path(__file__).resolve().parent.parent / "audio" / "battle_theme.tres"
# Layer volumes in dB, levelled with render_sounds.py --music.
VOL = {"bass": -20.0, "pulse": -23.0, "melody": -20.0, "glow": -26.0, "march": -20.0, "dread": -18.0}

# chord: (bass root, pulse tones low->high, glow tones)
CH = {
    "Dm":  ("D2",  ["D3", "A3", "D4", "F4"],  ["A4", "D5", "F5"]),
    "DmC": ("C2",  ["C3", "A3", "D4", "F4"],  ["A4", "D5", "F5"]),
    "Bb":  ("Bb1", ["D3", "F3", "Bb3", "D4"], ["F4", "Bb4", "D5"]),
    "Gm":  ("G2",  ["D3", "G3", "Bb3", "D4"], ["G4", "Bb4", "D5"]),
    "A":   ("A1",  ["E3", "A3", "C#4", "E4"], ["A4", "C#5", "E5"]),
    "Asus": ("A1", ["E3", "A3", "D4", "E4"],  ["A4", "D5", "E5"]),
    "F":   ("F2",  ["F3", "A3", "C4", "F4"],  ["A4", "C5", "F5"]),
    "C":   ("C2",  ["E3", "G3", "C4", "E4"],  ["G4", "C5", "E5"]),
    "Eb":  ("Eb2", ["Eb3", "G3", "Bb3", "Eb4"], ["G4", "Bb4", "Eb5"]),
}
CHART = ("Dm Dm Bb Bb Gm Gm A A Dm DmC Bb Bb Gm Gm Asus A "
         "Bb Bb F F C C Dm Dm Gm A Dm Bb Gm Eb A A").split()
assert len(CHART) == 32


def octave_up(note: str) -> str:
    return note[:-1] + str(int(note[-1]) + 1)


def bars(fn) -> str:
    out = []
    for i, name in enumerate(CHART):
        toks = fn(i, CH[name]).split()
        assert len(toks) == 8, (i, toks)
        out += toks
    return " ".join(out)


# Bass: a slow heartbeat, root held, a pickup before the next bar.
def bass(i, ch):
    r = ch[0]
    return f"{r} - - - - . {r} ." if i % 2 == 0 else f"{r} - - . {r} - . ."


# Pulse: the clock. Plucks on the beat, a little busier in the chart's second half.
def pulse(i, ch):
    t = ch[1]
    if i < 16:
        return f"{t[0]} . {t[2]} . {t[1]} . {t[2]} ."
    return f"{t[0]} . {t[2]} {t[3]} {t[1]} . {t[2]} ."


# Glow (calm and your turn): a high, slow arpeggio every other bar.
def glow(i, ch):
    g = ch[2]
    return f"{g[0]} . . {g[1]} . . {g[2]} ." if i % 2 == 0 else ". . . . . . . ."


# March (heroes' turn): staccato low chords pushing forward, root an octave up on top.
def march(i, ch):
    t = ch[1]
    r = octave_up(ch[0])
    return f"{t[0]} . {t[0]} {t[1]} . {t[0]} {r} ." if i % 2 == 0 else f"{t[0]} . {t[0]} {t[1]} . {t[1]} {t[2]} {t[1]}"


MELODY = """
D4 - - A4 - - G4 F4 | E4 - F4 - D4 - - . | . . D4 F4 Bb4 - A4 G4 | F4 - - - . . . .
G4 - - Bb4 - - A4 G4 | F4 - G4 - D4 - - . | E4 - - C#4 - - E4 G4 | A4 - - - . . . .
D5 - - A4 - - F4 G4 | A4 - G4 F4 E4 - - . | D4 - F4 - Bb4 - D5 . | C5 - Bb4 A4 - - . .
G4 - - D5 - - C5 Bb4 | A4 - G4 - F4 - - . | E4 - - - D4 - - - | C#4 - - - . . . .
F4 . F4 . Bb4 - A4 . | G4 - F4 - D4 - . . | A4 . A4 . C5 - Bb4 . | A4 - G4 - F4 - . .
G4 . G4 . C5 - D5 . | E5 - D5 - C5 - G4 . | A4 - - - F4 - D4 - | E4 - F4 - G4 - A4 -
Bb4 - - A4 G4 - - . | C#5 - - - E4 - - . | D5 - - A4 F4 - D4 . | F4 - - - Bb4 - - .
G4 - Bb4 - D5 - - . | Eb5 - D5 - Bb4 - G4 - | A4 - - - C#5 - E5 - | A4 - - - . . . .
. . . . A4 - - - | G4 F4 E4 F4 D4 - - - | . . . . F4 - - - | G4 A4 Bb4 A4 F4 - - -
. . . . D5 - - - | C5 Bb4 A4 Bb4 G4 - - - | . . . . E4 - - - | C#4 D4 E4 G4 E4 - - -
. . . . . . . . | . . . . . . . . | D5 . . . . . . . | . . . . . . . .
Bb4 . . . . . . . | . . . . . . . . | A4 - - - D5 - - - | C#5 - - - . . . .
D5 . D5 . F5 - D5 . | Bb4 - - - . . Bb4 . | C5 . C5 . F5 - C5 . | A4 - - - . . A4 .
E5 . E5 . G5 - E5 . | C5 - - - . . C5 . | D5 - - C5 A4 - - . | F4 - G4 - A4 - - .
Bb4 - A4 G4 D5 - - . | C#5 - - - A4 - - . | F5 - E5 D5 A4 - - . | D5 - C5 Bb4 F4 - - .
G4 - A4 - Bb4 - D5 - | Eb5 - - - G4 - Bb4 - | A4 - C#5 - E5 - A4 - | E4 - - - C#4 - . .
"""
mel_bars = [b.split() for b in MELODY.replace("\n", " | ").split("|") if b.strip()]
assert len(mel_bars) == 64 and all(len(b) == 8 for b in mel_bars), [len(b) for b in mel_bars]

# Dread (a wind-up pending): a semitone rub that drifts against the bar, 5 bars long.
DREAD = ("A3 Bb3 A3 Bb3 A3 . . . | . . . . D3 . D3 . | A3 Bb3 A3 Bb3 A3 Bb3 A3 . | "
         ". . . . . . D4 . | C#4 D4 C#4 D4 . . . .").replace("|", "")

layers = {
    "bass":   {"track": bars(bass),  "volume": VOL.get("bass", -17.0),  "moods": ["plan", "heroes"]},
    "pulse":  {"track": bars(pulse), "volume": VOL.get("pulse", -25.0), "moods": ["calm", "plan", "heroes"]},
    "melody": {"track": " ".join(t for b in mel_bars for t in b), "volume": VOL.get("melody", -20.0),
               "moods": ["calm", "plan", "heroes"]},
    "glow":   {"track": bars(glow),  "volume": VOL.get("glow", -27.0),  "moods": ["calm", "plan"]},
    "march":  {"track": bars(march), "volume": VOL.get("march", -24.0), "moods": ["heroes"]},
    "dread":  {"track": " ".join(DREAD.split()), "volume": VOL.get("dread", -23.0), "moods": ["danger"]},
}
body = ",\n".join(f"{json.dumps(k)}: {json.dumps(v)}" for k, v in layers.items())
OUT.write_text(
    '[gd_resource type="Resource" script_class="MusicTheme" format=3]\n\n'
    '[ext_resource type="Script" path="res://scripts/data/music_theme.gd" id="1"]\n\n'
    '[resource]\nscript = ExtResource("1")\nbpm = 88.0\nsteps_per_beat = 2\n'
    f"layers = {{\n{body}\n}}\n", encoding="utf-8", newline="\n")
print({k: len(v["track"].split()) for k, v in layers.items()})
