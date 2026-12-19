extends GutHookScript
## After every test: silence the game's sounds and let the audio thread drop them, so the run
## quits without leaking the playbacks of sounds still ringing. Some sounds have steps on a
## delay (up to 0.6 s), so it waits those out and silences again.


func run() -> void:
	GameSounds.silence()
	await gut.get_tree().create_timer(1.0).timeout
	GameSounds.silence()
	for frame: int in 2:
		await gut.get_tree().process_frame
