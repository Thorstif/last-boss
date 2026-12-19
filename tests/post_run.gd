extends GutHookScript
## After every test: silence the game's sounds and let the audio thread drop them, so the run
## quits without leaking the playbacks of sounds still ringing.


func run() -> void:
	GameSounds.silence()
	for frame: int in 2:
		await gut.get_tree().process_frame
