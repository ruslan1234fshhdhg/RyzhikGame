extends "res://ui/kit.gd"

const Profile = preload("res://systems/profile.gd")
const BoardScene = preload("res://scenes/board.tscn")
const Snow = preload("res://ui/snow.gd")
const Dialogs = preload("res://ui/dialogs.gd")
const CHAPTERS = ["Зимнее окно","Цветочная улочка","Первые проталины","Весенний сад"]
const GOALS = {"t":"Собери тюльпаны","p":"Собери сакуру","y":"Собери подсолнухи","b":"Собери васильки","score":"Набери очки","buds":"Раскрой большие бутоны","ice":"Растопи лёд","weed":"Убери плющ","drop":"Опусти ленты вниз","mega":"Вызови мегацветение"}
const SYMBOLS = {"ice":"ice","score":"coin","buds":"p","weed":"ivy","drop":"ribbon","mega":"sunlight"}
const TIPS = {"buds":"Закончи линию на бутоне того же цвета или собирай цветы рядом.","ice":"Собирай цветы на льду и рядом с ним.","weed":"Цвети рядом с плющом, иначе он разрастётся.","drop":"Убирай цветы и горшки под лентами.","mega":"Собери 15 силы за ход. Крупные цветы сильнее!"}
const TOOLS = ["Лапка","Лейка","Клубок","Луч"]
const TOOL_ICONS = ["paw","can","wool","sunlight","hint"]
const INFO = ["Убери цветок или повреди преграду.","Выбери центр полива. Цветы вокруг вырастут на две стадии.","Очисти горизонтальную полосу через выбранную клетку.","Выбери лёд, чтобы растопить его и соседние участки."]
var profile = Profile.new()
var original
var game:
	get: return profile.game
var p:
	get: return profile.p
var storage = preload("res://systems/storage.gd").new()
var audio = preload("res://systems/sound.gd").new()
var screen
var view = ""
var h = 1920.0
var top = 0.0
var popup
var board
var locked = false
var note
var bar
var hud
var mascot
var score_label
var moves_label
var power_label
var star_fill
var star_icons = []
var mood = ""
var points_tween
var toolbar
var life_label
var fps
var show_fps = false
var toast_node
var age = 0.0
var initialized = false
var no_save = false
var last_tip = ""
var saving_ok = true

func _ready():
	TranslationServer.set_locale("ru")
	add_child(audio)
	if not no_save:
		storage.restore(profile)
	profile.tick()
	audio.enabled = p.settings.audio
	initialized = true
	resized.connect(on_resize)
	boot()
	if storage.recovered:
		toast("Прогресс восстановлен из копии")
	elif storage.failed:
		toast("Не удалось загрузить сохранение")

func save():
	if initialized and not no_save and not profile.sandbox:
		saving_ok = storage.save(profile)
		if not saving_ok:
			toast("Не удалось сохранить прогресс")

func _notification(what):
	if not initialized:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if is_instance_valid(board) and not locked:
			board.cancel()
		save()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		back(true)

func _input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F10 and OS.is_debug_build() and not locked:
			get_viewport().set_input_as_handled()
			if is_instance_valid(popup) and popup.kind == "developer":
				dismiss()
			else:
				developer()
		elif event.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			back(false)

func back(android):
	if locked:
		return
	if is_instance_valid(popup):
		popup.back()
	elif view == "play":
		if board.pointer != -2 or board.tool:
			board.tool = ""
			board.cancel()
			tools()
		else:
			dialog("pause")
	elif view == "map":
		home()
	elif android:
		save()
		get_tree().quit()

func _process(delta):
	if not initialized:
		return
	age += delta
	if age >= 1:
		age = 0
		var old = p.lives
		profile.tick()
		if old != p.lives:
			save()
		if is_instance_valid(life_label):
			life_label.text = life()
		if is_instance_valid(fps):
			fps.text = "%d FPS" % Engine.get_frames_per_second()
		if is_instance_valid(popup):
			popup.tick()

func life():
	if profile.infinite_lives:
		return "∞"
	if p.unlimited > profile.now():
		return "∞ "+clock(p.unlimited)
	return str(p.lives) + (" · "+clock(p.refill) if p.refill else "")

func clock(deadline):
	var seconds = maxi(0,ceili((deadline-profile.now())/1000.0))
	return "%d:%02d" % [floori(seconds/60.0),seconds%60]

func metrics():
	top = 0.0
	var bottom = 0.0
	if OS.has_feature("mobile"):
		var safe = DisplayServer.get_display_safe_area()
		var actual = DisplayServer.screen_get_size()
		var ratio = size.y / maxf(actual.y,1)
		top = safe.position.y*ratio
		bottom = (actual.y-safe.end.y)*ratio
	var factor = minf(size.x/1080.0,(size.y-top-bottom)/1920.0)
	h = (size.y-top-bottom)/factor
	screen.scale = Vector2.ONE*factor
	screen.position = Vector2((size.x-1080*factor)*0.5,top)
	screen.size = Vector2(1080,h)

func on_resize():
	if not is_instance_valid(screen):
		return
	var before = h
	metrics()
	if absf(before-h)>1 and not locked and not is_instance_valid(popup):
		refresh()

func clear_node(node):
	if is_instance_valid(node):
		node.get_parent().remove_child(node)
		node.queue_free()

func change(value):
	clear_node(screen)
	board = null
	popup = null
	life_label = null
	toolbar = null
	hud = null
	fps = null
	screen = layer(self,0,0,1080,h)
	metrics()
	view = value
	screen.modulate.a = 0.55
	screen.create_tween().tween_property(screen,"modulate:a",1.0,0.22)
	if profile.sandbox:
		var flag = label(screen,"ТЕСТ",6,2,130,42,29,GOLD,BODY,6)
		flag.z_index = 9
	if show_fps and OS.is_debug_build():
		fps = label(screen,"FPS",904,0,170,42,31,CREAM,BODY,6)
		fps.z_index = 10

func toast(s):
	clear_node(toast_node)
	toast_node = panel(screen,40,h-365,1000,123,"10334df5","edcd87",50)
	toast_node.z_index = 12
	label(toast_node,s,20,0,960,123,42,CREAM)
	var tw = toast_node.create_tween()
	tw.tween_interval(1.7)
	tw.tween_property(toast_node,"modulate:a",0,0.25)
	tw.tween_callback(toast_node.queue_free)

func dialog(kind, arg = null):
	if locked:
		return
	if is_instance_valid(board):
		board.cancel()
		board.paused = true
	clear_node(popup)
	popup = Dialogs.new()
	screen.add_child(popup)
	popup.show_dialog(self,kind,arg)

func dismiss():
	clear_node(popup)
	popup = null
	if is_instance_valid(board):
		board.paused = false
		if not p.round:
			boot()
		elif not p.round.moves:
			dialog("lost")
		else:
			tools()
			line_change([],false)

func refresh():
	if view == "play" and p.round:
		play()
	elif view == "map":
		map_screen()
	elif view == "home":
		home()
	else:
		boot()

func boot():
	audio.enabled = p.settings.audio
	if p.round:
		play()
	elif p.name:
		home()
	elif p.stars.has(1):
		adopt()
	else:
		intro()

func intro():
	change("intro")
	picture(screen,"winter",0,0,1080,h)
	gradient(screen,0,0,1080,h,[Color("061e48a8"),Color("081e3900"),Color("081e3900"),Color("081d34fa")],[0,0.32,0.62,1])
	put(screen,Snow.new(),0,0,1080,h)
	button(screen,"",931,35,114,114,dialog.bind("settings"),"navy",48,"gear")
	label(screen,"Котёнок",85,h*0.058,910,195,169,CREAM,HEAD,9)
	label(screen,"за окном",130,h*0.058+182,820,162,149,GOLD,HAND,9)
	label(screen,"Т Р И   В   Р Я Д",190,h*0.058+360,700,55,38,CREAM,BODY,6)
	label(screen,"Можно я немного погреюсь?",40,h-410,1000,130,82,CREAM,HAND,8)
	button(screen,"Впустить котёнка",100,h-262,880,159,begin.bind(1),"gold",64,"paw")

func adopt():
	change("adopt")
	picture(screen,"gift",0,0,1080,h*0.69)
	gradient(screen,0,h*0.5,1080,h*0.5,[Color("153f4d00"),Color("153f4d"),Color("082c3e")],[0,0.45,1])
	var page = panel(screen,48,h-721,984,607,"fff6df","ffd292",70,14)
	label(page,"Теперь я дома!",50,22,884,118,82,INK,HEAD)
	label(page,"Как назовём малыша?",50,149,884,68,49)
	var input = field(page,"Рыжик","Имя",15,66,249,852)
	button(page,"Дать первую порцию",66,403,852,137,func():
		p.name = input.text.strip_edges()
		if not p.name:
			p.name = "Рыжик"
		p.fed = profile.now()
		save()
		home()
		audio.effect(true)
		toast("Мур-р! Теперь мы вместе"),"gold",54,"bowl")

func resources():
	var lives = button(screen,"",25,34,342,112,dialog.bind("lives"),"navy")
	picture(lives,"heart",18,22,72,72)
	life_label = label(lives,life(),93,0,230,112,41,CREAM)
	button(screen,p.coins,383,34,246,112,dialog.bind("market"),"navy",46,"coin")
	button(screen,str(p.gems)+" +",644,34,278,112,dialog.bind("market"),"navy",45,"gem")
	button(screen,"",939,34,112,112,dialog.bind("settings"),"navy",46,"gear")

func navigation():
	paint(screen,0,h-177,1080,177,"fff7e2")
	for i in 4:
		var active = ["home","map","events","market"][i] == view
		var fn = [home,map_screen,dialog.bind("events"),dialog.bind("market")][i]
		var b = button(screen,"",i*266+14,h-164,251,139,fn,"active" if active else "paper")
		var key = ["bowl","t","heart","coin"][i]
		picture(b,key,90,9,71,71,INK if i==0 else Color.WHITE)
		if i == 2 and profile.has_reward():
			var badge = panel(b,163,2,49,49,"de3d51","fff4bd",24)
			label(badge,"!",0,0,49,49,37,CREAM)
		label(b,["Лавка","Карта","События","Магазин"][i],6,76,239,54,38)

func home():
	if not p.name:
		boot()
		return
	profile.tick()
	change("home")
	var y = h-955
	var shop = button(screen,"",0,0,1080,y+100,pet,"navy")
	picture(shop,"shop",0,0,1080,y+100)
	if profile.unlocked() <= 5:
		put(shop,Snow.new(),0,0,1080,y+80)
	else:
		for n in mini(9,floori(profile.total()/5.0)):
			var petal = picture(shop,"p",50+posmod(n*209,925),180,51,51)
			petal.texture = flower("p",5)
			petal.modulate.a = 0.72
			if not p.settings.get("calm",false):
				var t = petal.create_tween().set_loops()
				t.tween_property(petal,"position:y",y-65,4.0+n*0.41).from(105.0)
	for i in p.decor:
		var prop = picture(shop,p.decor[i],[51,884,90][i],[y*0.32,y*0.36,y-156][i],145,145)
		if i == 0:
			prop.texture = flower(p.decor[i],5)
	if p.items.has("scarf") or p.bond >= 5:
		picture(shop,"scarf" if p.items.has("scarf") else "bow",809,y-149,156,156)
	resources()
	var shelf = panel(screen,0,y,1080,879,"fff6e2","ffe4ae",72)
	label(shelf,p.name,39,23,549,110,82,INK,HEAD)
	picture(shelf,"heart",622,48,72,72)
	label(shelf,p.bond,695,35,110,94,50)
	picture(shelf,"star",819,39,82,82)
	label(shelf,profile.total(),900,35,121,94,50)
	var chapter = CHAPTERS[floori((profile.unlocked()-1)/5.0)]
	var mood = "Сыт и мурлычет" if profile.now()-p.fed < profile.MEAL else "Заглядывает в миску"
	label(shelf,chapter+"   ·   "+mood,50,148,980,60,40,Color("48716d"))
	for i in 3:
		button(shelf,["Миска","Декор","Открытка"][i],48+i*333,237,316,117,dialog.bind(["feed","decor","card"][i]),"paper",44,["bowl","p","mail"][i])
	var order = p.round if p.round else game.start(profile.unlocked(),1)
	var paper = panel(shelf,48,402,984,172,"f6e5c4","f3dfb9",39)
	var done = p.stars.has(20) and not p.round
	label(paper,"Весна пришла!" if done else ("Мастер  ·  " if order.get("master",false) else "")+game.spec(order).title,20,8,944,80,54,INK,HEAD)
	label(paper,"Мастер  ·  медали %d / 20" % p.medals.size() if done else mission(order),20,92,944,65,43)
	if done:
		button(shelf,"Испытания мастера",48,605,984,135,map_screen,"plum",60,"star")
	else:
		button(shelf,("Продолжить" if p.round else "Играть")+"  ·  "+str(order.id),48,605,984,135,begin.bind(order.id,-1,order.get("master",false)),"gold",62,"paw")
	navigation()

func pet():
	p.pets += 1
	audio.effect(true)
	save()
	for i in 4:
		var heart = picture(screen,"heart",480,h*0.28,108,108)
		heart.pivot_offset = heart.size*0.5
		var t = heart.create_tween().set_parallel()
		t.tween_property(heart,"position",Vector2(185+i*205,h*0.28-360-70*(i%2)),0.96).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		t.tween_property(heart,"modulate:a",0.0,0.67).set_delay(0.3)
		t.tween_property(heart,"rotation",0.22*(i-2),0.9)
		t.chain().tween_callback(heart.queue_free)

func mission(g):
	return GOALS[game.spec(g).mode]+"  ·  "+str(game.left(g))

func symbol(mode):
	return SYMBOLS.get(mode,mode)

func map_screen():
	change("map")
	var scroll = ScrollContainer.new()
	paint(screen,0,0,1080,180,"123e52")
	put(screen,scroll,0,179,1080,h-356)
	scroll.mouse_filter = MOUSE_FILTER_STOP
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var length = game.LEVELS.size()*235+480
	var road = layer(scroll,0,0,1080,length)
	road.custom_minimum_size = Vector2(1080,length)
	var landscape = picture(road,"trail",0,0,1080,length)
	landscape.stretch_mode = TextureRect.STRETCH_SCALE
	var points = PackedVector2Array()
	var curve = Curve2D.new()
	for l in game.LEVELS:
		var pos = Vector2(540+201*sin(l.id*1.12),length-265-(l.id-1)*235)
		points.append(pos)
		var tangent = Vector2(57*cos(l.id*1.12),-72)
		curve.add_point(pos,-tangent,tangent)
	for cfg in [[75,"67351f55"],[63,"e8b364"],[51,"ffe3a2"]]:
		var line = Line2D.new()
		line.points = curve.get_baked_points()
		line.default_color = Color(cfg[1])
		line.width = cfg[0]
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		road.add_child(line)
	for l in game.LEVELS:
		var pos = points[l.id-1]
		var closed = l.id > profile.unlocked() and not profile.sandbox
		var rating = p.stars.get(l.id,0)
		var b = button(road,l.id,pos.x-90,pos.y-90,180,180,dialog.bind("level",l.id),"grey" if closed else ("plum" if l.id in p.medals else ("gold" if rating else "mint")),72,"",closed)
		for state in ["normal","hover","pressed","disabled"]:
			b.get_theme_stylebox(state).set_corner_radius_all(90)
		picture(b,"lock" if closed else symbol(l.mode),123,112,79,79)
		if rating:
			stars_row(road,rating,pos.x-90,pos.y-136,60)
		elif not closed and l.id == profile.unlocked():
			var cat = picture(road,"wink",pos.x-184 if pos.x>540 else pos.x+59,pos.y-126,132,132)
			if not p.settings.get("calm",false):
				var jump = cat.create_tween().set_loops()
				jump.tween_property(cat,"position:y",pos.y-144,0.65)
				jump.tween_property(cat,"position:y",pos.y-126,0.65)
		if l.id==p.order_id and not p.order_done:
			picture(b,"mail",1,115,62,62,Color("683725"))
		if l.id%5 == 1:
			var signboard = panel(road,20 if pos.x>540 else 665,pos.y-58,395,105,"164c59","ffe298",40)
			label(signboard,CHAPTERS[floori((l.id-1)/5.0)],10,0,375,105,39,CREAM)
	resources()
	navigation()
	scroll.set_deferred("scroll_vertical",int(points[(p.round.id if p.round else profile.unlocked())-1].y-h*0.48))

func begin(id,origin = -1,master = false):
	if p.round and (p.round.id != id or p.round.get("master",false)!=master):
		dialog("replace",[id,master])
		return
	if not profile.begin(id,origin,master):
		dialog("lives")
		return
	save()
	play()

func retry(id,master = null):
	if master == null:
		master = p.round.get("master",false)
	var origin = p.round.origin if profile.sandbox and p.round.id == id else -1
	profile.lose()
	save()
	boot()
	begin(id,origin,master)

func tip(g):
	if g.get("rival",0):
		return "Результат друга  ·  "+str(g.rival)+" очков"
	if g.get("master",false) and g.id==1:
		return "Сила 10 даёт взрыв. Закончи у красных цветов!"
	match g.id:
		1: return "Проведи по соседним тюльпанам.\nСоедини три или больше."
		2: return "После сбора соседи растут. Переросший цветок запускает новую волну."
		7: return "Цвети рядом с горшками, чтобы освободить клетки."
	return TIPS.get(game.spec(g).mode,"Сила 10 даёт взрыв в конце цепочки, 15 — мегацветение.")

func play():
	change("play")
	var g = p.round
	picture(screen,"meadow",0,0,1080,h,Color("d4f1ef"))
	gradient(screen,0,0,1080,h,[Color("153e39ab"),Color("07462212"),Color("144b2212"),Color("173325cd")],[0,0.27,0.68,1])
	button(screen,"",21,31,116,116,dialog.bind("pause"),"navy",48,"back")
	button(screen,"",943,31,116,116,dialog.bind("settings"),"navy",48,"gear")
	var nameplate = panel(screen,172,26,736,100,"653722ed","ffda90",45,7,"432417")
	label(nameplate,("Мастер " if g.get("master",false) else "")+str(g.id)+"   ·   "+game.spec(g).title,23,0,690,98,51,CREAM,HEAD)
	draw_hud(g)
	board = BoardScene.instantiate()
	screen.add_child(board)
	hud.move_to_front()
	board.setup(game,g)
	board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	board.assisted = p.settings.get("auto_hint",true)
	board.marks = p.settings.get("marks",false)
	board.relaxed = p.settings.get("calm",false)
	board.bonus.connect(collect_bonus)
	board.bloom.connect(audio.effect)
	var field_height = 178+174*(int(Array(game.spec(g).shape.split("")).max())-1)
	var factor = minf(0.99,(h-728)/field_height)
	board.scale = Vector2.ONE*factor
	board.position = Vector2(540*(1-factor),345+(h-728-1410*factor)*0.5)
	board.changed.connect(line_change)
	board.submitted.connect(commit)
	board.finished.connect(after_move)
	board.tone.connect(func(notes): audio.play(notes,0.14))
	var strip = panel(screen,26,h-375,1028,175,"124442f5","ffe8ae",54,9,"203828")
	mascot = picture(strip,"watch",0,-17,188,188)
	mood = ""
	react("sad" if g.moves<3 else "watch")
	panel(strip,206,16,590,34,"062d2f","427068",16)
	bar = paint(strip,214,24,0,18,"ffda56")
	for n in [10,15]:
		picture(strip,"spark",180+570*n/15.0,1,63,63)
	power_label = label(strip,"Сила",818,3,179,55,36,GOLD)
	note = label(strip,tip(g),186,51,826,115,39,CREAM,BODY,1,true)
	tools()
	if not g.moves:
		dialog("lost")
	elif not profile.sandbox and not g.id in p.seen and g.id in [2,4,6,7,11,13,15]:
		board.teach = true
		p.seen[g.id] = true
		save()
		dialog("mission")

func react(key):
	if mood == key:
		return
	mood = key
	mascot.texture = art(key)
	if not p.settings.get("calm",false):
		mascot.pivot_offset = Vector2(94,172)
		mascot.create_tween().tween_property(mascot,"scale",Vector2.ONE,0.31).from(Vector2.ONE*0.83).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func set_score(score,thresholds):
	score_label.text = str(int(score))
	var fill = 0.0
	var lower = 0.0
	for upper in thresholds:
		fill += clampf((score-lower)/(upper-lower),0,1)/3.0
		lower = upper
	star_fill.size.x = 412*fill
	for n in 3:
		if score>=thresholds[n] and star_icons[n].modulate != Color.WHITE:
			var star = star_icons[n]
			star.modulate = Color.WHITE
			star.pivot_offset = Vector2(33,33)
			star.create_tween().tween_property(star,"scale",Vector2.ONE,0.3).from(Vector2.ONE*1.65)

func collect_bonus(remaining,score):
	moves_label.text = str(remaining)
	set_score(score,game.spec(p.last).thresholds)
	note.text = "Букет в подарок!  +500 за ход"
	react("happy")
	if remaining%3==0:
		audio.effect()

func draw_hud(g,previous = -1):
	clear_node(hud)
	hud = panel(screen,29,150,1022,183,"743d2b","ffc57a",56,10,"41241a")
	var moves = panel(hud,15,12,198,157,"106e81","9cddd4",43)
	label(moves,"Ходы",6,5,186,55,40,CREAM)
	moves_label = label(moves,"∞" if profile.infinite_moves else g.moves,6,48,186,100,78,CREAM if g.moves>=4 else Color("ffbc8f"))
	score_label = label(hud,g.score,235,5,476,91,67,CREAM)
	var spec = game.spec(g)
	var ts = spec.thresholds
	panel(hud,254,116,426,27,"432316","512616",13)
	star_fill = paint(hud,261,123,412*minf(1,float(g.score)/ts[2]),13,"ffdb57")
	star_icons = []
	for threshold in ts:
		var star = picture(hud,"star",228+412*(star_icons.size()+1)/3.0,95,66,66,Color("a08773"))
		star_icons.append(star)
	set_score(g.score if previous<0 else previous,ts)
	if previous>=0:
		points_tween = hud.create_tween()
		points_tween.tween_method(set_score.bind(ts),float(previous),float(g.score),0.26 if board.relaxed else 0.46)
	var goal = button(hud,"",744,13,260,149,dialog.bind("mission"),"navy")
	label(goal,game.Catalog.NAMES[spec.mode],8,6,244,56,37,GOLD)
	var icon = picture(goal,symbol(spec.mode),24,65,70,70)
	if spec.mode in ["t","p","y","b","buds"]:
		icon.texture = flower(symbol(spec.mode),5)
	var remaining = label(goal,game.left(g),99,56,142,82,54,CREAM)
	if previous>=0 and game.left(g)<game.left(board.g):
		remaining.pivot_offset = Vector2(71,41)
		remaining.create_tween().tween_property(remaining,"scale",Vector2.ONE,0.38).from(Vector2.ONE*1.35)
		remaining.modulate = Color("9dffbd")

func tools():
	clear_node(toolbar)
	toolbar = layer(screen,0,h-180,1080,180)
	for i in 5:
		var enabled = i == 4 or profile.available(i)
		var selected = i < 4 and board.tool == game.TOOLS[i]
		var key = TOOL_ICONS[i]
		var b = button(toolbar,"",16+211*i,0,200,153,select_tool.bind(i),"gold" if selected else "navy")
		var tint = (INK if selected else CREAM) if key in ["paw","bowl","hint"] else Color.WHITE
		picture(b,key,55,8,89,89,tint)
		label(b,TOOLS[i] if i<4 else "Подсказка",5,94,190,49,35,INK if selected else CREAM)
		if not enabled:
			picture(b,"lock",133,3,60,60)
		elif i < 4:
			var count = panel(b,134,0,64,54,"ffca5b","ffdb81",23)
			label(count,p.stock[i]+int(i==0 and p.round.free),0,0,64,54,35)

func select_tool(i):
	if locked or board.pointer != -2:
		return
	if i == 4:
		board.hint()
	elif not profile.available(i) or not p.stock[i] and not (i == 0 and p.round.free):
		dialog("tool",i)
	else:
		board.tool = "" if board.tool == game.TOOLS[i] else game.TOOLS[i]
		board.cancel()
		tools()

func line_change(path,guide):
	if not p.round or locked:
		return
	var force = game.power(p.round,path)
	bar.size.x = minf(570,570*force/15.0)
	power_label.text = "Сила "+str(force) if path else "Сила"
	react("happy" if force>=15 else ("wink" if force>=10 else ("sad" if p.round.moves<3 else "watch")))
	if guide:
		note.text = "Начни с подсвеченных цветов"
		if board.lesson:
			note.text = {1:"Веди за лапкой по красным цветам",2:"Собери цепочку и посмотри, как вырастут соседи",4:"Цветы рядом с бутоном снимают с него очки",6:"Разбей лёд на пути цепочки",7:"Взрыв расколет соседние горшки",11:"Собирай рядом с плющом",13:"Освободи путь лентам вниз",15:"Соедини подсолнухи для мегацветения"}.get(p.round.id,note.text)
		tools()
	elif path:
		if path.size()<3:
			note.text = "Ещё %d до цепочки" % (3-path.size())
		elif path[-1] in p.round.block:
			note.text = "Бутон раскроется!" if force>=p.round.block[path[-1]].hp else "Урон бутону  ·  "+str(force)
		else:
			note.text = "%d в цепочке  ·  " % path.size()+("Мегацветение!" if force>=15 else ("Взрыв!" if force>=10 else "До взрыва "+str(10-force)))
	else:
		note.text = INFO[game.TOOLS.find(board.tool)] if board.tool else tip(p.round)

func commit(path):
	if locked or is_instance_valid(popup):
		return
	var r = profile.move(path,board.tool)
	if not r:
		note.text = "Выбери участок со льдом." if board.tool == "sun" else "Выбери другую клетку."
		return
	locked = true
	save()
	board.animate(r,path[-1])
	draw_hud(r.g,r.g.score-r.points)
	react("happy" if r.win or r.mega else ("wink" if r.waves.size()>1 else "watch"))
	note.text = "Заказ готов!" if r.win else ("Волн цветения  ·  "+str(r.waves.size()) if r.waves.size()>1 else mission(r.g))
	bar.size.x = 0
	power_label.text = "Сила"
	var prefix = "Мегацветение! " if r.mega else ("Цветопад! " if r.waves.size()>=3 else ("Красиво! " if r.force>=10 else ""))
	var fly = label(screen,prefix+"+"+str(r.points),30,h*0.42,1020,154,109,GOLD,HAND,12)
	var tw = fly.create_tween().set_parallel()
	tw.tween_property(fly,"position:y",h*0.29,0.78)
	tw.tween_property(fly,"modulate:a",0.0,0.45).set_delay(0.33)
	tw.chain().tween_callback(fly.queue_free)
	last_tip = "Добавили новую цепочку. Ход сохранён." if r.shuffled else ""

func after_move():
	locked = false
	if p.result:
		audio.effect(true)
		if not p.name:
			adopt()
		else:
			dialog("win")
	elif not p.round.moves:
		dialog("lost")
	else:
		tools()
		react("sad" if p.round.moves<3 else "watch")
		note.text = last_tip if last_tip else tip(p.round)

func developer():
	if not OS.is_debug_build():
		return
	if not profile.sandbox:
		save()
		original = profile
		profile = Profile.new()
		profile.test_profile()
		if original.p.round:
			p.round = original.p.round.duplicate(true)
		p.last = original.p.last.duplicate(true)
		boot()
	dialog("developer")

func leave_test():
	if profile.sandbox:
		profile = original
		original = null
		show_fps = false
		boot()

func test_level(id,origin = -1,master = false):
	if not profile.sandbox:
		return
	p.round = null
	profile.begin(id,origin,master)
	play()
