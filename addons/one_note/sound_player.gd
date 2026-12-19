extends Node
## Autoload "Sound": a round-robin voice pool and the pitch primitives everything else uses.

const SETTING := "one_note/sound_kit"
const DEFAULT_KIT := "res://sound_kit.tres"

var kit: SoundKit
var _pool: Array[AudioStreamPlayer] = []
var _next := 0


func _ready() -> void:
	var path: String = ProjectSettings.get_setting(SETTING, DEFAULT_KIT)
	if path != "" and ResourceLoader.exists(path):
		kit = load(path) as SoundKit
	if kit == null or kit.sample == null:
		push_warning("one_note: no SoundKit with a sample at '%s'. Set Project Settings > one_note/sound_kit. Sound is off." % path)
		kit = null
		return
	for i in maxi(kit.voices, 1):
		var p := AudioStreamPlayer.new()
		p.stream = kit.sample
		p.bus = kit.bus
		add_child(p)
		_pool.append(p)


## True once a kit is loaded; every play call is a no-op until then.
func is_active() -> bool:
	return not _pool.is_empty()


func midi_to_pitch(note: float) -> float:
	var base := kit.base_note if kit else 60
	return pow(2.0, (note - base) / 12.0)


func play_note(midi_note: float, duration := 0.2, volume_db := 0.0) -> void:
	if _pool.is_empty():
		return
	var p := _grab_voice()
	p.pitch_scale = midi_to_pitch(midi_note)
	p.volume_db = volume_db
	p.play()
	# Repitching changes the sample's length, so duration is enforced with a short fade.
	var tw := create_tween()
	tw.tween_interval(maxf(duration - 0.05, 0.0))
	tw.tween_property(p, "volume_db", -60.0, 0.05)
	tw.tween_callback(p.stop)
	p.set_meta("tw", tw)


## Pitch slides while the note plays. attack > 0 fades in to hide the pluck (whoosh, air).
func play_glide(from_note: float, to_note: float, duration := 0.3,
		volume_db := 0.0, attack := 0.0) -> void:
	if _pool.is_empty():
		return
	var p := _grab_voice()
	p.pitch_scale = midi_to_pitch(from_note)
	p.volume_db = -40.0 if attack > 0.0 else volume_db
	p.play()
	var tw := create_tween().set_parallel(true)
	tw.tween_property(p, "pitch_scale", midi_to_pitch(to_note), duration)
	if attack > 0.0:
		tw.tween_property(p, "volume_db", volume_db, attack)
	tw.chain().tween_property(p, "volume_db", -60.0, 0.1)
	tw.chain().tween_callback(p.stop)
	p.set_meta("tw", tw)


## count glides with random start and end pitches: a detuned cluster reads as noise.
func play_cluster(count: int, from_lo: float, from_hi: float, to_lo: float, to_hi: float,
		duration := 0.3, volume_db := -14.0, attack := 0.1) -> void:
	for i in count:
		play_glide(randf_range(from_lo, from_hi), randf_range(to_lo, to_hi), duration, volume_db, attack)


func _grab_voice() -> AudioStreamPlayer:
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	if p.has_meta("tw"):
		var old: Tween = p.get_meta("tw")
		if old and old.is_valid():
			old.kill()
	p.stop()
	return p
