extends SceneTree
func _initialize():
	call_deferred("run")

func run():
	var players = []
	for board in [false,true]:
		var sound = preload("res://systems/sound.gd").new()
		root.add_child(sound)
		sound.soundtrack(true,board)
		var track = sound.music.stream
		assert(track.loop_mode==AudioStreamWAV.LOOP_FORWARD)
		assert(absf(track.get_length()-float(track.loop_end)/track.mix_rate)<0.01)
		players.append(sound)
	var start = Time.get_ticks_msec()
	while Time.get_ticks_msec()-start<51000:
		await process_frame
	for sound in players:
		var position = sound.music.get_playback_position()
		print("wrap ",sound.music.stream.get_length(),"s to ",position)
		assert(sound.music.playing and position>0 and position<20)
		sound.soundtrack(false,false)
		assert(not sound.music.playing)
		sound.free()
	for n in 30:
		await process_frame
	print("PASS music")
	quit()
