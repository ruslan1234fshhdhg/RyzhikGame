extends "res://tests/compare_v3.gd"

# Одна траектория V3. Путь и начальное состояние позволяют воспроизвести
# позиции, остальные поля достаточны для пересчёта наград без изменения партии.
func components(path,r):
	return [path,r.force,r.blooms,r.points-r.link_points-r.bloom_points,r.points]

func record(start,policy):
	var g = start
	var cfg = game.balance(g)
	var steps = []
	rng.seed = 13*g.origin+31
	while g.moves and game.left(g):
		var path = choose(game.geo(g),game.spec(g),cfg,g.tiles,g.block,g.ice,g.weed,policy)
		var r = game.turn(g,path,"",false)
		var row = [g.seed,hash(g.tiles),components(path,r),null]
		if path.size()>cfg.min_chain and path[-1] not in g.block:
			var prefix = path.slice(0,-1)
			row[3] = components(prefix,game.turn(g,prefix,"",false))
		steps.append(row)
		g = r.g
	return [g.id,g.origin,policy,g.score,steps]

func _initialize():
	game.rules_v3 = true
	var args = OS.get_cmdline_user_args()
	var out = FileAccess.open("res://builds/"+args[3]+".jsonl",FileAccess.WRITE)
	for id in range(int(args[1]),101,int(args[2])):
		for n in int(args[0]):
			var start = game.start(id,7000003+id+113*n)
			for policy in POLICIES:
				out.store_line(JSON.stringify(record(start,policy)))
		out.flush()
		print("RECORD ",id)
	out.close()
	print("PASS record")
	quit()
