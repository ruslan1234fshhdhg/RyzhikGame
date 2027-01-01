extends RefCounted

# Один сохранённый базовый ход раскрывает один цветок. Соседи,
# уже вошедшие в букет, повышают его цену. Повторных источников нет.
static func collect(game,g,animate=false):
	var budget = game.saved_moves(g)
	if not budget or game.left(g):
		return []
	var field = g.duplicate(true)
	var layout = game.geo(field)
	var pool = layout.ids.filter(func(i): return game.color(field,i)!="")
	# После полного очищения можно использовать пустоты. Продолжаем
	# обычную очередь на копии, без расхода потока партии.
	if pool.size()<budget:
		for i in layout.ids:
			if i not in field.tiles and i not in field.block:
				field.tiles[i] = game.flower(field)
				pool.append(i)
				if pool.size()>=budget:
					break
	var picked = {}
	var events = []
	var total = g.score
	for n in mini(budget,pool.size()):
		var best = -1
		var highest = -1
		var links = []
		for i in pool:
			var adjacent = []
			for j in layout.near[i]:
				if j in picked:
					adjacent.append(j)
			var value = 100+20*field.tiles[i].s+40*adjacent.size()
			if value>highest:
				best = i
				highest = value
				links = adjacent
		pool.erase(best)
		picked[best] = true
		total += highest
		var event = {"cell":best,"points":highest,"total":total,"links":links,
			"strength":field.tiles[best].s,"waves":[[best]],"depth":1}
		if animate:
			event.board = {"tiles":field.tiles,"block":field.block,"ice":field.ice,
				"weed":field.weed,"rose":field.rose}.duplicate(true)
		events.append(event)
	return events
