extends "res://ui/kit.gd"

signal closed
const Doc = preload("res://editor/level_document.gd")
const Canvas = preload("res://editor/level_board.gd")
const Data = Doc.Data
const BRUSHES = ["flower","free","hole","ice","weed","snow","pots","crates","leaves","buds","parcel"]
const BRUSH_NAMES = ["Цветок","Генератор · свободно","Убрать клетку","Лёд","Плющ","Сугроб","Горшок","Ящик","Листья","Бутон","Лента"]
const TARGETS = ["Тюльпаны","Подсолнухи","Васильки","Сакура","Очки","Раскрытия","Лёд","Плющ","Сугробы","Горшки","Ящики","Листья","Бутоны","Ленты"]
var doc = Doc.new()
var board
var input = {}
var level_list
var brush
var power = 2
var flower_id = "t"
var color_buttons = []
var power_buttons = []
var tools_panel
var test_panel
var properties
var summary
var metrics
var status
var heading
var controls = []
var wave_label
var picker

func _ready():
	if not OS.is_debug_build() or not OS.has_feature("pc"):
		queue_free()
		return
	size = Vector2(1280,820)
	paint(self,0,0,1280,820,"e7eddf")
	paint(self,0,0,1280,78,"123f41")
	picture(self,"watch",16,7,60,60)
	label(self,"Мастерская",77,9,175,55,26,CREAM,HEAD)
	level_list = dropdown(self,[],273,18,235)
	level_list.item_selected.connect(select_level)
	for i in 3:
		var d = Data.read(Doc.Game.Campaign.AUTHOR_FILES[i+1])
		level_list.add_item("%d · %s"%[d.id,d.title])
	cmd(self,"Копия",523,18,88,clone_level)
	cmd(self,"Сохранить",619,18,120,save_draft,"mint")
	cmd(self,"Загрузить",747,18,117,browse.bind(false,true))
	cmd(self,"Импорт",872,18,101,browse.bind(false,false))
	cmd(self,"Экспорт",981,18,105,browse.bind(true,false))
	cmd(self,"Выйти",1145,18,115,func(): closed.emit(),"navy")
	heading = label(self,"",308,86,609,47,24,INK,HEAD)
	var stage = panel(self,310,137,608,560,"174d44","32705b",26)
	stage.clip_contents = true
	board = Canvas.new()
	stage.add_child(board)
	board.size = Vector2(1080,1710)
	board.mouse_filter = MOUSE_FILTER_IGNORE
	board.assisted = false
	board.attract = false
	board.relaxed = true
	board.haptics = false
	board.marks = true
	board.set_process(false)
	board.changed.connect(preview)
	board.submitted.connect(play_path)
	var pad = layer(stage,0,0,608,560)
	pad.mouse_filter = MOUSE_FILTER_STOP
	pad.mouse_default_cursor_shape = CURSOR_CROSS
	pad.gui_input.connect(canvas_input)
	summary = label(self,"",310,703,608,63,18,INK,BODY,0,true)
	status = label(self,"",14,775,1252,36,17,Color("196454"))
	tools_panel = panel(self,16,96,278,666,"fffdf5","cfddca",21)
	test_panel = panel(self,16,96,278,666,"fffdf5","cfddca",21)
	properties = panel(self,934,96,330,666,"fffdf5","cfddca",21)
	create_brush()
	create_fields()
	create_test()
	test_panel.hide()
	for child in get_children():
		if child is Button and child.text!="Выйти":
			controls.append(child)
	select_level(0)

func cmd(parent,text,x,y,w,fn,kind="paper",height=42):
	var node = Button.new()
	node.text = text
	node.add_theme_font_override("font",BODY)
	node.add_theme_font_size_override("font_size",fit(BODY,text,18,w-12))
	var p = PALETTE[kind]
	for k in ["normal","hover","pressed","disabled"]:
		var bg = Color(p[0])
		if k=="hover":
			bg = bg.lightened(0.10)
		if k=="pressed":
			bg = bg.darkened(0.12)
		node.add_theme_stylebox_override(k,style(bg,p[2],11,1))
		node.add_theme_color_override("font_"+k+"_color",Color(p[3]))
	node.add_theme_color_override("font_color",Color(p[3]))
	node.focus_mode = FOCUS_NONE
	put(parent,node,x,y,w,height)
	node.mouse_filter = MOUSE_FILTER_STOP
	node.pressed.connect(fn)
	return node

func dropdown(parent,values,x,y,w):
	var node = OptionButton.new()
	node.fit_to_longest_item = false
	for option in values:
		node.add_item(option)
	for k in ["normal","hover","pressed"]:
		node.add_theme_stylebox_override(k,style("20545a","457073",10,1))
	for item in [node,node.get_popup()]:
		item.add_theme_font_override("font",BODY)
		item.add_theme_font_size_override("font_size",17)
	node.add_theme_color_override("font_color",CREAM)
	put(parent,node,x,y,w,42)
	node.mouse_filter = MOUSE_FILTER_STOP
	return node

func edit(parent,key,x,y,w):
	var node = LineEdit.new()
	node.add_theme_font_override("font",BODY)
	node.add_theme_font_size_override("font_size",18)
	node.add_theme_color_override("font_color",INK)
	node.add_theme_color_override("caret_color",INK)
	node.add_theme_color_override("font_selected_color",Color.WHITE)
	node.add_theme_stylebox_override("normal",style("edf3eb","bbd1bd",9,1))
	node.add_theme_stylebox_override("focus",style("fff7dd","d99235",9,2))
	node.alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.select_all_on_focus = true
	put(parent,node,x,y,w,37)
	node.mouse_filter = MOUSE_FILTER_STOP
	input[key] = node
	node.text_submitted.connect(func(_value): node.release_focus(); apply_fields())
	return node

func caption(parent,text,x,y,w):
	var l = label(parent,text,x,y,w,25,16,Color("456360"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT

func create_brush():
	var p = tools_panel
	label(p,"Кисть",12,11,254,35,25,INK,HEAD)
	brush = dropdown(p,BRUSH_NAMES,17,56,244)
	caption(p,"Цвет",18,109,245)
	for n in 4:
		var c = Data.PALETTE[n]
		var b = cmd(p,"",17+62*n,139,56,choose_color.bind(c),"paper",58)
		var art_node = picture(b,"watch",4,5,48,48)
		art_node.texture = flower(c,5)
		color_buttons.append(b)
	caption(p,"Энергия цветка",18,210,226)
	for n in 9:
		power_buttons.append(cmd(p,str(n+1),17+84*(n%3),242+47*floori(n/3.0),76,choose_power.bind(n+1),"navy",40))
	caption(p,"Прочность",19,396,136)
	edit(p,"hp",157,390,104).text = "2"
	label(p,"Левая кнопка — поставить\nПравая — убрать клетку",12,436,254,64,16)
	cmd(p,"Отменить",17,509,117,undo.bind(false),"paper")
	cmd(p,"Повторить",142,509,119,undo.bind(true),"paper")
	cmd(p,"К исходному полю",17,562,244,restore_level,"navy")
	cmd(p,"Проверить в игре",17,615,244,enter_test,"mint")
	style_brush()

func choose_color(c):
	flower_id = c
	if brush.selected!=9:
		brush.select(0)
	style_brush()

func choose_power(value):
	power = value
	brush.select(0)
	style_brush()

func style_brush():
	for i in 4:
		color_buttons[i].add_theme_stylebox_override("normal",style("ffdf8a","c68419",12,3) if Data.PALETTE[i]==flower_id else style("edf3eb","c8d6bf",12,1))
	for n in 9:
		power_buttons[n].add_theme_stylebox_override("normal",style("108978","ffba43",10,3) if n+1==power else style("204c56","204c56",10,1))

func create_fields():
	var p = properties
	label(p,"Параметры",12,9,306,35,24,INK,HEAD)
	edit(p,"title",16,50,298)
	input.generation = dropdown(p,Data.MODES,16,96,298)
	caption(p,"Форма",17,144,177)
	caption(p,"Ходы",221,144,90)
	edit(p,"shape",16,169,186)
	edit(p,"moves",213,169,101)
	input.mode = dropdown(p,TARGETS,16,217,186)
	edit(p,"target",213,219,101)
	caption(p,"Пороги звёзд",17,265,280)
	for i in 3:
		edit(p,"t"+str(i),16+102*i,291,94)
	caption(p,"Начальное состояние пополнения",17,333,300)
	edit(p,"refill_seed",16,357,298)
	caption(p,"Очередь · t2y7b4",17,400,280)
	edit(p,"refill",16,425,298)
	caption(p,"Маршрут · номера через пробел",17,468,300)
	edit(p,"tutorial",16,492,298)
	caption(p,"Веса t y b    /    веса сил 1 2 3",17,534,300)
	edit(p,"colors",16,558,147)
	edit(p,"weights",171,558,143)
	cmd(p,"Применить параметры",16,610,298,apply_fields,"mint")

func create_test():
	var p = test_panel
	label(p,"Проверка хода",10,16,258,41,24,INK,HEAD)
	metrics = label(p,"",15,70,248,203,19,INK,BODY,0,true)
	wave_label = label(p,"",8,292,262,44,19,Color("186b61"))
	cmd(p,"Назад",17,350,118,step.bind(-1))
	cmd(p,"Дальше",143,350,118,step.bind(1))
	cmd(p,"К итогу хода",17,405,244,final_frame,"navy")
	cmd(p,"Вернуть ход",17,460,244,return_move)
	cmd(p,"Начать заново",17,515,244,restart)
	cmd(p,"К редактированию",17,599,244,leave_test,"mint")

func message(text,bad=false):
	status.text = text
	status.add_theme_color_override("font_color",Color("a02e37") if bad else Color("196454"))

func select_level(index):
	if doc.testing:
		leave_test()
	if not doc.open(Data.read(Doc.Game.Campaign.AUTHOR_FILES[index+1])):
		message(doc.error,true)
		return
	refresh()
	message("Встроенный заказ открыт в памяти. Сохранение создаст отдельный файл.")

func refresh():
	var d = doc.data
	level_list.select(d.id-1 if d.id<=3 else -1)
	for key in ["title","shape","moves","target","refill_seed","refill"]:
		input[key].text = str(d[key])
	input.generation.select(Data.MODES.find(d.generation))
	input.mode.select(Data.GOALS.find(d.mode))
	for n in 3:
		input["t"+str(n)].text = str(d.thresholds[n])
	input.tutorial.text = " ".join(d.get("tutorial",[]).map(func(i): return str(i)))
	var generator = d.get("generator",{})
	var colors = generator.get("initial_colors",{})
	input.colors.text = " ".join(["t","y","b"].map(func(c): return str(colors.get(c,100))))
	input.weights.text = " ".join(generator.get("initial_weights",[1,1,1]).map(func(i): return str(i)))
	render_board()

func numbers(text):
	var out = []
	for s in text.replace(","," ").split(" ",false):
		if not s.is_valid_int():
			return [-1]
		out.append(int(s))
	return out

func apply_fields():
	if doc.testing:
		return false
	var d = doc.data.duplicate(true)
	var old_shape = d.shape
	if not doc.resize(d,input.shape.text):
		message("Задайте до семи высот от 1 до 9",true)
		return false
	d.title = input.title.text.strip_edges()
	d.mode = Data.GOALS[input.mode.selected]
	d.generation = Data.MODES[input.generation.selected]
	d.refill = input.refill.text.strip_edges().replace(" ","")
	if d.shape==old_shape:
		d.tutorial = numbers(input.tutorial.text)
	for key in ["moves","target","refill_seed","t0","t1","t2"]:
		if not input[key].text.is_valid_int():
			message("Введите целое число в поле "+key,true)
			return false
		if key in ["t0","t1","t2"]:
			d.thresholds[int(key[1])] = int(input[key].text)
		else:
			d[key] = int(input[key].text)
	var colors = numbers(input.colors.text)
	var weights = numbers(input.weights.text)
	if colors.size()!=3 or weights.size()!=3:
		message("Для каждой группы весов укажите три целых числа",true)
		return false
	d.generator = d.get("generator",{})
	if colors!=[100,100,100] or d.generator.has("initial_colors"):
		d.generator.initial_colors = {"t":colors[0],"y":colors[1],"b":colors[2]}
	if weights!=[1,1,1] or d.generator.has("initial_weights"):
		d.generator.initial_weights = weights
	if d!=doc.data:
		d.solutions = []
	if not doc.update(d):
		message(doc.error,true)
		return false
	refresh()
	message("Параметры применены. Число слева — адрес, справа — сила, красное — прочность.")
	return true

func clone_level():
	if apply_fields() and doc.clone_level():
		refresh()
		message("Копия № %d создана в памяти. Нажмите «Сохранить»."%doc.data.id)

func undo(redo):
	doc.undo(redo)
	refresh()
	message("Повтор изменения" if redo else "Отмена изменения")

func restore_level():
	doc.update(doc.original.duplicate(true))
	refresh()
	message("Восстановлена расстановка при открытии")

func save_draft():
	if apply_fields():
		store_level(Data.DIRECTORY+"level_%d.json"%doc.data.id)

func store_level(path):
	var ok = Data.save(path,doc.data)
	message("Сохранено в "+ProjectSettings.globalize_path(path) if ok else "Не удалось записать JSON",not ok)

func load_level(path):
	if doc.open(Data.read(path)):
		refresh()
		message("Открыт "+path)
	else:
		message(doc.error,true)

func browse(exporting,drafts):
	if doc.testing or (exporting and not apply_fields()):
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Data.DIRECTORY))
	if is_instance_valid(picker):
		picker.queue_free()
	picker = FileDialog.new()
	picker.access = FileDialog.ACCESS_USERDATA
	picker.file_mode = FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.json ; Уровни"])
	picker.title = "Экспорт JSON" if exporting else ("Загрузка варианта" if drafts else "Импорт JSON")
	add_child(picker)
	picker.current_dir = Data.DIRECTORY if drafts else "user://"
	if exporting:
		picker.current_file = "ryzhik_%d.json"%doc.data.id
	picker.file_selected.connect(store_level if exporting else load_level)
	picker.popup_centered(Vector2i(850,560))

func render_board():
	var d = doc.data
	heading.text = "№ %d   ·   %s"%[d.id,d.title]
	var all = Doc.Game.geometry(d.shape)
	board.all_cells = all.pos
	board.editing = not doc.testing
	board.hybrid = d.generation=="HYBRID"
	board.fixed_ids = doc.game.spec(doc.state).fixed
	var factor = minf(0.52,526.0/(180+87*(all.y2.values().max()-all.y2.values().min())))
	board.scale = Vector2.ONE*factor
	var center = Vector2(30+25*(d.shape.length()-1),235+14.5*(all.y2.values().max()+all.y2.values().min()))
	board.position = Vector2(304,280)-center*3*factor
	board.path = []
	board.pointer = -2
	board.sources = []
	board.setup(doc.game,doc.frame())
	if doc.result and doc.wave>=0 and doc.wave<doc.result.depth:
		board.sources = doc.result.events[doc.wave].sources
	if doc.testing:
		show_metrics(doc.result)
	else:
		var description = {"AUTHORED":"Каждый цветок задан вручную.","HYBRID":"Зелёный адрес — фиксированный цветок.","PROCEDURAL":"Генерация V4. Очередь и refill_seed выключены."}
		summary.text = "%s   ·   %d клеток   ·   %d преград\n%s"%[d.generation,board.geo.ids.size(),d.obstacles.size(),description[d.generation]]

func canvas_input(event):
	var mouse = event is InputEventMouseButton
	if not mouse and not event is InputEventMouseMotion:
		return
	var pt = (event.position-board.position)/board.scale
	if doc.testing:
		if doc.result and doc.wave<doc.result.depth:
			return
		if doc.game.left(doc.state) and doc.state.moves:
			if mouse and event.button_index==MOUSE_BUTTON_LEFT:
				if event.pressed:
					board.press(pt,-1)
				else:
					board.release(pt,-1)
			elif not mouse:
				board.slide(pt,-1)
		return
	if not mouse or not event.pressed or event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		return
	for i in board.all_cells:
		if pt.distance_to(board.all_cells[i]*3.0)<=81:
			if not apply_fields() or not Data.in_shape(doc.data,i):
				return
			var action = "hole" if event.button_index==MOUSE_BUTTON_RIGHT else BRUSHES[brush.selected]
			if doc.paint_cell(i,action,flower_id,power,int(input.hp.text)):
				refresh()
				message("Клетка %d   ·   %s   ·   %s"%[i,Data.token(doc.data,i),BRUSH_NAMES[BRUSHES.find(action)]])
			else:
				message(doc.error,true)
			return

func enter_test():
	if not apply_fields():
		return
	if not doc.game.left(doc.start) or not doc.game.options(doc.start,true):
		message("Проверьте цель и наличие доступных цепочек на старте",true)
		return
	doc.reset_test(true)
	tools_panel.hide()
	test_panel.show()
	properties.modulate = Color("ffffff88")
	properties.process_mode = Node.PROCESS_MODE_DISABLED
	level_list.disabled = true
	for item in controls:
		item.disabled = true
	render_board()
	message("Проведите линию мышью. После хода можно изучить волны или вернуться назад.")

func leave_test():
	doc.reset_test(false)
	tools_panel.show()
	test_panel.hide()
	properties.modulate = Color.WHITE
	properties.process_mode = Node.PROCESS_MODE_INHERIT
	level_list.disabled = false
	for item in controls:
		item.disabled = false
	refresh()
	message("Проверка завершена. Рабочая расстановка сохранена.")

func preview(path,_guide):
	var r = doc.game.turn(doc.state,path,"",false) if path else null
	board.preview(r)
	show_metrics(r)

func play_path(path):
	if doc.play(path):
		render_board()

func show_metrics(r):
	var g = r.g if r else doc.state
	var remaining = doc.game.main_left(g)
	var title = TARGETS[Data.GOALS.find(doc.data.mode)]
	var before = doc.state if not r or r!=doc.result else doc.history.back()
	metrics.text = "%s\nОсталось по цели  %d → %d\nХодов осталось  %d\nСчёт  %d\n%s"%[title,doc.game.main_left(before),remaining,g.moves,g.score,("Победа!  Звёзд %d"%doc.game.stars(g)) if not doc.game.left(g) else ("Ходы закончились" if not g.moves else "Выберите цепочку")]
	wave_label.text = "Итог хода" if r else "Начало проверки"
	summary.text = "Соедините три соседних цветка одного цвета или больше."
	if r:
		summary.text = "Сила %d   ·   Раскрытий %d   ·   Волн %d   ·   +%d очк.\nЛиния +%d   ·   Цветение +%d   ·   Остальное +%d"%[r.force,r.blooms,r.depth,r.points,r.link_points,r.bloom_points,r.points-r.link_points-r.bloom_points]
	if doc.result and doc.wave<doc.result.depth:
		if doc.wave<0:
			wave_label.text = "Первое падение"
		else:
			var e = doc.result.events[doc.wave]
			wave_label.text = "Волна %d из %d"%[doc.wave+1,r.depth]
			summary.text = "Источники %s   ·   +%d очк.\nПоказано поле перед этой волной"%[e.sources,e.points]

func step(direction):
	if doc.result:
		doc.wave = clampi(doc.wave+direction,-1,doc.result.depth)
		render_board()

func final_frame():
	if doc.result:
		doc.wave = doc.result.depth
		render_board()

func return_move():
	doc.revert()
	render_board()

func restart():
	doc.reset_test(true)
	render_board()
