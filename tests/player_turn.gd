extends SceneTree

const Game = preload("res://systems/game.gd")
const ENERGY = ["287432","1496111","226713","2317621","525931","3511544","616445"]
const COLORS = ["yttbyt","ytbtbyb","ybbbbb","ybtbbby","ttytby","ttttttt","tytbyt"]
const A = [12,22,23,33,34,44,35,25,24,14]
const B = [12,22,23,33,34,44,35,25,24,14,3]

static func field(game,state=0):
	var g = game.deal(2,0,0)
	g.seed = state
	g.score = 3330
	g.moves = 1
	g.turn = g.limit-1
	for i in game.geo(g).ids:
		var col = int(i/10.0)
		g.tiles[i] = {"c":COLORS[col][i%10],"s":int(ENERGY[col][i%10])}
	return g

static func describe(game,g,path):
	var r = game.turn(g,path)
	var lines = ["Путь %s" % str(path)]
	lines.append("S=%d, раскрытий %d, волн %d, очки %d + %d = %d, итог %d, победа %s" % [
		r.force,r.blooms,r.depth,r.link_points,r.bloom_points,r.points,r.g.score,r.win])
	for phase in ["gravity","board"]:
		lines.append("После падения" if phase=="gravity" else "После заполнения")
		for col in game.geo(g).cols:
			var cells = []
			for i in col:
				var f = r.pre[phase].tiles.get(i)
				cells.append("%s=%s" % [i,f.c+str(f.s) if f else "–"])
			lines.append(" ".join(cells))
	for event in r.events:
		var growth = []
		for change in event.energy:
			growth.append("%d(%d+%d→%d)" % [change.cell,change.from,change.to-change.from,change.to])
		lines.append("Волна %d, источники %s, раскрытий %d, очки +%d" % [event.index,event.sources,event.sources.size(),event.points])
		lines.append(" ".join(growth))
	return "\n".join(lines)

func _initialize():
	var game = Game.new()
	game.rules_v3 = true
	var g = field(game)
	assert(game.profile_name=="PURE_GAMEPLAY" and game.spec(g).shape=="6767676" and game.left(g)==7170)
	var report = ["# Последний ход заказа 2","", "Контрольное состояние RNG = 0. Прочерк означает пустую клетку. В скобках указана энергия до и после передачи.", ""]
	for path in [A,B]:
		var trace = describe(game,g,path)
		print(trace)
		report.append("~~~text\n"+trace+"\n~~~\n")
	var file = FileAccess.open("res://builds/player-turn.md",FileAccess.WRITE)
	file.store_string("\n".join(report))
	file.close()
	var counts = {}
	for state in 128:
		g.seed = (state*2654435761)&0xffffffff
		var snapshot = g.duplicate(true)
		var a = game.turn(g,A,"",false)
		var b = game.turn(g,B,"",false)
		assert(g==snapshot)
		assert([a.force,a.blooms,a.depth,a.points,a.g.score,a.win]==[45,43,18,13780,17110,true])
		assert([b.force,b.blooms,b.depth,b.points,b.g.score,b.win]==[49,12,5,2350,5680,false])
		for i in [25,33,34]:
			assert(i in a.events[4].sources and i not in b.events[4].sources)
			var stopped = b.events[3].energy.filter(func(e): return e.cell==i)[0].to
			assert(stopped=={25:8,33:8,34:9}[i])
			assert(a.events[3].energy.filter(func(e): return e.cell==i)[0].to==stopped+3)
		var pair = str([a.blooms,a.depth,b.blooms,b.depth])
		counts[pair] = counts.get(pair,0)+1
	print("PASS player turn ",counts)
	quit()
