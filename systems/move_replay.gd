extends RefCounted

const FILE = "user://gameplay_move.json"
const VERSION = 2

static func report(game,before,path,tool,r):
	var selected = []
	for i in path:
		selected.append({"cell":i,"col":int(i/10.0),"row":i%10,"energy":before.tiles.get(i,{}).get("s",0)})
	var data = {"version":VERSION,"level":before.id,"seed":before.origin,"profile":game.profile_name,
		"modifiers":game.modifiers,"balance":game.balance(before),"rng_before":before.seed,
		"before":before,"path":path,"selected":selected,"tip":path[-1],"tool":tool,
		"type":"mega" if r.mega else ("normal" if r.blooms else "none"),
		"after":r.g,"rng_after":r.g.seed}
	for key in ["force","pre","events","energy","damage","transmitted","blooms","final","points",
			"link_points","bloom_points","cat_hits","new_stars","shuffled","win"]:
		data[key] = r[key]
	return data.duplicate(true)

static func save(data,file=FILE):
	if not OS.is_debug_build() or not data:
		return false
	var out = FileAccess.open(file,FileAccess.WRITE)
	if not out:
		return false
	out.store_string(JSON.stringify(data,"  ",true,true))
	out.close()
	return true

# В JSON числовые ключи словарей становятся строками, числа читаются как float.
static func restore(value):
	if value is Dictionary:
		var result = {}
		for key in value:
			result[int(key) if str(key).is_valid_int() else key] = restore(value[key])
		return result
	if value is Array:
		return value.map(restore)
	if value is float and value==floor(value):
		return int(value)
	return value

static func replay(file=FILE):
	if not OS.is_debug_build() or not FileAccess.file_exists(file):
		return {}
	var raw = JSON.parse_string(FileAccess.get_file_as_string(file))
	if not raw is Dictionary or raw.get("version")!=VERSION:
		return {}
	var data = restore(raw)
	for key in ["level","profile","modifiers","balance","before","path","tool","after"]:
		if key not in data:
			return {}
	if data.before.has("luck"):
		data.before.luck = float(data.before.luck)
	var game = load("res://systems/game.gd").new()
	if not data.level is int or data.level<1 or data.level>game.LEVELS.size() or data.before.get("id")!=data.level:
		return {}
	game.profile_name = data.profile
	game.modifiers = data.modifiers
	game.configs[data.level] = data.balance
	var r = game.turn(data.before,data.path,data.tool)
	if not r:
		return {}
	var computed = report(game,data.before,data.path,data.tool,r)
	if restore(computed)!=restore(data):
		return {}
	return {"game":game,"before":data.before,"path":data.path,"tool":data.tool,"result":r}
