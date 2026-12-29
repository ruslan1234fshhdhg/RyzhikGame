extends SceneTree
var app
var passed = false
var moves = 0

func _initialize():
	call_deferred("run")

func click(pt):
	for pressed in [true,false]:
		var e = InputEventMouseButton.new()
		e.pressed = pressed
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = pt
		e.global_position = pt
		root.push_input(e,true)

func mouse(pt,kind):
	var e
	if kind == "move":
		e = InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = kind == "down"
	e.position = pt
	e.global_position = pt
	root.push_input(e,true)

func touch(pt,kind):
	var e
	if kind == "move":
		e = InputEventScreenDrag.new()
	else:
		e = InputEventScreenTouch.new()
		e.pressed = kind == "down"
	e.index = 0
	e.position = pt
	root.push_input(e,true)

func at(i):
	return app.board.get_global_transform() * app.board.point(i)

func key_f10():
	var e = InputEventKey.new()
	e.keycode = KEY_F10
	e.pressed = true
	root.push_input(e,true)

func wait_move():
	for frame in 400:
		if not app.locked:
			return
		await process_frame
	assert(false,"Анимация зависла")

func winning_origin(id):
	for n in 100:
		var candidate = app.Profile.new()
		candidate.p = app.p.duplicate(true)
		candidate.p.round = null
		candidate.game.profile_name = app.game.profile_name
		var origin = 1000+id+113*n
		candidate.begin(id,origin)
		var g = candidate.p.round
		while g.moves and app.game.left(g):
			g = app.game.turn(g,app.game.hint(g)).g
		if not app.game.left(g):
			return origin
	assert(false,"Нет решения для уровня %d" % id)
	return -1

func run():
	create_timer(32000).timeout.connect(func(): quit(1))
	app = load("res://scenes/main.tscn").instantiate()
	app.no_save = true
	app.storage.file = "res://builds/scenes.dat"
	root.add_child(app)
	app.no_save = false
	await process_frame
	assert(app.view == "intro")
	click(app.screen.get_global_transform()*Vector2(540,app.h-188))
	await process_frame
	assert(app.popup.kind=="level")
	app.popup.launch()
	assert(app.view == "play")
	click(app.screen.get_global_transform()*Vector2(898,287))
	assert(app.popup.kind=="mission")
	app.dismiss()
	mouse(at(11),"down")
	mouse(at(21),"move")
	mouse(at(32),"move")
	assert(app.board.path == [11,21,32])
	mouse(at(21),"move")
	assert(app.board.path == [11,21])
	mouse(at(21),"up")
	assert(app.p.round.moves == app.game.LEVELS[0].moves)
	mouse(at(11),"down")
	mouse(at(21),"move")
	mouse(at(32),"move")
	mouse(app.board.get_global_transform()*Vector2(-100,0),"up")
	assert(app.p.round.moves == app.game.LEVELS[0].moves)
	app.dialog("pause")
	mouse(at(11),"down")
	assert(app.board.pointer == -2)
	app.dismiss()
	touch(at(11),"down")
	for i in [21,32,41,51]:
		touch(at(i),"move")
	touch(at(51),"up")
	assert(app.locked)
	await wait_move()
	assert(app.p.round)
	# Покупка декора после урока требует хотя бы двух звёзд.
	app.p.round = app.game.start(1,winning_origin(1))
	app.play()
	while app.p.round and app.p.round.moves:
		app.commit(app.game.hint(app.p.round))
		await wait_move()
	assert(app.view == "adopt")
	assert(app.p.stars[1]>=1)
	app.p.stars[1] = 3 # Фикстура для проверки покупки декора.
	var name_field = app.screen.find_children("*","LineEdit",true,false)[0]
	click(name_field.get_global_transform()*(name_field.size*0.5))
	await process_frame
	assert(name_field.has_focus() and name_field.get_parent().position.y<100)
	var keys = name_field.get_parent().get_parent().get_children().filter(func(n): return n is Control and n.position.y==710)[0]
	app.name_pad(name_field,keys)
	name_field.select_all()
	click(keys.get_global_transform()*Vector2(74,89))
	assert(name_field.text=="Й")
	click(keys.get_global_transform()*Vector2(172,89))
	assert(name_field.text=="Йц")
	click(keys.get_global_transform()*Vector2(765,504))
	assert(name_field.text=="Й")
	name_field.text = "Рыжик"
	click(app.screen.get_global_transform()*Vector2(540,68+470))
	await process_frame
	assert(app.view == "home" and app.p.name == "Рыжик")
	app.dialog("feed")
	app.popup.meal(true)
	assert(app.p.meals == 2 and app.p.treat)
	app.p.coins += 50
	app.pet()
	app.dialog("events")
	app.popup.daily()
	app.dialog("decor")
	app.popup.decorate(0,1)
	assert(app.p.decor[0] == "y")
	app.map_screen()
	await process_frame
	await process_frame
	var scroll = app.screen.get_child(1)
	var road = scroll.get_child(0)
	var nodes = road.get_children().filter(func(n): return n is Button)
	click(nodes[1].get_global_transform()*Vector2(90,90))
	assert(app.popup.kind == "level" and app.popup.arg == 2)
	app.begin(2,1002)
	assert(not app.popup and app.board.teach)
	app.dialog("mission")
	app.popup.reveal()
	assert(app.board.guide)
	app.commit(app.game.hint(app.p.round))
	await wait_move()
	assert(app.p.round)
	var snapshot = app.p.duplicate(true)
	var restored = app.Profile.new()
	assert(app.storage.restore(restored) and restored.p == snapshot)
	key_f10()
	assert(app.profile.sandbox and app.popup.kind == "developer")
	app.test_level(20)
	assert(app.board.diagnostics and not app.game.enabled("cat"))
	app.developer()
	app.popup.switch_mode()
	assert(app.game.enabled("cat"))
	app.dismiss()
	app.select_tool(0)
	mouse(at(12),"down")
	mouse(at(12),"up")
	await wait_move()
	assert(app.p.stock[0] == 4)
	app.developer()
	app.popup.replay()
	assert(app.p.round.origin == 1020 and not app.p.round.turn)
	app.developer()
	app.popup.force_result(false)
	assert(app.popup.kind == "lost")
	app.dialog("ad","moves")
	app.popup.finish_ad(false)
	assert(app.popup.kind == "lost" and app.p.round.moves == 0)
	app.dialog("ad","moves")
	app.popup.finish_ad(true)
	assert(app.p.round.moves == 3)
	app.developer()
	app.popup.force_result(true)
	assert(app.popup.kind == "win")
	app.developer()
	app.popup.reset_test()
	app.leave_test()
	assert(app.p == snapshot and not app.profile.sandbox)
	assert(app.storage.restore(restored) and restored.p == snapshot)
	print("PASS mouse, touch, modal, map, F10, seed, sandbox, resume")
	app.no_save = true
	Engine.time_scale = 35
	app.developer()
	var wins = 0
	for id in range(2,101):
		app.test_level(id,7000003+id)
		for n in app.game.LEVELS[id-1].moves:
			if not app.p.round:
				break
			var path = app.game.hint(app.p.round)
			app.commit(path)
			assert(app.locked)
			app.commit(path)
			moves += 1
			await wait_move()
		if app.p.result:
			assert(app.popup.kind=="win" and app.p.result.id==id)
			wins += 1
			var coins = app.p.coins
			app.dialog("ad","double")
			app.popup.finish_ad(true)
			assert(app.p.coins == coins + app.p.result.coins)
		else:
			assert(app.popup.kind=="lost" and app.p.round.moves==0 and app.game.left(app.p.round)>0)
		print("PASS scene ",id)
	assert(wins>0 and wins<99)
	app.leave_test()
	app.profile.lose()
	app.p.lives = 5
	app.p.stars[19] = 1
	for id in range(2,19):
		app.p.stars[id] = 1
	app.game.profile_name = "FULL"
	app.home()
	app.no_save = false
	app.dialog("payment",1)
	app.popup.finish_payment(true)
	assert(app.p.gems == 55)
	app.dialog("market")
	app.popup.purchase_tool(0)
	assert(app.p.stock[0]==1 and app.p.gems==52)
	app.begin(19)
	app.p.round.moves = 0
	app.play()
	app.popup.extra()
	assert(app.p.round.moves == 5 and app.p.gems == 43)
	app.dialog("pause")
	app.popup.abandon()
	assert(app.p.lives == 4 and not app.p.round)
	var expected = app.p.duplicate(true)
	app.free()
	app = load("res://scenes/main.tscn").instantiate()
	app.storage.file = "res://builds/scenes.dat"
	root.add_child(app)
	assert(app.p == expected and app.view == "home")
	app.dialog("level",1)
	app.begin(1,winning_origin(1))
	app.dialog("settings")
	app.popup.preference("marks")
	assert(app.board.marks)
	app.popup.preference("auto_hint")
	assert(not app.board.assisted)
	app.popup.preference("calm")
	assert(app.board.relaxed)
	app.dismiss()
	app.dialog("settings")
	app.popup.music()
	assert(not app.p.settings.music and app.p.settings.audio)
	app.popup.music()
	assert(app.p.settings.music)
	app.dismiss()
	while app.p.round:
		app.commit(app.game.hint(app.p.round))
		await wait_move()
	assert(app.popup.kind=="win" and app.score_label.text==str(app.p.result.score))
	print("PASS all 100 levels through main scene, tools, purchase, rewards, restart. Bot moves: ",moves)
	passed = true
	app.audio.soundtrack(false,false)
	app.free()
	# Даже при ускорении игровой сцены плееры освобождаются в реальном времени.
	for n in 24:
		OS.delay_msec(15)
		await process_frame
	quit()
