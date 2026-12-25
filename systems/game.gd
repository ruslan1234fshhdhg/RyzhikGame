extends RefCounted

const Catalog = preload("res://levels/catalog.gd")
var LEVELS = preload("res://levels/campaign.gd").LEVELS
var classic = false
const BONUS = 900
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
	var color = "tybp"[roll(g, 3 if g.id < 4 else 4)]
	if not classic and g.get("bias",""):
		var weight = g.luck
		if weight>1 and roll(g,100)<int((weight-1)*42):
			color = g.bias
		elif weight<1 and color==g.bias and roll(g,100)<30:
			color = "tybp"[roll(g,3 if g.id<4 else 4)]
	return {"c": color, "s": 1 + roll(g, 3 if classic else 2) + int(not classic and g.get("luck",1.0)==2.0 and color==g.get("bias",""))}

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
			g.tiles[i] = {"c":"y", "s":3}
	if not classic:
		prepare(g)
	ensure(g)
	return g

func prepare(g):
	g.charge = 0
	g.assist = true
	g.luck = 1.0
	g.bias = ""
	g.limit = g.moves
	g.bloom_rain = g.id%4==0
	g.next_weed = weed_target(g)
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
	for n in mini(count,ids.size()):
		var i = ids.pop_at(roll(g,ids.size()))
		if not full:
			g.tiles[i].star = true
		g.tiles[i].s = 5

func weed_target(g):
	for i in g.weed:
		for j in geo(g).near[i]:
			if color(g,j) and not g.weed.has(j):
				return j
	return -1

func tune(g):
	g.bias = ""
	g.luck = 1.0
	if not g.assist or g.moves<=0:
		return
	var spec_data = spec(g)
	var mode = spec_data.mode
	var total = spec_data.target.size() if spec_data.target is Array else spec_data.target
	var progress = 1.0-float(main_left(g))/maxi(1,total)
	if spec_data.floor:
		progress = minf(progress,float(g.score)/spec_data.floor)
	var spent = 1.0-float(g.moves)/maxi(1,g.limit)
	if progress>=0.8 and spent<0.5:
		g.luck = 0.7
	elif g.moves<=3 and progress>=0.70:
		g.luck = 2.0
	elif progress<spent:
		g.luck = 1.65
	if g.luck==1:
		return
	if mode in ["t","y","b","p"] and main_left(g):
		g.bias = mode
	elif g.luck>1:
		for i in g.block:
			if g.block[i].has("c"):
				g.bias = g.block[i].c
				return
		g.bias = "tybp"[roll(g,3 if g.id<4 else 4)]

func star_at(g,i):
	return g.tiles.get(i,{}).get("star",false)

func purr_target(g):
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

# Подсказка ищет простые пути. Бюджет ограничивает задержку на одноцветных полях.
func magnet(g):
	var best = []
	var stack = options(g)
	var budget = 12000
	while stack and budget>0:
		var path = stack.pop_back()
		budget -= 1
		if path.size()>best.size():
			best = path
		if not color(g,path[-1]):
			continue
		for i in geo(g).near[path[-1]]:
			if not i in path and target_color(g,i)==color(g,path[0]):
				stack.append(path+[i])
	return best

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

func final_score(g):
	return g.score+g.moves*(500 if classic else BONUS)

func stars(g):
	if left(g):
		return 0
	if not classic and g.moves >= ceili(spec(g).moves*0.32):
		return 3
	var rating = 0
	for t in spec(g).thresholds:
		if final_score(g) >= t:
			rating += 1
	return maxi(1, rating)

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

func hint(g):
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
	if not classic and spec(g).mode=="drop":
		for col in layout.cols:
			var below = false
			for i in col:
				if below:
					weights[i] += 9
					if i in g.block:
						for j in layout.near[i]:
							weights[j] += 4
				elif g.tiles.get(i,{}).has("parcel"):
					below = true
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
		if not classic and spec(g).mode=="mega" and power(g,path)>=15:
			points += 60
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

func settle(g):
	var falling = {}
	for col in geo(g).cols:
		var run = []
		for i in col:
			if run and i != run[-1]+1:
				pour(g,run,col[-1],falling)
				run = []
			if i in g.block:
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
	var g = before.duplicate(true)
	var force = 0 if tool else power(g,path)
	var made_star = not classic and not tool and path.size()>=7 and color(before,tip)!=""
	var activated = not classic and not tool and path.any(func(i): return star_at(before,i))
	if activated:
		force = maxi(force,10)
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
			if activated:
				for i in path:
					if star_at(before,i):
						for j in layout.ids:
							if int(j/10.0)==int(i/10.0) or absf(layout.pos[j].y-layout.pos[i].y)<31:
								front[j] = true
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
	var cat_hit = -1
	var released = false
	var big = int(force>=10)
	while front or pending:
		front.merge(pending)
		pending = {}
		var grow = {}
		var damage = {}
		var echoes = {}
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
				if item.s>=5:
					big += 1
				g[item.c] += 1
				g.tiles.erase(i)
				g.score += 100 * (depth + 1) + 30 * item.s
			hit(g,i,2,pending)
			for j in near[i]:
				if not classic and item and (item.s>=5 or (i==tip and force>=10)) and item.c==color(g,j):
					echoes[j] = true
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
				g.tiles[j].s += mini(3 if classic else 2,grow[j])
				if j in echoes:
					g.tiles[j].s += 1
				if g.tiles[j].s > 5 or (j in echoes and g.tiles[j].s>=5):
					pending[j] = true
		if burst:
			waves.append(burst)
		if not classic and not pending and cat_hit<0:
			g.charge = mini(6,g.charge+big)
			big = 0
			if g.charge>=6:
				cat_hit = purr_target(g)
				if cat_hit>=0:
					g.charge = 0
					affected[cat_hit] = true
					if cat_hit in g.block:
						g.block[cat_hit].hp = 1
						hit(g,cat_hit,99,pending)
					else:
						pending[cat_hit] = true
		front = pending
		pending = {}
		depth += 1
	if classic and not tool and g.weed and g.weed.size() == before.weed.size():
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
	if not classic:
		if not tool and g.weed and g.weed.size()==before.weed.size() and before.next_weed>=0:
			g.weed[before.next_weed] = 1
		tune(g)
	var falling = settle(g)
	if not classic:
		if made_star and color(g,tip):
			g.tiles[tip].star = true
			g.tiles[tip].s = 5
		elif made_star:
			plant(g,1)
		if g.rose>=0 and not g.rose in g.block:
			released = true
			g.rose = -1
			plant(g,2)
		if g.bloom_rain and not tool and g.turn%3==0:
			plant(g,1)
		g.next_weed = weed_target(g)
	var win = left(g) == 0
	var shuffled = not win and ensure(g)
	return {"g":g,"cat_hit":cat_hit,"new_star":made_star,"released":released,"activated":activated, "force":force, "mega":mega, "win":win, "waves":waves,
		"affected":affected.keys(), "falling":falling, "shuffled":shuffled, "points":g.score-before.score}
