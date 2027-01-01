extends Control

const Kit = preload("res://ui/kit.gd")
signal changed(path, guide)
signal submitted(path)
signal finished
signal scored(value)
var feedback = preload("res://ui/bloom_feedback.gd").new()
var skip_requested = false
signal bonus(remaining,score)
signal bloom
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
var assisted = true
var marks = false
var relaxed = false
var lesson = false
var teach = false
var finish_at = 0.0
var bonus_count = 0
var targets = []
var wave_gap = 0.15
const PAW_GAP = 0.32
var paw_times = []
var wave_times = []
var played_waves = 0
var has_ripe = false
var haptics = true
var attract = true
var rest = Vector2.ZERO
var shaken = false
signal finale
var diagnostics = false
var playback = 0 # Обычный, медленно, по шагам, мгновенно
var step_index = -1
var wave_index = -1
var pre_at = 0.0
var pre_end = 0.0
var last_move = ""
var tip_id = -1
var highlight = -1
var highlight_at = 0.0

var forecast = {}
var winning_lengths = []
var lost_win = false

func clear_forecast():
	feedback.reset()
	forecast.clear()
	winning_lengths.clear()
	lost_win = false

# Вызывается по сигналу changed. Изменения в волнах адресованы клеткам
# ПОСЛЕ первого падения. Подсветить нужно соответствующие цветы ДО падения.
func preview(r):
	forecast.clear()
	lost_win = false
	if not path or guide:
		clear_forecast()
		return
	if g.get("v6",false):
		feedback.predict(self,r)
	while winning_lengths and winning_lengths.back()>=path.size():
		winning_lengths.pop_back()
	if not r:
		return
	if r.win:
		winning_lengths.append(path.size())
	else:
		lost_win = not winning_lengths.is_empty()
	for event in r.events:
		for change in event.energy:
			var i = change.cell
			if i not in r.pre.spawned:
				var origin = i-r.pre.falling.get(i,0)
				if origin not in forecast:
					forecast[origin] = "energy"
		for i in event.sources:
			if i in g.block:
				forecast[i] = "bloom"
			elif i not in r.pre.spawned:
				forecast[i-r.pre.falling.get(i,0)] = "bloom"
	for hit in r.damage:
		if hit.cell not in forecast or forecast[hit.cell]=="energy":
			forecast[hit.cell] = "damage"
	queue_redraw()

func setup(engine, state):
	clear_forecast()
	game = engine
	g = state
	geo = game.geo(g)
	has_ripe = has_ready_flowers()
	queue_redraw()

func has_ready_flowers():
	for f in g.tiles.values():
		if f.get("s",0)>=game.ripe(g):
			return true
	return false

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
	lesson = false
	path = []
	idle = 0
	changed.emit(path,false)
	queue_redraw()

func hint(_full = true, for_score = false):
	if result or pointer != -2 or not g.moves:
		return
	tool = ""
	lesson = not g.log and (g.get("tutorial",[]) or g.id in [1,15])
	if lesson:
		path = g.get("tutorial",[11,21,32,41,51] if g.id == 1 else [1,11,21,31,41,51,61]).duplicate()
		if not game.valid(g,path):
			lesson = false
	if not lesson:
		if game.enabled("record") and not g.turn and g.has("record_path") and not for_score:
			path = g.record_path.duplicate()
		else:
			path = game.score_hint(g) if for_score else game.hint(g)
		lesson = teach and not g.log and path.size()>1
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
		tone.emit(1)
		buzz(9,0.25)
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
			if updated.size()>path.size():
				buzz(9,0.25)
			path = updated
			highlight = i
			highlight_at = elapsed
			changed.emit(path,false)
			tone.emit(path.size())
			queue_redraw()
	last = pt

func release(pt,index):
	if pointer != index:
		return
	slide(pt,index)
	pointer = -2
	if not Rect2(Vector2.ZERO,size).has_point(pt) or (path.size() < game.balance(g).min_chain and not (path.size()==1 and game.star_at(g,path[0]))):
		cancel()
		return
	submitted.emit(path)

func _gui_input(event):
	if result and diagnostics and playback==2 and not paused:
		if (event is InputEventScreenTouch or (event is InputEventMouseButton and event.device!=InputEvent.DEVICE_ID_EMULATION)) and event.pressed:
			next_wave()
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

func buzz(ms, strength):
	if haptics and OS.has_feature("mobile") and DisplayServer.has_feature(DisplayServer.FEATURE_TOUCHSCREEN):
		Input.vibrate_handheld(ms,strength)

func animate(r,tip):
	clear_forecast()
	rest = position
	shaken = not relaxed and (r.blooms>=1 or r.activated)
	if r.blooms>=1 or r.activated:
		buzz(50 if r.mega else 32,0.78)

	result = r
	skip_requested = false
	if g.get("v6",false):
		wave_gap = 0.26 if r.depth<=6 else 0.19
		feedback.running = r.link_points
	step_index = -1
	wave_index = -1
	pre_at = 0.20 if r.pre.has("board") else 0.0
	pre_end = pre_at+0.32 if pre_at else 0.0
	last_move = "S %d   Цветы %d   +%d очк.   Энергия +%d   Урон %d" % [r.force,r.blooms,r.points,r.transmitted,r.damage.reduce(func(total,d): return total+d.from-d.to,0)]
	tip_id = tip
	lesson = false
	guide = false
	bonus_count = 0
	targets = []
	tool = ""
	pointer = -2
	path = []
	time = 0
	starts = {}
	particles = []
	paw_times.clear()
	wave_times.clear()
	played_waves = 1
	for hit in r.cat_hits:
		var at = pre_end+hit.wave*wave_gap + paw_times.size()*PAW_GAP
		paw_times.append(at)
		starts[hit.cell] = at + PAW_GAP*0.65
		burst(point(hit.cell),10,0.8,Color("ffe07b"),starts[hit.cell])
	var paws = 0
	for n in r.waves.size():
		while paws<r.cat_hits.size() and r.cat_hits[paws].wave<=n:
			paws += 1
		wave_times.append(n*wave_gap + paws*PAW_GAP + (pre_end if n>0 or r.events and r.events[0].visual==0 else 0.0))
		for i in r.waves[n]:
			if not starts.has(i):
				starts[i] = wave_times[n] + minf(0.13,point(i).distance_to(point(tip))*0.00015)
			if not relaxed:
				burst(point(i),3 if g.get("v6",false) else 6,0.92,Color(["ff9faf","ffeb74","88ebff","ffa5f2"][i%4]),starts[i])
	for i in r.affected:
		if (i in g.block and not i in r.g.block) or (i in g.ice and not i in r.g.ice) or (i in g.weed and not i in r.g.weed):
			starts[i] = starts.get(i,0.0)
			burst(point(i),7,0.65,Color("c4f6ff") if i in g.ice else Color("ffb778"),starts[i])
	if not g.get("v6",false):
		burst(point(tip),68 if r.mega else 24,1.9 if r.mega else 1.0,Color("ffe07b"))
	fall_at = pre_end + r.waves.size()*wave_gap + paw_times.size()*PAW_GAP + (0.55 if r.mega else 0.41)
	finish_at = fall_at + 0.43
	if r.win and (r.g.moves or g.get("v6",false)):
		targets = r.get("flight",[])
	bloom.emit()
	queue_redraw()

func burst(pos,n,factor,tint,delay = 0.0):
	if relaxed:
		n = mini(3,n)
	for k in n:
		var color = [tint,Color("ffe9ab"),Color("ff98ae"),Color("fffadb")][k%4]
		var offset = Vector2.from_angle(k*2.4)*factor*(95+(k*37)%201)
		particles.append([pos,offset,color,k%3,delay])

func next_wave():
	if not diagnostics or not result or playback!=2:
		return
	step_index += 1
	if step_index<result.events.size():
		time = wave_times[result.events[step_index].visual]+0.01
	else:
		time = finish_at+targets.size()*bonus_delay()+1

func skip_bouquet():
	if result and g.get("v6",false) and targets:
		skip_requested = true

func _process(delta):
	if not g or paused:
		return
	elapsed += delta
	if result:
		if skip_requested or (diagnostics and playback==3):
			time = finish_at+targets.size()*bonus_delay()+1
		elif diagnostics and playback==2:
			if step_index<0:
				time = maxf(0.0,pre_end-0.01)
		else:
			time += delta*(0.25 if diagnostics and playback==1 else (2.5 if relaxed else 1.0))
		while wave_index+1<result.events.size() and time>=wave_times[result.events[wave_index+1].visual]:
			wave_index += 1
			if g.get("v6",false):
				feedback.running += result.events[wave_index].points
				if not skip_requested:
					scored.emit(g.score+feedback.running)
		if shaken:
			position = rest + Vector2(sin(time*91),sin(time*127))*maxf(0,1-time/0.32)*(12 if result.mega else 6)
			if time>=0.32:
				position = rest
				shaken = false
		while played_waves<wave_times.size() and time>=wave_times[played_waves]:
			if not skip_requested:
				tone.emit(played_waves+2)
			played_waves += 1
		if time >= finish_at:
			if g.get("v6",false) and not bonus_count:
				scored.emit(result.g.score)
			if targets and bonus_count < targets.size():
				var count = mini(targets.size(),1+floori((time-finish_at)/bonus_delay()))
				while bonus_count < count:
					if not bonus_count:
						finale.emit()
					var event = targets[bonus_count]
					var at = finish_at+bonus_count*bonus_delay()
					for n in event.waves.size():
						for cell in event.waves[n]:
							if not skip_requested:
								burst(point(cell),6 if n==0 else 3,0.75,Color("ffde54"),at+0.11+0.06*n)
					bonus_count += 1
				bonus.emit(targets.size()-bonus_count,targets[bonus_count-1].total)
			if targets and time < finish_at + bonus_delay()*(targets.size()-1)+0.72:
				queue_redraw()
				return
			g = result.g
			has_ripe = has_ready_flowers()
			result = null
			idle = 0.0
			finished.emit()
		queue_redraw()
		return
	if path or (has_ripe and not relaxed):
		queue_redraw()
	if not result and not path and not tool and pointer == -2:
		idle += delta
		if not g.log and (teach or g.id in [1,15] or g.get("tutorial",[])):
			if idle > 0.22:
				hint()
		elif assisted and idle > g.get("guide_time",4):
			hint(false)

func bonus_delay():
	return minf(0.55,3.8/maxi(1,targets.size()))

func bonus_target(index):
	return targets[index].cell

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
	if result and not falling:
		if wave_index>=0:
			state = result.events[wave_index].board
		elif time>=pre_at and result.pre.has("board"):
			state = result.pre.board
	if falling and bonus_count:
		var index = bonus_count-1
		var age = time-finish_at-index*bonus_delay()
		if age<minf(0.31,bonus_delay()*0.8):
			index -= 1
		if index>=0:
			state = targets[index].board
	var selected = PackedVector2Array()
	var pulse = sin(elapsed*5.0) if not relaxed else 0.0
	for i in geo.ids:
		var pos = point(i)
		draw_circle(pos+Vector2(0,6),84,Color("22472d19"),true,-1,true)
		if i in state.ice:
			draw_colored_polygon(hex(pos,96),Color("2a9cea"))
			draw_polyline(hex(pos,96),Color("d4faff"),6,true)
		if i in state.weed:
			draw_circle(pos,87,Color("315531"))
		if tool == "sun" and i in state.ice:
			draw_arc(pos,89,0,TAU,40,Color("fff28b"),9,true)
		if game.spec(g).mode=="drop" and i == geo.cols[int(i/10.0)][-1] and int(i/10.0) in game.spec(g).target:
			draw_polyline(PackedVector2Array([pos+Vector2(-28,75),pos+Vector2(0,95),pos+Vector2(28,75)]),Color("fff9bc"),10,true)
	for i in path:
		var pos = point(i)
		selected.append(pos)
		var intensity = 0.78 + 0.19*pulse if guide else 1.0
		draw_circle(pos,99,Color(1,0.78,0.12,intensity*0.35))
		draw_circle(pos,84,Color(1,0.87,0.3,intensity))
		draw_arc(pos,83,0,TAU,48,Color(1,1,0.8,intensity),8,true)
	if selected.size() >= 2:
		for pair in [[67,"f9972666"],[44,"ffd543"],[22,"fff9b4"]]:
			draw_polyline(selected,Color(pair[1]),pair[0],true)
	if path and not guide:
		var tip = point(path[-1])
		draw_arc(tip,98+5*pulse,0,TAU,56,Color("ff5749") if lost_win else Color("fffebb"),13 if lost_win else 7,true)
		for n in 3:
			icon("spark",tip+Vector2.from_angle(elapsed*2+n*TAU/3)*91,38)
	if not result:
		for i in forecast:
			if i in path:
				continue
			match forecast[i]:
				"bloom":
					draw_arc(point(i),82,0,TAU,44,Color("ffec8b"),9,true)
				"damage":
					draw_polyline(hex(point(i),88),Color("ffaf61"),7,true)
				"energy":
					draw_arc(point(i),82,0,TAU,44,Color("a4fff2be"),5,true)
	if not result and g.get("next_weed",-1)>=0:
		var risk = point(g.next_weed)
		draw_arc(risk,81+5*pulse,0,TAU,36,Color("ffb735"),9,true)
		icon("ivy",risk+Vector2(47,-48),88)
	var priority = []
	for i in geo.ids:
		if i in path or (result and i in starts and not falling):
			priority.append(i)
		else:
			tile(state,i,falling,pulse)
	for i in priority:
		tile(state,i,falling,pulse)
	if guide and path.size()>=game.balance(g).min_chain and not lesson:
		icon("paw",point(path[0])+Vector2(-19,-56),87,Color("fff3cf"))
		icon("star",point(path[-1])+Vector2(-14,-58),83)
	if guide and lesson and not relaxed:
		var t = fposmod(elapsed*1.95,path.size()+1.0)
		var n = mini(path.size()-1,floori(t))
		var pos = point(path[n]).lerp(point(path[mini(n+1,path.size()-1)]),t-n)
		draw_circle(pos,28,Color("fff9dcaa"))
		icon("paw",pos+Vector2(10,65),107,Color("77371a"))
		icon("paw",pos+Vector2(10,60),98,Color("fff6df"))
	if result:
		effects()
	if g.get("v6",false):
		if result:
			feedback.animation(self)
		elif path and not guide:
			feedback.selection(self)
	if diagnostics and not (g.get("v6",false) and (result or (path and not guide))):
		var info = "Seed %s   S %d   Волна %s   %s" % [g.origin,game.power(g,path) if path else (result.force if result else 0),str(wave_index) if wave_index>=0 else "–",game.profile_name]
		# Диагностика занимает зазор под HUD, не закрывая верхние клетки.
		var top = (346.0-rest.y if result else 346.0-position.y)/scale.y
		var left = 540.0-514.0/scale.x
		var width = 1028.0/scale.x
		draw_rect(Rect2(left,top,width,91.0/scale.y),Color("0c2335ed"))
		draw_string(Kit.BODY,Vector2(left,top+37.0/scale.y),info,HORIZONTAL_ALIGNMENT_CENTER,width,roundi(32.0/scale.y),Color.WHITE)
		draw_string(Kit.BODY,Vector2(left,top+78.0/scale.y),last_move,HORIZONTAL_ALIGNMENT_CENTER,width,roundi(30.0/scale.y),Color("ffe199"))
		for i in geo.ids:
			var pt = point(i)+Vector2(-55,-35)
			draw_rect(Rect2(pt-Vector2(34,28),Vector2(68,35)),Color("112436"))
			draw_string(Kit.BODY,pt-Vector2(34,0),"%d,%d" % [int(i/10.0),i%10],HORIZONTAL_ALIGNMENT_CENTER,68,28,Color.WHITE)

func tile(state,i,falling,pulse):
	var pos = point(i)
	var factor = 1.0
	var alpha = 1.0
	var opening = 0
	if attract and path and not guide and not relaxed and not result and not i in path and i in geo.near[path[-1]] and game.color(state,i)==game.color(state,path[0]):
		pos += (last-pos).limit_length(11)
		draw_circle(pos,83,Color(1,0.81,0.25,0.16+0.05*pulse))
	if i in path:
		factor = (1.05 if guide else 1.12)+0.04*pulse
		if i == highlight:
			factor += 0.16*maxf(0,1-(elapsed-highlight_at)*5)
	elif (path and not guide and g.get("v6",false)) or lesson or (tool=="sun" and i not in state.ice):
		alpha = 0.44
	var initial = result and not falling and time>=pre_at and time<pre_end
	if initial and i in result.pre.falling:
		var t = clampf((time-pre_at)/(pre_end-pre_at),0,1)
		pos.y -= 174*result.pre.falling[i]*pow(1-t,2.4)
		alpha = t if i in result.pre.spawned else 1.0
	elif falling:
		var progress = clampf((time-fall_at)/0.42,0,1)
		if i in result.falling:
			var distance = result.falling[i]
			pos.y -= 174*distance*pow(1-progress,2.4)
			pos.y += sin(progress*PI)*18
			alpha = clampf(1.0-(point(i).y-pos.y)/350.0,0,1)
		elif game.color(state,i) and game.color(g,i) and state.tiles[i].s > g.tiles[i].s:
			factor = 0.84+0.16*progress+sin(progress*PI)*0.20
		if bonus_count > 0 and not relaxed:
			for n in range(maxi(0,bonus_count-6),bonus_count):
				if bonus_target(n)==i:
					var f = clampf((time-finish_at-n*bonus_delay())/0.55,0,1)
					factor += 0.58*sin(f*PI)
					opening = 5 if f<0.92 else 0
	elif result and i in starts and (time<pre_at or not pre_at or (wave_index>=0 and i in result.events[wave_index].sources)):
		var at = wave_times[result.events[wave_index].visual] if wave_index>=0 else starts[i]
		var progress = clampf((time-at)/(wave_gap if wave_index>=0 else 0.20),0,1)
		factor = 1+(0.22 if relaxed else (1.12 if i==tip_id else 0.62))*sin(progress*PI)-progress*progress
		alpha = 1-progress*progress
		opening = mini(5,1+int(progress*14))
		draw_circle(pos,111*factor,Color(1,0.95,0.53,0.48*sin(progress*PI)))
	elif result and i in result.affected and i in g.block and not relaxed:
		pos.x += sin(time*54)*maxf(0,1-time*3)*12
	if alpha > 0.01:
		face(state,i,pos,factor,alpha,opening)
	if i in state.ice:
		draw_set_transform(point(i),PI*0.5)
		icon("shards" if state.ice[i]==1 else "frost",Vector2.ZERO,210,Color(1,1,1,0.56))
		draw_set_transform(Vector2.ZERO)
	if i in state.weed:
		icon("ivy",point(i),190,Color(1,1,1,0.9))
	if alpha>0.01 and factor>0.02 and game.color(state,i) and state.tiles[i].s>=game.ripe(g):
		var glow = 0.5 if relaxed else 0.5+0.5*sin(elapsed*3.6)
		draw_arc(pos,80*factor,0,TAU,48,Color("d47813",alpha),12*factor,true)
		draw_arc(pos,80*factor,0,TAU,48,Color("fff6ac",alpha),7*factor,true)
		icon("spark",pos+Vector2(54,-59)*factor,(52+15*glow)*factor,Color(1,1,1,alpha))
	if (diagnostics or ((marks or (path and i in path)) and not result)) and game.color(state,i):
		var tag = pos+Vector2(40,39)
		draw_circle(tag,25,Color("173950",alpha))
		draw_string(Kit.BODY,tag+Vector2(-28,14),str(state.tiles[i].s),HORIZONTAL_ALIGNMENT_CENTER,56,39,Color(1,1,1,alpha))

func effects():
	if time<0.7 and not relaxed:
		for i in g.ice:
			if g.ice[i]==result.g.ice.get(i,0):
				continue
			for n in (4 if i in result.g.ice else 11):
				var t = time/0.7
				var shard = point(i)+Vector2.from_angle(2.4*n)*t*174+Vector2.DOWN*t*t*145
				draw_set_transform(shard,t*10+n)
				draw_colored_polygon(PackedVector2Array([Vector2(-13,15),Vector2(5,-30),Vector2(16,6)]),Color("caffff",1-t))
			draw_set_transform(Vector2.ZERO)
	if result.activated and not relaxed and time<0.54:
		for i in result.crosses:
			var center = point(i)
			var glow = Color(1,0.86,0.44,sin(time*PI/0.54)*0.82)
			draw_line(Vector2(0,center.y),Vector2(size.x,center.y),glow,17,true)
			draw_line(Vector2(center.x,65),Vector2(center.x,1345),glow,17,true)
	for n in paw_times.size():
		var t = (time-paw_times[n])/PAW_GAP
		if t<0 or t>=1:
			continue
		var dest = point(result.cat_hits[n].cell)
		var land = 1.0 if relaxed else sin(minf(1,t/0.65)*PI*0.5)
		var jump = Vector2(115,1330).lerp(dest,land)+Vector2.UP*sin(PI*land)*82
		var tint = Color(1,1,1,minf(1,(1-t)*4))
		if not relaxed:
			icon("happy",jump-Vector2(65,64),215,tint)
		icon("pad",jump,135,tint)
	if bonus_count and targets and not relaxed and not g.get("v6",false):
		for n in range(maxi(0,bonus_count-6),bonus_count):
			var t = (time-finish_at-n*bonus_delay())/0.42
			if t>=0 and t<1:
				var dest = point(bonus_target(n))
				var pos = Vector2(125,-32).lerp(dest,minf(1,t*3))
				draw_line(pos.lerp(dest,0.4),dest,Color(1,0.88,0.23,1-t),9,true)
				icon("bee",pos,107,Color(1,1,1,1-t*t))
			var event = targets[n]
			for j in event.waves.size():
				var phase = (time-finish_at-n*bonus_delay()-0.1-0.06*j)/0.31
				if phase>0 and phase<1:
					for cell in event.waves[j]:
						draw_arc(point(cell),36+63*phase,0,TAU,32,Color(1,0.9,0.31,1-phase),9,true)
	if time < 0.78 and not relaxed:
		var amount = time/0.78
		for i in result.affected:
			if not i in g.block or not "c" in g.block[i]:
				continue
			var hp = result.g.block.get(i,{}).get("hp",0)
			var delta = g.block[i].hp - hp
			if delta <= 0:
				continue
			var pos = point(i)+Vector2(-78,-36-89*amount)
			var text = "−"+str(delta)
			draw_string_outline(Kit.BODY,pos,text,HORIZONTAL_ALIGNMENT_CENTER,156,56,13,Color("521635",1-amount*amount))
			draw_string(Kit.BODY,pos,text,HORIZONTAL_ALIGNMENT_CENTER,156,56,Color("fff698",1-amount*amount))
	for p in particles:
		var t = (time-p[4])/0.67
		if t < 0 or t > 1:
			continue
		var pos = p[0]+p[1]*(1-pow(1-t,2))+Vector2.DOWN*110*t*t
		var tint = Color(p[2],1-t*t)
		if p[3]:
			draw_set_transform(pos,t*8+p[1].angle(),Vector2(1,1.9))
			draw_circle(Vector2.ZERO,11,tint,true,-1,true)
			draw_set_transform(Vector2.ZERO)
		else:
			draw_circle(pos,34,Color(1,0.95,0.4,(1-t)*0.3))
			icon("spark",pos,52,tint)
	if (result.blooms or result.activated) and time<0.65 and not relaxed and not g.get("v6",false):
		var t = time/0.65
		var center = point(tip_id)
		for k in (22 if result.mega else 12):
			var dir = Vector2.from_angle(k*2.4+t*0.52)
			var radius = (540 if result.mega else 328)*(1.0-pow(1-t,2))*(0.78+0.12*(k%3))
			var tint = Color(["fff8af","ffaada","8deaff"][k%3],1-t*t)
			draw_line(center+dir*radius*0.51,center+dir*radius,tint,16*(1-t),true)
			flower("tybp"[k%4],5,center+dir*radius,76*(1-t*t),tint)
		draw_arc(point(tip_id),(520 if result.mega else 286)*t,0,TAU,80,Color(1,0.95,0.49,1-t),16,true)
	for n in range(maxi(0,bonus_count-6),bonus_count):
		var t = clampf((time-finish_at-n*bonus_delay())/0.57,0,1)
		if t>=1 or relaxed:
			continue
		var pos = point(bonus_target(n))
		var origin = Vector2(clampf(pos.x,111,969)-108,pos.y-95*t)
		draw_string_outline(Kit.BODY,origin,"+"+str(targets[n].points),HORIZONTAL_ALIGNMENT_CENTER,216,64,13,Color("51331e",1-t*t))
		draw_string(Kit.BODY,origin,"+"+str(targets[n].points),HORIZONTAL_ALIGNMENT_CENTER,216,64,Color("fff697",1-t*t))

func face(state,i,pos,factor,alpha,opening):
	var tint = Color(1,1,1,alpha)
	if i in state.block:
		var b = state.block[i]
		if b.has("c"):
			draw_circle(pos,86*factor,Color("ffda82",alpha))
			draw_circle(pos,79*factor,Color("245138",alpha))
			flower(b.c,5,pos,172*factor,tint)
			var font_size = maxi(1,int(66*factor))
			var origin = pos+Vector2(-94,26*factor)
			draw_string_outline(Kit.BODY,origin,str(b.hp),HORIZONTAL_ALIGNMENT_CENTER,188,font_size,17,Color("44263d",alpha))
			draw_string(Kit.BODY,origin,str(b.hp),HORIZONTAL_ALIGNMENT_CENTER,188,font_size,tint)
		else:
			var key = ["broken","cracked","vase"][clampi(b.hp-1,0,2)] if b.kind=="pots" else b.kind
			icon("rosebud" if i==state.get("rose",-1) else key,pos,181*factor,tint)
			if b.kind in ["crates","snow"]:
				for k in b.hp:
					draw_circle(pos+Vector2(21*(k-(b.hp-1)*0.5),37)*factor,8*factor,Color("5d6386",alpha))
	elif not i in state.tiles:
		return
	elif state.tiles[i].has("parcel"):
		icon("ribbon",pos,156*factor,tint)
	else:
		var f = state.tiles[i]
		var size_stage = game.stage(f.s,game.ripe(g))
		var side = [0,119,140,159,160,167,171,175,178,183][clampi(f.s,1,9)]*factor
		if f.s>=game.ripe(g) and factor>0.02:
			var glow = 0.5 if relaxed else 0.5+0.5*sin(elapsed*3.6)
			draw_circle(pos,(86+5*glow)*factor,Color(1,0.69,0.08,(0.28+0.15*glow)*alpha))
		if game.star_at(state,i):
			draw_circle(pos,82*factor,Color("ffd960",0.48*alpha))
			icon("nova",pos,183*factor,tint)
			flower(f.c,5,pos+Vector2(47,45),83*factor,tint)
		else:
			var stretch = 0.12*maxf(0,1-(elapsed-highlight_at)*5) if i==highlight and i in path and not relaxed else 0.0
			if stretch:
				draw_set_transform(pos,0,Vector2(1+stretch,1-stretch))
			flower(f.c,maxi(size_stage,opening),Vector2.ZERO if stretch else pos,side,tint)
			if stretch:
				draw_set_transform(Vector2.ZERO)
		if f.s>=4 and not game.star_at(state,i) and not opening and factor>0.1:
			var dots = (f.s-4)%3+1
			for j in dots:
				var dot = pos+Vector2((j-(dots-1)*0.5)*22,57)*factor
				draw_circle(dot,11*factor,Color("562e15",alpha),true,-1,true)
				draw_circle(dot,7*factor,Color("fff7a4",alpha),true,-1,true)

func flower(c,stage,pos,side,tint):
	var texture = Kit.flower(c,stage)
	var rect = Rect2(pos-Vector2.ONE*side*0.5,Vector2.ONE*side)
	draw_texture_rect(texture,Rect2(rect.position+Vector2(0,10),rect.size),false,Color(0.06,0.12,0.08,tint.a*0.45))
	draw_texture_rect(texture,rect,false,tint)
