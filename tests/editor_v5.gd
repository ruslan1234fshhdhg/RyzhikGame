extends "res://editor/launch.gd"

func capture(name):
	for k in 6:
		await process_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://builds/v5-"+name+".png")

func point(studio,i,kind):
	var event = InputEventMouseMotion.new() if kind=="slide" else InputEventMouseButton.new()
	if kind!="slide":
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = kind=="press"
	else:
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = studio.board.get_global_transform()*studio.board.point(i)
	event.global_position = event.position
	root.push_input(event,true)

func run():
	super.run()
	var studio = root.get_child(-1)
	var doc = studio.doc
	await capture("editor")
	studio.clone_level()
	assert(doc.data.id>100)
	studio.choose_color("b")
	studio.choose_power(9)
	point(studio,0,"press")
	assert(doc.state.tiles[0]=={"c":"b","s":9})
	studio.undo(false)
	assert(doc.state.tiles[0].s==3)
	studio.undo(true)
	assert(doc.state.tiles[0].s==9)
	studio.brush.select(3)
	point(studio,0,"press")
	assert(doc.state.ice[0]==2)
	studio.brush.select(2)
	point(studio,1,"press")
	assert(not studio.board.geo.pos.has(1))
	assert(doc.paint_cell(1,"flower","t",8,1))
	studio.refresh()
	assert(studio.board.geo.pos.has(1))
	studio.input.shape.text = "45676"
	studio.input.refill.text = "y7b4"
	studio.input.refill_seed.text = "0"
	assert(studio.apply_fields() and not studio.board.geo.pos.has(51))
	assert(not doc.data.tutorial and doc.state.seed==0)
	var path = doc.Data.DIRECTORY+"test-%d.json"%Time.get_ticks_usec()
	studio.store_level(path)
	var saved = doc.data.duplicate(true)
	studio.select_level(2)
	studio.load_level(path)
	assert(doc.data==saved)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for id in [1,2,3]:
		studio.select_level(id-1)
		var d = doc.data.duplicate(true)
		studio.enter_test()
		assert(doc.testing and doc.data==d)
		var before = doc.state.duplicate(true)
		point(studio,d.tutorial[0],"press")
		for i in d.tutorial.slice(1):
			point(studio,i,"slide")
		assert(studio.board.path==d.tutorial)
		point(studio,d.tutorial[-1],"release")
		assert(doc.result and doc.result.points==[590,2722,1348][id-1])
		for n in doc.result.depth:
			studio.step(-1)
			assert(studio.board.g.tiles==doc.result.events[doc.wave].board.tiles)
		if id==1:
			studio.step(1)
			await capture("wave")
			studio.step(-1)
		studio.step(-1)
		assert(studio.board.g.tiles==doc.result.pre.board.tiles)
		studio.final_frame()
		studio.return_move()
		assert(doc.state==before)
		for p in d.solutions[0]:
			studio.play_path(p)
		assert("Звёзд 3" in studio.metrics.text)
		studio.restart()
		assert(doc.state==before)
		studio.leave_test()
		assert(not doc.testing and doc.data==d)
	print("PASS editor V5")
	quit()
