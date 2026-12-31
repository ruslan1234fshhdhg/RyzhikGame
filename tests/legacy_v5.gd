extends SceneTree

func _initialize():
	var engine = preload("res://systems/game.gd").new()
	var checks = {}
	for id in range(4,101):
		var states = []
		for profile in ["PURE_GAMEPLAY","FULL"]:
			engine.profile_name = profile
			for n in 3:
				var g = engine.start(id,7000003+id+n*113)
				states.append(g)
				for k in 4:
					if not g.moves or not engine.left(g):
						break
					var options = engine.options(g,true)
					var path = options[0] if options else [g.tiles.keys().filter(func(i): return engine.star_at(g,i))[0]]
					var r = engine.turn(g,path,"",false)
					states.append(r)
					g = r.g
		checks[str(id)] = JSON.stringify(states).sha256_text()
	if "baseline" in OS.get_cmdline_user_args():
		var file = FileAccess.open("res://builds/levels4-100.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(checks,"  ")+"\n")
		file.close()
	else:
		var old = JSON.parse_string(FileAccess.get_file_as_string("res://tests/levels4-100-v4.json"))
		for key in checks:
			assert(checks[key]==old[key],key)
	print("PASS V4 comparison ",checks.size())
	quit()
