extends SceneTree

const Game = preload("res://systems/game.gd")
const Data = Game.LevelData
const Profile = preload("res://systems/profile.gd")
const Storage = preload("res://systems/storage.gd")
const SEEDS = [[23,1009063463,2348552521,622476537,2071555839],[1,1598909997,76067969,1279183175],[74,4120831108,50603796,3265613236,2748565634]]
const FIRST = [[10,4,590],[37,14,2722],[19,8,1348]]

func control(id):
	var game = Game.new()
	game.use_v6 = false
	var d = Data.read(Game.Campaign.AUTHOR_FILES[id])
	assert(Data.validate(d)=="")
	var g = game.start(id,731)
	var initial = g.duplicate(true)
	assert(game.left(g)>0 and game.stars(g)==0 and not g.turn)
	assert(g.tiles==game.spec(g).fixed and g.tiles.size()==game.geo(g).ids.size())
	assert(game.start(id,123).tiles==g.tiles and g.seed==SEEDS[id-1][0])
	game.repair_opening(g)
	assert(not game.ensure(g) and initial==g)
	var reverse = d.tutorial.duplicate()
	reverse.reverse()
	assert(game.turn(g,reverse).blooms==[5,8,1][id-1])
	for path in d.solutions[0]:
		var before = g.duplicate(true)
		var forecast = game.turn(g,path,"",false)
		var r = game.turn(g,path)
		assert(g==before and r==game.turn(g,path))
		assert(forecast.g==r.g and forecast.points==r.points and forecast.depth==r.depth)
		if not g.turn:
			assert(path==d.tutorial and [r.force,r.blooms,r.points]==FIRST[id-1])
			assert(r.mega==(id==2))
			if id==1:
				assert(r.events.map(func(e):return e.sources)==[[51],[52,61],[62]])
		g = r.g
		assert(g.seed==SEEDS[id-1][g.turn])
	assert(game.stars(g)==3 and not game.left(g))
	assert(g.turn==[4,3,4][id-1] and g.score==[9344,12258,11298][id-1])
	assert(g[d.mode]==[35,12258,41][id-1])
	print("PASS control ",id," score ",g.score," moves ",g.turn)

func roundtrip(p):
	var storage = Storage.new()
	storage.file = "res://builds/check-v5.dat"
	var other = Profile.new()
	assert(storage.save(p) and storage.restore(other))
	assert(p.p.round==other.p.round)
	return other

func saves():
	var p = Profile.new()
	p.game.use_v6 = false
	var d = Data.read(Game.Campaign.AUTHOR_FILES[1])
	d.refill = "t2y7b4".repeat(5)
	assert(not p.game.install_level(d) and p.begin(1,883))
	var g = p.p.round
	var preview = p.game.turn(g,d.tutorial,"",false)
	assert(not g.refill_pos and g.seed==23)
	var move = p.move(d.tutorial,"")
	# Profile.move отдельно записывает максимальную глубину за партию.
	preview.g.peak = preview.depth
	assert(preview.g==move.g and move.g.refill_pos>0 and move.g.seed==23)
	var other = roundtrip(p)
	var follow = p.game.options(p.p.round,true)[0]
	assert(p.game.turn(p.p.round,follow)==other.game.turn(other.p.round,follow))
	for i in 20:
		var pos = p.p.round.refill_pos
		var f = p.game.flower(p.p.round)
		assert(f==other.game.flower(other.p.round) and p.p.round==other.p.round)
		if pos<15:
			assert(f==Data.flower(d.refill.substr(2*pos,2)))
	assert(p.p.round.refill_pos==15 and p.p.round.seed!=23)
	roundtrip(p)
	for id in [1,2,3,4,15,100]:
		var old = Profile.new()
		old.game.legacy_levels = true
		old.p.round = old.game.start(id,91)
		assert(not old.p.round.has("refill_pos"))
		var migrated = roundtrip(old)
		var path = old.game.options(old.p.round,true)[0]
		assert(old.game.turn(old.p.round,path)==migrated.game.turn(migrated.p.round,path))

func independent_refill():
	var game = Game.new()
	game.use_v6 = false
	game.profile_name = "FULL"
	var g = game.start(2,900)
	var alternate = g.duplicate(true)
	alternate.bias = "b"
	alternate.favored = "t"
	alternate.extra = true
	alternate.assist = true
	for k in 100:
		assert(game.flower(g)==game.flower(alternate,"y") and alternate.seed==g.seed)
	var p = Profile.new()
	p.game.use_v6 = false
	p.game.profile_name = "FULL"
	p.p.stars[2] = 1
	p.p.stars[1] = 1
	p.p.losses[2] = 5
	assert(p.begin(2,984))
	assert(p.p.round.tiles==g.tiles and not p.p.round.has("record_path"))

func check_modes():
	var game = Game.new()
	game.use_v6 = false
	var d = Data.read(Game.Campaign.AUTHOR_FILES[1])
	d.columns[0] = "..b7y4t3"
	assert(Data.validate(d))
	d.generation = "HYBRID"
	d.generator = {"initial_colors":{"t":0,"y":0,"b":100},"initial_weights":[0,1,0]}
	assert(not game.install_level(d))
	var g = game.start(1,52)
	assert(g.tiles[0]=={"c":"b","s":2})
	for i in game.spec(g).fixed:
		assert(g.tiles[i]==game.spec(g).fixed[i])
	d.solutions = []
	d.holes = [0]
	d.obstacles = {1:{"kind":"ice","hp":3},2:{"kind":"snow","hp":2}}
	d.generation = "PROCEDURAL"
	d.generator = {}
	assert(not game.install_level(d))
	g = game.start(1,52)
	assert(not game.spec(g).fixed and not game.geo(g).pos.has(0))
	assert(g.ice[1]==3 and g.block[2].hp==2)
	d.holes = [0,1,2,3]
	d.obstacles = {}
	assert(not game.install_level(d))
	g = game.start(1,52)
	assert(game.turn(g,game.options(g,true)[0]))
	d.holes = []
	var old = Game.new()
	old.legacy_levels = true
	for id in [1,2,3]:
		var proc = Data.read(Game.Campaign.AUTHOR_FILES[id])
		proc.generation = "PROCEDURAL"
		assert(not game.install_level(proc))
		assert(game.start(id,52)==old.start(id,52))
	d.refill = "b0"
	assert(Data.validate(d))
	d.refill = ""
	d.id = 4
	assert(Data.validate(d))

func replay_routes():
	var game = Game.new()
	game.use_v6 = false
	var rows = Data.read("res://docs/v5/winning-v5.json")
	for id in [1,2,3]:
		var routes = {}
		var perfect = 0
		var other = 0
		var start = game.start(id,424242)
		var reverse = start.tutorial.duplicate()
		reverse.reverse()
		for run in rows[id]:
			var g = start
			for path in run.route:
				assert(game.left(g) and g.moves>0)
				var result = game.turn(g,path)
				assert(result)
				g = result.g
			assert(g.score==run.score and g.turn==run.moves and game.stars(g)==run.stars and run.stars>0)
			perfect += int(run.stars==3)
			other += int(start.tutorial not in run.route and reverse not in run.route)
			routes[JSON.stringify(run.route)] = true
		assert(routes.size()==rows[id].size() and routes.size()==[94,88,101][id-1])
		assert(perfect==[90,56,46][id-1] and other==[75,26,39][id-1])
	print("PASS replay 283 unique wins")

func _initialize():
	for id in [1,2,3]:
		control(id)
	saves()
	independent_refill()
	check_modes()
	replay_routes()
	print("PASS V5 authored saves and modes")
	quit()
