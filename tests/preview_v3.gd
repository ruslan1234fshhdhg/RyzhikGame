extends SceneTree

const PlayerTurn = preload("res://tests/player_turn.gd")

func _initialize():
	call_deferred("run")

func capture(app,title):
	await process_frame
	assert(app.note.get_line_count()==2,app.note.text)
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://builds/forecast-"+title+".png")

func run():
	var app = load("res://scenes/main.tscn").instantiate()
	app.no_save = true
	root.add_child(app)
	app.developer()
	app.game.rules_v3 = true
	app.playback = 3
	app.p.round = PlayerTurn.field(app.game)
	app.play()
	var before = app.p.round.duplicate(true)
	var board = app.board
	var a = app.game.turn(before,PlayerTurn.A)
	var b = app.game.turn(before,PlayerTurn.B)
	board.press(board.point(12),0)
	for cell in PlayerTurn.A.slice(1):
		board.slide(board.point(cell),0)
	assert(board.path==PlayerTurn.A and app.power_label.text=="Сила 45")
	assert("Победа!" in app.note.text and "43" in app.note.text and "+13780" in app.note.text and "17110 / 10500" in app.note.text)
	assert(not app.forecast_back.visible)
	for i in [21,30,31]:
		assert(board.forecast[i]=="bloom")
	await capture(app,"a")
	board.slide(board.point(3),0)
	assert(board.path==PlayerTurn.B and app.power_label.text=="Сила 49")
	assert(app.forecast_back.visible and "Была победа" in app.note.text)
	assert("12" in app.note.text and "+2350" in app.note.text and "5680 / 10500" in app.note.text)
	for i in [21,30,31]:
		assert(board.forecast[i]=="energy")
	await capture(app,"b")
	board.slide(board.point(14),0)
	assert(board.path==PlayerTurn.A and not board.lost_win and not app.forecast_back.visible)
	assert(before==app.p.round and before.seed==board.g.seed)
	assert(app.game.turn(before,PlayerTurn.B,"",false).g==b.g)
	board.release(board.point(14),0)
	assert(board.forecast.is_empty() and app.profile.last_report.after==a.g)
	while app.locked:
		await process_frame
	assert(app.p.result.score==17110)
	app.audio.soundtrack(false,false)
	app.free()
	for n in 24:
		OS.delay_msec(15)
		await process_frame
	print("PASS drag A B A, RNG, commit")
	quit()
