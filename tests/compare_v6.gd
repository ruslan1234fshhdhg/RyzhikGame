extends "res://tests/campaign_v4.gd"

const Data = Game.LevelData
const MODELS = ["A","B","C"]
var choices = RandomNumberGenerator.new()

func prices(r):
	var values = []
	for model in MODELS:
		var cfg = Game.Balance.DEFAULTS.duplicate()
		Game.Balance.cascade_curve(cfg,model)
		var total = Game.Balance.bloom_score(r.blooms,cfg)
		if model=="B":
			assert(total==100*r.blooms+5*r.blooms*(r.blooms-1))
		values.append(r.points-r.bloom_points+total)
	assert(values[0]==r.points)
	return values

func fixed(rows):
	var seen = {}
	var table = []
	for id in [1,2,3]:
		var start = game.start(id,424242)
		for run in rows[id]:
			var g = start
			for path in run.route:
				var key = str(id)+JSON.stringify([g.log,path])
				var r = game.turn(g,path,"",false)
				if key not in seen:
					seen[key] = true
					var rev = path.duplicate()
					rev.reverse()
					var alt = g.duplicate(true)
					alt.seed = (alt.seed+1000003)&0xffffffff
					var short = prices(game.turn(g,path.slice(0,-1),"",false)) if path.size()>3 else []
					table.append([id,path.size(),r.blooms,r.link_points,prices(r),short,
						prices(game.turn(g,rev,"",false)),prices(game.turn(alt,path,"",false))])
				g = r.g
			assert(g.score==run.score and game.stars(g)==run.stars)
	save_table("fixed",table)
	print("PASS V6 fixed ",table.size())

func pick(g,policy):
	if policy!="mix":
		return select_path(g,policy)
	var options = []
	for name in ALL.slice(1):
		var candidate = select_path(g,name)
		if not options.any(func(c):return c[0]==candidate[0]):
			options.append(candidate)
	options.sort_custom(func(a,b):
		var x = a[1]
		var y = b[1]
		return [int(x.win),-game.main_left(x.g),x.points]>[int(y.win),-game.main_left(y.g),y.points])
	return options[choices.randi_range(0,mini(2,options.size()-1))]

func simulate():
	var table = []
	for id in [1,2,3]:
		for model in MODELS:
			var start = game.start(id,424242)
			Game.Balance.cascade_curve(game.balance(start),model)
			for policy in ALL+["mix","refill"]:
				var count = 40 if policy in ["mix","random","refill"] else 1
				for n in count:
					rng.seed = 301*id+n
					choices.seed = 773*id+n
					var g = start.duplicate(true)
					if policy=="refill":
						g.seed = 1234567+113*n
					while g.moves and game.left(g):
						g = pick(g,"ENERGY_ENDPOINT" if policy=="refill" else policy)[1].g
					table.append([id,model,policy,n,not game.left(g),g.score,g.turn,g.log])
			print("games ",id,model)
	save_table("games",table)
	print("PASS V6 simulation ",table.size())

func save_table(label,table):
	var file = FileAccess.open("res://builds/v6-"+label+".json",FileAccess.WRITE)
	file.store_string(JSON.stringify(table))
	file.close()

func _initialize():
	game.use_v6 = false
	fixed(Data.read("res://docs/v5/winning-v5.json"))
	simulate()
	quit()
