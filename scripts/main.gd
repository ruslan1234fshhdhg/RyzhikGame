extends "res://ui/kit.gd"

const Profile = preload("res://systems/profile.gd")
const BoardScene = preload("res://scenes/board.tscn")
const Snow = preload("res://ui/snow.gd")
const Dialogs = preload("res://ui/dialogs.gd")
const Pet = preload("res://ui/pet.gd")
const CHAPTERS = ["Зима","Весна","Лето","Осень"]
var kitten
var hunger_label
var parcel_clock
var charge_label
var charge_fill
const GOALS = {"pots":"Разбей горшки","snow":"Растопи сугробы","crates":"Разбери ящики","leaves":"Собери листья","t":"Собери тюльпаны","p":"Собери сакуру","y":"Собери подсолнухи","b":"Собери васильки","score":"Набери очки","buds":"Раскрой большие бутоны","ice":"Растопи лёд","weed":"Убери плющ","drop":"Опусти ленты вниз","blooms":"Раскрой цветы"}
const SYMBOLS = {"ice":"ice","score":"medal","pots":"vase","buds":"p","weed":"ivy","drop":"ribbon","blooms":"sunlight"}
const TIPS = {"pots":"Трижды закончи цепочку у горшка.","snow":"Дважды закончи цепочку у сугроба или вызови цветение рядом.","crates":"Закончи цепочку у ящика. Цветение снимает два слоя.","leaves":"Закончи цепочку около листьев.","buds":"Закончи линию на бутоне того же цвета или вызови цветение рядом.","ice":"Соедини цветы на льду или вызови цветение рядом.","weed":"Закончи цепочку у плюща. Следи за золотой меткой.","drop":"Убирай цветы и горшки под лентами.","blooms":"Сложи 10 силы. Каждый раскрывшийся цветок идёт в зачёт."}
const TOOLS = ["Лапка","Лейка","Клубок","Луч"]
const TOOL_ICONS = ["paw","can","wool","sunlight","hint"]
const INFO = ["Убери цветок или повреди преграду.","Выбери центр полива. Цветы вокруг получат +4 силы.","Очисти горизонтальную полосу через выбранную клетку.","Выбери лёд, чтобы растопить его и соседние участки."]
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
var forecast_back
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
var playback = 0
const Replay = preload("res://systems/move_replay.gd")
var last_tip = ""
var saving_ok = true
var skip_button
var score_goal

func _ready():
	TranslationServer.set_locale("ru")
	add_child(audio)
	if not no_save:
		storage.restore(profile)
	profile.capture_moves = OS.is_debug_build()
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
		if event.keycode==KEY_SPACE and locked and profile.sandbox and is_instance_valid(board):
			board.next_wave()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_F10 and OS.is_debug_build() and not locked:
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
	if get_window().has_focus():
		profile.session.seconds += minf(delta,1.0)
	age += delta
	if age >= 1:
		age = 0
		var old_day = p.day
		var old = p.lives
		profile.tick()
		if view=="home" and is_instance_valid(hunger_label):
			hunger_label.text = hunger()
		if old_day!=p.day and view=="map" and not is_instance_valid(popup):
			map_screen()
		if is_instance_valid(parcel_clock):
			parcel_clock.text = parcel_countdown() if p.parcel_time>profile.now() else "Открыть"
		if old != p.lives or old_day!=p.day:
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

func parcel_countdown():
	var seconds = maxi(0,ceili((p.parcel_time-profile.now())/1000.0))
	return "%02d:%02d:%02d" % [floori(seconds/3600.0),floori(seconds/60.0)%60,seconds%60]

func clock(deadline):
	var seconds = maxi(0,ceili((deadline-profile.now())/1000.0))
	if seconds>=3600:
		return "%d ч %02d мин" % [floori(seconds/3600.0),floori(seconds/60.0)%60]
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
	audio.soundtrack(p.settings.music,view=="play")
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
	var night = picture(screen,"night",0,0,1080,h)
	night.stretch_mode = TextureRect.STRETCH_SCALE
	var frost = picture(screen,"winter",0,0,1080,h)
	frost.pivot_offset = frost.size/2
	gradient(screen,0,0,1080,h,[Color("061e48a8"),Color("081e3900"),Color("081e3900"),Color("081d34fa")],[0,0.32,0.62,1])
	put(screen,Snow.new(),0,0,1080,h)
	button(screen,"",931,35,114,114,dialog.bind("settings"),"navy",48,"gear")
	var logo = layer(screen,0,h*0.058,1080,415)
	label(logo,"Котёнок",85,0,910,195,169,CREAM,HEAD,9)
	label(logo,"за окном",130,182,820,162,149,GOLD,HAND,9)
	var line = label(screen,"Можно я немного погреюсь?",40,h-460,1000,180,76,CREAM,HAND,8)
	button(screen,"Впустить котёнка",100,h-262,880,159,dialog.bind("level",1),"gold",64,"paw")
	if p.attempts.has(1) or p.settings.get("calm",false):
		return
	frost.modulate.a = 0
	logo.modulate.a = 0
	line.text = "В тот вечер лавка уже закрылась…"
	var story = screen.create_tween()
	story.tween_interval(2.6)
	story.tween_callback(func(): line.text = "И вдруг кто-то постучал в окно.")
	story.tween_property(frost,"modulate:a",1.0,1.3)
	story.parallel().tween_property(frost,"scale",Vector2.ONE,6.6).from(Vector2.ONE*1.14)
	var paw = picture(screen,"pad",590,h*0.56,191,191,Color(1,1,1,0))
	paw.rotation = -0.25
	story.parallel().tween_property(paw,"modulate:a",0.76,0.36).set_delay(1.7)
	story.parallel().tween_property(paw,"modulate:a",0,1.6).set_delay(2.2)
	story.parallel().tween_callback(func():
		audio.effect(true)
		line.text = "Я потерялся…\nМожно я немного погреюсь?").set_delay(3.0)
	story.tween_property(logo,"modulate:a",1.0,1.2)
	story.tween_callback(func(): line.text = "Собери букет и согрей малыша!")

func adopt():
	change("adopt")
	paint(screen,0,0,1080,h,"103749")
	picture(screen,"gift",0,0,1080,1130)
	gradient(screen,0,816,1080,316,[Color("10374900"),Color("103749")],[0,1])
	var first_result = layer(screen,0,0,1080,h)
	stars_row(first_result,p.stars.get(1,3),297,970,162,true)
	if p.result:
		label(first_result,"%d очков   ·   +%d монет" % [p.result.score,p.result.coins],32,1114,1016,60,48,GOLD)
		label(first_result,rating_caption(p.result),32,1170,1016,48,36,CREAM)
	if h>2100:
		label(first_result,"Первый букет собран.\nА у малыша появился дом!",50,1205,980,h-1940,75,CREAM,HAND)
	var page = panel(screen,48,h-721,984,607,"fff6df","ffd292",70,14)
	label(page,"Теперь я дома!",50,22,884,118,82,INK,HEAD)
	label(page,"Как назовём малыша?",50,149,884,68,49)
	var input = field(page,"Рыжик","Имя",15,66,249,852)
	var keys = layer(screen,0,710,1080,795)
	input.focus_entered.connect(func():
		first_result.hide()
		page.position.y = 68
		if OS.get_name()=="Android" or OS.has_feature("mobile"):
			show_name_keyboard.call_deferred(input,keys))
	input.focus_exited.connect(func():
		first_result.show()
		page.position.y = h-721
		keys.hide()
		if OS.get_name()=="Android" or OS.has_feature("mobile"):
			DisplayServer.virtual_keyboard_hide())
	button(page,"Дать первую порцию",66,403,852,137,func():
		p.name = input.text.strip_edges()
		if not p.name:
			p.name = "Рыжик"
		p.fed = profile.now()
		p.meals = 1
		profile.tick()
		save()
		home()
		audio.effect(true)
		kitten.respond(true)
		toast("Мур-р! Первый букет  ·  +%d монет" % p.result.coins if p.result else "Теперь мы вместе!"),"gold",54,"bowl")

func show_name_keyboard(input,keys):
	if not is_instance_valid(input) or not input.has_focus():
		return
	DisplayServer.virtual_keyboard_show(input.text,input.get_global_rect(),DisplayServer.KEYBOARD_TYPE_DEFAULT,input.max_length,0,input.text.length())
	await get_tree().create_timer(0.85).timeout
	if is_instance_valid(input) and input.has_focus() and DisplayServer.virtual_keyboard_get_height()==0:
		name_pad(input,keys)

func name_pad(input,keys):
	if keys.get_child_count()==0:
		panel(keys,10,0,1060,743,"103749f7","c7a576",44)
		var rows = ["ЙЦУКЕНГШЩЗ","ХЪФЫВАПРОЛ","ДЖЭЯЧСМИТЬ","БЮЁ"]
		for row in rows.size():
			for i in rows[row].length():
				var letter = rows[row][i]
				button(keys,letter,29+i*103,29+row*141,95,122,enter_letter.bind(input,letter),"paper",49)
		button(keys,"Пробел",338,452,316,122,enter_letter.bind(input," "),"mint",44)
		button(keys,"Стереть",668,452,383,122,enter_letter.bind(input,""),"mint",44)
		button(keys,"Готово",29,593,1022,112,input.release_focus,"gold",50)
	keys.show()

func enter_letter(input,letter):
	if input.has_selection():
		var first = input.get_selection_from_column()
		var end = input.get_selection_to_column()
		input.deselect()
		input.delete_text(first,end)
		input.caret_column = first
		if not letter:
			return
	if letter:
		input.insert_text_at_caret(letter if not input.text else letter.to_lower())
	elif input.caret_column>0:
		var col = input.caret_column
		input.delete_text(col-1,col)
		input.caret_column = col-1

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
		var key = ["bowl","t","mail","coin"][i]
		picture(b,key,90,9,71,71,INK if i in [0,2] else Color.WHITE)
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
	var season = floori((profile.unlocked()-1)/25.0)
	var window = picture(shop,["room","spring_room","summer_room","fall_room"][season],0,0,1080,y+100)
	window.stretch_mode = TextureRect.STRETCH_SCALE
	if season==0 and not p.settings.get("calm",false):
		put(shop,Snow.new(),155,90,770,y*0.54)
	for i in p.decor:
		var prop = picture(shop,p.decor[i],[51,884,871][i],[y*0.32,y*0.36,y-156][i],145,145)
		if i == 0:
			prop.texture = flower(p.decor[i],5)
	kitten = Pet.new()
	kitten.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	kitten.profile = profile
	put(shop,kitten,0,0,1080,y)
	resources()
	var shelf = panel(screen,0,y,1080,879,"fff6e2","ffe4ae",72)
	label(shelf,p.name,39,23,549,110,82,INK,HEAD)
	label(shelf,CHAPTERS[season],595,36,200,94,44)
	picture(shelf,"star",819,39,82,82)
	label(shelf,profile.total(),900,35,121,94,50)
	hunger_label = label(shelf,hunger(),50,148,980,60,40,Color("48716d"))
	for i in 4:
		button(shelf,["Миска","Наряды","Декор","Открытка"][i],32+i*256,237,246,117,dialog.bind(["feed","wardrobe","decor","card"][i]),"paper",40)
	var order = p.round if p.round else game.start(profile.unlocked(),1)
	var paper = panel(shelf,48,402,984,172,"f6e5c4","f3dfb9",39)
	var done = p.stars.has(100)
	label(paper,"Год с Рыжиком" if done else game.spec(order).title,20,8,944,80,54,INK,HEAD)
	label(paper,"Все 100 букетов собраны!" if done else mission(order),20,92,944,65,43)
	if done:
		button(shelf,"Карта сезонов",48,605,984,135,map_screen,"gold",60,"star")
	else:
		button(shelf,"Играть  ·  "+str(order.id),48,605,984,135,dialog.bind("level",order.id),"gold",62,"paw")
	navigation()

func hunger():
	var stage = ["Кроха","Малыш","Непоседа","Юный кот","Взрослый кот"][profile.age()]
	var next = profile.age()+1
	var growth = "   ·   Рост %d/%d" % [p.meals,profile.AGES[next]] if next<profile.AGES.size() else ""
	return stage+growth+"   ·   "+("Пора покормить" if profile.hungry() else "Сыт и мурлычет")

func pet():
	kitten.respond()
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
	var description = GOALS[game.spec(g).mode]+"  ·  "+str(game.main_left(g))
	if game.points_left(g):
		description = (description+"   +   " if game.main_left(g) else "Осталось  ")+str(game.points_left(g))+" очк."
	return description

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
	var length = game.LEVELS.size()*235+940
	var road = layer(scroll,0,0,1080,length)
	road.custom_minimum_size = Vector2(1080,length)
	var fade = ShaderMaterial.new()
	fade.shader = Shader.new()
	fade.shader.code = "shader_type canvas_item; varying float local_y; void vertex(){local_y=VERTEX.y;} void fragment(){ COLOR.a *= 1.0-smoothstep(1175.0,1320.0,local_y); }"
	for n in 20:
		var panel_y = length-1175*(n+1)-145
		var landscape = picture(road,["winter_map","spring_map","summer_map","fall_map"][floori(n/5.0)],0,panel_y,1080,1320)
		landscape.stretch_mode = TextureRect.STRETCH_SCALE
		landscape.flip_h = n%2==1
		if n:
			landscape.material = fade
	picture(road,"fall_map",0,-400,1080,1320,Color("535374")).material = fade
	gradient(road,0,0,1080,796,[Color("10203c"),Color("17234000")],[0,1])
	label(road,"Дальше — новые приключения",50,253,980,150,62,CREAM,HEAD,6)
	label(road,"В следующих обновлениях",90,417,900,90,46,GOLD)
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
		var kind = ["mint","plum","berry"][l.difficulty]
		var b = button(road,"" if l.id%5==0 else l.id,pos.x-90,pos.y-90,180,180,dialog.bind("level",l.id),"grey" if closed else ("gold" if rating else kind),72,"",closed)
		for state in ["normal","hover","pressed","disabled"]:
			b.get_theme_stylebox(state).set_corner_radius_all(90)
		picture(b,"lock" if closed else symbol(l.mode),123,112,79,79)
		if l.difficulty:
			var badge = panel(b,-18,3,68,66,PALETTE[kind][0],"ffe7af",33)
			label(badge,"!" if l.difficulty==1 else "!!",0,-3,68,67,46,CREAM)
		if l.id%5==0:
			picture(b,"mail",38,17,100,100,CREAM if closed or (l.difficulty and not rating) else INK)
			label(b,l.id,31,96,113,67,48,CREAM if closed or (l.difficulty and not rating) else INK)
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
		if l.id%25 == 1:
			var signboard = panel(road,240 if pos.x>540 else 535,pos.y+58,288,91,"164c59","ffe298",40)
			label(signboard,CHAPTERS[floori((l.id-1)/25.0)],10,0,268,91,39,CREAM)
	resources()
	navigation()
	var book = button(screen,"",21,197,143,143,dialog.bind("diary"),"navy",76,"journal")
	if p.unread:
		var dot = panel(book,98,-8,58,58,"d43554","fff8de",27)
		label(dot,"1",0,0,58,58,41,CREAM)
	if p.parcel_day!=p.day:
		var box = button(screen,"",19,h-419,216,206,dialog.bind("parcel"),"navy")
		picture(box,"parcel",42,7,132,132)
		parcel_clock = label(box,parcel_countdown() if p.parcel_time>profile.now() else "Открыть",2,139,212,59,38,GOLD)
	scroll.set_deferred("scroll_vertical",int(points[(p.round.id if p.round else profile.unlocked())-1].y-h*0.48))

func begin(id,origin = -1,starters = []):
	if not profile.begin(id,origin,starters):
		dialog("lives")
		return
	save()
	play()

func retry(id):
	var origin = p.round.origin if profile.sandbox else -1
	profile.lose()
	save()
	boot()
	begin(id,origin)

func tip(g):
	if g.extra and g.moves and game.enabled("adaptive"):
		return "Продолжение с помощью Рыжика. Новые цветы помогут собрать цепочку."
	if not g.turn and game.enabled("record") and g.has("record_path"):
		return "Попробуй побить рекорд! Рыжик подготовил цепочку рядом со зрелым цветком."
	if not g.turn and not g.has("generation") and game.enabled("retry") and g.get("retry_moves",0):
		return "Рыжик усилил цепочку и дал ещё %d хода!" % g.retry_moves
	if game.enabled("rose") and g.get("rose",-1)>=0 and not g.turn:
		return "Три удара рядом с розой дадут два супербутона!"
	if game.enabled("rainbow") and not g.turn and g.get("spawned",0):
		return "Коснись радужного бутона, чтобы ударить крестом."
	if g.id==2 and g.turn and game.enabled("long_chain") and game.enabled("rainbow"):
		return "За 7, 10 и 14 звеньев получишь 1, 2 и 3 радужных бутона."
	if g.next_weed>=0:
		return "Плющ займёт метку. Собери цветок под плющом!"
	if not game.main_left(g) and game.points_left(g):
		return "Цель собрана! Набери ещё %d очков." % game.points_left(g)
	match g.id:
		1: return "Проведи по соседним тюльпанам.\nСоедини три или больше."
		2: return "От 10 силы цветок раскроется и даст соседям +3."
		7: return TIPS.pots
	return TIPS.get(game.spec(g).mode,"Сила суммируется в конце цепочки. От 10 — цветение, от 37 — мегацветение.")

func charge_caption(value):
	if not game.enabled("cat"):
		return "Рыжик"
	if value>game.PURR_COST:
		return "Мур ×%d +%d" % [int(value/game.PURR_COST),value%game.PURR_COST]
	return "Мур %d/6" % value

func play():
	change("play")
	var g = p.round
	var season = floori((g.id-1)/25.0)
	if season==0:
		picture(screen,"glasshouse",0,0,1080,h-202).stretch_mode = TextureRect.STRETCH_SCALE
		paint(screen,0,h-206,1080,206,"502a1c")
		if not p.settings.get("calm",false):
			put(screen,Snow.new(),75,0,930,(h-202)*0.29)
	else:
		picture(screen,"meadow",0,0,1080,h,[Color.WHITE,Color("cbecff"),Color("d4f1ef"),Color("ffbf88")][season])
	gradient(screen,0,0,1080,h,[Color("153e39ab"),Color("07462212"),Color("144b2212"),Color("173325cd")],[0,0.27,0.68,1])
	button(screen,"",21,31,116,116,dialog.bind("pause"),"navy",48,"back")
	button(screen,"",943,31,116,116,dialog.bind("settings"),"navy",48,"gear")
	var nameplate = panel(screen,172,26,736,100,"653722ed","ffda90",45,7,"432417")
	label(nameplate,str(g.id)+"   ·   "+game.spec(g).title,23,0,690,98,51,CREAM,HEAD)
	draw_hud(g)
	board = BoardScene.instantiate()
	screen.add_child(board)
	hud.move_to_front()
	board.setup(game,g)
	board.diagnostics = OS.is_debug_build() and profile.sandbox
	board.playback = playback if board.diagnostics else 0
	profile.capture_moves = OS.is_debug_build()
	board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	board.assisted = p.settings.get("auto_hint",true)
	board.marks = p.settings.get("marks",false)
	board.relaxed = p.settings.get("calm",false)
	board.haptics = p.settings.get("vibrate",true)
	board.attract = p.settings.get("magnet",true)
	board.finale.connect(func(): audio.cue(audio.WIN,1.0,-13))
	board.bonus.connect(collect_bonus)
	board.scored.connect(show_step_score)
	board.bloom.connect(audio.effect)
	var field_height = 178+174*(int(Array(game.spec(g).shape.split("")).max())-1)
	var inset = 112 if season==0 or board.diagnostics else 0
	var factor = minf(0.99,(h-728-inset)/field_height)
	board.scale = Vector2.ONE*factor
	board.position = Vector2(540*(1-factor),345+inset+(h-728-inset-1410*factor)*0.5)
	board.changed.connect(line_change)
	board.submitted.connect(commit)
	board.finished.connect(after_move)
	board.tone.connect(audio.link)
	var strip = panel(screen,26,h-375,1028,175,"124442f5","ffe8ae",54,9,"203828")
	mascot = picture(strip,"watch",12,-19,160,160)
	charge_label = label(strip,charge_caption(g.charge),4,125,179,46,34,GOLD)
	panel(strip,29,116,132,11,"183037","183037",5)
	charge_fill = paint(strip,29,116,mini(g.charge,game.PURR_COST)*22,11,"ffbd4f")
	mood = ""
	react("sad" if g.moves<3 else "watch")
	panel(strip,206,16,590,34,"062d2f","427068",16)
	bar = paint(strip,214,24,0,18,"ffda56")
	for n in [game.balance(g).bloom,game.balance(g).mega]:
		picture(strip,"spark",180+570.0*n/game.balance(g).mega,1,63,63)
	power_label = label(strip,"Сила",818,3,179,55,36,GOLD)
	forecast_back = panel(strip,186,54,826,109,"a32c40","ffb897",28,4)
	forecast_back.hide()
	note = label(strip,tip(g),186,51,826,115,39,CREAM,BODY,1,true)
	tools()
	if not g.moves:
		dialog("lost")
	elif not profile.sandbox and not g.id in p.seen and g.id in [2,3,4,6,7,11,13,15,28,53,76]:
		board.teach = true
		p.seen[g.id] = true
		save()

func react(key):
	if mood == key:
		return
	mood = key
	mascot.texture = art(key)
	if not p.settings.get("calm",false):
		mascot.pivot_offset = Vector2(94,172)
		mascot.create_tween().tween_property(mascot,"scale",Vector2.ONE,0.31).from(Vector2.ONE*0.83).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func rating_caption(result):
	var g = p.last
	if not g or g.id!=result.id:
		return "Звёзд за победу · %d" % result.s
	var reason = game.star_reason(g,result.score)
	return "%s · запас %d из %d" % [reason,game.saved_moves(g),game.spec(g).moves]

func show_rating(count,animate=false):
	for n in star_icons.size():
		var star = star_icons[n]
		if animate and n<count and star.modulate!=Color.WHITE:
			star.pivot_offset = Vector2(33,33)
			star.create_tween().tween_property(star,"scale",Vector2.ONE,0.3).from(Vector2.ONE*1.65)
		star.modulate = Color.WHITE if n<count else Color("a08773")

func set_score(score,thresholds):
	score_label.text = str(int(score))
	var fill = 0.0
	var lower = 0.0
	for upper in thresholds:
		fill += clampf((score-lower)/(upper-lower),0,1)/3.0
		lower = upper
	# Шкала показывает очки. Звёзды загораются при прогнозе победы
	# и при завершении хода, включая награду за экономию ходов.
	var rating = p.result.s if p.result and view=="play" else 0
	if rating and p.last.get("v6",false):
		rating = game.stars(p.last,int(score)) if score>=p.last.score else 0
	star_fill.size.x = 412*maxf(fill,rating/3.0)
	show_rating(rating,true)

func show_step_score(value):
	var g = board.result.g
	set_score(value,game.thresholds(g))
	if is_instance_valid(score_goal):
		var left = maxi(0,game.spec(g).target-value)
		score_goal.text = str(left) if left else "✓"

func collect_bonus(remaining,score):
	if points_tween:
		points_tween.kill()
	moves_label.text = str(remaining)
	set_score(score,game.thresholds(p.last))
	if p.last.get("v6",false):
		note.text = "Солнечный букет  ·  %d из %d   ·   +%d очков" % [p.result.rays-remaining,p.result.rays,score-p.last.score]
	else:
		note.text = "Пчёлы  ·  %d из %d   ·   +%d очков" % [p.last.moves-remaining,p.last.moves,score-p.last.score]
	react("happy")
	if remaining%3==0:
		audio.effect()

func draw_hud(g,previous = -1):
	clear_node(hud)
	hud = panel(screen,29,150,1022,183,"743d2b","ffc57a",56,10,"41241a")
	var moves = panel(hud,15,12,198,157,"106e81","9cddd4",43)
	label(moves,"Ходы",6,5,186,55,40,CREAM)
	moves_label = label(moves,"∞" if profile.infinite_moves and game.enabled("moves") else g.moves,6,48,186,100,78,CREAM if g.moves>=4 else Color("ffbc8f"))
	score_label = label(hud,g.score,235,0,476,98,79,GOLD,BODY,6)
	var spec = game.spec(g)
	var ts = game.thresholds(g)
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
	score_goal = null
	var rows = [[symbol(spec.mode),game.main_left(g)]]
	if spec.floor:
		rows.append(["medal",game.points_left(g)])
	for i in rows.size():
		var pair = rows[i]
		var y = 41 if rows.size()==1 else 6+i*68
		var icon = picture(goal,pair[0],14,y,65,65)
		if pair[0] in ["t","p","y","b"]:
			icon.texture = flower(pair[0],5)
		var counter = label(goal,pair[1] if pair[1] else "✓",81,y-4,164,72,48,CREAM if pair[1] else GOLD)
		if g.get("v6",false) and spec.mode=="score":
			score_goal = counter
	if previous>=0 and g.score>previous:
		score_label.pivot_offset = score_label.size/2
		score_label.create_tween().tween_property(score_label,"scale",Vector2.ONE,0.45).from(Vector2.ONE*1.2)

func tools():
	clear_node(toolbar)
	toolbar = layer(screen,0,h-180,1080,180)
	for i in 5:
		var enabled = i == 4 or (game.enabled("tools") and profile.available(i))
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
			label(count,p.stock[i],0,0,64,54,35)

func select_tool(i):
	if locked or board.pointer != -2:
		return
	if i == 4:
		board.hint()
	elif not game.enabled("tools"):
		toast("Чистая игра без усилителей")
	elif not profile.available(i) or not p.stock[i]:
		dialog("tool",i)
	else:
		board.tool = "" if board.tool == game.TOOLS[i] else game.TOOLS[i]
		board.cancel()
		tools()

func line_change(path,guide):
	if not p.round or locked:
		return
	var g = p.round
	forecast_back.hide()
	show_rating(0)
	var force = game.power(g,path)
	bar.size.x = minf(570,570.0*force/game.balance(g).mega)
	power_label.text = "Сила "+str(force) if path else "Сила"
	react("happy" if force>=game.balance(g).mega else ("wink" if force>=game.balance(g).bloom else ("sad" if g.moves<3 else "watch")))
	if guide or not path:
		board.clear_forecast()
	if guide:
		tools()
	if not path:
		note.text = INFO[game.TOOLS.find(board.tool)] if board.tool else tip(g)
		return
	if guide and board.lesson and path.size()>1:
		note.text = {1:"Соедини тюльпаны слева направо.\nСила 10 запустит цепную реакцию.",2:"Проведи по синим цветам до конца.\nСила 37 даст мегацветение!",3:"Закончи линию справа. Сравни прогноз, если начать с другого конца.",4:"Закончи линию на бутоне с числом",6:"Разбей лёд на пути цепочки",7:"Раскрой цветок около горшка",11:"Два попадания растопят сугроб",28:"Соедини цветы под плющом",13:"Освободи путь лентам вниз",15:"Вспомни мегацветение. Выбери конец линии подсолнухов."}.get(g.id,"Веди за лапкой")
		return
	var r = game.turn(g,path,"",false)
	board.preview(r)
	if not r:
		note.text = "Добавь ещё один цветок или вернись к радужному" if path.size()==2 and game.star_at(g,path[0]) else "Ещё %d до цепочки" % (game.balance(g).min_chain-path.size())
		return
	var effect = "Мега · " if r.mega else ""
	if path[-1] in g.block and not r.blooms:
		effect = "Бутон −%d · " % (g.block[path[-1]].hp-r.g.block[path[-1]].hp)
	elif r.activated:
		effect = "Крест · "
	var summary = "%sРаскрытий %d · +%d очк." % [effect,r.blooms,r.points]
	var left = game.main_left(r.g)
	var delta = "Цель %d → %d" % [game.main_left(g),left]
	if game.spec(g).mode=="score":
		delta = "%d / %d" % [r.g.score,game.spec(g).target]
	elif r.new_stars and not r.win:
		delta += " · Радужных %d" % r.new_stars
	if guide:
		summary = "Нажми на радужный бутон" if path.size()==1 else "Веди от лапки к звезде"
	if r.win:
		var rating = game.stars(r.g)
		show_rating(rating)
		delta = "Победа! %d зв. · " % rating + delta
	elif board.lost_win:
		forecast_back.show()
		delta = "Была победа!  " + delta
	note.text = summary+"\n"+delta

func commit(path):
	if locked or is_instance_valid(popup):
		return
	var r = profile.move(path,board.tool)
	if not r:
		note.text = "Выбери участок со льдом." if board.tool == "sun" else "Выбери другую клетку."
		return
	locked = true
	save()
	charge_label.text = charge_caption(r.g.charge)
	charge_fill.size.x = mini(r.g.charge,game.PURR_COST)*22
	if r.g.ice!=board.g.ice:
		audio.cue(audio.CRACK)
	if r.cat_hits:
		audio.effect(true)
	forecast_back.hide()
	board.animate(r,path[-1])
	var modern = r.g.get("v6",false)
	draw_hud(r.g,-1 if modern or (board.diagnostics and playback>=2) else r.g.score-r.points)
	if modern:
		show_step_score(r.g.score-r.points+r.link_points)
		if r.win and r.get("flight",[]):
			moves_label.text = str(r.flight.size())
			skip_button = button(screen,"Букет × %d   ·   Пропустить" % r.flight.size(),172,26,736,100,board.skip_bouquet,"mint",48)
	react("happy" if r.win or r.mega else ("wink" if r.waves.size()>1 else "watch"))
	note.text = ("Победа! Пчёлы раскрывают цветы  ·  %d" % r.g.moves if r.g.moves and game.enabled("bees") else "Заказ выполнен!") if r.win else mission(r.g)
	if modern and r.win:
		note.text = "Заказ выполнен!" if not r.flight else "Каждый сбережённый ход раскрывает цветок в букете"
	bar.size.x = 0
	power_label.text = "Сила"
	var combo = r.win or (r.g.moves>0 and (r.mega or r.blooms>=4))
	if r.depth>1 and not r.win:
		note.text = "Каскад ×%d   ·   +%d за цветение" % [r.depth,r.bloom_points]
	if combo and not modern and not (board.diagnostics and playback>=2):
		var praise = "Победа!" if r.win else ("Мегацветение!" if r.mega else "Каскад ×%d" % r.depth if r.depth>1 else "Цветопад!")
		var shout = label(screen,praise,20,h*0.37,1040,218,156,Color("fff8bd"),HAND,23)
		shout.pivot_offset = shout.size*0.5
		shout.add_theme_color_override("font_outline_color",Color("b33662"))
		var pop = shout.create_tween()
		pop.tween_property(shout,"scale",Vector2.ONE,0.33).from(Vector2.ONE*0.58).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		pop.tween_property(shout,"modulate:a",0.0,0.33).set_delay(0.26)
		pop.tween_callback(shout.queue_free)
	if r.points and not modern and not (board.diagnostics and playback>=2):
		var fly = label(screen,"+"+str(r.points),-40,h*0.47,1020,154,115 if combo else 89,GOLD,BODY,18)
		fly.pivot_offset = fly.size/2
		var tw = fly.create_tween().set_parallel()
		tw.tween_property(fly,"position:y",122,0.84).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(fly,"scale",Vector2.ONE*0.53,0.45).set_delay(0.39)
		tw.tween_property(fly,"modulate:a",0.0,0.21).set_delay(0.63)
		tw.chain().tween_callback(fly.queue_free)
	last_tip = "Добавили новую цепочку. Ход сохранён." if r.shuffled else ""
	if r.cat_hits or r.new_stars:
		var rewards = []
		if r.cat_hits:
			rewards.append("Лапка Рыжика ×%d" % r.cat_hits.size())
		if r.new_stars:
			rewards.append("Радужные бутоны ×%d" % r.new_stars)
		last_tip = "  ·  ".join(rewards)
	elif r.released:
		last_tip = "Роза раскрылась! На поле два супербутона."

func after_move():
	if is_instance_valid(skip_button):
		skip_button.queue_free()
		skip_button = null
	locked = false
	if p.result:
		if points_tween:
			points_tween.kill()
		set_score(p.result.score,game.thresholds(p.last))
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

func open_editor():
	if not OS.is_debug_build() or not OS.has_feature("pc") or not profile.sandbox:
		return null
	var win = Window.new()
	win.visible = false
	win.force_native = true
	win.title = "Рыжик · Мастерская уровней"
	win.transient = true
	win.exclusive = true
	win.content_scale_size = Vector2i(1280,820)
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.initial_position = Window.WINDOW_INITIAL_POSITION_CENTER_MAIN_WINDOW_SCREEN
	add_child(win)
	var studio = preload("res://editor/level_editor.gd").new()
	win.add_child(studio)
	win.close_requested.connect(win.queue_free)
	studio.closed.connect(win.queue_free)
	var screen = DisplayServer.screen_get_usable_rect(get_window().current_screen).size
	var ratio = minf(1.0,minf(screen.x/1280.0,(screen.y-60)/820.0))
	win.popup_centered(Vector2i(Vector2(1280,820)*ratio))
	return studio

func developer():
	if not OS.is_debug_build():
		return
	if not profile.sandbox:
		save()
		original = profile
		profile = Profile.new()
		profile.test_profile()
		profile.capture_moves = true
		if original.p.has("journal"):
			p.journal = original.p.journal.duplicate(true)
		if original.p.round:
			game.use_v6 = original.p.round.get("v6",game.use_v6 if original.p.round.id>3 else false)
		profile.last_report = original.last_report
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

func save_move():
	if OS.is_debug_build() and profile.sandbox:
		toast("Сохранено в gameplay_move.json" if Replay.save(profile.last_report) else "Сначала сделай ход в тесте")

func replay_move():
	if not OS.is_debug_build() or not profile.sandbox:
		return
	var check = Replay.replay()
	if not check:
		toast("Нет файла или расчёт разошёлся")
		return
	profile.game = check.game
	p.erase("journal")
	p.round = check.before
	p.result = null
	play()
	board.tool = check.tool
	if board.tool:
		var idx = game.TOOLS.find(board.tool)
		p.stock[idx] = maxi(1,p.stock[idx])
	commit(check.path)

func test_level(id,origin = -1):
	if not profile.sandbox:
		return
	p.round = null
	profile.begin(id,origin)
	play()
