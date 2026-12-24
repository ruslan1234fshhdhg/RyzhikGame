extends SceneTree
var game = preload("res://systems/game.gd").new()

func _initialize():
	call_deferred("run")

func run():
	var wins = 0
	for id in range(1,21):
		var cleared = 0
		var stars = 0
		var turns = 0
		for n in 100:
			var g = game.start(id,1000 + id + n*113,true)
			var geo = game.geo(g)
			assert(geo.ids.size() < game.geo(game.start(id,1)).ids.size())
			for i in geo.ids:
				assert(geo.near[i].size() <= 6)
			for k in ["tiles","block","ice","weed"]:
				for i in g[k]:
					assert(i in geo.ids,"Invalid %s %d at %d" % [k,i,id])
			for step in g.moves:
				if not game.left(g):
					break
				assert(g.tiles.size()+g.block.size() == geo.ids.size())
				var path = game.hint(g)
				assert(game.valid(g,path))
				var r = game.turn(g,path)
				assert(r and r.g.moves == g.moves-1)
				g = r.g
				turns += 1
			if not game.left(g):
				cleared += 1
				stars += int(game.stars(g)==3)
		wins += cleared
		print(id, " wins ",cleared," three ",stars," turns ",turns/100.0)
		assert(cleared >= 25 and stars > 0)
	assert(wins == 1477)
	print("PASS master 2000 games, ",wins," wins")
	quit()
