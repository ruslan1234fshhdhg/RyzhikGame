extends SceneTree

const Game = preload("res://systems/game.gd")
const POLICIES = ["random","long","goal","energy"]
var game = Game.new()
var rng = RandomNumberGenerator.new()

# Диагностика доступности среди просмотренных вариантов не меняет выбор.
var watch_options = false
var useful = false

func useful_path(path,s,layout,level,cfg,tiles,blocks,ice,weed):
	if path[-1] in blocks or s>=cfg.bloom-cfg.growth or tiles[path[0]].c==level.mode:
		return true
	if level.mode in ["ice","weed"]:
		for i in path:
			if i in ice or i in weed:
				return true
	if level.mode in Game.OBSTACLES:
		for j in layout.near[path[-1]]:
			if j in blocks:
				return true
	return false

# Политики видят только текущие объекты и правила. Начинаем с тройки,
# пробуем одно жадное продолжение из каждого направления и все его префиксы.
func choose(layout,level,cfg,tiles,blocks,ice,weed,policy):
	useful = false
	var adj = {}
	var aims = {}
	for col in layout.cols:
		var under = false
		for i in col:
			var f = tiles.get(i)
			if not f:
				continue
			if f.has("parcel"):
				under = true
				continue
			if i in ice and not cfg.ice_selectable:
				continue
			adj[i] = []
			if policy=="goal":
				match level.mode:
					"drop": aims[i] = int(under)
					"ice": aims[i] = int(i in ice)
					"weed": aims[i] = int(i in weed)
					_: aims[i] = int(level.mode==f.c)
	for i in adj:
		for j in layout.near[i]:
			if (j in adj and tiles[i].c==tiles[j].c) or (j in blocks and blocks[j].get("c","")==tiles[i].c):
				adj[i].append(j)
	var triples = []
	for mid in adj:
		for a in adj[mid]:
			if a in adj:
				for b in adj[mid]:
					if a!=b:
						triples.append([a,mid,b])
	assert(triples)
	if policy=="random":
		var path = triples[rng.randi_range(0,triples.size()-1)]
		while path[-1] in adj and rng.randf()<0.65:
			var more = []
			for j in adj[path[-1]]:
				if j not in path:
					more.append(j)
			if not more:
				break
			path.append(more[rng.randi_range(0,more.size()-1)])
		return path
	var best = []
	var highest = -1
	for path in triples:
		var s = tiles[path[0]].s+tiles[path[1]].s
		var targets = aims.get(path[0],0)+aims.get(path[1],0)
		while true:
			var tip = path[-1]
			var direct = tip in blocks
			s += 0 if direct else tiles[tip].s
			if watch_options and not useful:
				useful = useful_path(path,s,layout,level,cfg,tiles,blocks,ice,weed)
			var value = path.size()
			if policy!="long":
				var bloom = s>=cfg.bloom and not direct
				var mega = s>=cfg.mega and bloom
				value = s+20*int(bloom)+24*int(mega)
				if policy=="goal":
					targets += aims.get(tip,0)
					value += 50*targets+int(direct)*120
					if not direct:
						for j in layout.near[tip]:
							if j in blocks and (level.mode=="buds" and blocks[j].has("c") and bloom or level.mode in Game.OBSTACLES):
								value += 50
							elif level.mode=="ice" and j in ice and j not in path and bloom or level.mode=="weed" and j in weed and j not in path:
								value += 50
							elif level.mode=="blooms" and bloom and j in tiles and j not in path:
								value += 2
				elif not direct:
					for j in layout.near[tip]:
						if j not in path and j in tiles:
							var power = tiles[j].get("s",0)
							value += power+20*int(bloom and power+(cfg.ring1 if mega else cfg.growth)>=cfg.bloom)
					if mega:
						for j in layout.outer[tip]:
							if j not in path and j in tiles:
								value += tiles[j].get("s",0)
			if value>highest:
				best = path.duplicate()
				highest = value
			if direct:
				break
			var next = -1
			for i in adj[tip]:
				if i not in path:
					next = i
					break
			if next<0:
				break
			path.append(next)
	return best

# Сравнение ПОСЛЕ решения, результаты не возвращаются политике.
func sensitivity(g,path,r,stats):
	if path[-1] in g.block:
		return
	var short = r
	var longer = r
	if path.size()>game.balance(g).min_chain:
		short = game.turn(g,path.slice(0,-1),"",false)
	else:
		for j in game.geo(g).near[path[-1]]:
			if j not in path and game.color(g,j)==game.color(g,path[0]) and game.selectable(g,j):
				longer = game.turn(g,path+[j],"",false)
				break
		if longer==r:
			return
	stats.pairs += 1
	stats.half += int(2*longer.points<short.points)
	stats.prefix_win += int(short.win)
	stats.lost_win += int(short.win and not longer.win)
	if g.moves==1:
		stats.last += 1
		stats.last_win += int(short.win)
		stats.loss += int(short.win and not longer.win)

func play(start,policy,stats):
	var g = start
	rng.seed = 13*start.origin+31
	var layout = game.geo(g)
	var level = game.spec(g)
	var cfg = game.balance(g)
	while g.moves and game.left(g):
		var path = choose(layout,level,cfg,g.tiles,g.block,g.ice,g.weed,policy)
		var r = game.turn(g,path,"",false)
		assert(r)
		if g.turn==0 or g.moves==1 or r.win:
			sensitivity(g,path,r,stats)
		stats.shuffles += int(r.shuffled)
		stats.moves += 1
		g = r.g
	var stars = game.stars(g)
	stats.stars[stars] += 1
	stats.wins += int(stars>0)
	stats.remaining += g.moves
	return stars

func summary(id,n,version):
	var row = {"id":id,"n":n,"version":version,"mode":game.LEVELS[id-1].mode,"us":0,"max_us":0,
		"no_bloom":0,"one":0,"single_area":0,"zero":0,"goal":0,"access":0,"normal":0,"growth":0,"mixed":0,
		"combinations":0,"choices":0,"useful":0,"independent":0,"colors":0,"concentration":0.0,
		"length_sum":0,"max_length":0,"max_sum":0,"strength":[0,0,0,0,0],"capped":0,"penalty":0,
		"repaired":0,"changed":0,"bots":{}}
	for key in POLICIES:
		row.bots[key] = {"stars":[0,0,0,0],"moves":0,"wins":0,"remaining":0,"shuffles":0,
			"pairs":0,"half":0,"prefix_win":0,"lost_win":0,"last":0,"last_win":0,"loss":0,"only_win":0}
	return row

func measure(row,g,elapsed):
	var m = game.potential(g)
	row.us += elapsed
	row.max_us = maxi(row.max_us,elapsed)
	row.penalty += int(game.opening_metrics(g).penalty!=0)
	row.repaired += int(g.get("repaired",false))
	row.no_bloom += int(m.normal+m.mega==0)
	row.one += int(m.useful==1)
	row.zero += int(m.useful==0)
	row.single_area += int(m.independent==1)
	row.mixed += int(m.short>0 and m.long>0)
	row.access += int(m.obstacle>0)
	for key in ["goal","growth","normal","capped"]:
		row[key] += int(bool(m[key]))
	for key in ["combinations","choices","useful","independent","colors","concentration","length_sum"]:
		row[key] += m[key]
	row.max_length = maxi(row.max_length,m.max_length)
	row.max_sum += m.max_length
	for k in 5:
		row.strength[k] += m.strength[k]

func compare(id,count):
	game.geo({"id":id})
	game.balance({"id":id})
	var rows = [summary(id,count,2),summary(id,count,3)]
	for n in count:
		var origin = 7000003+id+n*113
		var boards = [null,null]
		for k in [n%2,1-n%2]:
			game.opening_mode = k
			var start = Time.get_ticks_usec()
			boards[k] = game.start(id,origin)
			measure(rows[k],boards[k],Time.get_ticks_usec()-start)
		assert(boards[0].seed==boards[1].seed)
		var changed = boards[0].tiles!=boards[1].tiles
		for row in rows:
			row.changed += int(changed)
		for key in POLICIES:
			var a = play(boards[0],key,rows[0].bots[key])
			var b = play(boards[1],key,rows[1].bots[key])
			assert(changed or a==b)
			if (a>0)!=(b>0):
				rows[int(b>0)].bots[key].only_win += 1
	return rows

func _initialize():
	game.rules_v3 = true
	var args = OS.get_cmdline_user_args()
	var out = FileAccess.open("res://builds/"+args[4]+".jsonl",FileAccess.WRITE)
	for id in range(int(args[1]),int(args[3])+1,int(args[2])):
		for row in compare(id,int(args[0])):
			out.store_line(JSON.stringify(row))
		out.flush()
		print("LEVEL ",id," ",Time.get_ticks_msec())
	out.close()
	print("PASS comparison")
	quit()
