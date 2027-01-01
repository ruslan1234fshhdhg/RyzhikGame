extends RefCounted

# Только данные действий. В журнал не попадают имя игрока, профиль и устройство.
static func begin(game,g,sandbox):
	return {"schema":1,"build":ProjectSettings.get_setting("application/config/version"),
		"level":g.id,"mechanics":"V6" if g.get("v6",false) else "V5",
		"profile":game.profile_name,"sandbox":sandbox,"origin":g.origin,"seed":g.seed,
		"modifiers":game.modifiers.duplicate(),"goal":game.spec(g).mode,
		"thresholds":game.thresholds(g).duplicate(),"base_moves":game.spec(g).moves,
		"moves":g.moves,"first_turn":g.turn,"gestures":[],"status":"playing"}

static func append(game,journal,before,path,tool,result):
	var g = result.g
	var row = {"path":path.duplicate(),"tool":tool,"length":path.size(),"strength":result.force,
		"seed_before":before.seed,"seed_after":g.seed,"queue_before":before.get("refill_pos",0),
		"queue_after":g.get("refill_pos",0),"blooms":result.blooms,"waves":result.depth,
		"link":result.link_points,"cascade":result.bloom_points,"points":result.points,
		"goal_before":game.main_left(before),"goal_after":game.main_left(g),
		"moves_left":g.moves,"score":g.score}
	journal.gestures.append(row)
	journal.status = "playing" if g.moves else "out_of_moves"

static func finish(game,journal,g,result,events):
	journal.status = "won"
	journal.score_before_final = g.score
	journal.final_points = result.score-g.score
	journal.score = result.score
	journal.rating_score = mini(result.score,g.get("rating_limit",result.score))
	journal.stars = result.s
	journal.saved_moves = game.saved_moves(g)
	journal.star_reason = game.star_reason(g,result.score)
	journal.final_flowers = events.map(func(event):return [event.cell,event.points])

static func save(journal,path):
	var f = FileAccess.open(path,FileAccess.WRITE)
	if not f:
		return false
	f.store_string(JSON.stringify(journal,"  "))
	f.close()
	return FileAccess.get_file_as_string(path)==JSON.stringify(journal,"  ")
