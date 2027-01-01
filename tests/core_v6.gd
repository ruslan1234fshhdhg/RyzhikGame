extends SceneTree

const Game = preload("res://systems/game.gd")
const Profile = preload("res://systems/profile.gd")
const Storage = preload("res://systems/storage.gd")
const Data = Game.LevelData
const Replay = preload("res://systems/move_replay.gd")

func restored(p):
	var storage = Storage.new()
	storage.file = "res://builds/check-v6.dat"
	var other = Profile.new()
	other.capture_moves = true
	assert(storage.save(p) and storage.restore(other))
	assert(p.p==other.p)
	return other

func controls(id):
	var p = Profile.new()
	p.capture_moves = true
	for n in range(1,id):
		p.p.stars[n] = 1
	var d = Data.read(Game.Campaign.AUTHOR_FILES[id])
	assert(p.begin(id,7025))
	var game = p.game
	var initial = p.p.round.duplicate(true)
	var previous = Profile.new()
	previous.game.use_v6 = false
	previous.p.round = previous.game.start(id,7025)
	var v5 = previous.p.round
	assert(game.stars(initial)==0 and v5.tiles==initial.tiles and v5.seed==initial.seed)
	assert(not v5.has("v6") and not game.victory_flowers(initial))
	var migrated = restored(previous)
	assert(migrated.game.turn(migrated.p.round,d.tutorial)==previous.game.turn(v5,d.tutorial))
	for path in d.solutions[0]:
		if not p.p.round:
			break
		var copy = p.p.round.duplicate(true)
		var forecast = game.turn(p.p.round,path,"",false)
		var detailed = game.turn(p.p.round,path)
		assert(forecast.g==detailed.g and forecast.points==detailed.points and p.p.round==copy)
		var expected = game.final_score(forecast.g)
		var rating = game.stars(forecast.g)
		var r = p.move(path)
		assert(r.g.tiles==forecast.g.tiles and r.g.seed==forecast.g.seed and r.points==forecast.points)
		assert(r.events.reduce(func(v,w):return v+w.points,0)==r.bloom_points)
		if r.win:
			assert(p.p.result.score==expected and p.p.result.s==rating)
			assert(r.flight.size()==game.saved_moves(r.g))
			var cells = {}
			for f in r.flight:
				assert(f.cell not in cells and f.points==100+20*f.strength+40*f.links.size())
				assert(f.links.all(func(i):return i in cells and i in game.geo(r.g).near[f.cell]))
				cells[f.cell] = true
			assert(r.flight.back().total==expected)
		else:
			p = restored(p)
			game = p.game
	var state = p.p
	assert(state.result.s==3 and state.result.score==[12318,13804,14826][id-1])
	assert(state.result.bouquet==[1740,2140,1540][id-1] and state.result.bee_points==0)
	assert(state.journal.gestures.size()==state.last.turn)
	assert(state.journal.final_points==state.result.bouquet and state.journal.stars==3)
	assert(state.journal.score==state.result.score and state.journal.status=="won")
	var path = "res://builds/v6-example-%d.json"%id
	assert(p.Journal.save(state.journal,path) and Data.read(path)==state.journal)
	var after = restored(p)
	assert(not after.win() and after.p==state)
	assert(after.begin(id,777) and after.p.round.tiles==initial.tiles)
	assert(after.p.round.seed==initial.seed and not after.p.journal.gestures)
	print("PASS V6 control ",id)

func extras():
	for price in [0,9,90]:
		var p = Profile.new()
		p.game.profile_name = "FULL"
		p.p.gems = 10
		p.p.coins = 91
		p.p.round = p.game.start(2,555)
		var g = p.p.round
		g.score = 10499
		g.turn = 9
		g.moves = 0
		assert(p.more(price))
		var r = p.move(g.tutorial)
		assert(r.win and r.g.score>=13000 and r.g.rating_limit==10499)
		assert(not r.flight and p.p.result.bouquet==0 and p.p.result.s==1)
		assert(p.game.bee_flight(r.g).is_empty())
	var game = Game.new()
	game.profile_name = "FULL"
	var g = game.start(2,772)
	g.turn = 4
	g.score = 10500
	g.moves = 5
	var saved = g.duplicate(true)
	var flowers = game.victory_flowers(g)
	assert(g==saved and flowers.size()==5 and not game.bee_flight(g))
	g.moves += 9
	g.limit += 9
	assert(game.victory_flowers(g)==flowers)
	g.tiles.clear()
	var sparse = g.duplicate(true)
	assert(game.victory_flowers(g).size()==5 and g==sparse)
	print("PASS V6 extra, gift, no double flight")

func curves():
	for model in ["A","B","C"]:
		var cfg = Game.Balance.DEFAULTS.duplicate()
		Game.Balance.cascade_curve(cfg,model)
		for n in range(1,65):
			var price = Game.Balance.bloom_score(n,cfg)-Game.Balance.bloom_score(n-1,cfg)
			match model:
				"A": assert(price==100+mini(4,n-1)*10+clampi(n-5,0,15)*4)
				"B": assert(price==100+10*(n-1))
				"C": assert(price==100+mini(9,n-1)*10+clampi(n-10,0,20)*6)
			assert(Game.Balance.line_score(8,16,cfg)==316)
	var game = Game.new()
	var g = game.start(1)
	g.t = 29
	g.turn = 8
	g.score = 8400
	assert(game.stars(g,g.score)==2)
	g.combo = 20
	assert(game.stars(g,g.score)==3)
	g.turn = 9
	assert(game.stars(g,g.score)==2)
	assert(game.stars(g,9800)==3)

func _initialize():
	curves()
	for id in [1,2,3]:
		controls(id)
	extras()
	print("PASS V6 core")
	quit()
