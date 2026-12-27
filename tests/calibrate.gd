extends SceneTree

# Подсказка оценивает ходы на копиях. В симуляции забираем уже вычисленный ход.
const Game = preload("res://systems/game.gd")
var game = Game.new()

func _initialize():
	var args = OS.get_cmdline_user_args()
	var count = int(args[0]) if args else 1000
	var first = int(args[1]) if args.size()>1 else 1
	var stride = int(args[2]) if args.size()>2 else 1
	var last = int(args[3]) if args.size()>3 else game.LEVELS.size()
	var base = int(args[4]) if args.size()>4 else 41000021
	assert(count>0 and stride>0 and first>=1 and last<=game.LEVELS.size())
	var score_bot = args.size()>5 and args[5]=="score"
	var played = 0
	for id in range(first,last+1,stride):
		var scores = []
		var best = 0
		var witness = 0
		var steps = 0
		for n in count:
			var origin = base+id+n*113
			var g = game.start(id,origin)
			while g.moves and game.left(g):
				var r = game.turn(g,game.score_hint(g)) if score_bot else game.hint(g,true)
				assert(r and r.g.moves==g.moves-1)
				g = r.g
				g.log.clear()
				steps += 1
			if not game.left(g):
				var score = game.final_score(g)
				scores.append(score)
				if score>best:
					witness = origin
					best = score
			played += 1
			if (n+1)%250==0:
				print("PROGRESS ",id," ",n+1)
		scores.sort()
		if not scores:
			print("NO WINS ",id,". Не удалось оценить пороги.")
			continue
		var second = scores[floori(scores.size()*0.5)]
		var third = scores[floori(scores.size()*0.8)]
		var goal = game.LEVELS[id-1]
		var bronze = goal.target if goal.mode=="score" else scores[0]
		var limits = [bronze,maxi(bronze+1,second),maxi(maxi(bronze+1,second)+1,third)]
		if limits[2]>best:
			print("NO SPREAD ",id,". Нужно больше успешных партий.")
			continue
		print("CAL ",JSON.stringify({"id":id,"played":count,"wins":scores.size(),"thresholds":limits,
			"three":scores.size()-scores.bsearch(limits[2]),"seed":witness,"best":best,"turns":steps}))
	print("PASS calibration ",played)
	quit()
