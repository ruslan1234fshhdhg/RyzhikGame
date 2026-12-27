@tool
extends Node

# Сцена для инспектора редактора. Прогон выполняется в отдельном процессе.
@export_range(1,100) var level = 1
@export_range(1,1000) var games = 1000
@export_enum("Цель","Очки") var strategy = 0
@export_tool_button("Проверить уровень") var simulate = run_check
var pid = -1

func run_check():
	if not Engine.is_editor_hint():
		return
	if pid>0 and OS.is_process_running(pid):
		print("Идёт предыдущая проверка")
		return
	var root = ProjectSettings.globalize_path("res://")
	var folder = root.path_join("builds")
	DirAccess.make_dir_recursive_absolute(folder)
	var log_path = folder.path_join("level-%03d.log" % level)
	var args = PackedStringArray(["--headless","--path",root,"--log-file",log_path,
		"--quit-after","4","--script","tests/calibrate.gd","--",str(games),str(level),
		"1",str(level),"41000021","score" if strategy==1 else "goal"])
	pid = OS.create_process(OS.get_executable_path(),args,false)
	if pid<0:
		push_error("Не удалось запустить проверку")
	else:
		print("Проверка заказа №%d. Итоги в файле %s" % [level,log_path])
