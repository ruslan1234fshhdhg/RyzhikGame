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
	game.use_reference()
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
	var p = profile.p
	var ms = profile.now()
	assert(not p.gems and not profile.begin(2))
	assert(profile.begin(1,1001))
	assert(not profile.move([11,21,32,41,51]).win)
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
	for i in range(1,60):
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
	print("PASS rules, goals, lives, economy, pet, recovery, migration")
	quit()
