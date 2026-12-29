extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var app = load("res://scenes/main.tscn").instantiate()
	app.no_save = true
	root.add_child(app)
	app.developer()
	if DisplayServer.get_name()!="headless":
		app.test_level(11,1011)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://builds/core-snow.png")
	app.test_level(15,1005)
	var original = app.p.round.duplicate(true)
	var expected = app.game.turn(original,[1,11,21,31,41,51,61])
	app.developer()
	app.popup.new_seed()
	assert(app.p.round.origin!=original.origin)
	app.test_level(15,1005)
	app.developer()
	app.popup.replay()
	assert(app.p.round==original)
	var frames = []
	for mode in [2,3,1,0]:
		app.playback = mode
		app.test_level(15,1005)
		app.commit([1,11,21,31,41,51,61])
		assert(app.locked and app.profile.last_report.after==expected.g)
		if mode==2:
			await process_frame
			assert(app.board.wave_index==-1)
			for i in expected.depth:
				app.board.next_wave()
				await process_frame
				assert(app.board.wave_index==i)
				if i==0 and DisplayServer.get_name()!="headless":
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_png("res://builds/core-wave.png")
			app.board.next_wave()
		var count = 0
		while app.locked and count<1200:
			await process_frame
			count += 1
		assert(not app.locked)
		frames.append(count)
		var replay = preload("res://systems/move_replay.gd")
		assert(replay.save(app.profile.last_report,"res://builds/test-sandbox.json"))
		assert(replay.replay("res://builds/test-sandbox.json").result==expected)
	assert(frames[1]<frames[3] and frames[3]<frames[2])
	app.leave_test()
	assert(not app.profile.sandbox and not app.p.round)
	app.audio.soundtrack(false,false)
	app.free()
	for n in 24:
		OS.delay_msec(15)
		await process_frame
	print("PASS sandbox playback ",frames)
	quit()
