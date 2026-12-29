extends SceneTree

func _initialize():
	var args = OS.get_cmdline_user_args()
	var replay = preload("res://systems/move_replay.gd")
	var check = replay.replay(args[0] if args else replay.FILE)
	if not check:
		printerr("Файл не найден, повреждён или расчёт разошёлся")
		quit(1)
		return
	print("PASS replay ",check.before.id," seed ",check.before.origin," points ",check.result.points)
	quit()
