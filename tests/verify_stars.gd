extends SceneTree

const REPLAYS = "res://tests/star_replays.json"

func replay(game,id,seed_value):
	var g = game.start(id,seed_value)
	while g.moves and game.left(g):
		var path = game.hint(g)
		assert(game.valid(g,path) or (path.size()==1 and game.star_at(g,path[0])))
		g = game.turn(g,path).g
	return game.final_score(g) if game.stars(g)==3 else -1

func _initialize():
	var game = preload("res://systems/game.gd").new()
	var rows = JSON.parse_string(FileAccess.get_file_as_string("res://tests/calibration.json"))
	assert(rows.size()==game.LEVELS.size())
	# Калибровка 0.9.0 хранит прежние пороги. Счёт после изменения правил проверяем отдельно.
	var record = "--record" in OS.get_cmdline_user_args()
	var replays = [] if record else JSON.parse_string(FileAccess.get_file_as_string(REPLAYS))
	assert(record or replays.size()==rows.size())
	for index in rows.size():
		var entry = rows[index]
		var id = index+1
		assert(int(entry.id)==id and entry.played==1000 and entry.three>0)
		var spec = game.LEVELS[index]
		for n in 3:
			assert(spec.thresholds[n]==int(entry.thresholds[n]))
		if record:
			print("Recording ",id)
			for n in range(-1,1000):
				var origin = int(entry.seed) if n<0 else 41000021+id+113*n
				var score = replay(game,id,origin)
				if score>=0:
					replays.append({"id":id,"seed":origin,"score":score})
					break
			assert(replays.size()==id,str(id))
		else:
			var witness = replays[index]
			assert(int(witness.id)==id and int(witness.score)>=spec.thresholds[2])
			assert(replay(game,id,int(witness.seed))==int(witness.score),str(id))
	if record:
		var file = FileAccess.open(REPLAYS,FileAccess.WRITE)
		file.store_string(JSON.stringify(replays,"  ")+"\n")
		file.close()
	print("PASS 100 three-star replays")
	quit()
