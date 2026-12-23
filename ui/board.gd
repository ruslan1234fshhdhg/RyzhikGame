extends Control

const Kit = preload("res://ui/kit.gd")
signal changed(path, guide)
signal submitted(path)
signal finished
signal tone(notes)
var game
var g
var geo
var path = []
var guide = false
var tool = ""
var pointer = -2
var last = Vector2.ZERO
var idle = 0.0
var paused = false
var elapsed = 0.0
var result
var time = 0.0
var starts = {}
var particles = []
var fall_at = 0.0

func setup(engine, state):
	game = engine
	g = state
	geo = game.geo(g)
	queue_redraw()

func point(i):
	return geo.pos[i]*3.0

func pick(pt):
	for i in geo.ids:
		if pt.distance_squared_to(point(i)) <= 81*81:
			return i
	return -1

func cancel():
	pointer = -2
	guide = false
	path = []
	idle = 0
	changed.emit(path,false)
	queue_redraw()

func hint():
	if result or pointer != -2 or not g.moves:
		return
	tool = ""
	path = [11,21,32,41,51] if g.id == 1 and not g.turn else game.hint(g)
	guide = true
	changed.emit(path,true)
	queue_redraw()

func press(pt, index):
	if pointer != -2 or paused or result:
		return
	var i = pick(pt)
	if i < 0:
		return
	if tool:
		submitted.emit([i])
		return
	cancel()
	path = game.extend(g,[],i)
	if path:
		last = pt
		pointer = index
		tone.emit([392])
		changed.emit(path,false)
		queue_redraw()

func slide(pt, index):
	if pointer != index:
		return
	var count = clampi(ceili(last.distance_to(pt)/36.0),1,60)
	for n in range(1,count+1):
		var i = pick(last.lerp(pt,float(n)/count))
		if i == -1:
			continue
		var updated = game.extend(g,path,i)
		if updated.size() != path.size():
			path = updated
			changed.emit(path,false)
			tone.emit([330*pow(1.09,mini(15,path.size()))])
			queue_redraw()
	last = pt

func release(pt,index):
	if pointer != index:
		return
	slide(pt,index)
	pointer = -2
	if not Rect2(Vector2.ZERO,size).has_point(pt) or path.size() < 3:
		cancel()
		return
	submitted.emit(path)

func _gui_input(event):
	if paused or result:
		return
	if event is InputEventScreenTouch:
		if event.canceled and pointer == event.index:
			cancel()
		elif event.pressed:
			press(event.position,event.index)
		else:
			release(event.position,event.index)
	elif event is InputEventScreenDrag:
		slide(event.position,event.index)
	elif event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				press(event.position,-1)
			else:
				release(event.position,-1)
		elif event is InputEventMouseMotion:
			slide(event.position,-1)

func animate(r,tip):
	result = r
	tool = ""
	pointer = -2
	path = []
	time = 0
	starts = {}
	particles = []
	for n in r.waves.size():
		for i in r.waves[n]:
			starts[i] = n*0.105
	for i in r.affected:
		if (i in g.block and not i in r.g.block) or (i in g.ice and not i in r.g.ice) or (i in g.weed and not i in r.g.weed):
			starts[i] = starts.get(i,0.0)
			burst(point(i),7,0.65,Color("c4f6ff") if i in g.ice else Color("ffb778"))
	burst(point(tip),48 if r.mega else 17,1.9 if r.mega else 1.0,Color("ffe07b"))
	fall_at = r.waves.size()*0.105 + (0.44 if r.mega else 0.25)
	tone.emit([523,659,784] if r.mega else [523,659])
	queue_redraw()

func burst(pos,n,factor,tint):
	for k in n:
		var color = [tint,Color("ffe9ab"),Color("ff98ae"),Color("fffadb")][k%4]
		var offset = Vector2.from_angle(k*2.4)*factor*(95+(k*37)%201)
		particles.append([pos,offset,color,k%3])

func _process(delta):
	if not g or paused:
		return
	elapsed += delta
	if result:
		var wave = int(time/0.105)
		time += delta
		if int(time/0.105) > wave and wave+1 < result.waves.size():
			tone.emit([588+wave*65,724+wave*65])
		if time >= fall_at+0.38:
			g = result.g
			result = null
			idle = 0.0
			finished.emit()
		queue_redraw()
	elif path:
		queue_redraw()
	elif not tool and pointer == -2:
		idle += delta
		if idle > (0.35 if g.id == 1 else 6.5):
			hint()

func icon(key, pos, side, tint = Color.WHITE):
	draw_texture_rect(Kit.art(key),Rect2(pos-Vector2.ONE*side*0.5,Vector2.ONE*side),false,tint)

func hex(pos, radius):
	var points = PackedVector2Array()
	for k in 6:
		points.append(pos+Vector2.from_angle(k*PI/3)*radius)
	points.append(points[0])
	return points

func _draw():
	if not g:
		return
	var falling = result != null and time >= fall_at
	var state = result.g if falling else g
	var selected = PackedVector2Array()
	var pulse = sin(elapsed*5.0)
	for i in geo.ids:
		var pos = point(i)
		var poly = hex(pos,94)
		draw_colored_polygon(poly,Color("4793ac") if i in state.ice else Color("082f3bc4"))
		draw_polyline(poly,Color("a7eceb") if i in state.ice else Color("80bda75f"),4,true)
		if i in state.weed:
			draw_circle(pos,73,Color("356c1a"))
			for k in 12:
				var a = k*PI/6
				draw_arc(pos,69,a,a+0.38,6,Color("9fe646"),16,true)
	for i in path:
		var pos = point(i)
		selected.append(pos)
		var intensity = 0.53 + 0.25*pulse if guide else 1.0
		draw_circle(pos,88,Color(1,0.78,0.12,intensity*0.23))
		draw_circle(pos,76,Color(1,0.93,0.53,intensity))
		draw_arc(pos,77,0,TAU,48,Color(1,0.88,0.33,intensity),6,true)
	if selected.size() >= 2:
		for pair in [[53,"ffac2249"],[35,"ffd543"],[18,"fff9b4"]]:
			draw_polyline(selected,Color(pair[1]),pair[0],true)
	var mega = path and not guide and game.power(g,path) >= 15
	for i in geo.ids:
		var pos = point(i)
		var scale_factor = 1.0
		var alpha = 1.0
		if i in path:
			scale_factor = (1.09 if guide else 1.18)+0.05*pulse
			if mega:
				pos.x += sin(elapsed*40+i)*6
		if falling:
			var progress = clampf((time-fall_at)/0.36,0,1)
			if i in result.falling:
				pos.y -= 174*result.falling[i]*pow(1-progress,3)
				pos.y += sin(progress*PI)*18
				alpha = minf(1,progress*3)
			elif game.color(state,i) and game.color(g,i) and state.tiles[i].s > g.tiles[i].s:
				var ratio = (26.0+5*g.tiles[i].s)/(26.0+5*state.tiles[i].s)
				scale_factor = lerpf(ratio,1.0,progress)+sin(progress*PI)*0.13
		elif result and i in starts:
			var progress = clampf((time-starts[i])/0.31,0,1)
			scale_factor = 1+0.62*sin(progress*PI)-progress*progress
			alpha = 1-progress*progress
		if alpha > 0.01:
			face(state,i,pos,scale_factor,alpha)
	if result:
		var t = minf(1,time/0.67)
		for p in particles:
			var pos = p[0]+p[1]*(1-pow(1-t,2))+Vector2.DOWN*110*t*t
			var tint = Color(p[2],1-t*t)
			if p[3]:
				draw_set_transform(pos,t*8+p[1].angle(),Vector2(1,1.9))
				draw_circle(Vector2.ZERO,11,tint,true,-1,true)
				draw_set_transform(Vector2.ZERO)
			else:
				draw_circle(pos,34,Color(1,0.95,0.4,(1-t)*0.3))
				icon("spark",pos,52,tint)
		if result.mega:
			draw_arc(particles[-1][0],510*t,0,TAU,80,Color(1,0.9,0.43,1-t),16,true)

func face(state,i,pos,factor,alpha):
	var tint = Color(1,1,1,alpha)
	if i in state.block:
		var b = state.block[i]
		if b.has("c"):
			draw_circle(pos,80*factor,Color("ffda82",alpha))
			draw_circle(pos,74*factor,Color("288452",alpha))
			icon(b.c,pos,154*factor,tint)
			var font_size = maxi(1,int(63*factor))
			var origin = pos+Vector2(-94,23*factor)
			draw_string_outline(Kit.BODY,origin,str(b.hp),HORIZONTAL_ALIGNMENT_CENTER,188,font_size,16,Color("44263d",alpha))
			draw_string(Kit.BODY,origin,str(b.hp),HORIZONTAL_ALIGNMENT_CENTER,188,font_size,tint)
		else:
			icon("pot"+str(b.hp),pos,186*factor,tint)
	elif state.tiles[i].has("parcel"):
		icon("bow",pos,187*factor,tint)
	else:
		var f = state.tiles[i]
		var side = (26 + f.s*5)*3*factor
		if f.s >= 4:
			draw_circle(pos,69*factor,Color(1,0.83,0.37,0.23*alpha))
			draw_arc(pos,71*factor,0,TAU,40,Color(1,0.92,0.6,alpha*0.7),3,true)
		icon(f.c,pos+Vector2(0,8),side,Color(0,0.08,0.1,alpha*0.44))
		icon(f.c,pos,side,tint)
		if f.s < 3:
			icon("leaf",pos,173*factor,tint)
	if i in state.ice:
		var edge = hex(point(i),85)
		draw_colored_polygon(edge,Color(0.55,0.9,1,0.20*alpha))
		draw_polyline(edge,Color("d9ffff",alpha),5,true)
		var center = point(i)
		var crack = [Vector2(30,72),Vector2(9,45),Vector2(21,27),Vector2(3,9)] if state.ice[i] == 1 else [Vector2(3,66),Vector2(36,66),Vector2(63,18)]
		draw_polyline(PackedVector2Array([center+Vector2(-66,-12),center+Vector2(-39,-60),center+Vector2(9,-60)]),tint,6,true)
		draw_polyline(PackedVector2Array(crack.map(func(v):return v+center)),tint,6,true)
