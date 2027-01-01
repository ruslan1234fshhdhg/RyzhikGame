extends SceneTree
const Game = preload("res://systems/game.gd")
const Data = Game.LevelData
var current = Game.new()
var old = Game.new()
var output = []

func compare(id,route,source,index):
	var a = old.start(id,424242)
	var b = current.start(id,424242)
	assert(a.seed==b.seed and a.tiles==b.tiles)
	var longest = 0
	var peak = 0
	var strongest = 0
	for path in route:
		var v5 = old.turn(a,path,"",false)
		if current.left(b):
			var v6 = current.turn(b,path,"",false)
			assert(v5.blooms==v6.blooms and v5.link_points==v6.link_points)
			if not v6.win:
				assert(v5.g.seed==v6.g.seed and v5.g.tiles==v6.g.tiles)
			b = v6.g
			peak = maxi(peak,v6.blooms)
			longest = maxi(longest,path.size())
			strongest = maxi(strongest,v6.force)
		a = v5.g
	var total = current.final_score(b)
	var score_only = current.stars(b,total,"score")
	var rating = current.stars(b,total)
	output.append({"id":id,"source":source,"number":index,"v5":a.score,"old":old.stars(a),
		"used5":a.turn,"used6":b.turn,"before":b.score,"final":total-b.score,"total":total,
		"score_only":score_only,"stars":rating,"length":longest,"peak":peak,"force":strongest,"combo":b.combo})
	return output.back()

func _initialize():
	old.use_v6 = false
	var rows = Data.read("res://docs/v5/winning-v5.json")
	for id in [1,2,3]:
		var d = Data.read(Game.Campaign.AUTHOR_FILES[id])
		print("CONTROL ",compare(id,d.solutions[0],"control",1))
		for k in rows[id].size():
			var run = rows[id][k]
			var row = compare(id,run.route,"archive",k+1)
			assert(row.old==run.stars and row.v5==run.score and row.stars>0)
	var sims = preload("res://systems/move_replay.gd").restore(JSON.parse_string(FileAccess.get_file_as_string("res://builds/v6-games.json")))
	for run in sims:
		if run[1]=="A" and run[2]=="random":
			compare(run[0],run[7].map(func(p):return p.slice(1)),"random",run[3])
	var file = FileAccess.open("res://builds/v6-ratings.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(output))
	file.close()
	print("PASS V6 ratings ",output.size())
	quit()
