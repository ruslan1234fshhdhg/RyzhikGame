extends RefCounted

# Один расчёт на независимой копии. Никаких ссылок на Node, таймеры или профиль.
const Balance = preload("res://systems/gameplay_balance.gd")
var game
var g
var cfg
var layout
var tip
var force = 0
var mega = false
var anchor = -1
var blooms = 0
var link_points = 0
var bloom_points = 0
var crosses = {}
var affected = {}
var waves = []
var events = []
var energy = []
var damage_log = []
var next = {}
var cat_hits = []
var broken = {}
var sweep = {}
var transmitted = 0
var capture = true
var stage = "merge"
var pre = {"falling":{},"empty":[],"spawned":{}}

func setup(engine,field,cell):
	game = engine
	g = field
	cfg = game.balance(g)
	layout = game.geo(g)
	tip = cell

func snapshot():
	if not capture:
		return {}
	return {"tiles":g.tiles,"block":g.block,"ice":g.ice,"weed":g.weed,"rose":g.rose}.duplicate(true)

func record(i,kind,hp,remaining,reward):
	affected[i] = true
	if remaining==0:
		g.score += reward
	damage_log.append({"phase":stage,"cell":i,"kind":kind,"from":hp,"to":remaining,
		"points":reward if remaining==0 else 0})

# Энергия суммируется по источникам. Для снега и керамики важны отдельные удары.
func damage(i,amount,count=1,strong=0):
	if i in g.ice and stage!="contact":
		var hp = g.ice[i]
		var loss = cfg.ice_link if stage=="merge" else cfg.ice_hit*count
		if stage in ["tool","cat","cross"]:
			loss = amount
		g.ice[i] = maxi(0,hp-loss)
		record(i,"ice",hp,g.ice[i],cfg.ice_score)
		if not g.ice[i]:
			g.ice.erase(i)
	if g.weed.erase(i):
		record(i,"weed",1,0,cfg.weed_score)
	if not i in g.block:
		return
	var b = g.block[i]
	var kind = b.get("kind","buds")
	var hp = b.hp
	var loss = amount
	match kind:
		"snow": loss = (count-strong)*cfg.snow_hit+strong*cfg.snow_mega
		"pots": loss = count
		"crates": loss = mini(amount,cfg.crate_hit*count)
		"leaves": loss = count
	if stage=="contact":
		loss = amount
	b.hp = maxi(0,hp-loss)
	record(i,kind,hp,b.hp,cfg.bud_score if kind=="buds" else cfg.block_score)
	if b.hp==0:
		g.block.erase(i)
		if kind=="buds":
			broken[i] = true
			next[i] = true

func take(i,visual):
	if not game.color(g,i):
		return
	var f = g.tiles[i]
	if game.star_at(g,i):
		crosses[i] = true
	g[f.c] += 1
	visual.append(i)
	g.tiles.erase(i)
	affected[i] = true
	if (i in g.ice or i in g.weed) and (not stage.begins_with("wave_") or (force==0 and events.is_empty())):
		damage(i,cfg.ice_link)

func change(i,value):
	var old = g.tiles[i].s
	g.tiles[i].s = value
	affected[i] = true
	energy.append({"phase":stage,"cell":i,"from":old,"to":value})

func start_link(path):
	var picked = []
	for i in path:
		if i!=tip:
			take(i,picked)
	if tip in g.block:
		damage(tip,force)
	else:
		anchor = tip
		change(tip,force)
		if tip in g.ice or tip in g.weed:
			damage(tip,cfg.ice_link)
		if force>=cfg.bloom or game.star_at(g,tip):
			next[tip] = true
		elif not crosses:
			# Как в 0.9.2, конец слабой линии задевает обычные преграды.
			# Цветные большие бутоны реагируют только на прямую линию или вспышку.
			stage = "contact"
			var neighbors = layout.near[tip].duplicate()
			neighbors.sort()
			for i in neighbors:
				var kind = g.block.get(i,{}).get("kind","weed" if i in g.weed else "")
				if not g.block.get(i,{}).has("c") and cfg.contact.get(kind,0)>0:
					damage(i,cfg.contact[kind])
	if picked:
		waves.append(picked)
	link_points = game.link_score(path.size(),force,cfg)
	g.score += link_points

func cross(i):
	for j in layout.ids:
		if j!=i and (int(j/10.0)==int(i/10.0) or absi(layout.y2[j]-layout.y2[i])<=1):
			sweep[j] = true

func clear_lines():
	stage = "cross"
	var batch = []
	for i in layout.ids:
		if not i in sweep or i in next:
			continue
		if game.color(g,i):
			if g.tiles[i].s>=game.ripe(g) or game.star_at(g,i):
				next[i] = true
			else:
				take(i,batch)
		else:
			damage(i,cfg.growth)
	sweep.clear()
	if batch:
		waves.append(batch)

func accumulate(hits,ring,amount,strong):
	for j in ring:
		if not hits.has(j):
			hits[j] = [0,0,0]
		hits[j][0] += amount
		hits[j][1] += 1
		hits[j][2] += int(strong)

func wave():
	var current = next.keys()
	current.sort()
	next = {}
	var hits = {}
	var burst = []
	var enhanced = []
	var index = events.size()
	stage = "wave_%d" % index
	var frame = snapshot()
	var first_change = energy.size()
	var first_hit = damage_log.size()
	var score_before = g.score
	for i in current:
		if i==anchor:
			anchor = -1
		var strong = (index==0 and i==tip and mega) or (index>0 and cfg.cascade_mega and g.tiles.get(i,{}).get("s",0)>=cfg.mega)
		if broken.erase(i):
			burst.append(i)
		elif game.color(g,i):
			take(i,burst)
		else:
			push_error("Повторный источник цветения %d" % i)
			continue
		accumulate(hits,layout.near[i],cfg.ring1 if strong else cfg.growth,strong)
		if strong:
			enhanced.append(i)
			accumulate(hits,layout.outer[i],cfg.ring2,true)
		if crosses.has(i):
			cross(i)
	var targets = hits.keys()
	targets.sort()
	for i in targets:
		if i in current:
			continue
		var h = hits[i]
		if i in g.block or i in g.ice or i in g.weed:
			damage(i,h[0],h[1],h[2])
		if game.color(g,i):
			transmitted += h[0]
			change(i,g.tiles[i].s+h[0])
			if g.tiles[i].s>=cfg.bloom:
				next[i] = true
	var points = Balance.bloom_score(blooms+burst.size(),cfg)-Balance.bloom_score(blooms,cfg)
	blooms += burst.size()
	g.score += points
	bloom_points += points
	events.append({"index":index,"visual":waves.size(),"sources":burst,"mega":enhanced,
		"energy":energy.slice(first_change),"damage":damage_log.slice(first_hit),
		"points":g.score-score_before,"board":frame})
	waves.append(burst)
	if sweep:
		clear_lines()

func use_tool(tool):
	stage = "tool"
	match tool:
		"paw":
			if game.color(g,tip):
				next[tip] = true
			else:
				damage(tip,cfg.paw)
		"water","sun":
			for i in [tip]+layout.near[tip]:
				if tool=="sun":
					if i in g.ice:
						damage(i,cfg.sun)
				elif game.color(g,i):
					change(i,g.tiles[i].s+cfg.water)
					if g.tiles[i].s>=cfg.bloom:
						next[i] = true
		"line":
			for i in layout.ids:
				if absi(layout.y2[i]-layout.y2[tip])<=1:
					if game.color(g,i):
						next[i] = true
					else:
						damage(i,cfg.growth)

func pollinate(engine,field,cell):
	setup(engine,field,cell)
	capture = false
	var prior = g.score
	next[cell] = true
	while next:
		wave()
	game.settle(g)
	return {"cell":cell,"waves":waves,"depth":events.size(),"points":g.score-prior,"total":g.score}

func spend_charge():
	if not game.enabled("cat"):
		return
	g.charge += blooms
	while g.charge>=cfg.purr:
		var cell = game.purr_target(g)
		if cell<0:
			break
		stage = "cat"
		g.charge -= cfg.purr
		cat_hits.append({"cell":cell,"wave":waves.size()})
		if game.color(g,cell):
			next[cell] = true
		else:
			var hp = g.block.get(cell,{}).get("hp",1)
			damage(cell,maxi(hp,g.ice.get(cell,1)),hp)
		while next:
			wave()

func reward_link(path):
	var count = game.rainbow_count(path.size(),cfg)
	var created = 0
	for n in range(path.size()-1,-1,-1):
		if created==count:
			break
		var i = path[n]
		if game.color(g,i) and not game.star_at(g,i):
			g.tiles[i].star = true
			change(i,cfg.bloom-1)
			created += 1
	if created<count:
		created += game.plant(g,count-created,false,energy)
	return created

func resolve(engine,before,path,tool,detailed=true):
	setup(engine,before.duplicate(true),path[-1])
	capture = detailed
	g.log.append([tool]+path)
	if tool:
		use_tool(tool)
	else:
		g.moves -= 1
		g.turn += 1
		force = game.power(g,path)
		mega = force>=cfg.mega and tip not in g.block
		g.mega += int(mega)
		start_link(path)
		pre = game.gravity(g,tip)
		if capture:
			pre.gravity = snapshot()
		if next or game.left(g) or (game.enabled("bees") and not g.get("v6",false) and g.moves):
			game.refill(g,pre)
		if capture:
			pre.board = snapshot()
		if crosses:
			for i in crosses:
				cross(i)
			clear_lines()
	while next:
		wave()
	spend_charge()
	g.blooms += blooms
	if not tool and g.weed and g.weed.size()==before.weed.size() and before.next_weed>=0 and game.color(g,before.next_weed):
		g.weed[before.next_weed] = 1
	stage = "final"
	var empty_board = g.tiles.is_empty() and not g.block
	if empty_board:
		g.score += cfg.clear
	var final = game.gravity(g,anchor)
	var win = game.left(g)==0
	if win:
		g.score += cfg.goal+cfg.final*g.moves
	if not win or (game.enabled("bees") and not g.get("v6",false) and g.moves):
		game.tune(g)
		var help_color = game.pity_color(g,before,tool) if game.enabled("pity") else ""
		game.refill(g,final,help_color)
	var reward = 0 if tool else reward_link(path)
	var released = g.rose>=0 and not g.rose in g.block
	if released:
		g.rose = -1
		if game.enabled("rose") and game.enabled("rainbow"):
			game.plant(g,2,false,energy)
	if game.enabled("rain") and game.enabled("rainbow") and g.bloom_rain and not tool and g.turn%cfg.rain_period==0:
		game.plant(g,1,false,energy)
	g.next_weed = game.weed_target(g)
	var shuffled = not win and g.moves>0 and game.ensure(g)
	return {"g":g,"cat_hits":cat_hits,"new_stars":reward,"released":released,"activated":not crosses.is_empty(),
		"link_points":link_points,"bloom_points":bloom_points,"depth":events.size(),"force":force,"mega":mega,
		"win":win,"waves":waves,"blooms":blooms,"crosses":crosses.keys(),"events":events,"energy":energy,
		"damage":damage_log,"transmitted":transmitted,"pre":pre,"final":final,"affected":affected.keys(),
		"falling":final.falling,"shuffled":shuffled,"points":g.score-before.score}
