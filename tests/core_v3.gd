extends SceneTree

const Game = preload("res://systems/game.gd")
const Potential = preload("res://systems/board_potential.gd")
var game = Game.new()

func analyze(g,analyzer):
	return analyzer.scan(game.geo(g),game.spec(g),game.balance(g),g.tiles,g.block,g.ice,g.weed)

func shapes():
	var g = game.deal(2,7,7)
	var cfg = game.balance(g)
	var scan = Potential.new()
	g.tiles = {}
	for i in [0,1,2]:
		g.tiles[i] = {"c":"t","s":3}
	var m = analyze(g,scan)
	assert(m.combinations==1 and m.choices==2 and m.independent==1 and m.growth==1 and not m.normal)
	assert(scan.groups[[0,1,2]].paths[0]==[2,1,0])
	g.tiles[3] = {"c":"t","s":1}
	m = analyze(g,scan)
	assert(m.combinations==3 and m.normal==1 and m.max_length==4 and m.independent==1)
	g.tiles[4] = {"c":"t","s":1}
	for i in [60,61,62]:
		g.tiles[i] = {"c":"y","s":3}
	m = analyze(g,scan)
	assert(m.independent==2 and m.colors==2 and m.long and m.short and m.concentration<1)
	g.tiles = {0:{"c":"t","s":3},1:{"c":"t","s":3}}
	g.block[2] = {"c":"t","hp":12}
	m = analyze(g,scan)
	assert(m.choices==1 and m.obstacle==1 and game.valid(g,scan.groups[[0,1,2]].paths[2]))
	g.block.clear()
	for i in game.geo(g).ids:
		g.tiles[i] = {"c":"t","s":3}
	m = analyze(g,scan)
	assert(m.capped and m.visited<=cfg.search_budget and m.max_length<=cfg.search_length)
	assert(m==game.potential(g) and m.mega>0)
	cfg.search_budget = 13
	assert(game.potential(g).visited==13)
	game.configs.clear()

func campaign():
	var changed = 0
	var old = Game.new()
	old.opening_mode = 0
	var scan = Potential.new()
	for id in range(1,101):
		var origin = 21685+id
		var g = game.start(id,origin)
		var prev = old.start(id,origin)
		var cfg = game.balance(g)
		var level = game.spec(g)
		var copy = g.duplicate(true)
		var m = analyze(g,scan)
		assert(g==copy and g==game.start(id,origin) and g.seed==prev.seed)
		assert(game.opening_metrics(g).penalty==0 and m.combinations>0)
		assert(g.block==prev.block and g.ice==prev.ice and g.weed==prev.weed)
		for i in level.get("fixed",{}):
			assert(g.tiles[i]==level.fixed[i])
		if id==1:
			assert(game.power(g,[11,21,32,41,51,42])==12 and game.valid(g,[11,21,32,41,51]))
		if id==15:
			assert(g==prev and game.power(g,[1,11,21,31,41,51,61])==42)
		assert(Potential.quality(m,level,cfg)>=Potential.quality(game.potential(prev),level,cfg))
		for item in scan.groups.values():
			for path in item.paths.values():
				assert(game.valid(g,path) and game.power(g,path)==item.energy)
		changed += int(prev.tiles!=g.tiles)
		g.seed ^= 1234
		assert(game.potential(g)==m)
		g.seed = copy.seed
		var path = game.options(g,true)[0]
		var preview = game.turn(g,path,"",false)
		var actual = game.turn(game.start(id,origin),path)
		for key in ["force","blooms","points","win","g","damage","energy"]:
			assert(preview[key]==actual[key])
		assert(g==copy)
		cfg.rank_openings = false
		assert(game.start(id,origin)==prev)
	assert(changed>0 and changed<100)
	print("PASS v3 100 levels, changed ",changed)

func _initialize():
	game.legacy_levels = true
	shapes()
	campaign()
	quit()
