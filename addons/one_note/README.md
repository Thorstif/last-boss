# one_note

A whole game's audio (music, SFX, NPC babble) built from one recorded instrument note,
by repitching it and tweening pitch and volume. Godot 4.2+.

## Setup

1. Copy `addons/one_note/` into the project and enable it in *Project Settings > Plugins*.
   That adds the `Sound`, `Sfx` and `Music` autoloads and the `one_note/sound_kit` setting.
2. Create a `SoundKit` resource (default path `res://sound_kit.tres`): set `sample` to your
   note and `base_note` to the MIDI note it was recorded at (60 = C4, 48 = C3).
3. Point *Project Settings > one_note/sound_kit* at it if you saved it elsewhere.

Without a kit the addon warns once and every play call does nothing.

On older editors (seen on 4.2–4.4) the editor's first scan, before step 1's enable, logs parse errors for
`examples/` (they name the autoloads). They stop once the plugin is enabled. Godot 4.7 is clean.

Then from gameplay code:

```gdscript
Sfx.play("jump")
Music.play(preload("res://music/theme.tres"))  # a Song resource
Music.stop()
$Babbler.say("Lost, are we?")                  # Babbler node on the NPC
Sound.play_note(60, 0.2)                       # primitives: play_note, play_glide, play_cluster
```

`examples/demo.tscn` has a button for every registered sound, the example song and a babbler.

## Songs

A `Song` has `bpm`, `steps_per_beat` (2 = eighth notes), `tracks` (one string per track)
and `volumes` (dB per track, default -10). Tokens are separated by spaces:

| Token | Meaning |
|---|---|
| `C4`, `F#3`, `Eb4` | note (C4 = MIDI 60; sharps `#`, flats `b`) |
| `.` | rest |
| `-` | hold the previous note one more step |

Each track loops on its own length, so a 4-bar bass under a 16-bar melody repeats four times.
Bad tokens warn and play as rests. See `examples/assassin_theme.tres`.

## Adding sounds

Keep game sounds out of the addon. Add an autoload of your own, listed after the addon's:

```gdscript
# res://game_sounds.gd
extends Node

func _ready() -> void:
	Sfx.register("coin", [[72, 0.0, 0.05], [79, 0.05, 0.1]])  # data: [midi_note, delay_sec, duration_sec]
	Sfx.register("slash", _slash)                              # code: any Callable
	Sfx.register("jump", [[55, 0.0, 0.08]])                    # re-registering overrides a default

func _slash() -> void:
	Sound.play_glide(86, 52, 0.16, -4.0)
	Sound.play_glide(74, 48, 0.20, -12.0, 0.03)
```

Defaults: `jump pickup hurt death click confirm deny victory defeat`.
Each play of a data sound is shifted by one random amount, up to ±0.5 semitones, so repeats
vary without going out of tune with themselves. Tunes shouldn't vary: register them with
`Sfx.register("fanfare", notes, 0.0)`, as the `victory` and `defeat` jingles are. Music never
jitters. `Sfx.play(name, jitter, volume_db)` can override the amount for one play; Callables
play as written. More examples in `examples/game_sounds_example.gd`.

Rule of thumb: a new gesture (reusable primitive) goes in `Sound`; a new sound goes in the game.

## Tips

- Repitching more than about ±1.5 octaves from `base_note` sounds chipmunky (up) or stretched
  (down). Below about MIDI 32 the sample turns into slow drones and booms: that's intended,
  for impacts and ambience.
- Import the sample with Loop disabled and trim its leading silence, which delays every note.
- Stretched sounds are only as good as the recording's tail: one clean sustained note upgrades
  everything.
- If music notes cut out during heavy SFX, raise `voices` in the kit.
