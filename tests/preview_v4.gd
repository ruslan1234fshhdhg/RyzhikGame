extends "res://tests/compare_v3.gd"

func _initialize():
	call_deferred("run")

func capture(title):
	for k in 14:
		await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://builds/rating-"+title+".png")

func lit(app):
	return app.star_icons.filter(func(star): return star.modulate==Color.WHITE).size()

func run():
	var app = load("res://scenes/main.tscn").instantiate()
	app.no_save = true
	root.add_child(app)
	app.developer()
	app.game.legacy_levels = true
	game.legacy_levels = true
	app.playback = 3
	app.p.stars.clear()
	for id in [1,2]:
		app.test_level(id,7000908 if id==1 else 7006559)
		var count = 3 if id==1 else 2
		while app.p.round:
			var g = app.p.round
			var path = choose(game.geo(g),game.spec(g),game.balance(g),g.tiles,g.block,g.ice,g.weed,"energy")
			var copy = g.duplicate(true)
			var r = app.game.turn(g,path)
			var board = app.board
			board.press(board.point(path[0]),0)
			for i in path.slice(1):
				board.slide(board.point(i),0)
			assert(board.path==path and g==copy)
			if r.win:
				assert(lit(app)==count and ("Победа! %d зв."%count) in app.note.text)
				await capture("preview-"+str(id))
				assert(app.note.get_line_count()==2)
				board.cancel()
				assert(lit(app)==0 and app.p.round==copy)
				board.press(board.point(path[0]),0)
				for i in path.slice(1):
					board.slide(board.point(i),0)
			else:
				assert(lit(app)==0)
			board.release(board.point(path[-1]),0)
			while app.locked:
				await process_frame
		assert(app.popup.kind=="win" and app.p.result.s==count and app.p.stars[id]==count)
		assert(lit(app)==count and "экономию" in app.rating_caption(app.p.result))
		await capture("victory-"+str(id))
	app.map_screen()
	await capture("map")
	app.audio.soundtrack(false,false)
	app.free()
	for n in 24:
		OS.delay_msec(15)
		await process_frame
	print("PASS V4 preview HUD profile victory map")
	quit()
