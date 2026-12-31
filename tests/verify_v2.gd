extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	var app
	if "scene" in OS.get_cmdline_user_args():
		app = load("res://scenes/main.tscn").instantiate()
		app.no_save = true
		root.add_child(app)
		app.developer()
		app.game.rules_v3 = true
		app.game.opening_mode = 0
		app.playback = 3
	var game = preload("res://systems/game.gd").new()
	game.rules_v3 = true
	game.opening_mode = 0 # solutions_v2.json содержит пути на полях V2.
	var rows = JSON.parse_string(FileAccess.get_file_as_string("res://tests/solutions_v2.json"))
	assert(rows.size()==game.LEVELS.size())
	var steps = 0
	for k in rows.size():
		var entry = rows[k]
		assert(int(entry.id)==k+1)
		var g = game.start(k+1,int(entry.seed))
		if app:
			app.test_level(k+1,int(entry.seed))
		for action in entry.log:
			var path = action.slice(1).map(func(i): return int(i))
			assert(action[0]=="" and game.valid(g,path))
			var r = game.turn(g,path)
			assert(r and r.g.moves==g.moves-1 and not r.cat_hits and not r.new_stars)
			if app:
				app.commit(path)
				assert(app.locked)
				while app.locked:
					await process_frame
				var actual = app.p.last if r.win else app.p.round
				assert(actual.tiles==r.g.tiles and actual.score==r.g.score and actual.seed==r.g.seed)
			g = r.g
			steps += 1
		assert(g.score==int(entry.score) and not game.left(g) and game.stars(g)>=1,str(k+1))
		if app:
			assert(app.p.result.id==k+1 and app.p.result.score==g.score and app.popup.kind=="win")
	if app:
		app.audio.soundtrack(false,false)
		app.free()
		for n in 24:
			OS.delay_msec(15)
			await process_frame
		print("PASS main scene victories")
	print("PASS 100 pure solutions, ",steps," moves")
	quit()
