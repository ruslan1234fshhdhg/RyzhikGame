extends SceneTree

const Game = preload("res://systems/game.gd")
const Move = preload("res://systems/bloom_move.gd")
const Replay = preload("res://systems/move_replay.gd")
const Profile = preload("res://systems/profile.gd")
var game = Game.new()
var checks = 0
var failures = 0

func check(condition,label):
	checks += 1
	if not condition:
		failures += 1
		push_error("FAIL "+str(label))

func garden():
	var g = game.start(2,314159)
	for i in g.tiles:
		g.tiles[i] = {"c":"t","s":1}
	return g

func thresholds():
	for s in [8,9,10,11,36,37,38]:
		var g = garden()
		var path = [10,11,12] if s<36 else [10,11,12,13,14]
		var values = [s-6,3,3] if s<36 else [s-29,8,7,7,7]
		for k in path.size():
			g.tiles[path[k]].s = values[k]
		var copy = g.duplicate(true)
		var preview = game.turn(g,path,"",false)
		var r = game.turn(g,path)
		check(r.force==s and r.mega==(s>=37) and r.blooms==int(s>=10),s)
		check(g==copy and r.g==preview.g and r.points==preview.points,"preview")
		check(r.points==s*10+100*int(s>=10),"points")
		if s<10:
			check(r.g.tiles[12].s==s and r.g.tiles[13].s==1 and not r.events,"weak")
		else:
			check(r.events[0].board.tiles[path[-1]].s==s,"merged")
			check(r.g.tiles[path[-1]+1].s==(7 if r.mega else 4),"ring1")
			if r.mega:
				check(r.g.tiles[16].s==4,"ring2")
		check(not game.turn(g,[10,11,10]) and not game.turn(g,[10,11]),"invalid")
	for example in [[8,0,80],[12,1,220],[24,4,700],[24,27,6450],[34,44,14200]]:
		check(game.link_score(3,example[0],game.balance({"id":2}))+Game.Balance.bloom_score(example[1],game.balance({"id":2}))==example[2],example)

func waves():
	var g = garden()
	var layout = game.geo(g)
	check(layout.near[33].size()==6 and layout.outer[33].size()==12,"center")
	check(layout.near[0].size()==3 and 0 not in layout.outer[0],"corner")
	for n in [2,3]:
		var m = Move.new()
		m.setup(game,g.duplicate(true),33)
		m.g.tiles[33].s = 10-3*n
		for i in layout.near[33].slice(0,n):
			m.next[i] = true
		m.wave()
		check(m.g.tiles[33].s==10 and 33 in m.next,["sources",n])
		m.wave()
		check(33 in m.events[1].sources,"next wave")
	var m = Move.new()
	m.setup(game,g,33)
	var initial = [2,4,6,7,8,9]
	for k in 6:
		g.tiles[layout.near[33][k]].s = initial[k]
	m.next[33] = true
	m.wave()
	check(layout.near[33].map(func(i): return g.tiles[i].s)==[5,7,9,10,11,12] and m.next.size()==3,"six")
	g = garden()
	for i in g.tiles:
		g.tiles[i].s = 9
	var path = [30,31,32,33,34]
	var before = g.duplicate(true)
	var r = game.turn(g,path)
	var seen = {}
	for wave in r.events:
		for i in seen:
			check(not i in wave.board.tiles,"no midwave gravity")
		for i in wave.sources:
			check(not i in seen,"unique")
			seen[i] = true
	check(r.depth>=4 and r.blooms>=38 and r.win and not r.final.spawned,"no artificial cap")
	check(r.bloom_points==Game.Balance.bloom_score(r.blooms,game.balance(g)),"running count")
	var reversed = before.duplicate(true)
	reversed.tiles.clear()
	var keys = before.tiles.keys()
	keys.reverse()
	for i in keys:
		reversed.tiles[i] = before.tiles[i]
	for neighbors in layout.near.values():
		neighbors.reverse()
	Engine.max_fps = 15
	var alt = game.turn(reversed,path)
	Engine.max_fps = 120
	check(alt==r and game.turn(before,path)==r,"order and fps")
	for neighbors in layout.near.values():
		neighbors.reverse()
	Engine.max_fps = 0
	var file = "res://builds/check-move.json"
	check(Replay.save(Replay.report(game,before,path,"",r),file),"export")
	var restored = Replay.replay(file)
	check(restored and restored.result==r,"replay")
	var data = JSON.parse_string(FileAccess.get_file_as_string(file))
	data.points += 1
	Replay.save(data,"res://builds/bad-move.json")
	check(not Replay.replay("res://builds/bad-move.json"),"mismatch")
	print("CASCADE ",r.blooms," flowers ",r.depth," waves")

func gravity():
	var g = garden()
	g.tiles[10].s = 8
	g.tiles[11].s = 5
	g.tiles[13].s = 2
	var r = game.turn(g,[12,13,14])
	check(r.pre.gravity.tiles[14].s==4 and r.g.tiles[14].s==4,"pinned")
	check(r.pre.gravity.tiles[12].s==8 and r.pre.gravity.tiles[13].s==5,"stable order")
	check(r.pre.spawned.size()==2 and r.pre.spawned.values().all(func(f): return f.s>=1 and f.s<=3),"spawn")
	g.tiles[14].s = 7
	r = game.turn(g,[12,13,14])
	check(r.final.spawned.size()==1 and r.g.tiles[14].s==8,"final gravity")
	g = garden()
	g.ice[12] = 2
	g.tiles[12].s = 6
	g.tiles.erase(14)
	game.settle(g)
	check(g.tiles[12].s==6 and g.tiles[13].s<=3,"frozen")
	var custom = Game.new()
	custom.legacy_levels = true
	custom.LEVELS = game.LEVELS.duplicate(true)
	var spec = custom.LEVELS[1]
	spec.shape = "676767676"
	spec.holes = [32,34,43]
	spec.balance = {"palette":["t","y"],"initial_colors":{"t":0},"refill_colors":{"y":0},
		"initial_weights":[0,1,0],"refill_weights":[0,0,1],"bloom":12}
	spec.fixed = {10:{"c":"t","s":8}}
	g = custom.deal(2,100,100)
	check(custom.geo(g).cols.size()==9 and 35 in custom.geo(g).outer[33] and not 34 in custom.geo(g).near[33],"hole ring")
	check(g.tiles[10].s==8 and g.tiles[11]=={"c":"y","s":2},"fixed and weighted")
	g.tiles[31].s = 6
	g.tiles.erase(33)
	custom.settle(g)
	check(g.tiles[31].s==6 and g.tiles[33]=={"c":"t","s":3},"hole refill")
	check(custom.turn(g,[11,12,13]).blooms==0,"override")
	var copy = g.duplicate(true)
	for i in 200:
		randf()
	check(custom.flower(g)==custom.flower(copy) and g.seed==copy.seed,"rng isolation")

func obstacles():
	var g = garden()
	g.tiles.erase(13)
	g.block[13] = {"c":"t","hp":25}
	g.tiles[11].s = 4
	g.tiles[12].s = 5
	var r = game.turn(g,[11,12,13])
	check(r.g.block[13].hp==16 and r.force==9 and not r.blooms,"direct")
	g.block[13].c = "b"
	check(not game.turn(g,[11,12,13]),"wrong color")
	g.tiles[11].s = 3
	check(game.turn(g,[10,11,12]).g.block[13].hp==25,"weak nearby")
	g.tiles[11].s = 4
	r = game.turn(g,[10,11,12])
	check(r.g.block[13].hp==22,"adjacent")
	g.block[13] = {"kind":"snow","hp":2}
	check(game.turn(g,[10,11,12]).g.block[13].hp==1,"snow")
	g.tiles[11].s = 3
	var weak = game.turn(g,[10,11,12])
	check(weak.g.block[13].hp==1 and not weak.blooms and weak.damage[0].phase=="contact","snow contact")
	g.tiles[11].s = 4
	g.block[13] = {"c":"t","hp":9}
	r = game.turn(g,[11,12,13])
	check(not 13 in r.g.block and r.points==1190 and r.blooms==1,"bud clear once")
	g = garden()
	g.ice[13] = 1
	g.weed[13] = 1
	g.tiles[10].s = 8
	g.tiles[13].c = "y"
	r = game.turn(g,[10,11,12])
	check(r.g.tiles[13]=={"c":"y","s":4} and r.points==1200 and not r.g.ice and not r.g.weed,"ice content")
	g.moves = 1
	g.score = game.spec(g).target-1
	g.tiles[13].s = 7
	r = game.turn(g,[10,11,12])
	check(r.win and r.g.moves==0 and r.depth>=2 and not r.final.spawned and not game.turn(r.g,[0,1,2]),"last")
	g = garden()
	for i in g.tiles:
		g.tiles[i].c = "tybp"[(i%10*2+int(i/10.0))%4]
	check(not game.options(g),"dead")
	var counts = g.tiles.values().map(func(f): return f.c)
	check(game.ensure(g) and game.options(g),"shuffle")
	for f in g.tiles.values():
		check(f.c in counts,"preserve")
		counts.erase(f.c)

func profiles():
	var player = Profile.new()
	player.test_profile()
	player.p.streak = 3
	player.p.losses[4] = 5
	player.p.surprise = 2
	player.p.worn = {"hat":"crown","neck":"scarf"}
	check(not player.begin(4,51,[0]) and player.begin(4,51),"disable boosters")
	var g = player.p.round
	check(g.moves==game.spec(g).moves and not g.charge and not g.bloom_rain and player.p.surprise==2,"pure")
	check(not player.move([0],"paw") and not game.rainbow_count(15),"tools")
	var saved = player.p.duplicate(true)
	saved.round.erase("opening_seed")
	var loaded = Profile.new()
	loaded.migrate(saved.duplicate(true))
	check(saved==loaded.p and loaded.move(loaded.game.hint(loaded.p.round)),"save 0.9.2")
	for id in range(1,101):
		g = game.start(id,7000003+id)
		check(g==game.start(id,g.origin) and game.options(g) and game.spec(g).id==id,id)
		check(game.geo(g).ids.all(func(i): return game.geo(g).near[i].size()<=6),"geometry")
	var full = Game.new()
	full.profile_name = "FULL"
	var rain = full.start(4,818)
	rain.turn = 2
	var path = full.hint(rain)
	var r = full.turn(rain,path)
	check(r.energy.any(func(e): return e.phase=="bonus"),"rain history")
	Replay.save(Replay.report(full,rain,path,"",r),"res://builds/check-full.json")
	var replay = Replay.replay("res://builds/check-full.json")
	check(replay and replay.result==r,"full replay")
	for key in Game.Balance.FEATURES:
		player.game.profile_name = "FULL"
		player.game.modifiers = {key:false}
		check(not player.game.enabled(key),"switch "+key)

func _initialize():
	game.rules_v3 = true
	thresholds()
	waves()
	gravity()
	obstacles()
	profiles()
	if failures:
		quit(1)
		return
	print("PASS core v2 checks ",checks)
	quit()
