extends RefCounted

const Catalog = preload("res://levels/catalog.gd")
var LEVELS = preload("res://levels/campaign.gd").LEVELS
var classic = false
const SCORE_VERSION = 9
const ScorePlanner = preload("res://systems/score_planner.gd")
const DIFFICULTY = ["Обычный","Сложный","Суперсложный"]
const Balance = preload("res://systems/gameplay_balance.gd")
const BLOOM = Balance.DEFAULTS.bloom
const SUPER = Balance.DEFAULTS.mega
const PURR_COST = Balance.DEFAULTS.purr
const RIPE = BLOOM - Balance.DEFAULTS.growth
const COLORS = Balance.DEFAULTS.palette
const MIN_TARGET = Balance.DEFAULTS.min_target
const MAX_TARGET = Balance.DEFAULTS.max_target
var profile_name = Balance.PURE_GAMEPLAY
var modifiers = {}
var configs = {}

func enabled(key):
	return modifiers.get(key,profile_name==Balance.FULL)

func balance(g):
	if not configs.has(g.id):
		configs[g.id] = Balance.settings(spec(g))
	return configs[g.id]

func ripe(g):
	return balance(g).bloom-balance(g).growth

const BloomMove = preload("res://systems/bloom_move.gd")
const OBSTACLES = ["snow","pots","crates","leaves"]
const TOOLS = ["paw", "water", "line", "sun"]
var layouts = {}

func use_reference():
	classic = true
	LEVELS = Catalog.LEVELS
	layouts.clear()

func spec(g):
	return LEVELS[g.id - 1]

func geo(g):
	var key = g.id
	if layouts.has(key):
		return layouts[key]
	var layout = {"ids": [], "cols": [], "pos": {}, "near": {}, "outer":{}, "y2":{}}
	var shape = spec(g).shape
	for c in shape.length():
		var col = []
		var height = int(shape[c])
		for r in height:
			var i = 10 * c + r
			if i in spec(g).get("holes",[]):
				continue
			col.append(i)
			layout.ids.append(i)
			# Удвоенная ордината сохраняет шахматное смещение без дробей.
			var shift = (height+int(shape[0])+c)%2
			layout.y2[i] = 2*r-height+1+shift
			layout.pos[i] = Vector2(30+50*c,235+29*layout.y2[i])
		layout.cols.append(col)
	for i in layout.ids:
		layout.near[i] = []
		layout.outer[i] = []
		for j in layout.ids:
			var dx = absi(int(i/10.0)-int(j/10.0))
			var dy = absi(layout.y2[i]-layout.y2[j])
			var distance = maxi(dx,int((dx+dy)/2.0))
			if distance==1:
				layout.near[i].append(j)
			elif distance==2:
				layout.outer[i].append(j)
	layouts[key] = layout
	return layout

# Двоичный генератор MVP. Порядок обхода клеток влияет на повторы.
func roll(g, n):
	g.seed = (g.seed * 1664525 + 1013904223) & 0xffffffff
	return (g.seed * n) >> 32

func flower(g,help_color=""):
	if classic:
		return {"c":"tybp"[roll(g,3 if g.id<4 else 4)],"s":1+roll(g,3)}
	return Balance.spawn(self,g,false,help_color)

func stage(value,threshold=RIPE):
	return 5 if value>=threshold else clampi(value,1,4)

func rainbow_count(length,cfg=Balance.DEFAULTS):
	if not enabled("long_chain") or not enabled("rainbow"):
		return 0
	var count = 0
	for minimum in cfg.long_chain:
		count += int(length>=minimum)
	return count

func start(id, origin=-1):
	if origin<0:
		origin = RandomNumberGenerator.new()
		origin.randomize()
		origin = origin.randi()
	if classic or id==15:
		var lesson = deal(id,origin,origin)
		ensure(lesson)
		return lesson
	var next_seed = origin
	var closest
	var penalty = INF
	for attempt in balance({"id":id}).opening_tries:
		var candidate = deal(id,origin,next_seed)
		next_seed = candidate.opening_seed
		var check = opening_metrics(candidate)
		if check.penalty==0:
			return candidate
		if check.penalty<penalty:
			penalty = check.penalty
			closest = candidate
	repair_opening(closest)
	return closest

func deal(id, origin, state):
	var l = LEVELS[id - 1]
	var g = {"id":id, "origin":origin, "seed":state, "moves":l.moves, "score":0,
		"turn":0, "mega":0, "t":0, "p":0, "b":0, "y":0, "block":{}, "ice":{},
		"weed":{}, "tiles":{}, "delivered":0, "log":[], "extra":false, "free":false}
	if not classic:
		g.campaign = 5
	var layout = geo(g)
	for i in layout.ids:
		g.tiles[i] = flower(g) if classic else Balance.spawn(self,g,true)
	for i in l.pots:
		if classic:
			g.block[i] = {"hp":2 if id >= 10 else 1}
		else:
			var kind = l.mode if l.mode in OBSTACLES else ("crates" if id>50 else "pots")
			var hp = balance(g)[kind+"_layers"]
			g.block[i] = {"hp":hp,"kind":kind}
		g.tiles.erase(i)
	for i in (l.target if l.mode == "ice" else l.ice):
		g.ice[i] = (2 if id>=9 else 1) if classic else balance(g).ice_layers
	match l.mode:
		"weed":
			for i in l.target:
				g.weed[i] = 1
		"buds":
			for k in l.target.size():
				var bud = l.target[k]
				g.block[bud[0]] = {"hp":bud[1], "c":"tybp"[k % 4]}
				g.tiles.erase(bud[0])
		"drop":
			for c in l.target:
				g.tiles[layout.cols[c][0]] = {"parcel":true}
	if id == 1:
		for i in [11,21,32,41,51,42]:
			g.tiles[i] = {"c":"t", "s":2}
	if id == 15:
		for i in [1,11,21,31,41,51,61]:
			g.tiles[i] = {"c":"y", "s":3 if classic else 6}
	if not classic:
		prepare(g)
		for i in l.get("fixed",{}):
			if color(g,i):
				g.tiles[i] = l.fixed[i].duplicate()
		# Независимый поток пополнения, даже при повторной раздаче.
		g.opening_seed = g.seed
		g.seed = (origin ^ 0x9e3779b9) & 0xffffffff
	return g

func near_obstacle(g,i):
	if i in g.block or i in g.ice or i in g.weed:
		return true
	for j in geo(g).near[i]:
		if j in g.block or j in g.ice or j in g.weed:
			return true
	return false

# Сначала отсеиваем группы с заведомо недостаточной суммой силы.
func has_opening_mega(g):
	var layout = geo(g)
	var seen = {}
	for i in layout.ids:
		if i in seen or not color(g,i):
			continue
		var c = color(g,i)
		var group = [i]
		seen[i] = true
		var total = 0
		var pos = 0
		while pos<group.size():
			var cell = group[pos]
			pos += 1
			total += g.tiles[cell].s
			for j in layout.near[cell]:
				if not j in seen and color(g,j)==c:
					seen[j] = true
					group.append(j)
		if total>=balance(g).mega:
			# Ограничение для плотных ветвящихся групп на слабых устройствах.
			var budget = [4096]
			for cell in group:
				if mega_route(g,layout.near,[cell],c,g.tiles[cell].s,budget):
					return true
	return false

func mega_route(g,near,path,c,strength,budget):
	budget[0] -= 1
	if strength>=balance(g).mega or budget[0]<=0:
		return true
	for i in near[path[-1]]:
		if not i in path and color(g,i)==c:
			path.append(i)
			if mega_route(g,near,path,c,strength+g.tiles[i].s,budget):
				return true
			path.pop_back()
	return false

func opening_metrics(g):
	var mode = spec(g).mode
	var cfg = balance(g)
	var count = 0
	var distance = 0
	if mode in COLORS:
		for f in g.tiles.values():
			count += int(f.get("c","")==mode)
		distance = maxi(0,cfg.min_target-count)+maxi(0,count-cfg.max_target)
	var paths = options(g)
	var access = false
	var colors = {}
	var weak = 0
	var bloom = 0
	var goal_paths = 0
	var obstacles = not (g.block.is_empty() and g.ice.is_empty() and g.weed.is_empty())
	for path in paths:
		var c = color(g,path[0])
		colors[c] = true
		var direct = path[-1] in g.block
		var enough = power(g,path)>=cfg.bloom
		weak += int(not direct and not enough)
		bloom += int(not direct and enough)
		var adjacent = near_obstacle(g,path[-1])
		access = access or not obstacles or adjacent
		if c==mode or mode=="score" or (mode=="blooms" and enough) or direct or (adjacent and enough):
			goal_paths += 1
		elif mode in ["ice","weed"] and path.any(func(i): return i in g[mode]):
			goal_paths += 1
	var mega = g.id!=15 and has_opening_mega(g)
	return {"target":count,"paths":paths.size(),"access":access,"mega":mega,
		"colors":colors.size(),"growth":weak,"blooms":bloom,"goal_paths":goal_paths,
		"penalty":distance+int(not access)*10+int(mega)*30+int(not paths)*100}

func repair_opening(g):
	g.repaired = true
	var cfg = balance(g)
	var mode = spec(g).mode
	var layout = geo(g)
	if not opening_metrics(g).access:
		make_triple(g)
	var keep = [11,21,32,41,51,42] if g.id==1 else []
	keep.append_array(spec(g).get("fixed",{}).keys())
	for path in options(g):
		if near_obstacle(g,path[-1]) or (not g.block and not g.ice and not g.weed):
			keep.append_array(path)
			break
	if mode in cfg.palette and cfg.palette.size()>1 and cfg.initial_colors.get(mode,100)>0:
		# Сохраняем один путь к преграде и учебную цепочку первого заказа.
		var count = opening_metrics(g).target
		for i in layout.ids:
			if i in keep or not color(g,i):
				continue
			if count<cfg.min_target and color(g,i)!=mode:
				g.tiles[i].c = mode
				count += 1
			elif count>cfg.max_target and color(g,i)==mode:
				g.tiles[i].c = cfg.palette[(cfg.palette.find(mode)+1)%cfg.palette.size()]
				count -= 1
	if not has_opening_mega(g):
		return
	# Крайний случай — сплошной массив одного цвета. Раскладываем остальные
	# виды равномерно, не трогая число целевых цветов и проходимую тройку.
	var palette = cfg.palette.filter(func(c): return cfg.initial_colors.get(c,100)>0 and c!=mode)
	if not palette:
		return
	var index = 0
	for i in layout.ids:
		if i in keep or not color(g,i):
			continue
		if color(g,i)!=mode:
			g.tiles[i].c = palette[index%palette.size()]
			index += 1
		if not star_at(g,i):
			g.tiles[i].s = 1

func prepare(g):
	g.charge = 0
	g.math_version = SCORE_VERSION
	g.blooms = 0
	g.assist = false
	g.luck = 1.0
	g.bias = ""
	g.limit = g.moves
	g.bloom_rain = enabled("rain") and enabled("rainbow") and g.id%4==0
	g.next_weed = -1
	g.rose = -1
	if enabled("rose") and g.id>=10 and g.id%3==1:
		for i in spec(g).pots:
			if i in g.block and not g.block[i].has("c"):
				g.rose = i
				g.block[i].hp = 3
				g.block[i].kind = "pots"
				break
	if g.bloom_rain:
		plant(g,balance(g).rain_start)

func plant(g,count,full=false):
	var ids = []
	for i in geo(g).ids:
		if color(g,i) and not g.tiles[i].get("star",false):
			ids.append(i)
	var planted = mini(count,ids.size())
	for n in planted:
		var i = ids.pop_at(posmod(g.origin+g.turn+n,ids.size()))
		if not full:
			g.tiles[i].star = true
		g.tiles[i].s = 7 if not full else 9
	return planted

# Помогаем на старте видимой цепочкой, сохраняя препятствия, цвета и порядок выпадения.
func prime_retry(g):
	var best = []
	var priority = -1
	var mode = spec(g).mode
	for path in options(g):
		if not color(g,path[-1]):
			continue
		var rank = 20*int(color(g,path[0])==mode)
		for j in geo(g).near[path[-1]]:
			if j in g.block or j in g.ice or j in g.weed:
				rank += 3
		if rank>priority:
			best = path
			priority = rank
	if not best:
		best = options(g,true)[0]
	for i in best:
		if color(g,i):
			var minimum = 5 if g.retry_moves==2 else 7
			g.tiles[i].s = maxi(minimum,g.tiles[i].s)
	g.retry_path = best

# Для перепрохождения на звёзды оставляем место у конца цепочки
# для цветка, который раскроется от первой волны. Блоки и ленты не трогаем.
func prepare_record(g):
	var layout = geo(g)
	var route = []
	if g.id in [1,15]:
		route = [11,21,32,41,51] if g.id==1 else [1,11,21,31,41,51,61]
		for i in layout.near[route[-1]]:
			if color(g,i) and not i in route:
				route.append(i)
				break
	else:
		var offset = posmod(g.origin,layout.ids.size())
		for length in [8,7,6,5,4]:
			for n in layout.ids.size():
				var i = layout.ids[(n+offset)%layout.ids.size()]
				if color(g,i) and not star_at(g,i) and build_route(g,[i],length,route):
					break
			if route:
				break
	if route.size()<4:
		return
	var adjacent = route.pop_back()
	var source = -1
	while route.size()>=balance(g).min_chain:
		source = record_neighbor(g,route)
		if source>=0:
			break
		route.reverse()
		source = record_neighbor(g,route)
		if source>=0:
			break
		route.reverse()
		route.pop_back()
	if source<0:
		return
	adjacent = source
	var c = color(g,route[0])
	if spec(g).mode in ["t","y","b","p"]:
		c = spec(g).mode
	for i in route:
		g.tiles[i].c = c
		g.tiles[i].s = maxi(4,g.tiles[i].s)
	g.tiles[adjacent].s = maxi(ripe(g),g.tiles[adjacent].s)
	g.record_path = route

# Учитываем первичное падение при выборе подготовленного соседа.
func record_neighbor(g,route):
	var layout = geo(g)
	var probe = g.duplicate(true)
	for i in route.slice(0,-1):
		probe.tiles.erase(i)
	for i in probe.tiles:
		probe.tiles[i].source = i
	gravity(probe,route[-1])
	for i in layout.near[route[-1]]:
		if color(probe,i):
			return probe.tiles[i].source
	return -1

func build_route(g,path,length,route):
	if path.size()==length:
		route.assign(path)
		return true
	for i in geo(g).near[path[-1]]:
		if not i in path and color(g,i) and not star_at(g,i) and build_route(g,path+[i],length,route):
			return true
	return false

func score_hint(g):
	return ScorePlanner.new().pick(self,g)

func weed_target(g):
	for i in geo(g).ids:
		if not i in g.weed:
			continue
		for j in geo(g).near[i]:
			if color(g,j) and not g.weed.has(j):
				return j
	return -1

# Бонусы повтора и продолжения не меняют уже видимое поле.
func tune(g):
	g.bias = ""
	if enabled("record") and g.has("record_path"):
		var counts = {}
		var most = 0
		g.favored = ""
		for i in geo(g).ids:
			var tile = g.tiles.get(i,{})
			if tile.has("c"):
				counts[tile.c] = counts.get(tile.c,0)+1
				if counts[tile.c]>most:
					most = counts[tile.c]
					g.favored = tile.c
	var mode = spec(g).mode
	if enabled("adaptive") and (g.extra or (g.assist and g.moves<=3)) and g.moves>0 and main_left(g):
		if mode in ["t","y","b","p"]:
			g.bias = mode
		else:
			for i in geo(g).ids:
				if g.block.get(i,{}).has("c"):
					g.bias = g.block[i].c
					return
			var pick = purr_target(g) if g.extra else -1
			if pick>=0:
				for i in geo(g).near[pick]:
					if color(g,i):
						g.bias = color(g,i)
						return
			g.bias = balance(g).palette[g.turn%balance(g).palette.size()]

func star_at(g,i):
	return enabled("rainbow") and g.tiles.get(i,{}).get("star",false)

func purr_target(g):
	if spec(g).mode=="drop":
		for col in geo(g).cols:
			var below = false
			for i in col:
				if below and (i in g.block or color(g,i)):
					return i
				if g.tiles.get(i,{}).has("parcel"):
					below = true
	for group in [g.weed,g.ice,g.block]:
		if group:
			var keys = group.keys()
			keys.sort()
			var target = keys[0]
			for i in keys:
				if group==g.block and g.block[i].get("hp",0)>g.block[target].get("hp",0):
					target = i
			return target
	for i in geo(g).ids:
		if color(g,i)==spec(g).mode:
			return i
	for i in geo(g).ids:
		if color(g,i):
			return i
	return -1

# Проверяем продолжение на копии, без расхода валюты, изменения поля или генератора.
func extra_distance(g,extra_moves=3):
	if g.moves or g.extra or not left(g):
		return 0
	var probe = g.duplicate(true)
	probe.moves = extra_moves
	probe.extra = true
	for step in 2:
		var action = hint(probe)
		if not action:
			return 0
		probe = turn(probe,action).g
		if not left(probe):
			return step+1
	return 0

func magnet(g):
	return hint(g)

func main_left(g):
	var l = spec(g)
	match l.mode:
		"buds":
			var count = 0
			for b in g.block.values():
				if b.has("c"):
					count += 1
			return count
		"snow","pots","crates","leaves": return g.block.size()
		"drop": return l.target.size() - g.delivered
		"ice", "weed": return g[l.mode].size()
		_: return maxi(0, l.target - g[l.mode])

func points_left(g):
	return maxi(0,spec(g).get("floor",0)-g.score)

func left(g):
	return main_left(g) + points_left(g)

func link_score(length,strength,cfg=Balance.DEFAULTS):
	return cfg.chain*strength if length>=cfg.min_chain else 0

# В равных условиях остаётся первая клетка в порядке обхода поля.
func bee_target(field):
	var layout = geo(field)
	var best = -1
	var highest = -1
	for i in layout.ids:
		if not color(field,i):
			continue
		var strength = field.tiles[i].s
		var ripe = 0
		var growth = 0
		for j in layout.near[i]:
			if color(field,j):
				var value = field.tiles[j].s
				ripe += int(value>=RIPE)
				growth += maxi(0,value-3)
		# Сначала зрелость цели, затем число готовых соседей, рост вокруг и сила.
		var rank = int(strength>=RIPE)*10000 + ripe*1000 + growth*10 + strength
		if rank>highest:
			highest = rank
			best = i
	return best

func bee_flight(g, animate = false):
	var flight = []
	if classic or not enabled("bees") or not g.moves or left(g):
		return flight
	var field = g.duplicate(true)
	for n in g.moves:
		var cell = bee_target(field)
		if cell<0:
			break
		var event = BloomMove.new().pollinate(self,field,cell)
		if animate:
			# Кадры живут только до конца анимации, в профиль не попадают.
			event.board = {"tiles":field.tiles,"block":field.block,"ice":field.ice,
				"weed":field.weed,"rose":field.rose}.duplicate(true)
		flight.append(event)
	return flight

func final_score(g):
	if classic:
		return g.score+500*g.moves
	var flight = bee_flight(g)
	return flight[-1].total if flight else g.score

func stars(g,score = -1):
	if left(g):
		return 0
	if score<0:
		score = final_score(g)
	var rating = 0
	for t in spec(g).thresholds:
		if score>=t:
			rating += 1
	return maxi(1,rating)

func power(g, path):
	var total = 0
	for i in path:
		total += g.tiles.get(i, {}).get("s", 0)
	return total

func color(g, i):
	return g.tiles.get(i, {}).get("c", "")

func target_color(g, i):
	return g.tiles.get(i, g.block.get(i, {})).get("c", "")

func selectable(g,i):
	return classic or not i in g.ice or balance(g).ice_selectable

func extend(g, path, i):
	var n = path.size()
	if n > 1 and path[n - 2] == i:
		return path.slice(0, n - 1)
	if not selectable(g,i):
		return path
	if n == 0:
		return [i] if color(g,i) else []
	if i in path or not color(g,path[-1]) or not i in geo(g).near[path[-1]]:
		return path
	return path + [i] if target_color(g,i) == color(g,path[0]) else path

func valid(g, path):
	if not path is Array or path.size() < (3 if classic else balance(g).min_chain):
		return false
	var p = []
	for i in path:
		if not i is int:
			return false
		var previous = p.size()
		p = extend(g,p,i)
		if p.size() != previous + 1:
			return false
	return true

# Большой бутон может быть только последним звеном подходящего цвета.
func options(g, first_only = false):
	var out = []
	var minimum = 3 if classic else balance(g).min_chain
	for i in geo(g).ids:
		if color(g,i) and selectable(g,i):
			find_paths(g,[i],color(g,i),minimum,first_only,out)
			if first_only and out:
				break
	return out

func find_paths(g,path,c,minimum,first_only,out):
	if path.size()==minimum:
		out.append(path)
		return
	if path[-1] in g.block:
		return
	for j in geo(g).near[path[-1]]:
		if not j in path and selectable(g,j) and target_color(g,j)==c:
			find_paths(g,path+[j],c,minimum,first_only,out)
			if first_only and out:
				return

func ensure(g):
	if options(g,true) or (not classic and g.tiles.keys().any(func(i): return star_at(g,i) and selectable(g,i))):
		return false
	return make_triple(g)

func make_triple(g):
	var layout = geo(g)
	if classic:
		for i in layout.ids:
			if color(g,i):
				var pair = layout.near[i].filter(func(j): return color(g,j)!="")
				if pair.size()>=2:
					for j in pair.slice(0,2):
						g.tiles[j].c = color(g,i)
					return true
		return false
	# Сначала перестановка целых цветов. Не расходуем поток пополнения.
	var fixed = spec(g).get("fixed",{}) if g.turn==0 else {}
	var available = []
	for i in layout.ids:
		if color(g,i) and selectable(g,i) and not i in fixed:
			available.append(i)
	var paths = []
	for i in available:
		free_route(g,available,[i],balance(g).min_chain,paths)
		if paths:
			break
	if not paths:
		return false
	var path = paths[0]
	var best = []
	for c in balance(g).palette:
		var matching = available.filter(func(i): return color(g,i)==c)
		if matching.size()>best.size():
			best = matching
	if not best:
		return false
	var c = color(g,best[0])
	var swaps = best.filter(func(i): return not i in path)
	for i in path:
		if i in best:
			continue
		if swaps:
			var j = swaps.pop_front()
			var temp = g.tiles[i]
			g.tiles[i] = g.tiles[j]
			g.tiles[j] = temp
		else:
			# Маленькое поле без достаточного числа цветов одного вида.
			g.tiles[i].c = c
	return true

func free_route(g,available,path,minimum,out):
	if path.size()==minimum:
		out.append(path)
		return
	for j in geo(g).near[path[-1]]:
		if j in available and not j in path:
			free_route(g,available,path+[j],minimum,out)
			if out:
				return

func reference_hint(g):
	var best = []
	var maximum = 0
	var layout = geo(g)
	var weights = {}
	for i in layout.ids:
		var w = 0
		for j in [i] + layout.near[i]:
			if j in g.ice or j in g.weed or j in g.block or g.tiles[j].has("parcel"):
				w += 2
		weights[i] = w
	for path in options(g):
		var c = g.tiles[path[0]].c
		while path.size() < 9 and path[-1] in g.tiles:
			var pick = -1
			var value = 0
			for i in layout.near[path[-1]]:
				if i in path or target_color(g,i) != c:
					continue
				var strength = 10 if i in g.block else g.tiles[i].s
				if strength > value:
					pick = i
					value = strength
			if pick < 0:
				break
			path.append(pick)
		var points = power(g,path) + path.size()
		if path[-1] in g.block:
			points += 22
		if spec(g).mode == c:
			points += 15
		for i in path:
			points += weights[i]
		if points > maximum:
			best = path
			maximum = points
	return best

func goal_progress(before,g):
	if main_left(g)<main_left(before):
		return true
	var mode = spec(g).mode
	if mode in OBSTACLES or mode=="buds":
		for i in before.block:
			if mode=="buds" and not before.block[i].has("c"):
				continue
			if not i in g.block or g.block[i].hp<before.block[i].hp:
				return true
	elif mode=="ice":
		for i in before.ice:
			if g.ice.get(i,0)<before.ice[i]:
				return true
	elif mode=="drop":
		for col in geo(g).cols:
			var start_at = -1
			for i in col:
				if before.tiles.get(i,{}).has("parcel"):
					start_at = i
				if start_at>=0 and i>start_at and g.tiles.get(i,{}).has("parcel"):
					return true
	return false

func useful_triple(g,c):
	var mode = spec(g).mode
	var layout = geo(g)
	for j in layout.ids:
		if color(g,j)!=c:
			continue
		var neighbors = 0
		var useful_end = false
		var bud_end = false
		for i in layout.near[j]:
			if target_color(g,i)!=c:
				continue
			if i in g.block:
				bud_end = true
			else:
				neighbors += 1
				if mode in COLORS or mode in ["blooms","score"] or near_obstacle(g,i):
					useful_end = true
		if (neighbors>=2 and useful_end) or (neighbors>=1 and bud_end):
			return true
	return false

func pity_color(g,before,tool):
	var mode = spec(g).mode
	if not left(g):
		return ""
	if goal_progress(before,g):
		g.dry_turns = 0
		g.pity = ""
	elif not tool:
		g.dry_turns = mini(3,before.get("dry_turns",0)+1)
	if not g.moves:
		return ""
	var c = mode if mode in COLORS else g.get("pity","")
	if mode=="buds":
		for i in geo(g).ids:
			if g.block.get(i,{}).has("c"):
				c = g.block[i].c
				break
	var scarce = false
	if mode in COLORS or (mode=="buds" and c):
		var total = 0
		var matching = 0
		for f in g.tiles.values():
			if f.has("c"):
				total += 1
				matching += int(f.c==c)
		scarce = total>0 and 10*matching<total
	if not scarce and g.get("dry_turns",0)<3 and not g.get("pity",""):
		return ""
	if not c:
		var target = purr_target(g)
		if target>=0:
			for i in geo(g).near[target]:
				if color(g,i):
					c = color(g,i)
					break
	g.pity = c
	if c and useful_triple(g,c):
		g.pity = ""
		g.dry_turns = 0
	# Никакого суммирования с усиленным выпадением при продолжении или повторе.
	return "" if g.get("bias","") or g.get("favored","") else g.pity

# Блоки разделяют столбец на независимые участки падения.
func pour(g, run, bottom, falling, empty):
	if not run:
		return
	var src = []
	var items = []
	for i in run:
		if i in g.tiles:
			src.append(i)
			items.append(g.tiles[i])
	if run[-1] == bottom and items and items[-1].has("parcel"):
		src.pop_back()
		items.pop_back()
		g.delivered += 1
		g.score += 800 if classic else balance(g).delivery
	var add = run.size() - src.size()
	for k in run.size():
		var i = run[k]
		if k<add:
			g.tiles.erase(i)
			empty.append(i)
		else:
			g.tiles[i] = items[k-add]
		if k < add or i != src[k-add]:
			falling[i] = add if k < add else i - src[k-add]

func gravity(g,anchor = -1):
	var falling = {}
	var empty = []
	for col in geo(g).cols:
		var run = []
		for i in col:
			if run and i != run[-1]+1:
				pour(g,run,col[-1],falling,empty)
				run = []
			if i == anchor or i in g.block or (not classic and i in g.ice and not balance(g).ice_mobile and i in g.tiles):
				pour(g,run,col[-1],falling,empty)
				run = []
			else:
				run.append(i)
		pour(g,run,col[-1],falling,empty)
	return {"falling":falling,"empty":empty,"spawned":{}}

func refill(g,phase,help_color=""):
	for i in phase.empty:
		g.tiles[i] = flower(g,help_color)
		phase.spawned[i] = g.tiles[i].duplicate()
		if help_color and color(g,i)==help_color and useful_triple(g,help_color):
			help_color = ""
			g.pity = ""
			g.dry_turns = 0

func settle(g,anchor=-1):
	var phase = gravity(g,anchor)
	refill(g,phase)
	return phase.falling

# Только исторический эталон tests/simulate.gd.
func hit(g, i, damage, pending):
	if i in g.ice:
		g.ice[i] -= damage
		if g.ice[i] <= 0:
			g.ice.erase(i)
			g.score += 150
	if g.weed.erase(i):
		g.score += 150
	if i in g.block:
		var b = g.block[i]
		if not classic and not b.has("c"):
			damage = 1 if b.kind in ["pots","snow"] else mini(2,damage)
		b.hp -= damage
		if b.hp <= 0:
			g.block.erase(i)
			g.score += 700 if b.has("c") else 200
			if b.has("c"):
				pending[i] = true

func radius_cells(g,tip,force):
	if not classic:
		var area = {}
		if force>=balance(g).bloom:
			for i in geo(g).near[tip]:
				area[i] = true
		if force>=balance(g).mega:
			for i in geo(g).outer[tip]:
				area[i] = true
		return area
	var cells = {}
	var near = geo(g).near
	if force >= 10:
		for i in near[tip]:
			cells[i] = true
		if force >= 15:
			for i in near[tip]:
				for j in near[i]:
					cells[j] = true
	return cells

func turn(before, path, tool = "", detailed=true):
	if before.moves <= 0 or not left(before) or not path is Array or not path:
		return null
	var tip = path[-1]
	var layout = geo(before)
	if tool:
		if not classic and not enabled("tools"):
			return null
		if not tool in TOOLS or path.size() != 1 or not tip in layout.ids:
			return null
		if tool == "paw" and before.tiles.get(tip,{}).has("parcel"):
			return null
		if tool == "sun" and not tip in before.ice:
			return null
	elif not (not classic and path.size()==1 and selectable(before,tip) and star_at(before,tip)) and not valid(before,path):
		return null
	if not classic:
		return BloomMove.new().resolve(self,before,path,tool,detailed)
	var g = before.duplicate(true)
	var force = 0 if tool else power(g,path)
	var mega = force >= 15
	var affected = {}
	var removed = {}
	var waves = []
	var pending = {}
	var front = {}
	var near = layout.near
	if not tool:
		g.moves -= 1
		g.turn += 1
	if mega:
		g.mega += 1
	g.log.append([tool] + path)
	match tool:
		"":
			for i in path:
				if color(g,i):
					front[i] = true
			if g.block.get(tip,{}).has("c"):
				hit(g,tip,force,pending)
				affected[tip] = true
			front.merge(radius_cells(g,tip,force))
		"line":
			for j in layout.ids:
				if absf(layout.pos[j].y - layout.pos[tip].y) < 31:
					front[j] = true
		"paw": front[tip] = true
		"water","sun":
			for j in [tip] + near[tip]:
				if tool == "sun":
					hit(g,j,2,pending)
				elif color(g,j):
					g.tiles[j].s += 2
					if g.tiles[j].s > 5:
						front[j] = true
				affected[j] = true
	var depth = 0
	while front or pending:
		front.merge(pending)
		pending = {}
		var grow = {}
		var damage = {}
		var burst = []
		for i in front:
			var item = g.tiles.get(i,{})
			if i in removed or item.has("parcel"):
				continue
			affected[i] = true
			if i in g.block:
				if i != tip or tool:
					hit(g,i,6 if tool == "paw" or mega else 3,pending)
				continue
			removed[i] = true
			burst.append(i)
			if item:
				g[item.c] += 1
				g.tiles.erase(i)
				g.score += 100 * (depth + 1) + 30 * item.s
			hit(g,i,2,pending)
			for j in near[i]:
				grow[j] = grow.get(j,0) + 1
				var same = item and g.block.get(j,{}).get("c") == item.c
				damage[j] = damage.get(j,0) + (3 if same else 1)
		for j in layout.ids:
			if not j in grow or j in front or j in removed:
				continue
			if j in g.ice or j in g.weed or j in g.block:
				hit(g,j,damage[j],pending)
				affected[j] = true
			if color(g,j):
				g.tiles[j].s += mini(3,grow[j])
				if g.tiles[j].s > 5:
					pending[j] = true
		if burst:
			waves.append(burst)
		front = pending
		pending = {}
		depth += 1
	if not tool and g.weed and g.weed.size() == before.weed.size():
		var candidates = []
		var weeds = g.weed.keys()
		weeds.sort()
		for i in weeds:
			for j in near[i]:
				if color(g,j) and not j in g.weed:
					candidates.append(j)
		if candidates:
			g.weed[candidates[roll(g,candidates.size())]] = 1
	g.score += force * 25
	var falling = settle(g)
	var win = left(g) == 0
	var shuffled = not win and ensure(g)
	return {"g":g,"force":force, "mega":mega, "win":win, "waves":waves,
		"affected":affected.keys(), "falling":falling, "shuffled":shuffled, "points":g.score-before.score}

# Подсказка учитывает конец пути и проверяет результат нескольких разных ходов.
func hint(g, return_move = false):
	if classic:
		return reference_hint(g)
	var mode = spec(g).mode
	var layout = geo(g)
	var impact = {}
	var candidates = {}
	var taps = []
	var last = g.moves==1
	for i in layout.ids:
		var w = 0
		for j in layout.near[i]:
			if j in g.block:
				w += 9 if mode in OBSTACLES or mode in ["drop","buds"] else 2
			elif j in g.ice or j in g.weed:
				w += 8 if mode in ["ice","weed"] else 1
			elif g.tiles.get(j,{}).get("s",0)>=ripe(g):
				w += 6
		impact[i] = w
		if star_at(g,i) and selectable(g,i):
			taps.append([i])
	if mode=="drop":
		for col in layout.cols:
			var below = false
			for i in col:
				if below:
					impact[i] += 65
					for j in layout.near[i]:
						impact[j] += 14
				if g.tiles.get(i,{}).has("parcel"):
					below = true
	var routes = []
	for path in options(g):
		var c = color(g,path[0])
		var strength = power(g,path)
		var weight = 0
		for i in path:
			weight += 9*int(i in g.ice or i in g.weed)+14*int(star_at(g,i))
		while true:
			var end = path[-1]
			var value = strength + weight + impact[end] + 8*int(strength>=balance(g).bloom) + 32*rainbow_count(path.size(),balance(g))
			if end in g.block:
				value += 45
			if mode==c:
				value += 7*path.size()
			if strength>=balance(g).mega:
				value += 180 if mode=="mega" else 60
			if value>candidates.get(end,0):
				candidates[end] = value
				routes.append([value,path.duplicate()])
			if not color(g,end) or path.size()>=16:
				break
			var pick = -1
			var best = 0
			for i in layout.near[end]:
				if not i in path and selectable(g,i) and target_color(g,i)==c:
					var v = 12 if i in g.block else g.tiles[i].s
					if v>best:
						best = v
						pick = i
			if pick<0:
				break
			path.append(pick)
			strength += g.tiles.get(pick,{}).get("s",0)
			weight += 9*int(pick in g.ice or pick in g.weed)+14*int(star_at(g,pick))
	routes.sort_custom(func(a,b):return a[0]>b[0])
	var check = []
	for entry in routes:
		if entry[0]!=candidates[entry[1][-1]]:
			continue
		check.append(entry[1])
		if check.size()>=(12 if last else 2):
			break
	if check and color(g,check[0][-1]):
		var backwards = check[0].duplicate()
		backwards.reverse()
		if not backwards in check:
			check.append(backwards)
	check.append_array(taps)
	if last and routes:
		var top = routes[0][1]
		for length in range(balance(g).min_chain,top.size()):
			check.append(top.slice(0,length))
			check.append(top.slice(top.size()-length))
	var choice = []
	var best_result
	var highest = -INF
	for path in check:
		var r = turn(g,path,"",return_move)
		if not r:
			continue
		if r.win:
			return r if return_move else path
		# Для предметных задач оцениваем площадь раскрытия и препятствия.
		# Глубокий каскад очков сам по себе не приближает к ленте или горшку.
		var value = r.points+90*r.new_stars
		if mode!="score":
			value -= r.link_points+r.bloom_points
			value += r.force*(20 if r.mega else 10)+r.blooms*(95+5*r.blooms)
		if mode!="score":
			value -= main_left(r.g)*(6000 if mode in ["drop","mega","buds"] else 650)
		if mode in OBSTACLES or mode in ["buds","drop"]:
			for block in r.g.block.values():
				value -= block.hp*(75 if mode=="buds" else 280)
		if mode=="drop":
			for col in layout.cols:
				for i in col:
					if r.g.tiles.get(i,{}).has("parcel"):
						value -= (col[-1]-i)*950
		if value>highest:
			highest = value
			choice = path
			best_result = r
	return best_result if return_move else choice
