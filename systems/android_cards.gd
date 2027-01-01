extends RefCounted

# На Android 10+ публикуем копию созданной пользователем открытки в Pictures.
# Приложение-получатель выбирает сам игрок в системном окне.
static func supported():
	if not OS.has_feature("android") or not Engine.has_singleton("AndroidRuntime"):
		return false
	var version = JavaClassWrapper.wrap("android.os.Build$VERSION")
	return version != null and version.SDK_INT >= 29

static func publish(local_path, share, journal=false):
	if not supported():
		return false
	var runtime = Engine.get_singleton("AndroidRuntime")
	var activity = runtime.getActivity()
	var resolver = activity.getContentResolver()
	var images = JavaClassWrapper.wrap("android.provider.MediaStore$Downloads" if journal else "android.provider.MediaStore$Images$Media")
	var mime = "application/json" if journal else "image/png"
	var values_class = JavaClassWrapper.wrap("android.content.ContentValues")
	var values = values_class.ContentValues()
	values.put("_display_name",local_path.get_file())
	values.put("mime_type",mime)
	values.put("relative_path","Download/Ryzhik" if journal else "Pictures/Ryzhik")
	values.put("is_pending","1")
	var uri = resolver.insert(images.EXTERNAL_CONTENT_URI,values)
	if not uri:
		return false
	var stream = resolver.openOutputStream(uri)
	if not stream:
		resolver.delete(uri,"",PackedStringArray())
		return false
	var files = JavaClassWrapper.wrap("java.nio.file.Files")
	var file_class = JavaClassWrapper.wrap("java.io.File")
	var source = file_class.File(ProjectSettings.globalize_path(local_path))
	var count = files.copy(source.toPath(),stream)
	stream.close()
	if count != source.length():
		resolver.delete(uri,"",PackedStringArray())
		return false
	values.clear()
	values.put("is_pending","0")
	if resolver.update(uri,values,"",PackedStringArray()) < 1:
		resolver.delete(uri,"",PackedStringArray())
		return false
	if share:
		var intent_class = JavaClassWrapper.wrap("android.content.Intent")
		var intent = intent_class.Intent()
		intent.setAction(intent_class.ACTION_SEND)
		intent.setType(mime)
		intent.putExtra(intent_class.EXTRA_STREAM,uri)
		intent.addFlags(intent_class.FLAG_GRANT_READ_URI_PERMISSION)
		activity.startActivity(intent_class.createChooser(intent,"Отправить журнал" if journal else "Отправить открытку"))
	return true
