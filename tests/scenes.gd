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

func run():
	create_timer(180).timeout.connect(func(): quit(1))
	app = load("res://scenes/main.tscn").instantiate()
	app.no_save = true
	app.storage.file = "res://builds/scenes.dat"
	root.add_child(app)
	app.no_save = false
	await process_frame
	assert(app.view == "intro")
	click(app.screen.get_global_transform()*Vector2(540,app.h-188))
	await process_frame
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
	assert(app.p.round.moves == 6)
	mouse(at(11),"down")
	mouse(at(21),"move")
	mouse(at(32),"move")
	mouse(app.board.get_global_transform()*Vector2(-100,0),"up")
	assert(app.p.round.moves == 6)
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
	assert(app.view == "adopt")
	click(app.screen.get_global_transform()*Vector2(540,app.h-256))
	await process_frame
	assert(app.view == "home" and app.p.name == "Рыжик")
	app.dialog("feed")
	app.popup.meal(true)
	assert(app.p.bond == 3)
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
	assert(app.popup.kind == "mission")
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
	app.select_tool(0)
	mouse(at(2),"down")
	mouse(at(2),"up")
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
	for id in range(2,21):
		if id > 2:
			app.begin(id,1000+id)
		if is_instance_valid(app.popup):
			app.dismiss()
		for n in app.game.LEVELS[id-1].moves:
			if not app.p.round:
				break
			var path = app.game.hint(app.p.round)
			app.commit(path)
			assert(app.locked)
			app.commit(path)
			moves += 1
			await wait_move()
		assert(app.popup.kind == "win" and app.p.result.id == id)
		var coins = app.p.coins
		app.dialog("ad","double")
		app.popup.finish_ad(true)
		assert(app.p.coins == coins + app.p.result.coins)
		app.home()
		print("PASS scene ",id)
	assert(app.p.stars.size() == 20 and app.p.stock == [3,3,3,3])
	app.dialog("market")
	app.popup.purchase_tool(0)
	assert(app.p.stock[0] == 4)
	var gems = app.p.gems
	app.dialog("payment",0)
	app.popup.finish_payment(true)
	assert(app.p.gems == gems+10)
	app.begin(19)
	app.p.round.moves = 0
	app.play()
	app.popup.extra()
	assert(app.p.round.moves == 5 and app.p.gems == gems+1)
	app.p.round.moves = 0
	app.play()
	app.popup.abandon()
	assert(app.p.lives == 4)
	app.dialog("ad","life")
	app.popup.finish_ad(true)
	assert(app.p.lives == 5)
	var expected = app.p.duplicate(true)
	app.free()
	app = load("res://scenes/main.tscn").instantiate()
	app.storage.file = "res://builds/scenes.dat"
	root.add_child(app)
	assert(app.p == expected and app.view == "home")
	app.dialog("level",1)
	app.begin(1,1001,true)
	assert(app.p.round.master)
	app.dialog("settings")
	app.popup.preference("marks")
	assert(app.board.marks)
	app.popup.preference("auto_hint")
	assert(not app.board.assisted)
	app.popup.preference("calm")
	assert(app.board.relaxed)
	app.dismiss()
	for n in 4:
		if app.p.round:
			app.commit(app.game.hint(app.p.round))
			await wait_move()
	assert(app.popup.kind=="win" and app.p.result.master and app.p.medals.has(1))
	assert(app.score_label.text==str(app.p.result.score))
	app.dialog("friends")
	app.popup.recipient.text = app.profile.challenge_code()
	app.popup.accept_challenge()
	assert(app.p.round.master and app.p.round.rival>0)
	app.begin(3)
	assert(app.popup.kind=="replace")
	app.retry(3,false)
	assert(app.p.round.id==3 and not app.p.round.get("master",false))
	print("PASS master win, score, settings, challenge and replacement")
	print("PASS all 20 levels through main scene, tools, purchase, rewards, restart. Bot moves: ",moves)
	passed = true
	quit()
