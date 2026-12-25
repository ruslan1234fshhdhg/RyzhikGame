extends SceneTree

# Последовательность заказов с повторами, серией и автоматической помощью.
# Не читаем пользовательский профиль. Пропускаем только ожидание восстановления жизней.
const Profile = preload("res://systems/profile.gd")

func _initialize():
	var args = OS.get_cmdline_user_args()
	var first = int(args[0]) if args else 1
	var count = int(args[1]) if args.size()>1 else 10
	var limit = int(args[2]) if args.size()>2 else 0
	var attempts = 0
	var tries = [0,0,0]
	var wins = [0,0,0]
	var peak = 0
	for run in range(first,first+count):
		var player = Profile.new()
		player.infinite_lives = true
		player.p.name = "Рыжик"
		var game = player.game
		for id in range(1,101):
			for n in 50:
				if limit and attempts>=limit:
					print("PASS attempts ",attempts," tries ",tries," wins ",wins," max ",peak)
					quit()
					return
				attempts += 1
				var started = player.begin(id,20000000+run*100000+id*100+n)
				assert(started)
				var g = player.p.round
				var tier = int(g.retry_moves/2.0)
				tries[tier] += 1
				peak = maxi(peak,n+1)
				while g.moves and game.left(g):
					var path = game.hint(g)
					if not g.turn and id in [1,15]:
						path = [11,21,32,41,51] if id==1 else [1,11,21,31,41,51,61]
					var result = player.move(path)
					assert(result!=null)
					g = result.g
				print("A ",id," ",game.spec(g).difficulty," ",n," ",int(not game.left(g))," ",g.get("spawned",0)," ",g.retry_moves)
				if not game.left(g):
					wins[tier] += 1
					assert(not player.p.losses.has(id))
					break
				player.lose()
			assert(player.p.stars.has(id))
		print("PASS run ",run)
	assert(not limit or attempts==limit)
	print("PASS journeys ",count," tries ",tries," wins ",wins," max ",peak)
	quit()
