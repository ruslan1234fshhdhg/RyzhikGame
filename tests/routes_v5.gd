extends "res://tests/campaign_v4.gd"

const Data = preload("res://levels/level_data.gd")
var pick = RandomNumberGenerator.new()
var winners = {}
var rows = []
var examples = {}

func trial(start,strategy,attempt,forced=[]):
	var g = start
	var route = []
	rng.seed = 13*start.origin+31
	pick.seed = 773*start.id+attempt
	while g.moves and game.left(g):
		var action
		if forced and not g.turn:
			action = [forced,game.turn(g,forced,"",false)]
		elif strategy=="mix":
			var choices = []
			for name in ["goal","long","energy","LONG_ENDPOINT","ENERGY_ENDPOINT"]:
				var option = select_path(g,name)
				if not choices.any(func(c): return c[0]==option[0]):
					choices.append(option)
			choices.sort_custom(func(a,b):
				var x = a[1]
				var y = b[1]
				return [int(x.win),-game.main_left(x.g),x.points]>[int(y.win),-game.main_left(y.g),y.points])
			action = choices[pick.randi_range(0,mini(2,choices.size()-1))]
		else:
			action = select_path(g,strategy)
		route.append(action[0])
		g = action[1].g
	return outcome(g,route)

func outcome(g,route):
	var data = {"score":g.score,"stars":game.stars(g),"route":route,"moves":g.turn}
	if data.stars:
		winners[JSON.stringify(route)] = data
	return data

func check_level(id,count):
	var d = Data.read(Game.Campaign.AUTHOR_FILES[id])
	var g = game.start(id,7000003+id)
	winners = {}
	var initial = g.duplicate(true)
	var control = g
	for path in d.solutions[0]:
		control = game.turn(control,path).g
	outcome(control,d.solutions[0])
	var row = {"id":id,"strategies":{}}
	for key in ALL:
		row.strategies[key] = trial(g,key,0)
	var reverse = d.tutorial.duplicate()
	reverse.reverse()
	var weak = []
	for path in game.options(g):
		var r = game.turn(g,path,"",false)
		if r.blooms==0 and game.main_left(r.g)==game.main_left(g) or (id==2 and r.points<100):
			weak.append(path)
	assert(weak)
	for kind in ["free","reverse","recover"]:
		var seen = {}
		for n in count:
			var first = []
			if kind=="reverse":
				first = reverse
			if kind=="recover":
				first = weak[n%weak.size()]
			var result = trial(g,"mix",n,first)
			seen[JSON.stringify(result.route)] = result
		var wins = seen.values().filter(func(x): return x.stars>0)
		row[kind] = {"distinct":seen.size(),"wins":wins.size(),"example":wins[0] if wins else {}}
		assert(wins.size()>0)
	row.reverse_blooms = game.turn(g,reverse).blooms
	var other = winners.values().filter(func(x): return d.tutorial not in x.route and reverse not in x.route)
	assert(other.size()>0 and g==initial)
	row.other = other.size()
	row.example = other[0]
	row.total = winners.size()
	row.perfect = winners.values().filter(func(x): return x.stars==3).size()
	rows.append(row)
	examples[str(id)] = winners.values()
	print("LEVEL ",id," wins ",row.total," three ",row.perfect," other ",row.other)

func _initialize():
	game.use_v6 = false
	var args = OS.get_cmdline_user_args()
	var count = int(args[0]) if args else 40
	for id in [1,2,3]:
		check_level(id,count)
	for name in ["routes","winning"]:
		var f = FileAccess.open("res://builds/"+name+"-v5.json",FileAccess.WRITE)
		f.store_string(JSON.stringify(rows if name=="routes" else examples))
		f.close()
	assert(rows.size()==3)
	print("PASS V5 routes ",count)
	quit()
