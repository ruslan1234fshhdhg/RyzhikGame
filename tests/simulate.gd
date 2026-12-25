extends SceneTree

var game = preload("res://systems/game.gd").new()
var tracing
var turns = 0
var wins = 0
var coverage = {}
const EXPECTED = [100,100,100,77,82,87,100,92,78,75,84,75,72,77,75,68,75,74,100,70]

func _initialize():
	game.use_reference()
	if "--trace" in OS.get_cmdline_user_args():
		tracing = FileAccess.open("res://builds/trace.jsonl",FileAccess.WRITE)
	call_deferred("run")

func board(g):
	var layout = game.geo(g)
	var parcels = 0
	for i in layout.ids:
		assert((i in g.tiles) != (i in g.block))
		if i in g.tiles:
			var a = g.tiles[i]
			if a.has("parcel"):
				parcels += 1
			else:
				assert(a.s >= 1 and a.s <= 5 and a.c in "tybp")
				coverage[a.s] = true
		if not g.turn:
			assert(layout.near[i].size() <= 6)
			for j in layout.near[i]:
				assert(i in layout.near[j])
	assert(g.moves >= 0 and game.left(g) >= 0)
	if g.moves and game.left(g):
		assert(game.options(g,true))
	if game.spec(g).mode == "drop":
		assert(parcels == game.left(g))
	if tracing:
		tracing.store_line(JSON.stringify(g))

func run():
	assert(game.LEVELS.size() == 20)
	for id in range(1,21):
		var successes = 0
		for n in 100:
			var g = game.start(id,13*n+id if n else 1000+id)
			board(g)
			for invalid in [[],[1,1,1],[0,80,61]]:
				assert(game.turn(g,invalid) == null)
			for step in game.spec(g).moves:
				if not game.left(g):
					break
				var path = game.options(g,true)[0] if n > 74 else game.hint(g)
				assert(game.valid(g,path))
				var snapshot = g.duplicate(true)
				var result = game.turn(g,path)
				if n == 0:
					assert(result == game.turn(snapshot,path))
				assert(g == snapshot and result.g.moves == g.moves-1 and result.g.score > g.score)
				if result.waves.size() > 1:
					coverage.cascade = true
				for key in ["ice","block","weed"]:
					if g[key].size() > result.g[key].size():
						coverage[key] = true
				if g.delivered < result.g.delivered:
					coverage.delivery = true
				if g.weed.size() < result.g.weed.size():
					coverage.spread = true
				if result.mega:
					coverage.mega = true
				g = result.g
				board(g)
				turns += 1
			if not n:
				assert(not game.left(g))
			if not game.left(g):
				assert(game.stars(g) in [1,2,3])
				successes += 1
				wins += 1
			else:
				assert(game.stars(g) == 0 and g.moves == 0)
			assert(game.turn(g,[0],"paw") == null)
		print(id, "  ", successes, "/100")
		assert(successes == EXPECTED[id-1])
	for key in [1,2,3,4,5,"ice","block","weed","spread","cascade","delivery","mega"]:
		assert(coverage.has(key))
	assert(turns == 12211 and wins == 1661)
	print("PASS 2000 games, ",turns," moves, ",wins," wins")
	tracing = null
	quit()
