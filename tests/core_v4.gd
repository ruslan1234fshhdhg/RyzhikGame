extends "res://tests/campaign_v4.gd"

const Profile = preload("res://systems/profile.gd")
const Replay = preload("res://systems/move_replay.gd")

func ratings():
	var g = game.start(1,777)
	g.score = 99999
	assert(game.stars(g)==0)
	g.t = game.spec(g).target
	g.score = 0
	for used in range(0,16):
		g.turn = used
		g.limit = 99
		g.moves = 99-used
		g.extra = true
		var expected = 3 if used<=6 else (2 if used<=8 else 1)
		assert(game.stars(g)==expected and game.stars(g,0,"score")==1)
		assert(game.stars(g,23000)==3)
	var round2 = game.start(2,777)
	assert(game.required_savings(round2,2)==2 and game.required_savings(round2,3)==4)
	round2.score = 10500
	round2.turn = 6
	round2.moves = 9
	assert(game.stars(round2)==2)
	var profile = Profile.new()
	var old = profile.fresh()
	old.name = "Тест"
	old.stars[2] = 3
	old.best[2] = 22000
	old.round = game.start(2,59)
	old.round.score = 3330
	var before = old.round.duplicate(true)
	profile.migrate(old)
	assert(profile.p.round==before and profile.p.stars[2]==3)
	profile.p.round = round2
	var result = profile.win()
	assert(result.s==2 and profile.p.stars[2]==3 and profile.p.best[2]==22000)
	for price in [0,90,9]:
		var full = Profile.new()
		full.game.profile_name = "FULL"
		full.p.gems = 12
		full.p.coins = 100
		full.p.round = full.game.start(2,59)
		var field = full.p.round
		field.moves = 0
		field.turn = 9
		assert(full.more(price))
		field.score = 10500
		assert(full.game.stars(field,10500)==1 and full.game.saved_moves(field)==0)

func prices():
	var cfg = game.balance({"id":1})
	assert(cfg.score_model=="D" and cfg.rating_model=="efficiency" and cfg.refill_model=="A")
	for n in range(1,85):
		var step = Game.Balance.bloom_score(n,cfg)-Game.Balance.bloom_score(n-1,cfg)
		assert(step==100+10*mini(n-1,4)+4*clampi(n-5,0,15))
	assert(game.link_score(3,10,cfg)==100 and game.link_score(5,11,cfg)==146)
	assert(game.link_score(17,38,cfg)-game.link_score(16,37,cfg)==10)
	assert(game.link_score(15,35,cfg)>game.link_score(8,35,cfg))

func refills():
	var start = game.start(2,1234)
	var streams = {}
	for model in ["A","B","C","D"]:
		game.balance(start).refill_model = model
		assert(game.start(2,1234)==start)
		var g = start.duplicate(true)
		var copy = g.duplicate(true)
		var colors = []
		var energy = []
		for n in 120:
			var f = game.flower(g)
			assert(f==game.flower(copy))
			colors.append(f.c)
			energy.append(f.s)
			if n%6==5:
				if model=="B":
					for c in ["t","y","b"]:
						assert(colors.slice(n-5,n+1).count(c)==2)
				if model=="D":
					for value in [1,2,3]:
						assert(energy.slice(n-5,n+1).count(value)==2)
		streams[model] = [colors,energy,g.seed]
		assert(g.tiles==start.tiles and g.seed==streams.A[2])
		var path = game.options(start,true)[0]
		var before = start.duplicate(true)
		var r = game.turn(start,path)
		assert(start==before and r.g==game.turn(start,path,"",false).g)
		var file = "res://builds/check-v4-"+model+".json"
		assert(Replay.save(Replay.report(game,start,path,"",r),file) and Replay.replay(file).result==r)
	assert(streams.A[0]==streams.D[0] and streams.A[1]!=streams.D[1])
	for k in ["B","C"]:
		assert(streams.A[1]==streams[k][1] and streams.A[0]!=streams[k][0])
	game.configs.clear()

func endpoints():
	var legacy = Game.new()
	legacy.rules_v3 = true
	for id in range(1,101):
		var g = game.start(id,7000003+id)
		assert(g==legacy.start(id,g.origin))
		for key in ["LONG_ENDPOINT","ENERGY_ENDPOINT"]:
			var before = g.duplicate(true)
			var action = select_path(g,key)
			assert(g==before and game.valid(g,action[0]))
			assert(game.turn(g,action[0]).g==action[1].g)
			var raw = select_path(g,key.trim_suffix("_ENDPOINT").to_lower())
			assert(not raw[1].win or action[1].win)
			assert(action[0].size() in [raw[0].size(),raw[0].size()-1])

func _initialize():
	game.legacy_levels = true
	ratings()
	prices()
	refills()
	endpoints()
	print("PASS v4 ratings, rewards, paired RNG, endpoints")
	quit()
