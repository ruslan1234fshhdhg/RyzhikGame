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
	var p = profile.p
	var ms = profile.now()
	assert(profile.begin(1,123))
	p.round.moves = 1
	assert(profile.move([11,21,32,41,51]).win)
	var coins = p.coins
	assert(coins == 25+5*p.result.s and p.result.moves == 0)
	assert(not profile.win() and p.coins == coins)
	ads.request("double")
	assert(ads.finish(profile,true))
	ads.request("double")
	assert(not ads.finish(profile,true) and p.coins == 2*coins)
	assert(profile.begin(2,2))
	p.round.moves = 0
	ads.request("moves")
	assert(not ads.finish(profile,false) and p.round.moves == 0)
	assert(profile.more(9) and p.gems == 41 and p.round.moves == 5)
	p.round.moves = 0
	assert(not profile.more(0))
	profile.lose(ms)
	profile.lose(ms)
	assert(p.lives == 4)
	profile.tick(ms+599999)
	assert(p.lives == 4)
	profile.tick(ms+600000)
	assert(p.lives == 5)
	p.unlimited = ms+1200000
	profile.begin(2)
	profile.lose(ms)
	assert(p.lives == 5)
	p.unlimited = 0
	p.lives = 1
	assert(profile.refill() and p.gems == 29 and p.lives == 5)
	assert(profile.feed(false) and not profile.feed(false))
	assert(profile.feed(true) and not profile.feed(true))
	assert(profile.gift() and not profile.gift())
	p.flowers = 36
	p.season = 10
	assert(profile.quest(0) and not profile.quest(0))
	assert(profile.weekly() and not profile.weekly())
	p.stars[4] = 2
	assert(profile.decorate(0,1))
	coins = p.coins
	assert(profile.decorate(0,2) and p.coins == coins)
	assert(profile.buy_tool(0) and p.stock[0] == 1)
	pay.request(p,0)
	var gems = p.gems
	assert(pay.finish(p,true) and not pay.finish(p,true) and p.gems == gems+10)
	pay.request(p,5)
	assert(pay.finish(p,true))
	pay.request(p,5)
	assert(not pay.finish(p,true))
	profile.begin(2,440)
	profile.move([2],"paw")
	assert(p.stock[0] == 3)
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
	var garden = Profile.new()
	assert(not garden.begin(1,111,true))
	assert(garden.begin(1,111))
	assert(garden.move([11,21,32,41,51]).win)
	var code = garden.challenge_code()
	var rewards = garden.p.duplicate(true)
	assert(not garden.challenge("15-1-2-3"))
	assert(not garden.challenge("0-0-0-2"))
	assert(not garden.challenge("1-0-9999999999-2"))
	assert(garden.challenge(code) and garden.p.round.origin==111)
	assert(garden.p.round.rival==rewards.result.score)
	assert(garden.move([11,21,32,41,51]).win)
	for field in ["gems","coins","bond","wins","streak","season"]:
		assert(garden.p[field]==rewards[field])
	assert(garden.begin(1,1001,true))
	for k in 4:
		if garden.p.round:
			garden.move(game.hint(garden.p.round))
	assert(garden.p.medals.has(1) and garden.p.gems==rewards.gems+2)
	assert(garden.p.stars==rewards.stars and garden.p.master_stars.has(1))
	assert(not garden.chest(1))
	garden.p.stars = {1:3,2:3,3:3,4:3}
	assert(garden.chest(1) and not garden.chest(1))
	assert(garden.buy_tool(0,true) and garden.p.stock[0]==5)
	assert(not garden.buy_tool(1,true))
	for n in 4:
		ads.request("tool0")
		assert(ads.finish(garden,true)==(n<3))
	assert(garden.p.stock[0]==8)
	garden.tick(ms,{"year":2031,"month":2,"day":3})
	assert(not garden.p.today and garden.p.ad_tools==0)
	assert(garden.p.medals.has(1) and not garden.chest(1))
	assert(garden.begin(1,567,true))
	assert(disk.save(garden) and disk.restore(restored))
	assert(restored.p.round.master and restored.p==garden.p)
	print("PASS master unlock, daily limits, ad cap, friend code, chests and save")
	print("PASS rules, gestures, tools, economy, receipts, backups")
	quit()
