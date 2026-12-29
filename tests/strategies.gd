extends SceneTree

var game = preload("res://systems/game.gd").new()
var rng = RandomNumberGenerator.new()
var old
var pairs = {"n":0,"old_score":0,"new_score":0,"old_blooms":0,"new_blooms":0}

# Все минимальные линии и по одному жадному продолжению каждой.
func candidates(g):
	var routes = game.options(g)
	var extra = []
	for start in routes:
		var path = start.duplicate()
		var color = game.color(g,path[0])
		while game.color(g,path[-1]):
			var pick = -1
			var best = -1
			for i in game.geo(g).near[path[-1]]:
				if i in path or not game.selectable(g,i) or game.target_color(g,i)!=color:
					continue
				var value = g.tiles.get(i,{}).get("s",0)
				if value>best:
					pick = i
					best = value
			if pick<0:
				break
			path.append(pick)
		if path.size()>start.size():
			extra.append(path)
	return routes+extra

func choose(g,policy):
	if policy=="goal":
		return game.hint(g)
	var routes = candidates(g)
	if policy=="random":
		return routes[rng.randi_range(0,routes.size()-1)]
	var best = -1
	var choice
	for path in routes:
		var value = path.size() if policy=="length" else game.power(g,path)
		if value>best:
			best = value
			choice = path
	return choice

func run(policy,count,lo,hi):
	var a = {"games":0,"wins":0,"left":0,"moves":0,"length":0,"energy":0,"none":0,
		"weak":0,"normal":0,"mega":0,"ordinary_start":0,"mega_start":0,"direct":0,"blooms":0,"max_blooms":0,"depth":{},
		"progress":0,"score":0,"shuffle":0,"levels":{}}
	for id in range(lo,hi+1):
		var won = 0
		for n in count:
			var seed_value = 7000003+id+113*n
			rng.seed = seed_value
			var g = game.start(id,seed_value)
			a.games += 1
			while g.moves and game.left(g):
				var path = choose(g,policy)
				var r = game.turn(g,path)
				assert(r and r.g.moves==g.moves-1)
				assert(r.win or r.g.tiles.size()+r.g.block.size()==game.geo(g).ids.size())
				if old and not g.turn and policy=="goal":
					var v1 = old.turn(g,path)
					pairs.n += 1
					pairs.old_score += v1.points
					pairs.new_score += r.points
					pairs.old_blooms += v1.blooms
					pairs.new_blooms += r.blooms
				a.moves += 1
				a.length += path.size()
				a.energy += r.force
				a.none += int(r.blooms==0)
				a.direct += int(path[-1] in g.block)
				a.ordinary_start += int(r.blooms>0 and not r.mega)
				a.mega_start += int(r.mega)
				a.weak += int(r.force<game.balance(g).bloom)
				a.normal += int(r.force>=game.balance(g).bloom and r.force<game.balance(g).mega)
				a.mega += int(r.force>=game.balance(g).mega)
				a.blooms += r.blooms
				a.max_blooms = maxi(a.max_blooms,r.blooms)
				a.depth[r.depth] = a.depth.get(r.depth,0)+1
				a.progress += int(game.goal_progress(g,r.g))
				a.score += r.points
				a.shuffle += int(r.shuffled)
				g = r.g
			if not game.left(g):
				won += 1
				a.wins += 1
				a.left += g.moves
		a.levels[id] = won
	return a

func _initialize():
	var args = OS.get_cmdline_user_args()
	var count = int(args[0]) if args else 3
	var lo = int(args[1]) if args.size()>1 else 1
	var hi = int(args[2]) if args.size()>2 else 100
	if "paired" in args:
		old = load("res://builds/compare092/game.gd").new()
	var totals = {}
	for policy in ["random","length","energy","goal"]:
		totals[policy] = run(policy,count,lo,hi)
		print(policy," ",totals[policy].moves," moves, ",totals[policy].wins," wins")
	totals.pairs = pairs
	var file = FileAccess.open("res://builds/strategies_%d.json" % lo,FileAccess.WRITE)
	file.store_string(JSON.stringify(totals,"  "))
	file.close()
	print("PASS strategies ",lo,"-",hi)
	quit()
