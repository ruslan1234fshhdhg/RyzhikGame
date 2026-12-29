extends SceneTree

# Поиск свидетельства проходимости. Пополнение видно поиску заранее.
# Счёт побед этого поиска не используется в статистике стратегий.
var game = preload("res://systems/game.gd").new()

func rank_board(g):
	var hp = 0
	if game.spec(g).mode=="ice":
		for value in g.ice.values():
			hp += value
	else:
		for b in g.block.values():
			if game.spec(g).mode!="buds" or b.has("c"):
				hp += b.hp
	var energy = 0
	for f in g.tiles.values():
		energy += maxi(f.s-3,0)
	var unit = 5 if game.spec(g).mode=="buds" else 1
	return energy*unit-20*hp-4*unit*game.left(g)

func solve(id,origin):
	var initial = game.start(id,origin)
	var beam = [[0,initial]]
	for step in initial.moves:
		var candidates = []
		var seen = {}
		for entry in beam:
			var g = entry[1]
			var paths = game.options(g)
			for path in paths:
				while true:
					var r = game.turn(g,path,"",false)
					if r.win:
						return r.g
					var signature = hash([r.g.tiles,r.g.block,r.g.ice])
					if not seen.has(signature):
						seen[signature] = true
						candidates.append([rank_board(r.g),r.g])
					var end = path[-1]
					if not game.color(g,end):
						break
					var pick = -1
					var best = -1
					for j in game.geo(g).near[end]:
						if not j in path and game.target_color(g,j)==game.color(g,end):
							var value = g.tiles.get(j,{}).get("s",20)
							if value>best:
								best = value
								pick = j
					if pick<0:
						break
					path = path+[pick]
		candidates.sort_custom(func(a,b): return a[0]>b[0])
		beam = candidates.slice(0,8)
	return {}

func _initialize():
	for token in OS.get_cmdline_user_args():
		var id = int(token)
		for n in 20:
			var result = solve(id,7000003+id+113*n)
			if result:
				var g = game.start(id,result.origin)
				for action in result.log:
					g = game.turn(g,action.slice(1)).g
				assert(not game.left(g) and g==result)
				print("SOLVED ",JSON.stringify({"id":id,"seed":g.origin,"log":g.log,"score":g.score}))
				break
			print("ATTEMPT ",id," ",n)
	print("PASS solutions")
	quit()
