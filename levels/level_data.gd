extends RefCounted

# JSON schema 1. В столбцах ".." оставляет свободную клетку генератору.
const MODES = ["AUTHORED","HYBRID","PROCEDURAL"]
const GOALS = ["t","y","b","p","score","blooms","ice","weed","snow","pots","crates","leaves","buds","drop"]
const HARD = ["snow","pots","crates","leaves","buds","parcel"]
const DIRECTORY = "user://levels/"
const PALETTE = ["t","y","b","p"]

static func read(path):
	if not FileAccess.file_exists(path):
		return {}
	var json = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path))!=OK or not json.data is Dictionary:
		return {}
	return preload("res://systems/move_replay.gd").restore(json.data)

static func save(path,d):
	if not path.begins_with("user://") or ".." in path or validate(d):
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f = FileAccess.open(path,FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(d,"  ")+"\n")
	f.close()
	return read(path)==d

static func in_shape(d,i):
	return i is int and i>=0 and i<10*d.shape.length() and i%10<int(d.shape[int(i/10.0)])

static func token(d,i):
	return d.columns[int(i/10.0)].substr(2*(i%10),2)

static func flower(pair):
	return {"c":pair[0],"s":int(pair[1])}

static func valid_pair(pair):
	return pair.length()==2 and pair[0] in PALETTE and pair[1] in "123456789"

static func validate(d):
	if not d is Dictionary or d.get("schema")!=1:
		return "Нужна схема 1"
	for key in ["generation","shape","title","mode","refill"]:
		if not d.get(key) is String:
			return "Не задано поле "+key
	for key in ["id","moves","target","refill_seed"]:
		if not d.get(key) is int or d[key]<int(key!="refill_seed") or d[key]>4294967295:
			return "Проверьте "+key
	if d.id in range(4,101) or not d.title.strip_edges() or d.generation not in MODES or d.mode not in GOALS:
		return "Проверьте номер, название, режим и цель"
	if not d.get("thresholds") is Array or d.thresholds.size()!=3:
		return "Нужны три порога"
	var prev = 0
	for n in d.thresholds:
		if not n is int or n<=prev:
			return "Пороги должны возрастать"
		prev = n
	if not d.get("columns") is Array or not d.get("holes") is Array or not d.get("obstacles") is Dictionary:
		return "Проверьте столбцы, пропуски и преграды"
	if d.shape.length()<1 or d.shape.length()>7 or d.columns.size()!=d.shape.length():
		return "Форма должна содержать от 1 до 7 столбцов"
	for c in d.shape.length():
		if d.shape[c] not in "123456789" or not d.columns[c] is String or d.columns[c].length()!=2*int(d.shape[c]):
			return "Неверная высота столбца "+str(c)
	for i in d.holes:
		if not in_shape(d,i) or d.holes.count(i)!=1:
			return "Неверный пропуск "+str(i)
	for i in d.obstacles:
		var b = d.obstacles[i]
		if not in_shape(d,i) or i in d.holes or not b is Dictionary or b.get("kind") not in HARD+["ice","weed"]:
			return "Неверная преграда "+str(i)
		if not b.get("hp") is int or b.hp<1 or b.hp>99 or (b.kind in ["weed","parcel"] and b.hp!=1):
			return "Неверная прочность "+str(i)
		if b.kind=="buds" and b.get("c") not in PALETTE:
			return "Для бутона нужен цвет"
	var active = 0
	for c in d.shape.length():
		for r in int(d.shape[c]):
			var i = c*10+r
			var pair = token(d,i)
			if not valid_pair(pair) and pair!="..":
				return "Неверный цвет или сила в "+str(i)
			if i in d.holes or d.obstacles.get(i,{}).get("kind","") in HARD:
				continue
			active += 1
			if d.generation=="AUTHORED" and pair=="..":
				return "Не задан цветок "+str(i)
	if active<3:
		return "Нужно хотя бы три цветка"
	for i in range(0,d.refill.length(),2):
		if not valid_pair(d.refill.substr(i,2)):
			return "Пополнение задаётся парами, например t2y7b4"
	if not d.get("generator",{}) is Dictionary:
		return "Неверные настройки генератора"
	for key in d.get("generator",{}):
		var value = d.generator[key]
		if key=="initial_colors" and value is Dictionary:
			var total = 0
			for c in value:
				if c not in PALETTE or not value[c] is int or value[c]<0 or value[c]>1000:
					return "Проверьте веса цветов"
			for c in ["t","y","b"]:
				total += value.get(c,100)
			if total:
				continue
		if key=="initial_weights" and value is Array and value.size()==3 and value.all(func(n): return n is int and n>=0 and n<=1000) and value.max()>0:
			continue
		return "Неверная настройка "+str(key)
	if not d.get("solutions",[]) is Array:
		return "Решения должны быть массивом"
	for route in d.get("solutions",[])+[[d.get("tutorial",[])]]:
		if not route is Array:
			return "Неверное решение"
		for path in route:
			if not path is Array:
				return "Неверный путь"
			for i in path:
				if not in_shape(d,i) or i in d.holes:
					return "Путь вне поля"
	return ""

# Адаптер к обычной спецификации кампании, без отдельной логики ходов.
static func compile_level(d):
	var level = {"id":d.id,"title":d.title,"mode":d.mode,"target":d.target,"shape":d.shape,
		"moves":d.moves,"thresholds":d.thresholds,"holes":d.holes,"ice":[],"pots":[],"floor":0,
		"difficulty":0,"generation":d.generation,"fixed":{},"obstacles":d.obstacles,
		"tutorial":d.get("tutorial",[]),"refill_seed":d.refill_seed,"refill":d.refill,
		"balance":d.get("generator",{}).duplicate(true)}
	if d.id>100:
		level.balance.palette = ["t","y","b"]
	if d.generation!="PROCEDURAL":
		for c in d.shape.length():
			for r in int(d.shape[c]):
				var i = c*10+r
				var pair = token(d,i)
				if pair!=".." and i not in d.holes and d.obstacles.get(i,{}).get("kind","") not in HARD:
					level.fixed[i] = flower(pair)
	if d.mode in ["drop","ice","weed","buds"]:
		level.target = []
	for i in d.obstacles:
		var b = d.obstacles[i]
		if d.mode=="drop" and b.kind=="parcel":
			level.target.append(int(i/10.0))
		elif b.kind==d.mode and d.mode in ["ice","weed","buds"]:
			level.target.append([i,b.hp] if d.mode=="buds" else i)
	return level
