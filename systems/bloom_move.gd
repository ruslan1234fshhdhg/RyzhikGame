extends RefCounted

# Контекст одного хода. Предпросмотр использует свою копию состояния и генератора.
var game
var g
var layout
var tip
var force = 0
var mega = false
var anchor = -1
var blooms = 0
var depth = 0
var link_points = 0
var bloom_points = 0
var crosses = {}
var affected = {}
var waves = []
var next = {}
var cat_hit = -1
var broken = {}
var sweep = {}

func damage(i,amount):
	if not (i in g.block or i in g.ice or i in g.weed):
		return
	affected[i] = true
	var opened = {}
	game.hit(g,i,amount,opened)
	for j in opened:
		broken[j] = true
		next[j] = true

func take(i,visual):
	if not game.color(g,i):
		return
	var f = g.tiles[i]
	if f.get("star",false):
		crosses[i] = true
	g[f.c] += 1
	visual.append(i)
	g.tiles.erase(i)
	affected[i] = true
	damage(i,2)

func start_link(path):
	var picked = []
	for i in path:
		if i != tip:
			take(i,picked)
	if tip in g.block:
		damage(tip,force)
	elif force < game.BLOOM and crosses.is_empty() and not game.star_at(g,tip):
		# Слияние сохраняет последний цветок и его точную силу.
		g.tiles[tip].s = force
		anchor = tip
		damage(tip,1)
		for j in layout.near[tip]:
			if j in g.weed or j in g.block:
				damage(j,1)
	else:
		next[tip] = true
	if picked:
		waves.append(picked)
	if crosses:
		for i in crosses:
			cross(i)
		clear_lines()
	link_points = game.link_score(path.size(),force)
	g.score += link_points

func cross(i):
	for j in layout.ids:
		if j!=i and (int(j/10.0)==int(i/10.0) or absf(layout.pos[j].y-layout.pos[i].y)<31):
			sweep[j] = true

# Крест собирает незрелые цветы. Зрелые и радужные продолжают каскад.
func clear_lines():
	var batch = []
	for i in sweep:
		if i in next:
			continue
		if game.color(g,i):
			if g.tiles[i].s>=7 or game.star_at(g,i):
				next[i] = true
			else:
				take(i,batch)
		else:
			damage(i,3)
	sweep.clear()
	if batch:
		waves.append(batch)

func apply_hits(hits):
	for i in hits:
		var amount = hits[i]
		if i in g.block or i in g.ice or i in g.weed:
			damage(i,amount)
		if game.color(g,i):
			g.tiles[i].s += amount
			if g.tiles[i].s>=game.BLOOM:
				next[i] = true

func wave():
	var current = next
	next = {}
	var hits = {}
	var burst = []
	for i in current:
		if not game.color(g,i) and not broken.has(i):
			continue
		if broken.erase(i):
			burst.append(i)
		else:
			take(i,burst)
		if i==anchor:
			anchor = -1
		blooms += 1
		var strong = i==tip and mega
		for j in layout.near[i]:
			hits[j] = hits.get(j,0)+(6 if strong else 3)
		if strong:
			var outer = {}
			for j in layout.near[i]:
				for k in layout.near[j]:
					if k!=i and not k in layout.near[i]:
						outer[k] = true
			for k in outer:
				hits[k] = hits.get(k,0)+3
		if crosses.has(i):
			cross(i)
	for i in current:
		hits.erase(i)
	apply_hits(hits)
	if burst:
		depth += 1
		var amount = burst.size()*100*depth
		g.score += amount
		bloom_points += amount
		waves.append(burst)
	if sweep:
		clear_lines()

func use_tool(tool):
	match tool:
		"paw":
			if game.color(g,tip):
				next[tip] = true
			else:
				damage(tip,6)
		"water","sun":
			for i in [tip]+layout.near[tip]:
				if tool=="sun":
					if i in g.ice:
						damage(i,2)
				elif game.color(g,i):
					g.tiles[i].s += 4
					affected[i] = true
					if g.tiles[i].s>=game.BLOOM:
						next[i] = true
		"line":
			for i in layout.ids:
				if absf(layout.pos[i].y-layout.pos[tip].y)<31:
					if game.color(g,i):
						next[i] = true
					else:
						damage(i,3)

# Пчела раскрывает цветок по тем же правилам. Нет нового хода, заряда или новой пчелы.
func pollinate(engine,field,cell):
	game = engine
	g = field
	layout = game.geo(g)
	tip = cell
	var prior = g.score
	next[cell] = true
	while next:
		wave()
	game.settle(g)
	return {"cell":cell,"waves":waves,"depth":depth,"points":g.score-prior,"total":g.score}

func resolve(engine,before,path,tool):
	game = engine
	g = before.duplicate(true)
	layout = game.geo(g)
	tip = path[-1]
	g.log.append([tool]+path)
	if tool:
		use_tool(tool)
	else:
		g.moves -= 1
		g.turn += 1
		force = game.power(g,path)
		mega = force>=game.SUPER
		g.mega += int(mega)
		start_link(path)
	while next:
		wave()
	g.charge = mini(6,g.charge+blooms)
	if g.charge==6 and game.left(g):
		cat_hit = game.purr_target(g)
		if cat_hit>=0:
			g.charge = 0
			if cat_hit in g.block:
				g.block[cat_hit].hp = 1
				damage(cat_hit,99)
			elif game.color(g,cat_hit):
				next[cat_hit] = true
			else:
				damage(cat_hit,99)
			while next:
				wave()
	g.blooms += blooms
	if not tool and g.weed and g.weed.size()==before.weed.size() and before.next_weed>=0:
		g.weed[before.next_weed] = 1
	game.tune(g)
	var falling = game.settle(g,anchor)
	var reward = not tool and path.size()>=7
	if reward:
		if game.color(g,tip) and not game.star_at(g,tip):
			g.tiles[tip].star = true
			g.tiles[tip].s = 9
		else:
			game.plant(g,1)
	var released = g.rose>=0 and not g.rose in g.block
	if released:
		g.rose = -1
		game.plant(g,2)
	if g.bloom_rain and not tool and g.turn%3==0:
		game.plant(g,1)
	g.next_weed = game.weed_target(g)
	var win = game.left(g)==0
	var shuffled = not win and game.ensure(g)
	return {"g":g,"cat_hit":cat_hit,"new_star":reward,"released":released,"activated":not crosses.is_empty(),
		"link_points":link_points,"bloom_points":bloom_points,"depth":depth,"force":force,"mega":mega,"win":win,"waves":waves,"blooms":blooms,"crosses":crosses.keys(),
		"affected":affected.keys(),"falling":falling,"shuffled":shuffled,"points":g.score-before.score}
