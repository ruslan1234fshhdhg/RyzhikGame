extends SceneTree

func _initialize():
	call_deferred("run")

func capture(title,count):
	for k in count:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://builds/v5-"+title+".png")

func run():
	var app = load("res://scenes/main.tscn").instantiate()
	app.no_save = true
	app.game.use_v6 = false
	root.add_child(app)
	assert(app.open_editor()==null)
	var original = app.p.duplicate(true)
	app.developer()
	var studio = app.open_editor()
	for k in 10:
		await process_frame
	assert(studio and studio.doc.data.id==1 and studio.get_window()!=root)
	studio.enter_test()
	studio.play_path(studio.doc.data.tutorial)
	studio.closed.emit()
	await process_frame
	app.leave_test()
	assert(app.p==original)
	app.p.name = "Рыжик"
	for id in [1,2,3]:
		app.map_screen()
		app.begin(id,555)
		var data = app.game.LevelData.read(app.game.Campaign.AUTHOR_FILES[id])
		app.board.hint()
		assert(app.board.path==data.tutorial and app.p.round.turn==0)
		await capture("start-"+str(id),32)
		app.board.cancel()
		for path in data.solutions[0]:
			var b = app.board
			b.press(b.point(path[0]),0)
			for i in path.slice(1):
				b.slide(b.point(i),0)
			assert(b.path==path)
			b.release(b.point(path[-1]),0)
			while app.locked:
				await process_frame
		assert(app.popup.kind=="win" and app.p.result.s==3)
		assert(app.p.result.score==[9344,12258,11298][id-1])
		await capture("win-"+str(id),36)
	app.audio.soundtrack(false,false)
	app.free()
	for n in 24:
		OS.delay_msec(15)
		await process_frame
	print("PASS V5 windows, profile, tutorials and victories")
	quit()
