extends SceneTree
var game = preload("res://systems/game.gd").new()
func _initialize():
	call_deferred("run")

func run():
	var args = OS.get_cmdline_user_args()
	var count = int(args[0]) if args else 100
	var lo = int(args[1]) if args.size()>1 else 1
	var hi = int(args[2]) if args.size()>2 else 100
	var base = int(args[3]) if args.size()>3 else 7000003
	var wins = 0
	var steps = 0
	for id in range(lo,hi+1):
		var cleared = 0
		var stars = 0
		var turns = 0
		var close = 0
		var one = 0
		var two = 0
		var good = 0
		var scores = 0
		for n in count:
			var origin = base+id+113*n
			var g = game.start(id,origin)
			var geo = game.geo(g)
			assert(game.spec(g).id==id and geo.ids.size()>26)
			if not n:
				for key in ["tiles","block","ice","weed"]:
					for i in g[key]:
						assert(i in geo.ids,"%d %d" % [id,i])
				for i in geo.ids:
					assert(geo.near[i].size()<=6)
			for step in g.moves:
				if not game.left(g):
					break
				assert(g.tiles.size()+g.block.size()==geo.ids.size())
				var path = game.hint(g)
				assert(game.valid(g,path) or (path.size()==1 and game.star_at(g,path[0])))
				var result = game.turn(g,path)
				assert(result and result.g.moves==g.moves-1)
				g = result.g
				steps += 1
			scores += g.score
			if not game.left(g):
				if not good:
					good = origin
				turns += g.turn
				cleared += 1
				close += int(g.moves<=1)
				stars += int(game.stars(g)==3)
			else:
				assert(not g.moves and game.stars(g)==0)
				match game.extra_distance(g):
					1: one += 1
					2: two += 1
		wins += cleared
		print("L ",id," ",cleared," ",stars," ",snappedf(float(turns)/maxi(1,cleared),0.1)," ",good," ",int(scores/count)," ",close," ",one," ",two," ",game.LEVELS[id-1].difficulty)
		if count>=100:
			assert(good>0)
	print("PASS campaign ",count*(hi-lo+1)," games ",wins," wins ",steps," moves")
	quit()
