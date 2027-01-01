extends RefCounted

const SessionStats = preload("res://systems/session_stats.gd")
var session = SessionStats.new()
var ad_ready = true
const Diary = preload("res://systems/diary.gd")
const PERKS = {"bowtie":"+5% монет","cap":"+1 мур","honey":"+8% монет","mouse":"+1 мур","scarf":"+1 ход","roses":"+15% монет","crown":"+2 мур","moon":"+1 супербутон","specs":"Подсказка через 3 с","santa":"+1 ход","beehat":"+1 супербутон"}
const Game = preload("res://systems/game.gd")
const OPEN = [4,25,50,75]
const PRICES = [3,4,6,5]
const PACK_PRICES = [8,10,15,12]
const CLOCK = 600000
const MEAL = 28800000
const FOOD = 18
const TREAT = 9
const GIFTS = [6,8,10,12,14,16,24]
const AGES = [1,5,14,30,60]
const WARDROBE = {
	"specs":["Очки","face",115,"coins"],
	"santa":["Колпак","hat",99,"pack"],
	"beehat":["Пчёлка","hat",129,"pack"],
	"bowtie":["Синий бант","neck",90,"coins"],
	"cap":["Помпон","hat",150,"coins"],
	"honey":["Медовая шёрстка","coat",210,"coins"],
	"mouse":["Мышка","toy",75,"coins"],
	"scarf":["Алый шарф","neck",15,"gems"],
	"roses":["Венок роз","hat",22,"gems"],
	"crown":["Корона","hat",35,"gems"],
	"moon":["Лунное сияние","coat",40,"gems"]
}
const TASKS = [["Собери цветы","flowers",30],["Пройди уровни","wins",2],["Погладь котёнка","pets",1],["Вызови мегацветение","mega",1]]
const DECOR = [["Цветы",2,25,"t","y","p"],["Уютный свет",9,60,"lamp","candle","spark"],["Игрушки",20,90,"yarn","bear","ball"]]
var game = Game.new()
var p = fresh()
var sandbox = false
var infinite_lives = false
var infinite_moves = false

func fresh():
	return {"stats":SessionStats.empty(),"version":3,"name":"","stars":{},"best":{},"coins":0,"gems":0,"stock":[0,0,0,0],
		"meals":0,"worn":{},"fed":0,"treat":0,"round":null,"items":{},"lives":5,"refill":0,"unlimited":0,
		"day":"","daily":0,"claimed":"","wins":0,"streak":0,"flowers":0,"mega":0,"pets":0,
		"prizes":{},"settings":{"audio":true,"music":true},"bouquet":["t","y","p","b","t"],"attempts":{},"losses":{},
		"seen":{},"decor":{},"week":-1,"season":0,"weekClaim":false,"result":null,"last":{},
		"receipt":0,"today":{},"chests":{},"order_done":false,"order_id":0,"campaign":5,
		"diary":{},"album":{},"unread":false,"parcel_day":"","parcel_time":0,"jar":0,"surprise":0}

func migrate(data):
	p.merge(data,true)
	if data.get("campaign") != 5:
		p.round = null
		p.result = null
		p.last = {}
		p.meals = int(p.fed>0)
		p.campaign = 5
		if p.items.has("scarf"):
			p.worn.neck = "scarf"
		for k in ["master_best","master_stars","medals","bond","ad_tools"]:
			p.erase(k)
	if p.round and not p.round.has("charge"):
		game.prepare(p.round)
		p.round.limit = game.spec(p.round).moves
	if p.round and not p.round.has("math_version"):
		var g = p.round
		g.math_version = 7
		g.assist = p.settings.get("adaptive",false)
		g.bias = ""
		g.blooms = g.mega
		g.next_weed = game.weed_target(g) if g.turn else -1
		for f in g.tiles.values():
			if f.has("s"):
				f.s = mini(9,2*f.s-1)
	if p.round and p.round.get("math_version",7)<Game.SCORE_VERSION:
		var spec = game.spec(p.round)
		if spec.has("previous_target"):
			# В начатой партии сохраняем выполненную долю прежней цели.
			p.round.score = ceili(float(p.round.score)*spec.target/spec.previous_target)
		p.round.math_version = Game.SCORE_VERSION
	# Цель по очкам могла снизиться после обновления кампании.
	if p.round and not game.left(p.round):
		tick()
		win()
	if not p.settings.has("music"):
		p.settings.music = p.settings.audio

func test_profile():
	if not OS.is_debug_build():
		return
	sandbox = true
	infinite_lives = true
	infinite_moves = false
	p = fresh()
	p.name = "Рыжик"
	p.coins = 250
	p.stock = [5,5,5,5]
	tick()

func now():
	return int(Time.get_unix_time_from_system() * 1000)

func tick(ms = now(), date = Time.get_date_dict_from_system()):
	var key = "%04d-%02d-%02d" % [date.year,date.month,date.day]
	if key != p.day:
		if p.day and p.parcel_day==p.day:
			p.parcel_time = ms+10800000
		p.day = key
		p.today = {}
		p.order_done = false
		p.order_id = 2 + posmod(key.hash(),maxi(1,unlocked()-1))
		for task in TASKS:
			p[task[1]] = 0
		p.prizes = {}
	if p.name and not p.parcel_time:
		p.parcel_time = ms+10800000
	Diary.record(p,key,floori((unlocked()-1)/25.0))
	if not p.order_id:
		p.order_id = 2
	var week = floori((Time.get_unix_time_from_datetime_dict(date) / 86400.0 + 3) / 7)
	if p.week != week:
		p.week = week
		p.season = 0
		p.weekClaim = false
	while p.refill and ms >= p.refill and p.lives < 5:
		p.lives += 1
		p.refill += CLOCK
	if p.lives >= 5:
		p.refill = 0

func total():
	return p.stars.values().reduce(func(a,b): return a+b,0)

func unlocked():
	return mini(game.LEVELS.size(),1 + p.stars.size())

func available(idx):
	return sandbox or p.stars.has(OPEN[idx]) or p.stock[idx]>0

func unlimited():
	return infinite_lives or p.unlimited > now()

func parcel(method,ms=now()):
	if p.parcel_day==p.day or not p.parcel_time or not method in ["wait","coins","ad"]:
		return false
	if method=="wait" and ms<p.parcel_time:
		return false
	if method=="coins":
		if p.coins<50:
			return false
		p.coins -= 50
	p.surprise += 2
	p.parcel_day = p.day
	p.parcel_time = ms+10800000
	return true

func outfit():
	if not game.enabled("outfit"):
		return {"moves":0,"charge":0,"stars":0,"gold":0}
	var items = p.worn.values()
	return {"moves":(int("scarf" in items)+int("santa" in items)) if game.enabled("moves") else 0,
		"charge":int("cap" in items)+int("mouse" in items)+2*int("crown" in items),
		"stars":int("moon" in items)+int("beehat" in items),
		"gold":5*int("bowtie" in items)+15*int("roses" in items)+8*int("honey" in items)}

# Счётчик хранится отдельно для каждого заказа. Выход на паузе не ускоряет помощь.
func retry_help(id, pending = false):
	if not game.enabled("retry") or not p.settings.get("retry_help",true):
		return 0
	var count = p.losses.get(id,0)+int(pending)
	return 4 if count>=5 else (2 if count>=3 else 0)

func rewarded_available():
	return ad_ready and (sandbox or p.stars.size()>=3) and p.settings.get("rewarded",true)

func record_help(id):
	return game.enabled("record") and p.settings.get("record_help",true) and p.stars.get(id,0) in [1,2]

func streak_charge():
	return mini(3,p.streak) if game.enabled("streak") else 0

func start_charge(with_paw = false):
	if not game.enabled("cat"):
		return 0
	return mini(Game.PURR_COST,outfit().charge+streak_charge()+(3 if with_paw else 0))

func can_start(idx):
	return game.enabled("tools") and ((idx==0 and game.enabled("cat")) or (idx==1 and game.enabled("boost")) or (idx==2 and game.enabled("rainbow")))

func begin(id, origin = -1, starters = []):
	tick()
	if p.round:
		return p.round.id == id
	if id < 1 or id > game.LEVELS.size():
		return false
	if not sandbox and id > unlocked() or not p.lives and not unlimited():
		return false
	var picked = []
	for idx in starters:
		if idx not in [0,1,2] or idx in picked or not can_start(idx) or not available(idx) or not p.stock[idx]:
			return false
		if idx==0 and start_charge()==Game.PURR_COST:
			return false
		picked.append(idx)
	if origin < 0:
		origin = 1000 + id if sandbox else now() & 0xffffffff
	p.attempts[id] = p.attempts.get(id,0) + 1
	p.result = null
	p.round = game.start(id,origin)
	var g = p.round
	var bonus = outfit()
	g.goal_size = game.left(g)
	g.assist = game.enabled("adaptive") and p.settings.get("adaptive",false)
	g.starters = picked
	g.retry_moves = retry_help(id)
	g.moves += bonus.moves+(g.retry_moves if game.enabled("moves") else 0)
	g.limit = g.moves
	g.charge = start_charge(0 in picked)
	g.gold = bonus.gold
	g.guide_time = 3 if game.enabled("outfit") and p.worn.has("face") else 4
	var surprise = mini(2,p.surprise) if game.enabled("rainbow") else 0
	var gifts = bonus.stars+surprise if game.enabled("rainbow") else 0
	p.surprise -= surprise
	for idx in picked:
		p.stock[idx] -= 1
		match idx:
			1: game.plant(g,6,true)
			2: gifts += 2
	if gifts:
		game.plant(g,gifts)
		g.spawned = gifts
	if not g.has("generation") and g.retry_moves and game.enabled("boost"):
		game.prime_retry(g)
	if not g.has("generation") and record_help(id) and game.enabled("boost"):
		game.prepare_record(g)
	if capture_moves and OS.is_debug_build():
		p.journal = Journal.begin(game,g,sandbox)
	return true

func lose(ms = now()):
	if not p.round:
		return
	tick(ms)
	if p.round.moves==0 and p.round.turn>0 and game.left(p.round):
		var id = p.round.id
		p.losses[id] = mini(5,p.losses.get(id,0)+1)
	if p.has("journal"):
		p.journal.status = "lost" if not p.round.moves else "abandoned"
	session.close_round(p,game,p.round,false)
	p.last = p.round
	p.round = null
	p.streak = 0
	if infinite_lives or ms < p.unlimited or not p.lives:
		return
	if p.lives == 5:
		p.refill = ms + CLOCK
	p.lives -= 1

func win(animation = null):
	var g = p.round
	if not g or game.left(g):
		return null
	var id = g.id
	p.losses.erase(id)
	var flight = game.victory_flowers(g,animation!=null)
	if animation!=null:
		animation.flight = flight
	var score = flight[-1].total if flight else g.score
	session.close_round(p,game,g,true,score)
	var s = game.stars(g,score)
	var first = not p.stars.has(id)
	var up = maxi(0,s - p.stars.get(id,0))
	var record = score>p.best.get(id,0)
	p.best[id] = maxi(p.best.get(id,0),score)
	p.stars[id] = maxi(p.stars.get(id,0),s)
	var counted = not id in p.today
	var coins = (10+3*s) if first else (4 if counted else 1)+up*3
	if counted:
		p.today[id] = true
		p.wins += 1
		p.season += 1
	p.streak += 1
	if p.streak % 3 == 0 and counted:
		coins += 6
	if id == p.order_id and not p.order_done:
		p.order_done = true
		coins += 12
	var guest = id%5==0 and not id in p.album
	if guest:
		p.album[id] = p.day
		p.unread = true
		coins += 25
	if counted and g.get("bloom_rain",false):
		coins += 24
	coins += ceili(coins*g.get("gold",0)/100.0)
	var saved = mini(300-p.jar,20+id%11) if counted else 0
	p.jar += saved
	p.coins += coins
	var flowers = ["t","y","b","p"]
	var order = flowers.duplicate()
	flowers.sort_custom(func(a,b): return g[a] > g[b] if g[a] != g[b] else order.find(a) < order.find(b))
	p.bouquet = [flowers[1],flowers[0],flowers[2],flowers[0],flowers[1]]
	p.last = g
	p.round = null
	p.result = {"id":id,"s":s,"coins":coins,"score":score,"up":up,"first":first,"moves":g.moves,"bee_points":score-g.score,"doubled":false,"record":record,"counted":counted,"saved":saved,"guest":guest}
	if g.get("v6",false):
		p.result.bee_points = 0
		p.result.bouquet = score-g.score
		p.result.rays = flight.size()
	if p.has("journal") and p.journal.level==id:
		Journal.finish(game,p.journal,g,p.result,flight)
	return p.result

var last_report = {}
var capture_moves = false
const Journal = preload("res://systems/round_journal.gd")

func move(path, tool = ""):
	if not p.round:
		return null
	var idx = Game.TOOLS.find(tool)
	if tool and (idx < 0 or not available(idx) or not p.stock[idx]):
		return null
	var r = game.turn(p.round,path,tool)
	if not r:
		return null
	if OS.is_debug_build() and capture_moves:
		last_report = preload("res://systems/move_replay.gd").report(game,p.round,path,tool,r)
	tick()
	if tool:
		p.stock[idx] -= 1
	elif infinite_moves and game.enabled("moves"):
		r.g.moves += 1
	if OS.is_debug_build() and capture_moves:
		if not p.has("journal") or p.journal.level!=p.round.id:
			p.journal = Journal.begin(game,p.round,sandbox)
		Journal.append(game,p.journal,p.round,path,tool,r)
	r.g.peak = maxi(r.g.get("peak",0),r.depth)
	p.round = r.g
	if game.enabled("moves") and not r.win and not r.g.moves and not r.g.extra:
		r.g.near = game.extra_distance(r.g)>0 and game.extra_distance(r.g,5)>0
	for wave in r.waves:
		p.flowers += wave.size()
	if r.mega:
		p.mega += 1
	if r.win:
		win(r)
	return r

func more(price):
	if not game.enabled("moves") or not p.round or p.round.moves or p.round.extra or not price in [0,9,90] or (p.coins<90 if price==90 else p.gems<price):
		return false
	if price==90:
		p.coins -= price
	else:
		p.gems -= price
	p.round.before_extra = game.left(p.round)
	p.round.near = false
	p.round.extra = true
	p.round.moves = 5 if price else 3
	p.round.continued = p.round.moves
	game.ensure(p.round)
	if p.settings.get("stats",true):
		p.stats.revives += 1
	p.round.log.append(["extra",p.round.moves])
	return true

func refill():
	if p.gems < 12 or p.lives >= 5:
		return false
	p.gems -= 12
	p.lives = 5
	p.refill = 0
	return true

func buy_time():
	if p.gems < 18:
		return false
	p.gems -= 18
	p.unlimited = maxi(now(),p.unlimited)+1800000
	return true

func hungry(ms = now()):
	return ms-p.fed>=MEAL

func age():
	var stage = 0
	while stage<AGES.size()-1 and p.meals>=AGES[stage+1]:
		stage += 1
	return stage

func feed(special, ms = now()):
	var price = TREAT if special else FOOD
	if special == hungry(ms) or p.coins<price:
		return false
	p.coins -= price
	if special:
		p.treat = ms
	else:
		p.fed = ms
	p.meals += 1
	return true

func wear(key):
	if not WARDROBE.has(key):
		return false
	var item = WARDROBE[key]
	var slot = item[1]
	if not p.items.has(key):
		if item[3]=="pack" or p[item[3]]<item[2]:
			return false
		p[item[3]] -= item[2]
		p.items[key] = true
	if p.worn.get(slot)==key:
		p.worn.erase(slot)
	else:
		p.worn[slot] = key
	return true

func buy_tool(idx,pack = false):
	if idx < 0 or idx >= 4 or not available(idx):
		return false
	var price = PACK_PRICES[idx] if pack else PRICES[idx]
	if p.gems<price:
		return false
	p.gems -= price
	p.stock[idx] += 3 if pack else 1
	return true

func chest(chapter):
	if chapter < 1 or chapter > 4 or chapter in p.chests or total() < 45*chapter:
		return false
	p.chests[chapter] = true
	p.coins += 25
	return true

func has_reward():
	if p.day != p.claimed or (p.season >= 10 and not p.weekClaim):
		return true
	for i in 4:
		if (i not in p.prizes and p[TASKS[i][1]] >= TASKS[i][2]) or (i+1 not in p.chests and total() >= 45*(i+1)):
			return true
	return false

func decorate(idx, choice):
	var category = DECOR[idx]
	if not idx in p.decor:
		if total() < category[1] or p.coins < category[2]:
			return false
		p.coins -= category[2]
	p.decor[idx] = category[3+choice]
	return true

func gift():
	if p.day == p.claimed:
		return false
	var i = p.daily % 7
	p.claimed = p.day
	p.daily += 1
	p.coins += GIFTS[i]
	return true

func quest(i):
	var task = TASKS[i]
	if i in p.prizes or p[task[1]] < task[2]:
		return false
	p.prizes[i] = true
	p.coins += 6
	return true

func weekly():
	if p.weekClaim or p.season < 10:
		return false
	p.weekClaim = true
	p.coins += 30
	return true
