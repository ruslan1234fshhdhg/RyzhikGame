extends SceneTree
var app

func _initialize():
	call_deferred("run")

func capture(key):
	await create_timer(0.48).timeout
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	print(key," ",image.get_size()," ",image.save_png("res://builds/"+key+".png"))

func run():
	app = load("res://scenes/main.tscn").instantiate()
	app.no_save = true
	root.add_child(app)
	await capture("intro")
	await create_timer(10.4).timeout
	await capture("story")
	app.begin(1,111)
	await capture("board")
	app.board.press(app.board.point(11),0)
	for i in [21,32,41,51]:
		app.board.slide(app.board.point(i),0)
	await capture("select")
	app.board.release(app.board.point(51),0)
	await capture("bloom")
	await create_timer(0.52).timeout
	await capture("bonus")
	while app.locked:
		await process_frame
	app.adopt()
	await capture("adopt")
	var input = app.screen.find_children("*","LineEdit",true,false)[0]
	input.grab_focus()
	var keys = app.screen.get_children().filter(func(n): return n is Control and n.position.y==710)[0]
	app.name_pad(input,keys)
	await capture("namefield")
	input.release_focus()
	app.profile.test_profile()
	app.home()
	await capture("home")
	app.p.meals = 60
	app.p.fed = app.profile.now()
	app.p.worn = {"hat":"crown","neck":"scarf","toy":"mouse","coat":"moon"}
	app.home()
	await capture("grown")
	app.p.worn = {"hat":"cap","neck":"bowtie"}
	app.home()
	await capture("cap")
	app.map_screen()
	await capture("map")
	app.dialog("level",5)
	await capture("hard")
	app.p.losses[11] = 3
	app.dialog("level",11)
	await capture("rescue")
	app.p.losses.clear()
	app.p.streak = 3
	app.p.worn = {"hat":"beehat","face":"specs","neck":"scarf"}
	app.home()
	await capture("costume")
	app.map_screen()
	for key in ["diary","parcel","bank"]:
		app.dialog(key)
		await capture(key)
	app.dialog("level",20)
	await capture("guest")
	app.popup.toggle_start(0)
	await capture("charged")
	app.test_level(10)
	await capture("rose")
	app.test_level(15)
	await capture("mega")
	for id in [7,11,28,53,76,100]:
		app.test_level(id)
		await capture("level"+str(id))
	app.test_level(20)
	await capture("level20")
	for key in ["mission","pause","settings","help","report","developer","level","tool","feed","wardrobe","decor","market","events","lives","card"]:
		app.dialog(key,3 if key in ["level","tool"] else null)
		if key == "card":
			app.popup.recipient.text = "Любимой маме"
			app.popup.change_card(5)
			app.popup.save_card()
		await capture(key)
	app.profile.infinite_lives = false
	app.dialog("developer")
	app.popup.force_result(false)
	await capture("lost")
	app.dialog("developer")
	app.popup.force_result(true)
	await capture("win")
	app.dialog("statistics")
	await capture("stats")
	app.p.stars[2] = 1
	app.dialog("level",2)
	await capture("record")
	app.test_level(2,741)
	app.dialog("mission")
	app.popup.score_reveal()
	await capture("score_hint")
	app.test_level(2,742)
	app.p.round.score = app.game.spec(app.p.round).target-1
	app.p.round.moves = 5
	app.play()
	app.commit(app.p.round.record_path)
	while app.locked and app.board.bonus_count==0:
		await process_frame
	await capture("bees")
	while app.locked:
		await process_frame
	assert(app.p.result.score==int(app.score_label.text))
	await capture("bee_win")
	app.p.stars = {}
	for i in 100:
		app.p.stars[i+1] = 3
		if i in [24,49,74,99]:
			app.home()
			await capture("season"+str(i))
	app.map_screen()
	await capture("end")
	app.audio.soundtrack(false,false)
	app.free()
	# Даже при ускорении игровой сцены плееры освобождаются в реальном времени.
	for n in 24:
		OS.delay_msec(15)
		await process_frame
	quit()
