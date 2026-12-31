extends SceneTree

var game = preload("res://systems/game.gd").new()

func sample(id,count,base):
	var low = 100
	var high = 0
	var no_access = 0
	var outside = 0
	var mega = 0
	var changed = 0
	var repaired = 0
	var total = 0.0
	var squared = 0.0
	var rejected = [0,0,0]
	var first_min = 100
	var first_max = 0
	var first_sum = 0.0
	var first_squared = 0.0
	for n in count:
		var origin = base+id+n*113
		var g = game.start(id,origin)
		var check = game.opening_metrics(g)
		var raw = game.deal(id,origin,origin)
		var initial = game.opening_metrics(raw)
		first_min = mini(first_min,initial.target)
		first_max = maxi(first_max,initial.target)
		first_sum += initial.target
		first_squared += initial.target*initial.target
		rejected[0] += int(game.spec(g).mode in game.COLORS and (initial.target<game.MIN_TARGET or initial.target>game.MAX_TARGET))
		rejected[1] += int(not initial.access)
		rejected[2] += int(initial.mega)
		if initial.penalty==0:
			if not game.opening_mode:
				assert(g==raw)
			else:
				var cfg = game.balance(g)
				assert(game.Potential.quality(game.potential(g),game.spec(g),cfg)>=game.Potential.quality(game.potential(raw),game.spec(g),cfg))
		else:
			changed += 1
		if n%100==0:
			assert(game.start(id,origin)==g)
		repaired += int(g.get("repaired",false))
		assert(check.penalty==0 and check.paths>0,str([id,origin,check]))
		var value = check.target
		if game.spec(g).mode in game.COLORS:
			outside += int(value<game.MIN_TARGET or value>game.MAX_TARGET)
		low = mini(low,value)
		high = maxi(high,value)
		total += value
		squared += value*value
		no_access += int(not check.access)
		mega += int(check.mega)
	var initial_sd = sqrt(maxf(0,first_squared/count-pow(first_sum/count,2)))
	var sd = sqrt(maxf(0,squared/count-pow(total/count,2)))
	print("START ",id," ",count," min ",low," max ",high," mean ",total/count," sd ",sd,
		" outside ",outside," no_access ",no_access," mega ",mega," rerolled ",changed," repaired ",repaired,
		" initial ",first_min," ",first_max," ",initial_sd," rejected ",rejected)

func _initialize():
	game.legacy_levels = true
	var args = OS.get_cmdline_user_args()
	game.opening_mode = 1 if "v3" in args else 0
	var count = int(args[0]) if args else 1000
	var levels = range(1,101) if "all" in args else [3,11,12,14]
	var base = int(args[2]) if args.size()>2 else 41000021
	for id in levels:
		sample(id,count,base)
	print("PASS openings ",count*levels.size())
	quit()
