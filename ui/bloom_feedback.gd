extends RefCounted

# Полоса над цветами и кольцо на выбранной клетке получают один прогноз.
const Kit = preload("res://ui/kit.gd")
const GOLD = Color("ffe27a")
const MINT = Color("99ffdc")
const ROSE = Color("ffaccc")
var preview = {}
var prefixes = []
var running = 0

func reset():
	preview = {}
	prefixes.clear()
	running = 0

func predict(b,r):
	var power = b.game.power(b.g,b.path)
	while prefixes and prefixes.back()[0]>=b.path.size():
		prefixes.pop_back()
	preview = {"power":power,"count":r.blooms if r else 0,"valid":r!=null,
		"value":r.points if r else 0,"drop":0,"stars":0}
	if r:
		if prefixes:
			preview.drop = maxi(0,prefixes.back()[1]-r.points)
		prefixes.append([b.path.size(),r.points])
		if r.win:
			preview.stars = b.game.stars(r.g)

func ribbon(b,title,tint):
	var scale = b.scale.x
	var y = (394-(b.rest.y if b.result else b.position.y))/scale
	var px = roundi(44/scale)
	var width = Kit.BODY.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if width>890/scale:
		px = floori(px*890/scale/width)
		width = Kit.BODY.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	width += 42/scale
	var a = Vector2(540-width/2,y)
	var z = Vector2(540+width/2,y)
	for layer in [[89,tint],[79,Color("113838")]]:
		var radius = layer[0]*0.5/scale
		b.draw_line(a,z,layer[1],radius*2.0,true)
		b.draw_circle(a,radius,layer[1],true,-1,true)
		b.draw_circle(z,radius,layer[1],true,-1,true)
	b.draw_string(Kit.BODY,a+Vector2(0,px*0.36),title,HORIZONTAL_ALIGNMENT_CENTER,width,px,Color("fffadb"))

func selection(b):
	if not preview or not b.path or b.guide:
		return
	var cfg = b.game.balance(b.g)
	var power = preview.power
	var mega = power>=cfg.mega
	var ready = power>=cfg.bloom
	var tint = ROSE if mega else (GOLD if ready else MINT)
	for n in range(1,b.path.size()):
		var start = b.point(b.path[n-1])
		var end = b.point(b.path[n])
		var direction = (end-start).normalized()
		var mid = start.lerp(end,0.5)
		var normal = direction.orthogonal()*14
		b.draw_polyline(PackedVector2Array([mid-direction*8-normal,mid+direction*9,mid-direction*8+normal]),Color("92391d"),9,true)
	var at = b.point(b.path[-1])
	b.draw_arc(at,90,0,TAU,56,Color("163d44"),19,true)
	var progress = minf(1,power/float(cfg.mega if ready else cfg.bloom))
	if ready:
		b.draw_arc(at,84,0,TAU,56,GOLD,6,true)
	b.draw_arc(at,93,-PI/2,-PI/2+TAU*progress,56,tint,13,true)
	if ready:
		for n in (10 if mega else 6):
			var angle = TAU*n/(10 if mega else 6)+(0 if b.relaxed else b.elapsed*0.46)
			b.icon("spark",at+Vector2.from_angle(angle)*104,41 if mega else 28,tint)
	var p = at+Vector2(0,-95)
	b.draw_circle(p,46,tint)
	b.draw_circle(p,40,Color("462443") if mega else Color("194349"))
	b.draw_string(Kit.BODY,p+Vector2(-55,18),str(power),HORIZONTAL_ALIGNMENT_CENTER,110,49,Color.WHITE)
	var caption = "Мега" if mega else ("Цветение" if ready else "Сила")
	var message = "%s %d" % [caption,power]
	if preview.valid:
		message += "   ·   Раскрытий %d   ·   +%d"%[preview.count,preview.value]
		if preview.stars:
			message += "   ·   %d зв."%preview.stars
		elif b.lost_win or preview.drop>0:
			tint = Color("ff7968")
			message += "   ·   Верни победу" if b.lost_win else "   ·   −%d"%preview.drop
	else:
		message += "   ·   Ещё %d до линии"%maxi(0,cfg.min_chain-b.path.size())
	ribbon(b,message,tint)

func animation(b):
	var r = b.result
	if b.bonus_count:
		bouquet(b)
		return
	if b.wave_index<0:
		if r.link_points:
			ribbon(b,("Мегацветение" if r.mega else "Линия")+"   ·   +%d"%r.link_points,ROSE if r.mega else MINT)
		return
	var wave = r.events[b.wave_index]
	var t = clampf((b.time-b.wave_times[wave.visual])/b.wave_gap,0,1)
	var intensity = minf(1.0,(b.wave_index+wave.sources.size())/8.0)
	var tint = ROSE if wave.mega else GOLD.lerp(MINT,intensity)
	if t<1 and not b.relaxed:
		for cell in wave.sources:
			var start = b.point(cell)
			var strong = cell in wave.mega
			var radius = (162 if strong else 115)+32*intensity
			b.draw_arc(start,68+radius*t,0,TAU,48,Color(tint,1-t),9+6*intensity,true)
			for hit in wave.energy:
				if hit.cell not in b.geo.near[cell] and not (strong and hit.cell in b.geo.outer[cell]):
					continue
				var dest = b.point(hit.cell)
				var front = start.lerp(dest,t)
				var tail = start.lerp(dest,maxf(0,t-0.42))
				b.draw_line(tail,front,Color(tint,0.65),15 if strong else 10,true)
				b.draw_circle(front,13 if strong else 10,Color("ffffd9"))
	if b.wave_index==r.depth-1 and t>=0.8:
		ribbon(b,"Каскад ×%d   ·   Раскрытий %d   ·   +%d"%[r.depth,r.blooms,r.points] if r.depth>1 else "За ход   +%d"%r.points,GOLD)
	else:
		ribbon(b,"Волна %d   ·   +%d   ·   За ход +%d"%[b.wave_index+1,wave.points,running],tint)

func bouquet(b):
	for n in b.bonus_count:
		var event = b.targets[n]
		var pos = b.point(event.cell)
		var age = b.time-b.finish_at-n*b.bonus_delay()
		var t = clampf(age/0.36,0,1) if not b.relaxed else 1.0
		for i in event.links:
			b.draw_line(b.point(i),b.point(i).lerp(pos,t),GOLD,12,true)
		if t<0.6:
			var sun = Vector2(540,5).lerp(pos,t/0.6)
			b.icon("sunlight",sun,122)
			continue
		b.draw_circle(pos,86,Color("ffe88185"))
		b.draw_arc(pos,84,0,TAU,44,GOLD,9,true)
		b.flower(event.board.tiles[event.cell].c,5,pos,165+38*sin(t*PI),Color.WHITE)
	var event = b.targets[b.bonus_count-1]
	ribbon(b,"Солнечный букет   ·   %d/%d   ·   +%d"%[b.bonus_count,b.targets.size(),event.total-b.result.g.score],GOLD)
