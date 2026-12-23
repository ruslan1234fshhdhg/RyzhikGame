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
	app.begin(1,111)
	await capture("board")
	app.adopt()
	await capture("adopt")
	app.profile.test_profile()
	app.home()
	await capture("home")
	app.map_screen()
	await capture("map")
	app.test_level(20)
	await capture("level20")
	for key in ["mission","pause","settings","help","report","developer","level","tool","feed","decor","market","events","lives","card"]:
		app.dialog(key,3 if key in ["level","tool"] else null)
		if key == "card":
			app.popup.recipient.text = "Любимой маме"
			app.popup.change_card(5)
			app.popup.save_card()
		await capture(key)
	app.dialog("developer")
	app.popup.force_result(false)
	await capture("lost")
	app.dialog("developer")
	app.popup.force_result(true)
	await capture("win")
	quit()
