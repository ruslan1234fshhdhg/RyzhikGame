extends RefCounted

const Catalog = preload("res://levels/catalog.gd")
var LEVELS = preload("res://levels/campaign.gd").LEVELS
var classic = false
const SCORE_VERSION = 9
const ScorePlanner = preload("res://systems/score_planner.gd")
const DIFFICULTY = ["Обычный","Сложный","Суперсложный"]
const BLOOM = 10
const SUPER = 37
const PURR_COST = 6
const RIPE = BLOOM - 3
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
	var layout = {"ids": [], "cols": [], "pos": {}, "near": {}}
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
			layout.pos[i] = Vector2(30 + 50 * c, 235 + 58 * (r - (height - 1) * 0.5))
		layout.cols.append(col)
	for i in layout.ids:
		layout.near[i] = []
		for j in layout.ids:
			if j != i and layout.pos[i].distance_to(layout.pos[j]) < 59:
				layout.near[i].append(j)
	layouts[key] = layout
	return layout

# Двоичный генератор MVP. Порядок обхода клеток влияет на повторы.
func roll(g, n):
	g.seed = (g.seed * 1664525 + 1013904223) & 0xffffffff
	return (g.seed * n) >> 32

func flower(g):
	var palette = 3 if g.id < 4 else 4
	var color_id
	if g.get("favored",""):
		var draw = roll(g,palette*100+18)
		color_id = g.favored if draw>=palette*100 else "tybp"[int(draw/100.0)]
	else:
		color_id = "tybp"[roll(g,palette)]
	if classic:
		return {"c":color_id,"s":1+roll(g,3)}
	if g.get("bias","") and roll(g,100)<18:
		color_id = g.bias
	return {"c":color_id,"s":1+roll(g,3)}

func stage(value):
	return 5 if value>=RIPE else clampi(value,1,4)

func rainbow_count(length):
	return int(length>=7)+int(length>=10)+int(length>=14)

func start(id, origin):
	var l = LEVELS[id - 1]
	var g = {"id":id, "origin":origin, "seed":origin, "moves":l.moves, "score":0,
		"turn":0, "mega":0, "t":0, "p":0, "b":0, "y":0, "block":{}, "ice":{},
		"weed":{}, "tiles":{}, "delivered":0, "log":[], "extra":false, "free":false}
	if not classic:
		g.campaign = 5
	var layout = geo(g)
	for i in layout.ids:
		g.tiles[i] = flower(g)
	for i in l.pots:
		if classic:
			g.block[i] = {"hp":2 if id >= 10 else 1}
		else:
			var kind = l.mode if l.mode in OBSTACLES else ("crates" if id>50 else "pots")
			var hp = {"snow":2,"pots":3,"crates":4,"leaves":1}[kind]
			g.block[i] = {"hp":hp,"kind":kind}
		g.tiles.erase(i)
	for i in (l.target if l.mode == "ice" else l.ice):
		g.ice[i] = 2 if id >= 9 else 1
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
	ensure(g)
	return g

func prepare(g):
	g.charge = 0
	g.math_version = SCORE_VERSION
	g.blooms = 0
	g.assist = false
	g.luck = 1.0
	g.bias = ""
	g.limit = g.moves
	g.bloom_rain = g.id%4==0
	g.next_weed = -1
	g.rose = -1
	if g.id>=10 and g.id%3==1:
		for i in spec(g).pots:
			if i in g.block and not g.block[i].has("c"):
				g.rose = i
				g.block[i].hp = 3
				g.block[i].kind = "pots"
				break
	if g.bloom_rain:
		plant(g,2)

func plant(g,count,full=false):
	var ids = []
	for i in geo(g).ids:
		if color(g,i) and not g.tiles[i].get("star",false):
			ids.append(i)
	var planted = mini(count,ids.size())
	for n in planted:
		var i = ids.pop_at(roll(g,ids.size()))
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
	var c = color(g,route[0])
	if spec(g).mode in ["t","y","b","p"]:
		c = spec(g).mode
	for i in route:
		g.tiles[i].c = c
		g.tiles[i].s = maxi(4,g.tiles[i].s)
	g.tiles[adjacent].s = maxi(7,g.tiles[adjacent].s)
	g.record_path = route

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
	for i in g.weed:
		for j in geo(g).near[i]:
			if color(g,j) and not g.weed.has(j):
				return j
	return -1

# Не менять уже видимое поле. Дополнительная помощь только по выбору игрока.
func tune(g):
	g.bias = ""
	if g.has("record_path"):
		var counts = {}
		var most = 0
		g.favored = ""
		for tile in g.tiles.values():
			if tile.has("c"):
				counts[tile.c] = counts.get(tile.c,0)+1
				if counts[tile.c]>most:
					most = counts[tile.c]
					g.favored = tile.c
	var mode = spec(g).mode
	if (g.extra or (g.assist and g.moves<=3)) and g.moves>0 and main_left(g):
		if mode in ["t","y","b","p"]:
			g.bias = mode
		else:
			for i in g.block:
				if g.block[i].has("c"):
					g.bias = g.block[i].c
					return
			var pick = purr_target(g) if g.extra else -1
			if pick>=0:
				for i in geo(g).near[pick]:
					if color(g,i):
						g.bias = color(g,i)
						return
			g.bias = "tybp"[roll(g,3 if g.id<4 else 4)]

func star_at(g,i):
	return g.tiles.get(i,{}).get("star",false)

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
			var target = group.keys()[0]
			for i in group:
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

func link_score(length,strength):
	return int(10.0*pow(length,1.6))+15*strength if length>=3 else 0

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
	if classic or not g.moves or left(g):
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

func extend(g, path, i):
	var n = path.size()
	if n > 1 and path[n - 2] == i:
		return path.slice(0, n - 1)
	if n == 0:
		return [i] if color(g,i) else []
	if i in path or not color(g,path[-1]) or not i in geo(g).near[path[-1]]:
		return path
	return path + [i] if target_color(g,i) == color(g,path[0]) else path

func valid(g, path):
	if not path is Array or path.size() < 3:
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

func options(g, first_only = false):
	var out = []
	var layout = geo(g)
	for i in layout.ids:
		var c = color(g,i)
		if not c:
			continue
		for j in layout.near[i]:
			if color(g,j) != c:
				continue
			for k in layout.near[j]:
				if k != i and target_color(g,k) == c:
					out.append([i,j,k])
					if first_only:
						return out
	return out

func ensure(g):
	if options(g,true):
		return false
	for i in geo(g).ids:
		if not color(g,i):
			continue
		var pair = []
		for j in geo(g).near[i]:
			if color(g,j):
				pair.append(j)
		if pair.size() >= 2:
			for j in pair.slice(0,2):
				g.tiles[j].c = g.tiles[i].c
			return true
	push_error("Нет связной тройки на поле %d" % g.id)
	return false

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

# Блоки разделяют столбец на независимые участки падения.
func pour(g, run, bottom, falling):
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
		g.score += 800
	var add = run.size() - src.size()
	for k in run.size():
		var i = run[k]
		g.tiles[i] = flower(g) if k < add else items[k-add]
		if k < add or i != src[k-add]:
			falling[i] = add if k < add else i - src[k-add]

func settle(g,anchor = -1):
	var falling = {}
	for col in geo(g).cols:
		var run = []
		for i in col:
			if run and i != run[-1]+1:
				pour(g,run,col[-1],falling)
				run = []
			if i == anchor or i in g.block:
				pour(g,run,col[-1],falling)
				run = []
			else:
				run.append(i)
		pour(g,run,col[-1],falling)
	return falling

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

func turn(before, path, tool = ""):
	if before.moves <= 0 or not left(before) or not path is Array or not path:
		return null
	var tip = path[-1]
	var layout = geo(before)
	if tool:
		if not tool in TOOLS or path.size() != 1 or not tip in layout.ids:
			return null
		if tool == "paw" and before.tiles.get(tip,{}).has("parcel"):
			return null
		if tool == "sun" and not tip in before.ice:
			return null
	elif not (not classic and path.size()==1 and star_at(before,tip)) and not valid(before,path):
		return null
	if not classic:
		return BloomMove.new().resolve(self,before,path,tool)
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
			elif g.tiles[j].get("s",0)>=7:
				w += 6
		impact[i] = w
		if star_at(g,i):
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
			var value = strength + weight + impact[end] + 8*int(strength>=BLOOM) + 32*rainbow_count(path.size())
			if end in g.block:
				value += 45
			if mode==c:
				value += 7*path.size()
			if strength>=SUPER:
				value += 180 if mode=="mega" else 60
			if value>candidates.get(end,0):
				candidates[end] = value
				routes.append([value,path.duplicate()])
			if not color(g,end) or path.size()>=16:
				break
			var pick = -1
			var best = 0
			for i in layout.near[end]:
				if not i in path and target_color(g,i)==c:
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
		for length in range(3,top.size()):
			check.append(top.slice(0,length))
			check.append(top.slice(top.size()-length))
	var choice = []
	var best_result
	var highest = -INF
	for path in check:
		var r = turn(g,path)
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
