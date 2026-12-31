extends RefCounted

const Game = preload("res://systems/game.gd")
const Data = preload("res://levels/level_data.gd")
var game = Game.new()
var data = {}
var original = {}
var past = []
var future = []
var start = {}
var state = {}
var history = []
var result
var testing = false
var wave = -1
var error = ""

func open(d):
	error = Data.validate(d)
	if error:
		return false
	original = d.duplicate(true)
	past.clear()
	future.clear()
	apply(d)
	return true

func apply(d):
	data = d.duplicate(true)
	game.custom.clear()
	game.layouts.clear()
	game.configs.clear()
	error = game.install_level(data)
	if not error:
		start = game.start(data.id,1001)
		reset_test(false)

func update(d):
	error = Data.validate(d)
	if error:
		return false
	if d!=data:
		past.append(data)
		if past.size()>120:
			past.pop_front()
		future.clear()
		apply(d)
	return true

func undo(redo=false):
	var stack = future if redo else past
	if stack:
		var other = past if redo else future
		other.append(data)
		apply(stack.pop_back())

func clone_level():
	var d = data.duplicate(true)
	d.id = maxi(101,1+data.id)
	while FileAccess.file_exists(Data.DIRECTORY+"level_%d.json"%d.id):
		d.id += 1
	d.title += " · копия"
	return open(d)

func resize(d,shape):
	if not shape or shape.length()>7:
		return false
	for symbol in shape:
		if symbol not in "123456789":
			return false
	if d.shape==shape:
		return true
	d.shape = shape
	d.columns.resize(shape.length())
	for c in shape.length():
		var old = d.columns[c] if d.columns[c]!=null else ""
		d.columns[c] = (old+"t1".repeat(9)).left(int(shape[c])*2)
	d.holes = d.holes.filter(func(i): return Data.in_shape(d,i))
	for i in d.obstacles.keys():
		if not Data.in_shape(d,i):
			d.obstacles.erase(i)
	d.tutorial = []
	d.solutions = []
	return true

func paint_cell(i,brush,color_id,energy,hp):
	var d = data.duplicate(true)
	var c = int(i/10.0)
	var pos = 2*(i%10)
	var pair = Data.token(d,i)
	d.holes.erase(i)
	d.obstacles.erase(i)
	if brush=="hole":
		d.holes.append(i)
		d.holes.sort()
		if i in d.get("tutorial",[]):
			d.tutorial = []
	elif brush=="free":
		pair = ".."
		if d.generation=="AUTHORED":
			d.generation = "HYBRID"
	elif brush=="flower":
		pair = color_id+str(energy)
		if d.generation=="PROCEDURAL":
			d.generation = "HYBRID"
	else:
		var block = {"kind":brush,"hp":1 if brush in ["weed","parcel"] else hp}
		if brush=="buds":
			block.c = color_id
		d.obstacles[i] = block
	d.columns[c] = d.columns[c].left(pos)+pair+d.columns[c].substr(pos+2)
	if d!=data:
		d.solutions = []
	return update(d)

func reset_test(on):
	testing = on
	state = start.duplicate(true)
	history.clear()
	result = null
	wave = -1

func play(path):
	var r = game.turn(state,path)
	if not r:
		return false
	history.append(state)
	state = r.g
	result = r
	wave = r.depth
	return true

func revert():
	if history:
		state = history.pop_back()
		result = null
		wave = -1

func frame():
	if not result or wave>=result.depth:
		return state
	var g = state.duplicate()
	var snapshot = result.pre.board if wave<0 else result.events[wave].board
	g.merge(snapshot,true)
	return g
