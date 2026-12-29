extends RefCounted

# Поиск в глубину ограничен числом посещений, а не временем устройства.
# Сначала короткий список по силе и соседям, затем настоящий расчёт хода.
const BUDGET = 3200
const FINALISTS = 18
var game
var board
var layout
var ranked = {}
var seen = 0

func pick(engine,g):
	game = engine
	board = g
	layout = game.geo(g)
	var moves = [game.hint(g)]
	for i in layout.ids:
		if game.star_at(g,i) and game.selectable(g,i):
			moves.append([i])
		var color = game.color(g,i)
		if color and game.selectable(g,i):
			visit([i],color,g.tiles[i].s,0)
	var options = ranked.values()
	options.sort_custom(func(a,b): return a[0]>b[0])
	for candidate in options.slice(0,FINALISTS):
		moves.append(candidate[1])
	var best = -1
	var choice = []
	var solved = false
	for path in moves:
		var result = game.turn(g,path)
		if not result or (solved and not result.win):
			continue
		var points = game.final_score(result.g)-g.score if result.win else result.points
		if (result.win and not solved) or points>best:
			solved = result.win
			best = points
			choice = path
	return choice

func visit(path,c,strength,rainbows):
	if seen>=BUDGET:
		return
	seen += 1
	var cell = path[-1]
	rainbows += int(game.star_at(board,cell))
	if path.size()>=game.balance(board).min_chain:
		var estimate = game.link_score(path.size(),strength,game.balance(board))+500*rainbows
		if strength>=game.balance(board).bloom or rainbows:
			for i in layout.near[cell]:
				if not i in path and board.tiles.get(i,{}).get("s",0)>=game.ripe(board):
					estimate += 240
		if strength>=game.balance(board).mega:
			estimate += 650
		if cell in board.block and board.block[cell].hp<=strength:
			estimate += 700
		if not ranked.has(cell) or estimate>ranked[cell][0]:
			ranked[cell] = [estimate,path.duplicate()]
	if cell in board.block or path.size()>=20:
		return
	for i in layout.near[cell]:
		if not i in path and game.selectable(board,i) and game.target_color(board,i)==c:
			path.append(i)
			visit(path,c,strength+board.tiles.get(i,{}).get("s",0),rainbows)
			path.pop_back()
