extends "res://tests/compare_v3.gd"

const IDS = [1,2,3,4,9,11,15,17]

func trial(start,state,policy,model):
	var g = start.duplicate(true)
	g.seed = state
	var cfg = game.balance(g)
	cfg.refill_model = model
	var layout = game.geo(g)
	var level = game.spec(g)
	var streak = 0
	var longest = 0
	var dry = 0
	var stalled = 0
	var shuffles = 0
	while g.moves and game.left(g):
		var path = choose(layout,level,cfg,g.tiles,g.block,g.ice,g.weed,policy)
		streak = 0 if useful else streak+1
		dry += int(not useful)
		longest = maxi(longest,streak)
		var r = game.turn(g,path,"",false)
		assert(r)
		shuffles += int(r.shuffled)
		var delta = game.main_left(g)-game.main_left(r.g)
		stalled += int(not r.win and (delta<=0 or (level.mode=="score" and delta*4*level.moves<level.target)))
		g = r.g
	return [int(not game.left(g)),g.score,g.moves,g.turn,shuffles,dry,longest,stalled]

func _initialize():
	game.rules_v3 = true
	watch_options = true
	var args = OS.get_cmdline_user_args()
	var out = FileAccess.open("res://builds/"+args[3]+".jsonl",FileAccess.WRITE)
	var streams = RandomNumberGenerator.new()
	for n in range(int(args[1])-1,int(args[0]),int(args[2])):
		for id in IDS:
			var origin = 7000003+id+n*113
			game.balance({"id":id}).refill_model = "A"
			var start = game.start(id,origin)
			streams.seed = origin*7919
			var states = []
			for j in 20:
				var state = streams.randi()
				assert(state not in states)
				states.append(state)
			for policy in ["long","energy"]:
				for model in ["A","B","C","D"]:
					var results = []
					for state in states:
						results.append(trial(start,state,policy,model))
					out.store_line(JSON.stringify([id,origin,policy,model,results]))
		out.flush()
		print("SET ",n," ",Time.get_ticks_msec())
	out.close()
	print("PASS refill")
	quit()
