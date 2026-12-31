extends "res://tests/compare_v3.gd"

const ALL = ["random","long","goal","energy","LONG_ENDPOINT","ENERGY_ENDPOINT"]
var comparisons = {}

# Оценка получает ровно те величины, которые показаны во время жеста.
# В профиль PURE не входят пчёлы и бонусы. Следующее поле здесь недоступно.
func visible_rank(win,progress,points,blooms):
	return [int(win),progress,points,blooms]

func select_path(g,policy):
	var base = policy.trim_suffix("_ENDPOINT").to_lower()
	var path = choose(game.geo(g),game.spec(g),game.balance(g),g.tiles,g.block,g.ice,g.weed,base)
	var best = game.turn(g,path,"",false)
	assert(best)
	if not policy.ends_with("_ENDPOINT"):
		return [path,best]
	var variants = []
	for count in [path.size(),path.size()-1]:
		var sub = path.slice(0,count)
		if sub!=path:
			variants.append(sub)
		var rev = sub.duplicate()
		rev.reverse()
		variants.append(rev)
	var chosen = path
	var before = game.main_left(g)
	var rank = visible_rank(best.win,before-game.main_left(best.g),best.points,best.blooms)
	for candidate in variants:
		if not game.valid(g,candidate):
			continue
		var r = game.turn(g,candidate,"",false)
		var value = visible_rank(r.win,before-game.main_left(r.g),r.points,r.blooms)
		if value>rank:
			chosen = candidate
			rank = value
			best = r
	return [chosen,best]

func pair(key,length,a,b,last):
	var band = "3-4" if length<5 else ("5-7" if length<8 else ("8-10" if length<11 else "11+"))
	key += "/"+band
	if not comparisons.has(key):
		comparisons[key] = {"pairs":0,"half":0,"severe":0,"less":0,"progress":0,"worse":0,
			"last":0,"won":0,"lost":0,"gain":0,"different":0,"win_change":0}
	var row = comparisons[key]
	row.pairs += 1
	row.half += int(2*b.points<a.points)
	row.severe += int(4*b.points<a.points)
	row.less += int(b.blooms<a.blooms)
	row.different += int(a.points!=b.points)
	row.progress += int(game.main_left(a.g)!=game.main_left(b.g))
	row.worse += int(game.main_left(a.g)<game.main_left(b.g))
	row.win_change += int(a.win!=b.win)
	if last:
		row.last += 1
		row.won += int(a.win)
		row.lost += int(a.win and not b.win)
		row.gain += int(not a.win and b.win)

func sample(g,path,r,policy,model):
	var phase = "first" if g.turn==0 else ("last" if g.moves==1 else ("win" if r.win else "middle"))
	if phase=="middle" and (g.turn+g.origin)%4!=0:
		return
	var key = model+"/"+policy+"/"+phase+"/"
	var rev = path.duplicate()
	rev.reverse()
	if game.valid(g,rev):
		pair(key+"reverse",path.size(),r,game.turn(g,rev,"",false),g.moves==1)
	# Исходный ход, а также префикс выбранной линии и все его продолжения.
	for size in [path.size(),path.size()-1]:
		if size<game.balance(g).min_chain:
			continue
		var prefix = path.slice(0,size)
		if prefix[-1] in g.block:
			continue
		var a = r if size==path.size() else game.turn(g,prefix,"",false)
		for j in game.geo(g).near[prefix[-1]]:
			if j in prefix or game.color(g,j)!=game.color(g,prefix[0]) or not game.selectable(g,j):
				continue
			var longer = prefix+[j]
			var b = r if longer==path else game.turn(g,longer,"",false)
			pair(key+"extend",size,a,b,g.moves==1)

func match_game(start,policy,model):
	var g = start
	var cfg = game.balance(g)
	cfg.score_model = model
	rng.seed = 13*start.origin+31
	var shuffles = 0
	var longest = 0
	while g.moves and game.left(g):
		var action = select_path(g,policy)
		var r = action[1]
		if model in ["A","D"]:
			sample(g,action[0],r,policy,model)
		shuffles += int(r.shuffled)
		longest = maxi(longest,action[0].size())
		g = r.g
	var stars = []
	for mode in ["score","efficiency","bonus"]:
		stars.append(game.stars(g,g.score,mode))
	assert((stars[0]>0)==(game.left(g)==0))
	return [g.score,g.moves,g.turn,shuffles,longest]+stars

func _initialize():
	game.legacy_levels = true
	var args = OS.get_cmdline_user_args()
	var out = FileAccess.open("res://builds/"+args[3]+".jsonl",FileAccess.WRITE)
	for id in range(int(args[1]),101,int(args[2])):
		var level = game.LEVELS[id-1]
		for n in int(args[0]):
			var origin = 7000003+id+n*113
			var start = game.start(id,origin)
			for policy in ALL:
				var results = {}
				for model in ["A","B","C","D"]:
					results[model] = match_game(start,policy,model)
				out.store_line(JSON.stringify([id,origin,level.mode,level.difficulty,policy,results]))
		out.flush()
		print("LEVEL ",id," ",Time.get_ticks_msec())
	out.close()
	var summary_file = FileAccess.open("res://builds/"+args[3]+"-pairs.json",FileAccess.WRITE)
	summary_file.store_string(JSON.stringify(comparisons))
	summary_file.close()
	print("PASS campaign")
	quit()
