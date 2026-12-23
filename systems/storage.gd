extends RefCounted

var file = "user://profile.dat"
var recovered = false
var failed = false

# Сохраняем числовые ключи клеток без преобразования в строки.
func read_one(path):
	if not FileAccess.file_exists(path):
		return null
	var f = FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length() < 36 or f.get_length() > 16777216:
		return null
	var expected = f.get_buffer(32)
	var body = f.get_buffer(f.get_length()-32)
	if digest(body) != expected:
		return null
	var p = bytes_to_var(body)
	if not p is Dictionary or p.get("version") != 3 or not p.get("stock") is Array or p.stock.size() != 4:
		return null
	return p

func digest(bytes):
	var ctx = HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish()

func restore(profile):
	for path in [file,file+".tmp",file+".bak"]:
		var data = read_one(path)
		if data:
			profile.p.merge(data,true)
			recovered = path != file
			return true
	failed = FileAccess.file_exists(file) or FileAccess.file_exists(file+".bak")
	return false

func save(profile):
	if profile.sandbox:
		return true
	var body = var_to_bytes(profile.p)
	var tmp = file + ".tmp"
	var f = FileAccess.open(tmp,FileAccess.WRITE)
	if not f:
		return false
	f.store_buffer(digest(body))
	f.store_buffer(body)
	f.close()
	if not read_one(tmp):
		return false
	var base = ProjectSettings.globalize_path(file)
	if DirAccess.rename_absolute(base+".tmp",base) != OK:
		return false
	# Резерв содержит уже выданные награды, как и основной файл.
	if DirAccess.copy_absolute(base,base+".bak.tmp") != OK:
		return false
	return DirAccess.rename_absolute(base+".bak.tmp",base+".bak") == OK
