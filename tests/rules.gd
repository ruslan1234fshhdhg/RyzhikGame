extends SceneTree
const Profile = preload("res://systems/profile.gd")
var profile = Profile.new()
var game = profile.game
var ads = preload("res://systems/test_ads.gd").new()
var pay = preload("res://systems/test_pay.gd").new()
var disk = preload("res://systems/storage.gd").new()

func _initialize():
	call_deferred("run")

func run():
	game = preload("res://tests/mvp_reference.gd").new()
	var g = game.start(1,111)
	assert(game.extend(g,[11,21,32],21) == [11,21])
	assert(not game.turn(g,[11,21]))
	assert(game.turn(g,[11,21,32,41,51]).win)
	for i in game.geo(g).ids:
		var pos = game.geo(g).pos[i]
		g.tiles[i].c = "tyb"[posmod(roundi(pos.y/29.0),3)]
	assert(not game.options(g))
	assert(game.ensure(g) and game.options(g))
	g = game.start(20,46)
	g.score = 999999
	assert(game.stars(g) == 0)
	for tool in game.TOOLS:
		var r = game.turn(g,[2],tool)
		assert(r.g.moves == g.moves and g != r.g)
	assert(not game.turn(g,[0],"sun"))
	var bud = game.start(4,444)
	for i in [11,12]:
		bud.tiles[i] = {"c":"t","s":3}
	assert(game.valid(bud,[11,12,13]))
	assert(not game.valid(bud,[11,12,13,14]))
	assert(game.left(game.turn(bud,[11,12,13]).g) == 1)
	var drop = game.start(13,17)
	assert(not game.turn(drop,[10],"paw"))
	assert(game.turn(drop,[11],"paw").g.tiles[11].has("parcel"))
	var pot = game.turn(drop,[14],"paw")
	assert(not 14 in pot.g.block)
	assert(game.turn(g,[2],"sun").g.ice.size() < g.ice.size())
	assert(game.turn(g,[0],"water").g.tiles[0].s == g.tiles[0].s+2)
	profile = Profile.new()
	game = profile.game
	game.profile_name = game.Balance.FULL
	var p = profile.p
	var ms = profile.now()
	assert(not p.gems and not profile.begin(2))
	assert(profile.begin(1,1001))
	assert(not profile.move(game.hint(p.round)).win)
	while p.round and p.round.moves:
		assert(profile.move(game.hint(p.round)))
	assert(p.result and p.result.moves>0)
	var coins = p.coins
	assert(coins == 10+3*p.result.s and p.lives==5)
	assert(not profile.win() and p.coins == coins)
	ads.request("double")
	assert(ads.finish(profile,true))
	assert(not ads.finish(profile,true) and p.coins==2*coins)
	for i in 7:
		var date = {"year":2028,"month":1,"day":i+1}
		profile.tick(ms,date)
		assert(profile.gift() and not profile.gift())
		assert(not p.flowers and not p.prizes)
		p.flowers = 40
		assert(profile.quest(0) and not profile.quest(0))
	profile.tick()
	p.flowers = 40
	p.season = 10
	assert(profile.gift() and profile.weekly() and profile.quest(0))
	assert(not p.gems and p.stock==[0,0,0,0])
	assert(profile.begin(2,2))
	p.round.moves = 0
	ads.request("moves")
	assert(not ads.finish(profile,false) and not profile.more(9))
	pay.request(p,2)
	assert(pay.finish(p,true) and not pay.finish(p,true))
	assert(profile.more(9) and p.gems==111 and p.round.moves==5)
	assert(not profile.more(0))
	profile.lose(ms)
	profile.tick(ms+profile.CLOCK-1)
	assert(p.lives==4)
	profile.tick(ms+profile.CLOCK)
	assert(p.lives==5)
	assert(profile.begin(2,2))
	profile.lose(ms)
	assert(profile.refill() and p.gems==99 and p.lives==5)
	assert(profile.buy_time() and profile.begin(2,2))
	profile.lose()
	assert(p.lives==5 and p.gems==81)
	assert(profile.feed(false,ms) and not profile.feed(false,ms))
	assert(profile.feed(true,ms) and profile.hungry(ms+profile.MEAL))
	p.coins = 2000
	for i in range(1,59):
		assert(profile.feed(false,ms+i*profile.MEAL))
	assert(profile.age()==4 and p.meals==60)
	assert(profile.wear("mouse") and p.worn.toy=="mouse")
	assert(profile.wear("cap") and profile.wear("crown") and p.worn.hat=="crown")
	coins = p.coins
	assert(profile.wear("cap") and profile.wear("cap") and not p.worn.has("hat") and p.coins==coins)
	assert(not profile.buy_tool(0))
	for id in range(1,16):
		p.stars[id] = 3
	assert(profile.chest(1) and not profile.chest(1))
	assert(profile.decorate(0,1))
	coins = p.coins
	assert(profile.decorate(0,2) and p.coins==coins)
	assert(profile.buy_tool(0,true) and p.stock[0]==3 and p.coins==coins)
	assert(not profile.buy_tool(1,true))
	pay.request(p,5)
	assert(pay.finish(p,true))
	pay.request(p,5)
	assert(not pay.finish(p,true))
	game.use_v6 = false # Снимок V5 перед миграцией и старый финал с пчёлами.
	profile.begin(2,440)
	profile.move([2],"paw")
	assert(p.stock[0]==2)
	disk.file = "res://builds/check.dat"
	assert(disk.save(profile))
	profile.move(game.hint(p.round))
	assert(disk.save(profile))
	var restored = Profile.new()
	assert(disk.restore(restored) and restored.p == p)
	var f = FileAccess.open(disk.file,FileAccess.WRITE)
	f.store_string("partial")
	f.close()
	assert(disk.restore(restored) and disk.recovered and restored.p == p)
	assert(not restored.gift() and not restored.weekly() and not restored.quest(0))
	assert(disk.save(profile))
	var old = p.duplicate(true)
	old.erase("campaign")
	old.settings.erase("music")
	old.round.master = true
	var migrated = Profile.new()
	migrated.migrate(old)
	assert(not migrated.p.round and migrated.p.coins==p.coins and migrated.p.gems==p.gems)
	assert(migrated.p.items==p.items and migrated.p.stars==p.stars and migrated.p.lives==p.lives)
	var pots = game.start(7,1007)
	for hits in 3:
		pots = game.turn(pots,[3],"paw").g
		assert(pots.block.get(3,{}).get("hp",0)==2-hits)
	check_session()
	check_balance()
	check_math()
	check_skill()
	check_rng()
	check_wonders()
	print("PASS rules, goals, lives, economy, pet, recovery, migration")
	quit()

func check_wonders():
	var test = Profile.new()
	test.game.profile_name = game.Balance.FULL
	test.test_profile()
	var state = test.p
	assert(test.parcel("coins") and not test.parcel("ad"))
	assert(state.surprise==2 and state.diary.size()==1)
	state.streak = 2
	state.worn = {"neck":"scarf","hat":"roses"}
	assert(not test.begin(6,84,[0,0]))
	assert(test.begin(6,84,[0,1,2]))
	var g = state.round
	assert(g.charge==5 and g.gold==15 and g.moves==game.LEVELS[5].moves+1)
	assert(g.tiles.values().filter(func(tile): return tile.get("star",false)).size()==4)
	assert(state.stock==[4,4,4,5] and state.surprise==0)
	g.moves = 0
	var old = state.coins
	assert(test.more(90) and state.coins==old-90 and not test.more(0))
	test.lose()
	assert(not state.streak)
	assert(test.begin(5,45))
	state.round.block.clear()
	state.round.score = 999999
	assert(test.win() and 5 in state.album and state.jar==25)
	pay.request(state,7)
	assert(pay.finish(state,true) and not state.jar and not pay.finish(state,true))
	pay.request(state,8)
	assert(pay.finish(state,true) and state.worn.hat=="santa")
	assert(test.begin(15,100))
	var r = test.move([1,11,21,31,41,51,61])
	assert(r.new_stars==1 and game.star_at(r.g,61))
	assert(test.move([61]).activated)
	var ice = game.start(6,102)
	ice.charge = 6
	r = game.turn(ice,game.hint(ice))
	assert(r.cat_hits.size()>=1 and r.g.charge<6)
	var weed = game.start(28,342)
	weed.turn = 2
	weed.next_weed = game.weed_target(weed)
	assert(weed.next_weed>=0)
	for path in game.options(weed):
		r = game.turn(weed,path)
		if r.g.weed.size()>weed.weed.size():
			assert(weed.next_weed in r.g.weed)
			break
	var rose = game.start(10,110)
	assert(rose.rose>=0)
	for n in 3:
		r = game.turn(rose,[rose.rose],"paw")
		rose = r.g
	assert(r.released and rose.rose==-1)
	var suggestion = game.hint(rose)
	assert(game.turn(rose,suggestion))

func check_math():
	game.legacy_levels = true # Синтетические поля и повторы V4.
	var g = game.start(2,5297)
	var row = [10,11,12]
	for i in g.tiles:
		g.tiles[i] = {"c":"b","s":1}
	for i in row:
		g.tiles[i] = {"c":"t","s":3}
	var copy = g.duplicate(true)
	var r = game.turn(g,row)
	assert(g==copy and r.g.tiles[12].s==9 and r.points==90 and not r.blooms)
	assert(r.g.tiles[13].s==1 and r.g.t==2)
	g.tiles[10].s = 4
	r = game.turn(g,row)
	assert(r.force==10 and r.points==200 and r.blooms==1 and r.g.tiles[13].s==4)
	g.tiles[13].s = 7
	g.tiles[14].s = 7
	r = game.turn(g,row)
	assert(r.blooms==3 and r.points==430 and r.depth==3 and r.bloom_points==330 and r.g.charge==3)
	for i in g.tiles:
		g.tiles[i] = {"c":"y","s":1}
	for i in [10,11,12,13,14]:
		g.tiles[i] = {"c":"t","s":7}
	g.tiles[10].s = 8
	row = [10,11,12,13,14]
	r = game.turn(g,row)
	assert(not r.mega and r.g.tiles[15].s==4 and r.g.tiles[16].s==1)
	g.tiles[10].s = 9
	r = game.turn(g,row)
	assert(r.mega and r.force==37 and r.g.tiles[15].s==7 and r.g.tiles[16].s==4)
	assert(r.points==662 and r.g.mega==1) # 370 + 30 за длину + 162 за силу + 100
	g.tiles[15].star = true
	g.tiles[15].s = 7
	g.tiles[16].star = true
	g.tiles[16].s = 7
	r = game.turn(g,row)
	assert(r.activated and r.crosses.size()==2)
	assert(not game.turn(g,[15,16]) and game.turn(g,[15]).activated)
	var buds = game.start(4,1004)
	var link = [22,21,20,10,0,1,12,13]
	for i in link.slice(0,7):
		buds.tiles[i] = {"c":"t","s":2}
	buds.block[13].hp = 22
	var stars_before = buds.tiles.values().filter(func(f):return f.get("star",false)).size()
	r = game.turn(buds,link)
	assert(r.new_stars==1 and r.g.block[13].hp==8)
	assert(r.g.tiles.values().filter(func(f):return f.get("star",false)).size()==stars_before+1)
	var win = game.start(3,5297)
	win.y = game.spec(win).target
	assert(not game.left(win) and game.stars(win)>=1)
	var before = win.duplicate(true)
	var flight = game.bee_flight(win,true)
	assert(flight.size()==win.moves and game.final_score(win)==flight[-1].total and win==before)
	var total = win.score
	for event in flight:
		assert(event.points>=100 and event.waves.size()>=event.depth and event.depth>=1)
		total += event.points
		assert(event.total==total)
	assert(game.stars(win,total)==game.stars(win))
	assert(game.link_score(8,16)==316 and game.link_score(4,8)==80)
	var old = Profile.new()
	var data = old.fresh()
	data.round = win
	data.round.erase("math_version")
	data.round.erase("blooms")
	data.name = "Кот"
	old.migrate(data)
	assert(not old.p.round and old.p.result.id==3 and old.p.lives==5)
	var saved = Profile.new()
	var active = saved.fresh()
	active.round = game.start(19,123)
	active.round.math_version = 7
	active.round.score = 3430
	active.name = "Кот"
	saved.migrate(active)
	assert(not saved.p.round and saved.p.result.id==19)
	for sample in [[3,5297],[4,1004],[7,1233],[8,3833],[16,2372]]:
		g = game.start(sample[0],sample[1])
		while g.moves and game.left(g):
			var suggested = game.hint(g)
			assert(suggested==game.magnet(g))
			r = game.turn(g,suggested)
			assert(r and r.g.turn==g.turn+1)
			for item in r.g.tiles.values():
				assert(item.has("parcel") or (item.s>=1 and item.s<=9))
			g = r.g
		assert(not game.left(g))
		print("REPLAY ",sample," ",g.turn," ходов, осталось ",game.left(g)," очки ",g.score)
	for id in range(1,101):
		g = game.start(id,13700+id)
		game.prepare_record(g)
		assert(game.valid(g,g.record_path) and game.turn(g,g.record_path).depth>=2, str(id))
		var snapshot = g.duplicate(true)
		var points_path = game.score_hint(g)
		assert(game.turn(g,points_path) and g==snapshot)
	game.legacy_levels = false
	print("PASS bloom math, previews, rewards, saves")

func check_skill():
	assert(game.stage(1)<game.stage(2) and game.stage(2)<game.stage(3))
	for count in [5,6,12,18,19]:
		var field = game.start(2,95)
		field.charge = 2 if count==19 else 0
		for i in game.geo(field).ids:
			if i in game.geo(field).ids.slice(0,count):
				field.tiles[i].s = 7
			else:
				field.tiles.erase(i)
				field.block[i] = {"kind":"crates","hp":30}
		var before = field.duplicate(true)
		var r = game.turn(field,[0],"paw")
		assert(field==before and r.blooms==count)
		assert(r.cat_hits.size()==int(count/6.0) and r.g.charge==(count+field.charge)%6)
		var visited = []
		for hit in r.cat_hits:
			assert(not hit.cell in visited and not hit.cell in r.g.block)
			visited.append(hit.cell)
		if count==5:
			var follow = game.turn(r.g,[0],"paw")
			assert(follow.cat_hits.size()==1 and follow.g.charge==0)
	# После полной очистки до оседания нет ни одной цели для лапки.
	var empty = game.start(3,916)
	for i in empty.tiles:
		empty.tiles[i] = {"c":"b","s":7}
	var cleared = game.turn(empty,[0],"paw")
	assert(cleared.cat_hits.is_empty() and cleared.g.charge==empty.tiles.size())
	var resumed = game.turn(cleared.g,[0],"paw")
	assert(resumed.cat_hits.size()==int((cleared.g.charge+1)/6.0))
	var g = game.start(2,345)
	for i in g.tiles:
		g.tiles[i] = {"c":"t","s":1}
	var path = [0,1,2,3,4,5,16,15,14,13,12,11,10,20,21]
	for length in [6,7,9,10,13,14,15]:
		var expected = {6:0,7:1,9:1,10:2,13:2,14:3,15:3}[length]
		var r = game.turn(g,path.slice(0,length))
		assert(r and r.new_stars==expected)
		assert(r.g.tiles.values().filter(func(f):return f.get("star",false)).size()==expected)
		for n in expected:
			assert(game.star_at(r.g,path[length-1-n]))
	g.score = game.spec(g).target
	g.tiles[0].s = 9
	g.tiles[13].s = 7
	g.tiles[14].s = 8
	assert(game.bee_target(g) in [13,14])
	var flight = game.bee_flight(g,true)
	assert(flight[0].cell in [13,14] and flight[0].depth>=2)
	for n in range(1,flight.size()):
		var board = flight[n-1].board
		board.id = g.id
		assert(flight[n].cell==game.bee_target(board))
	g.tiles[13].s = 5
	g.tiles[14].s = 6
	assert(game.bee_target(g)==0)
	g.tiles[0].s = 1
	var chosen = game.bee_target(g)
	assert(13 in game.geo(g).near[chosen] and 14 in game.geo(g).near[chosen])
	g.seed = 2577
	assert(game.bee_target(g)==chosen)
	print("PASS skill: charge queue, rainbow tiers, bee priorities")

func check_rng():
	# Неподвижные элементы и учебное мегацветение сохраняются.
	var lesson = game.start(15,107)
	assert(game.power(lesson,[1,11,21,31,41,51,61])==42)
	var previous_mode = game.opening_mode
	game.opening_mode = 0 # Здесь проверяем выбор первого допустимого кандидата V2.
	var rerolled = false
	for seed_value in range(3100,3170):
		var first = game.deal(14,seed_value,seed_value)
		var g = game.start(14,seed_value)
		var check = game.opening_metrics(g)
		assert(g.origin==seed_value and check.penalty==0)
		assert(g.block==first.block and g.ice==first.ice)
		var candidate = first
		for n in game.balance(g).opening_tries:
			if not game.opening_metrics(candidate).penalty:
				assert(candidate==g)
				break
			rerolled = true
			candidate = game.deal(14,seed_value,candidate.opening_seed)
	game.opening_mode = previous_mode
	assert(rerolled)
	var field = game.start(14,222)
	for f in field.tiles.values():
		f.c = "b"
		f.s = 1
	assert(game.has_opening_mega(field))
	var snap = field.duplicate(true)
	game.repair_opening(field)
	assert(game.opening_metrics(field).penalty==0 and snap.block==field.block)
	var dead = game.start(14,222)
	for i in dead.tiles:
		dead.tiles[i].c = "ybp"[(int(i/10.0)+i%10)%3]
	# Искусственная доска с единственным центральным тюльпаном у горшка.
	var center = 35
	dead.tiles[center].c = "t"
	for i in dead.tiles.keys():
		if i!=center and not i in game.geo(dead).near[center] and not i in [0,1,2]:
			dead.tiles.erase(i)
	assert(not game.options(dead,true))
	var blocks = dead.block.duplicate(true)
	assert(game.ensure(dead) and game.options(dead,true))
	assert(game.valid(dead,game.options(dead,true)[0]) and dead.block==blocks)
	# Проверяем строгую границу дефицита на 10 и 11 цветах.
	var dry = game.start(14,222)
	dry.tiles.clear()
	for i in [0,1,2,3,4,5,6,7,11,12]:
		dry.tiles[i] = {"c":"t" if i==0 else "y","s":1}
	var before = dry.duplicate(true)
	assert(game.pity_color(dry,before,"")=="")
	assert(game.pity_color(dry,dry.duplicate(true),"")=="")
	var saved = dry.duplicate(true)
	assert(game.pity_color(dry,saved,"")=="t" and dry.dry_turns==3)
	var scarce = before.duplicate(true)
	scarce.tiles[13] = {"c":"y","s":1}
	assert(game.pity_color(scarce,before,"")=="t")
	scarce.tiles[1].c = "t"
	scarce.tiles[2].c = "t"
	assert(game.pity_color(scarce,scarce.duplicate(true),"")=="" and not scarce.pity)
	dry.t += 1
	assert(game.pity_color(dry,saved,"")=="" and not dry.dry_turns)
	var snow = game.start(11,222)
	snow.dry_turns = 2
	before = snow.duplicate(true)
	snow.block[snow.block.keys()[0]].hp -= 1
	assert(game.pity_color(snow,before,"")=="" and not snow.dry_turns)
	assert(game.pity_color(snow,snow.duplicate(true),"paw")=="" and not snow.dry_turns)
	var normal = game.start(14,933)
	var helped = normal.duplicate(true)
	var matches = 0
	for n in 10000:
		var a = game.flower(normal)
		var b = game.flower(helped,"t")
		assert(a.s==b.s)
		matches += int(b.c=="t")
	assert(normal.seed==helped.seed and matches>2600 and matches<2900)
	print("PASS RNG, weighted target ",matches,"/10000")

func check_session():
	var tester = Profile.new()
	tester.game.legacy_levels = true # Сценарий помощи для прежнего процедурного рекорда.
	tester.game.profile_name = game.Balance.FULL
	var state = tester.p
	assert(not tester.rewarded_available())
	state.stars = {1:1,2:2,3:3}
	assert(tester.rewarded_available() and not tester.record_help(3))
	assert(tester.begin(2,77))
	var g = state.round
	assert(game.valid(g,g.record_path))
	var first = tester.move(g.record_path)
	assert(first.depth>=2 and first.g.favored!="")
	tester.session.seconds = 170
	tester.lose()
	assert(state.stats.quit==1 and state.stats.history[0].sec==170)
	state.settings.record_help = false
	assert(tester.begin(2,77) and not state.round.has("record_path"))
	state.round.moves = 0
	state.round.turn = 3
	var offer = preload("res://systems/test_ads.gd").new()
	tester.ad_ready = false
	offer.request("moves")
	assert(not offer.finish(tester,true) and not state.stats.ads)
	tester.ad_ready = true
	offer.request("moves")
	assert(offer.finish(tester,true) and not offer.finish(tester,true))
	assert(state.stats.ads==1 and state.round.continued==3 and not state.round.near)
	state.round.score = game.spec(state.round).target-1
	var result = tester.move(game.hint(state.round))
	assert(result.win and state.stats.saved==1 and state.stats.revives==1)
	assert(state.stats.history[-1].score==state.result.score)
	assert(state.result.score==game.final_score(state.last) and state.result.bee_points==state.result.score-state.last.score)
	assert(result.flight.size()==state.result.moves and not state.last.has("flight"))
	for i in 65:
		tester.session.close_round(state,game,state.last,true)
	assert(state.stats.history.size()==60)
	state.settings.stats = false
	var snapshot = state.stats.duplicate(true)
	tester.session.close_round(state,game,state.last,true)
	assert(state.stats==snapshot)
	print("PASS replay, local stats, offers, bee totals")

func check_balance():
	var totals = [0,0,0]
	var last = 0
	for level in game.LEVELS:
		totals[level.difficulty] += 1
		assert(level.moves>=5 and level.thresholds[2]>level.thresholds[1] and level.thresholds[1]>level.thresholds[0])
		assert(not last or not level.difficulty)
		last = level.difficulty
	assert(totals==[70,20,10])
	# Урок до первого пика. Затем в каждой группе из 10 есть два сложных заказа.
	for block in 10:
		var region = game.LEVELS.slice(block*10,block*10+10)
		assert(region.filter(func(l): return l.difficulty==1).size()==2)
		var peaks = region.filter(func(l): return l.difficulty==2).size()
		assert(peaks==(0 if block==0 else (2 if block==1 else 1)))
	for id in 4:
		assert(game.LEVELS[id].difficulty==0)
	var run = Profile.new()
	run.game.profile_name = game.Balance.FULL
	run.test_profile()
	for id in [6,5,11]:
		run.p.streak = 8
		assert(run.begin(id,2100+id))
		assert(run.p.round.charge==3 and not run.p.round.get("spawned",0))
		run.lose()
		assert(run.start_charge()==0)
	run.p.worn = {"hat":"crown","toy":"mouse"}
	run.p.streak = 3
	assert(run.start_charge()==6 and not run.begin(6,84,[0]) and run.p.stock[0]==5)
	var tester = Profile.new()
	tester.game.profile_name = game.Balance.FULL
	tester.test_profile()
	var state = tester.p
	var base = game.LEVELS[10].moves
	assert(tester.begin(11,1011))
	tester.lose()
	assert(state.losses.is_empty())
	for n in 5:
		assert(tester.begin(11,1011))
		assert(state.round.moves==base+(2 if n>=3 else 0))
		state.round.moves = 0
		state.round.turn = base
		if not n:
			assert(tester.more(0))
			assert(state.losses.is_empty())
			state.round.moves = 0
		tester.lose()
		assert(state.losses[11]==n+1)
		assert(tester.retry_help(11)==(4 if n==4 else (2 if n>=2 else 0)))
		assert(tester.retry_help(12)==0)
	assert(tester.begin(11,1011))
	var saved = state.duplicate(true)
	assert(saved.round.moves==base+4 and saved.round.limit==base+4)
	assert(game.valid(saved.round,saved.round.retry_path))
	assert(game.power(saved.round,saved.round.retry_path)>=14)
	var loaded = Profile.new()
	loaded.migrate(saved.duplicate(true))
	assert(loaded.p==saved)
	loaded.p.round.block.clear()
	assert(loaded.win() and loaded.retry_help(11)==0)
	tester.lose()
	state.settings.retry_help = false
	assert(tester.begin(11,1011) and state.round.moves==base and not state.round.has("retry_path"))
	var almost = game.start(2,2134)
	almost.score = game.spec(almost).target-1
	almost.moves = 0
	var snapshot = almost.duplicate(true)
	assert(game.extra_distance(almost)==1 and game.extra_distance(almost,5)==1 and almost==snapshot)
	almost.extra = true
	assert(game.extra_distance(almost)==0)
	print("PASS tiers, relief, retry persistence, near wins")
