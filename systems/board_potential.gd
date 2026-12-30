extends RefCounted

# На входе только геометрия, правила и видимые объекты. Нет Game, RNG и Game.turn.
# Ключ группы — множество адресов. В группе хранится один путь на каждый конец.
var layout
var cfg
var mode
var tiles
var blocks
var ice
var weed
var links = {}
var below = {}
var groups = {}
var visited = 0
var remaining = 0
var capped = false

func scan(geometry,level,rules,flowers,obstacles,frost,ivy):
	layout = geometry
	cfg = rules
	mode = level.mode
	tiles = flowers
	blocks = obstacles
	ice = frost
	weed = ivy
	groups = {}
	links = {}
	below = {}
	visited = 0
	capped = false
	for col in layout.cols:
		var under = false
		for i in col:
			if under:
				below[i] = true
			if tiles.get(i,{}).has("parcel"):
				under = true
	for i in layout.ids:
		if tiles.get(i,{}).has("c") and (cfg.ice_selectable or i not in ice):
			links[i] = []
	for i in links:
		var c = tiles[i].c
		for j in layout.near[i]:
			if (j in links and tiles[j].c==c) or (blocks.get(j,{}).get("c","")==c and (cfg.ice_selectable or j not in ice)):
				links[i].append(j)
		links[i].sort()
	# Локальная квота не позволяет одной плотной группе поглотить весь бюджет.
	for i in layout.ids:
		if i not in links or not links[i]:
			continue
		remaining = mini(cfg.search_per_root,cfg.search_budget-visited)
		if remaining<=0:
			capped = true
			break
		visit([i],tiles[i].s)
	return summarize()

func visit(path,energy):
	remaining -= 1
	visited += 1
	var tip = path[-1]
	if path.size()>=cfg.min_chain:
		var key = path.duplicate()
		key.sort()
		if not groups.has(key):
			groups[key] = {"energy":energy,"paths":{}}
		var ends = groups[key].paths
		if not ends.has(tip):
			ends[tip] = path.duplicate()
		if tip not in blocks and not ends.has(path[0]):
			var reverse = path.duplicate()
			reverse.reverse()
			ends[path[0]] = reverse
	if tip in blocks:
		return
	for j in links[tip]:
		if j in path:
			continue
		if remaining<=0 or path.size()>=cfg.search_length:
			capped = true
			return
		path.append(j)
		visit(path,energy+tiles.get(j,{}).get("s",0))
		path.pop_back()

# Оценка доступа по видимым объектам, без предположений о цветах пополнения.
func impact(cells,tip,energy):
	var direct = tip in blocks
	var bloom = not direct and energy>=cfg.bloom
	var target = (mode=="score" or mode=="blooms") and bloom
	var obstacle = direct
	if mode=="buds" and direct:
		target = true
	if tiles.get(cells[0],blocks.get(cells[0],{})).get("c","")==mode:
		target = true
	for i in cells:
		if i in ice or i in weed:
			obstacle = true
			target = target or (mode=="ice" and i in ice) or (mode=="weed" and i in weed)
		if mode=="drop" and i in below and (i!=tip or bloom):
			target = true
	if not direct:
		var zone = layout.near[tip]
		if energy>=cfg.mega:
			zone = zone+layout.outer[tip]
		for j in zone:
			if j in blocks:
				var b = blocks[j]
				if bloom or cfg.contact.get(b.get("kind",""),0)>0:
					obstacle = true
					target = target or (mode=="buds" and b.has("c")) or mode in ["snow","pots","leaves","crates"] or (mode=="drop" and j in below)
			if (j in weed and (bloom or cfg.contact.get("weed",0)>0)) or (j in ice and bloom):
				obstacle = true
				target = target or (mode=="ice" and j in ice) or (mode=="weed" and j in weed)
	return [target,obstacle]

func summarize():
	var out = {"combinations":groups.size(),"choices":0,"independent":0,"useful":0,"colors":0,
		"normal":0,"mega":0,"growth":0,"short":0,"long":0,"goal":0,"obstacle":0,
		"length_sum":0,"max_length":0,"strength":[0,0,0,0,0],"concentration":0.0,
		"visited":visited,"capped":capped}
	var useful_colors = {}
	var useful_sets = []
	var regions = [0,0,0,0]
	for cells in groups:
		var item = groups[cells]
		var energy = item.energy
		var length = cells.size()
		out.choices += item.paths.size()
		out.length_sum += length
		out.max_length = maxi(out.max_length,length)
		out.short += int(length==cfg.min_chain)
		out.long += int(length>=cfg.long_length)
		var band = 0 if energy<cfg.bloom else (1 if energy<15 else (2 if energy<25 else (3 if energy<cfg.mega else 4)))
		out.strength[band] += 1
		var goal = false
		var obstacle = false
		var flower_end = false
		for tip in item.paths:
			var hit = impact(cells,tip,energy)
			goal = goal or hit[0]
			obstacle = obstacle or hit[1]
			flower_end = flower_end or tip not in blocks
		var bloom = flower_end and energy>=cfg.bloom
		var growth = flower_end and not bloom and energy>=cfg.bloom-cfg.growth
		out.normal += int(bloom and energy<cfg.mega)
		out.mega += int(bloom and energy>=cfg.mega)
		out.growth += int(growth)
		out.goal += int(goal)
		out.obstacle += int(obstacle)
		if not (goal or bloom or growth):
			continue
		useful_sets.append(cells)
		useful_colors[tiles[item.paths.values()[0][0]].c] = true
		var x = 0
		var y = 0
		for i in cells:
			x += int(i/10.0)
			y += layout.y2[i]
		var region = int(2*x>=length*(layout.cols.size()-1))+2*int(y>=0)
		regions[region] += 1
	out.useful = useful_sets.size()
	out.colors = useful_colors.size()
	if useful_sets:
		out.concentration = float(regions.max())/useful_sets.size()
	# Жадная нижняя оценка числа непересекающихся вариантов, сначала короткие.
	var used = {}
	for length in range(cfg.min_chain,out.max_length+1):
		for cells in useful_sets:
			if cells.size()!=length:
				continue
			var overlap = false
			for i in cells:
				if i in used:
					overlap = true
					break
			if not overlap:
				out.independent += 1
				for i in cells:
					used[i] = true
	return out

static func quality(m,level,cfg):
	var w = cfg.quality
	var early = level.id<=cfg.early_levels
	var target = cfg.independent_target[level.get("difficulty",0)]
	# Насыщение важно: плотное пятно одного цвета не должно выигрывать за счёт числа путей.
	var score = w.independent*mini(m.independent,target)
	score += w.colors*mini(m.colors,target)
	score += w.goal*int(m.goal>0)+w.access*int(m.obstacle>0)
	score += w.variety*int(m.short>0 and m.long>0)
	score += w.spread*(1.0-m.concentration) if m.useful else 0
	score += (cfg.early_weight if early else 1.0)*(w.bloom*int(m.normal>0)+w.growth*int(m.growth>0))
	return score
