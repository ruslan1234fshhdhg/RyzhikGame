extends SceneTree

var app
var elapsed = []
var captured = {}

func _initialize():
	call_deferred("run")

func capture(title):
	if captured.has(title) or DisplayServer.get_name()=="headless":
		return
	captured[title] = true
	await RenderingServer.frame_post_draw
	var img = root.get_texture().get_image()
	assert(img.save_png("res://builds/v6-"+title+".png")==OK)

func run():
	app = load("res://scenes/main.tscn").instantiate()
	app.no_save = true
	root.add_child(app)
	app.p.name = "Рыжик"
	for id in [1,2,3]:
		app.map_screen()
		app.begin(id,555)
		var data = app.game.LevelData.read(app.game.Campaign.AUTHOR_FILES[id])
		assert(app.p.round.v6)
		var b = app.board
		for frame in 12:
			await process_frame
		var stage = 0
		for path in data.solutions[0]:
			if not app.p.round:
				break
			var before = app.p.round.duplicate(true)
			var preview = app.game.turn(before,path,"",false)
			b.press(b.point(path[0]),0)
			for i in path.slice(1):
				b.slide(b.point(i),0)
			assert(b.path==path and app.p.round==before)
			assert(b.feedback.preview.value==preview.points)
			if not stage:
				await capture("select-"+str(id))
				b.slide(b.point(path[-2]),0)
				assert(b.path==path.slice(0,-1))
				b.slide(b.point(path[-1]),0)
				assert(b.path==path and b.feedback.preview.value==preview.points and app.p.round==before)
			if preview.win:
				assert(b.feedback.preview.stars==app.game.stars(preview.g))
				await capture("forecast")
			b.release(b.point(path[-1]),0)
			assert(app.locked and b.result.points==preview.points)
			var last_score = 0
			var frames = 0
			while app.locked:
				frames += 1
				assert(frames<300)
				if b.wave_index==1 and b.time-b.wave_times[b.result.events[1].visual]>0.10:
					await capture("wave-"+str(id))
				if b.wave_index==0 and b.time-b.wave_times[b.result.events[0].visual]>0.08 and id==2:
					await capture("mega")
				if b.bonus_count>0:
					assert(int(app.score_label.text)>=last_score)
					last_score = int(app.score_label.text)
					if b.bonus_count==4:
						await capture("bouquet")
					if id==3:
						var score = app.p.result.score
						app.skip_button.pressed.emit()
						assert(b.skip_requested and app.p.result.score==score)
				var ts = Time.get_ticks_usec()
				await process_frame
				elapsed.append(Time.get_ticks_usec()-ts)
			stage += 1
		assert(app.popup.kind=="win" and app.p.result.s==3)
		assert(app.p.result.score==[12318,13804,14826][id-1])
		assert(int(app.score_label.text)==app.p.result.score)
		assert(app.p.journal.score==app.p.result.score)
		for n in 35:
			await process_frame
		await capture("win-"+str(id))
		print("PASS V6 scene ",id," score ",app.p.result.score)
	var snapshot = app.p.duplicate(true)
	app.developer()
	for frame in 12:
		await process_frame
	await capture("debug")
	app.popup.toggle_version()
	assert(not app.p.round.has("v6") and app.p.round.id==3)
	var seed_before = app.p.round.seed
	var tiles = app.p.round.tiles.duplicate(true)
	app.developer()
	app.popup.toggle_version()
	assert(app.p.round.v6 and app.p.round.tiles==tiles and seed_before==app.p.round.seed)
	app.game.profile_name = "FULL"
	app.game.modifiers.cat = true
	app.developer()
	app.popup.pure_start()
	assert(not app.game.enabled("cat") and app.p.round.charge==0 and app.p.round.tiles==tiles)
	app.leave_test()
	assert(app.p.stars==snapshot.stars and app.p.journal==snapshot.journal and app.p.coins==snapshot.coins)
	# Пятый путь первого заказа пересекает третий порог только в финале.
	var archive = app.game.LevelData.read("res://docs/v5/winning-v5.json")
	app.map_screen()
	app.begin(1,555)
	var lit = {}
	for path in archive[1][4].route:
		app.commit(path)
		while app.locked:
			if app.board.bonus_count:
				var count = app.star_icons.filter(func(s):return s.modulate==Color.WHITE).size()
				assert(count==app.game.stars(app.p.last,int(app.score_label.text)))
				if not lit.has(count):
					lit[count] = true
					await capture("stars-"+str(count))
			await process_frame
	assert(lit.has(2) and lit.has(3) and app.p.result.score==10386)
	print("PASS V6 progressive 2 to 3 stars")
	app.audio.soundtrack(false,false)
	app.free()
	for n in 24:
		OS.delay_msec(15)
		await process_frame
	elapsed.sort()
	print("V6 PC frame intervals us (fixed 30) ",elapsed.size()," p50 ",elapsed[int(elapsed.size()*0.5)]," p95 ",elapsed[int(elapsed.size()*0.95)])
	print("PASS V6 switch, skip and scenes")
	quit()
