extends SceneTree

func _initialize():
	var game = preload("res://systems/game.gd").new()
	var rows = JSON.parse_string(FileAccess.get_file_as_string("res://tests/calibration.json"))
	assert(rows.size()==game.LEVELS.size())
	var count = 0
	var wins = 0
	var three = 0
	for index in rows.size():
		var entry = rows[index]
		var id = index+1
		assert(int(entry.id)==id and entry.played==1000 and entry.three>0)
		var g = game.start(id,int(entry.seed))
		var spec = game.spec(g)
		for n in 3:
			assert(spec.thresholds[n]==int(entry.thresholds[n]))
		while g.moves and game.left(g):
			var path = game.hint(g)
			assert(game.valid(g,path) or (path.size()==1 and game.star_at(g,path[0])))
			g = game.turn(g,path).g
		assert(not game.left(g) and game.stars(g)==3 and game.final_score(g)==int(entry.best),str(id))
		count += int(entry.played)
		wins += int(entry.wins)
		three += int(entry.three)
	print("PASS 100 three-star replays, calibration ",count," games, ",wins," wins, ",three," three stars")
	quit()
