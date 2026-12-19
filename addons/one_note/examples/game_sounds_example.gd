extends Node
## Example per-game registration. In a game this is its own autoload (res://game_sounds.gd),
## listed after Sound, Sfx and Music. The demo adds it as a child instead.


func _ready() -> void:
	Sfx.register("coin", [[72, 0.0, 0.05], [79, 0.05, 0.1]])  # data
	Sfx.register("slash", slash)  # code
	Sfx.register("swing_miss", swing_miss)
	Sfx.register("unsheathe", unsheathe)
	Sfx.register("parry", parry)
	Sfx.register("body_drop", body_drop)
	Sfx.register("kill_sting", kill_sting)
	Sfx.register("heartbeat", heartbeat)
	Sfx.register("shadow_step", shadow_step)
	Sfx.register("guard_alert", guard_alert)
	Sfx.register("guard_calm", guard_calm)
	Sfx.register("door_creak", door_creak)
	Sfx.register("dungeon_drone", dungeon_drone)
	Sfx.register("riser", riser)


func slash() -> void:
	Sound.play_glide(86, 52, 0.16, -4.0)
	Sound.play_glide(74, 48, 0.20, -12.0, 0.03)


func swing_miss() -> void:
	Sound.play_cluster(4, 48, 54, 66, 74, 0.25, -14.0, 0.12)


func unsheathe() -> void:
	Sound.play_glide(70, 88, 0.25, -14.0, 0.10)
	Sound.play_glide(71, 89, 0.25, -18.0, 0.10)


func parry() -> void:
	# Two notes a minor second apart, at once: a clang.
	Sound.play_note(70, 0.12)
	Sound.play_note(71, 0.12)


func body_drop() -> void:
	Sound.play_glide(45, 28, 0.12, -4.0)
	Sound.play_note(26, 0.9, -8.0)


func kill_sting() -> void:
	Sound.play_glide(88, 50, 0.10, -4.0)
	Sound.play_note(24, 1.8, -6.0)
	await get_tree().create_timer(0.25).timeout
	Sound.play_note(96, 0.5, -20.0)


func heartbeat() -> void:
	Sound.play_note(33, 0.10, -6.0)
	await get_tree().create_timer(0.22).timeout
	Sound.play_note(31, 0.14, -10.0)


func shadow_step() -> void:
	Sound.play_cluster(3, 60, 66, 38, 44, 0.35, -16.0, 0.15)


func guard_alert() -> void:
	Sound.play_glide(58, 65, 0.18, -8.0, 0.04)


func guard_calm() -> void:
	Sound.play_glide(63, 56, 0.30, -12.0, 0.08)


func door_creak() -> void:
	Sound.play_glide(30, 34, 1.2, -10.0, 0.30)
	Sound.play_glide(31, 33, 1.4, -16.0, 0.40)


func dungeon_drone(dur := 6.0) -> void:
	Sound.play_note(24, dur, -18.0)
	Sound.play_note(31, dur, -22.0)
	Sound.play_glide(36, 35, dur, -24.0, 2.0)


func riser(dur := 1.5) -> void:
	Sound.play_cluster(5, 40, 46, 70, 78, dur, -18.0, dur * 0.5)
