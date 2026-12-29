extends SceneTree

# Отдельная выборка для проблемных уровней. До первой победы, без оценки процента.
func _initialize():
	var game = preload("res://systems/game.gd").new()
	var args = OS.get_cmdline_user_args()
	for id in [9,11,20,29,34,39,42,52,69,88,96,98,100]:
		if args and not str(id) in args:
			continue
		var best = 100000
		var witness = 0
		var attempts = 0
		for n in 100:
			attempts += 1
			var g = game.start(id,9000001+id+113*n)
			while g.moves and game.left(g):
				var r = game.hint(g,true)
				assert(r and r.g.moves==g.moves-1)
				g = r.g
			best = mini(best,game.left(g))
			if not best:
				witness = g.origin
				break
		print("LEVEL ",id," trials ",attempts," seed ",witness," left ",best)
	print("PASS reachability")
	quit()
