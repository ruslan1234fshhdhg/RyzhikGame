extends RefCounted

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
	return {"version":3,"name":"","stars":{},"best":{},"coins":0,"gems":0,"stock":[0,0,0,0],
		"meals":0,"worn":{},"fed":0,"treat":0,"round":null,"items":{},"lives":5,"refill":0,"unlimited":0,
		"day":"","daily":0,"claimed":"","wins":0,"streak":0,"flowers":0,"mega":0,"pets":0,
		"prizes":{},"settings":{"audio":true,"music":true},"bouquet":["t","y","p","b","t"],"attempts":{},
		"seen":{},"decor":{},"week":-1,"season":0,"weekClaim":false,"result":null,"last":{},
		"receipt":0,"today":{},"chests":{},"order_done":false,"order_id":0,"campaign":5}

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
		p.day = key
		p.today = {}
		p.order_done = false
		p.order_id = 2 + posmod(key.hash(),maxi(1,unlocked()-1))
		for task in TASKS:
			p[task[1]] = 0
		p.prizes = {}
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

func begin(id, origin = -1):
	tick()
	if p.round:
		return p.round.id == id
	if id < 1 or id > game.LEVELS.size():
		return false
	if not sandbox and id > unlocked() or not p.lives and not unlimited():
		return false
	if origin < 0:
		origin = 1000 + id if sandbox else now() & 0xffffffff
	p.attempts[id] = p.attempts.get(id,0) + 1
	p.result = null
	p.round = game.start(id,origin)
	return true

func lose(ms = now()):
	if not p.round:
		return
	tick(ms)
	p.last = p.round
	p.round = null
	p.streak = 0
	if infinite_lives or ms < p.unlimited or not p.lives:
		return
	if p.lives == 5:
		p.refill = ms + CLOCK
	p.lives -= 1

func win():
	var g = p.round
	if not g or game.left(g):
		return null
	var id = g.id
	var s = game.stars(g)
	var first = not p.stars.has(id)
	var up = maxi(0,s - p.stars.get(id,0))
	var score = game.final_score(g)
	var record = score>p.best.get(id,0)
	p.best[id] = maxi(p.best.get(id,0),score)
	p.stars[id] = maxi(p.stars.get(id,0),s)
	var counted = not id in p.today
	var coins = (10+3*s) if first else (4 if counted else 1)+up*3
	if counted:
		p.today[id] = true
		p.wins += 1
		p.streak += 1
		p.season += 1
		if p.streak % 3 == 0:
			coins += 6
	if id == p.order_id and not p.order_done:
		p.order_done = true
		coins += 12
	p.coins += coins
	var flowers = ["t","y","b","p"]
	var order = flowers.duplicate()
	flowers.sort_custom(func(a,b): return g[a] > g[b] if g[a] != g[b] else order.find(a) < order.find(b))
	p.bouquet = [flowers[1],flowers[0],flowers[2],flowers[0],flowers[1]]
	p.last = g
	p.round = null
	p.result = {"id":id,"s":s,"coins":coins,"score":score,"up":up,"first":first,"moves":g.moves,"doubled":false,"record":record,"counted":counted}
	return p.result

func move(path, tool = ""):
	if not p.round:
		return null
	var idx = Game.TOOLS.find(tool)
	if tool and (idx < 0 or not available(idx) or not p.stock[idx]):
		return null
	var r = game.turn(p.round,path,tool)
	if not r:
		return null
	tick()
	if tool:
		p.stock[idx] -= 1
	elif infinite_moves:
		r.g.moves += 1
	p.round = r.g
	for wave in r.waves:
		p.flowers += wave.size()
	if r.mega:
		p.mega += 1
	if r.win:
		win()
	return r

func more(price):
	if not p.round or p.round.moves or p.round.extra or not price in [0,9] or p.gems < price:
		return false
	p.gems -= price
	p.round.extra = true
	p.round.moves = 5 if price else 3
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
		if p[item[3]]<item[2]:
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
