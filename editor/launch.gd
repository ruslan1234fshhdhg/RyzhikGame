extends SceneTree

func _initialize():
	call_deferred("run")

func run():
	if not OS.is_debug_build() or not OS.has_feature("pc"):
		quit(1)
		return
	root.content_scale_size = Vector2i(1280,820)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.title = "Рыжик · Мастерская уровней"
	var editor = preload("res://editor/level_editor.gd").new()
	root.add_child(editor)
	editor.closed.connect(quit)
