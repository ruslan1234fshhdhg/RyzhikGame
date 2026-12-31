extends "res://tests/compare_v3.gd"

const Player = preload("res://tests/player_turn.gd")

func control(id,origin,lengths,points):
	var g = game.start(id,origin)
	var moves = []
	var found = []
	while g.moves and game.left(g):
		var path = choose(game.geo(g),game.spec(g),game.balance(g),g.tiles,g.block,g.ice,g.weed,"energy")
		moves.append(path)
		found.append(path.size())
		g = game.turn(g,path).g
	print("CONTROL ",id," ",found," ",g.score," ",g.moves," ",game.stars(g)," ",moves)
	assert(found==lengths and g.score==points and g.moves==6 and game.stars(g)==1)
	return moves

func compare_control(id,origin,paths):
	game.rules_v3 = false
	for model in ["A","B","C","D"]:
		var cfg = game.balance({"id":id})
		cfg.score_model = model
		var g = game.start(id,origin)
		for path in paths:
			if not game.left(g):
				break
			var result = game.turn(g,path)
			assert(result)
			g = result.g
		print("REPLAY ",id," ",model," ",g.score," ",g.turn," ",g.moves," ",game.stars(g,g.score,"score")," ",game.stars(g,g.score,"bonus")," ",game.stars(g))
		if model=="A":
			assert(game.stars(g)==3 and game.stars(g,g.score,"score")==1)
		g = game.start(id,origin)
		while game.left(g) and g.moves:
			var path = choose(game.geo(g),game.spec(g),cfg,g.tiles,g.block,g.ice,g.weed,"energy")
			g = game.turn(g,path).g
		print("FULL ",id," ",model," ",g.score," ",g.turn," ",g.moves," ",game.stars(g))
		if model=="D":
			assert([g.score,g.turn,game.stars(g)]==([8506,4,3] if id==1 else [10732,6,2]))

func _initialize():
	game.legacy_levels = true
	game.rules_v3 = true
	var first = control(1,7000908,[11,6,16,7],8720)
	var second = control(2,7006559,[7,14,7],11480)
	compare_control(1,7000908,first)
	compare_control(2,7006559,second)
	var before = Player.field(game)
	for model in ["A","B","C","D"]:
		game.balance(before).score_model = model
		var a = game.turn(before,Player.A)
		var b = game.turn(before,Player.B)
		assert(a.blooms==43 and b.blooms==12 and a.win and not b.win)
		if model=="D":
			assert(a.points==8572 and b.points==2554)
		print("LAST ",model," ",a.points," ",b.points)
	print("PASS controls V3 V4")
	quit()
