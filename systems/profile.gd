extends RefCounted

const Game = preload("res://systems/game.gd")
const PRICES = [60,45,95,50]
const PACK_PRICES = [6,5,9,5]
const CLOCK = 600000
const MEAL = 28800000
const TREAT = 900000
const GIFTS = ["100 монет","Лапка","5 кристаллов","15 минут без потери жизней","2 лейки","10 кристаллов","30 минут без потерь и 100 монет"]
const TASKS = [["Собери цветы","flowers",30],["Пройди уровни","wins",2],["Погладь котёнка","pets",1],["Вызови мегацветение","mega",1]]
const DECOR = [["Цветы",2,25,"t","y","p"],["Уютный свет",9,60,"lamp","candle","spark"],["Игрушки",20,90,"yarn","bear","ball"]]
var game = Game.new()
var p = fresh()
var sandbox = false
var infinite_lives = false
var infinite_moves = false

func fresh():
	return {"version":3,"name":"","stars":{},"best":{},"coins":0,"gems":50,"stock":[0,0,0,0],
		"bond":0,"fed":0,"treat":0,"round":null,"items":{},"lives":5,"refill":0,"unlimited":0,
		"day":"","daily":0,"claimed":"","wins":0,"streak":0,"flowers":0,"mega":0,"pets":0,
		"prizes":{},"settings":{"audio":true},"bouquet":["t","y","p","b","t"],"attempts":{},
		"seen":{},"decor":{},"week":-1,"season":0,"weekClaim":false,"result":null,"last":{},
		"receipt":0,"today":{},"medals":{},"master_best":{},"chests":{},"master_stars":{},"order_done":false,"order_id":0,"ad_tools":0}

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
		p.ad_tools = 0
		p.order_id = 2 + posmod(key.hash(),maxi(1,unlocked()-1))
	elif not p.order_id:
		p.order_id = 2
		for task in TASKS:
			p[task[1]] = 0
		p.prizes = {}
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
	return mini(Game.LEVELS.size(),1 + p.stars.size())

func available(idx):
	return sandbox or p.stars.has((idx+1)*4)

func unlimited():
	return infinite_lives or p.unlimited > now()

func begin(id, origin = -1, master = false):
	tick()
	if p.round:
		return p.round.id == id and p.round.get("master",false) == master
	if id < 1 or id > Game.LEVELS.size() or (master and not sandbox and not p.stars.has(id)):
		return false
	if not sandbox and id > unlocked() or not p.lives and not unlimited():
		return false
	if origin < 0:
		origin = 1000 + id if sandbox else now() & 0xffffffff
	p.attempts[id] = p.attempts.get(id,0) + 1
	p.result = null
	p.round = game.start(id,origin,master)
	p.round.free = p.bond >= 5 and now() - p.fed < MEAL
	return true

# Дружеский код не выдаёт валюту и не открывает закрытые заказы.
func challenge_code():
	if not p.last or not p.result or p.last.id != p.result.id:
		return ""
	return "%d-%d-%d-%d" % [p.last.id,int(p.last.get("master",false)),p.last.origin,p.result.score]

func challenge(code):
	if p.round:
		return false
	var fields = code.strip_edges().split("-")
	if fields.size()!=4:
		return false
	for field in fields:
		if field.length()>10 or not field.is_valid_int() or field.begins_with("+"):
			return false
	var id = int(fields[0])
	var master = fields[1]=="1"
	var seed_value = int(fields[2])
	var target = int(fields[3])
	if fields[1] not in ["0","1"] or seed_value>0xffffffff or target<=0 or target>99999999:
		return false
	if not begin(id,seed_value,master):
		return false
	p.round.rival = target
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
	var master = g.get("master",false)
	var ratings = p.master_stars if master else p.stars
	var records = p.master_best if master else p.best
	var first = not ratings.has(id)
	var up = maxi(0,s - ratings.get(id,0))
	var score = g.score + 500 * g.moves
	records[id] = maxi(records.get(id,0),score)
	ratings[id] = maxi(ratings.get(id,0),s)
	var key = id + (100 if master else 0)
	var counted = not key in p.today
	var coins = (45 if master else 25) + 5*s if first else (10 if counted else 0) + up*5
	p.coins += coins
	var gems = 0
	if counted:
		p.today[key] = true
		p.bond += 1
		p.wins += 1
		p.streak += 1
		p.season += 1
		if p.streak % 3 == 0:
			gems += 3
	if id == p.order_id and not p.order_done:
		p.order_done = true
		gems += 2
	if first and master:
		p.medals[id] = true
		gems += 2
	if first and not master and id % 4 == 0 and id <= 16:
		p.stock[(id >> 2)-1] += 3
	p.gems += gems
	var flowers = ["t","y","b","p"]
	var order = flowers.duplicate()
	flowers.sort_custom(func(a,b): return g[a] > g[b] if g[a] != g[b] else order.find(a) < order.find(b))
	p.bouquet = [flowers[1],flowers[0],flowers[2],flowers[0],flowers[1]]
	p.last = g
	p.round = null
	p.result = {"id":id,"s":s,"coins":coins,"score":score,"up":up,"first":first,"moves":g.moves,"doubled":false,"master":master,"rival":g.get("rival",0),"gems":gems,"counted":counted}
	return p.result

func move(path, tool = ""):
	if not p.round:
		return null
	var idx = Game.TOOLS.find(tool)
	var free = tool == "paw" and p.round.free
	if tool and (idx < 0 or not available(idx) or not free and not p.stock[idx]):
		return null
	var r = game.turn(p.round,path,tool)
	if not r:
		return null
	tick()
	if tool:
		if free:
			r.g.free = false
		else:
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

func feed(special, ms = now()):
	if special:
		if ms - p.treat < TREAT or p.coins < 8:
			return false
		p.coins -= 8
		p.treat = ms
	elif ms - p.fed < MEAL:
		return false
	p.fed = ms
	p.bond += 2 if special else 1
	if p.round and p.bond >= 5 and not p.round.log.any(func(row): return row[0] == "paw"):
		p.round.free = true
	return true

func buy_tool(idx,pack = false):
	if idx < 0 or idx >= 4 or not available(idx):
		return false
	if pack:
		if p.gems < PACK_PRICES[idx]:
			return false
		p.gems -= PACK_PRICES[idx]
		p.stock[idx] += 3
	else:
		if p.coins < PRICES[idx]:
			return false
		p.coins -= PRICES[idx]
		p.stock[idx] += 1
	return true

func chest(chapter):
	if chapter < 1 or chapter > 4 or chapter in p.chests or total() < 12*chapter:
		return false
	p.chests[chapter] = true
	p.stock[chapter-1] += 2
	p.coins += 50
	return true

func has_reward():
	if p.day != p.claimed or (p.season >= 10 and not p.weekClaim):
		return true
	for i in 4:
		if (i not in p.prizes and p[TASKS[i][1]] >= TASKS[i][2]) or (i+1 not in p.chests and total() >= 12*(i+1)):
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
	match i:
		0: p.coins += 100
		1: p.stock[0] += 1
		2: p.gems += 5
		3: p.unlimited = maxi(now(),p.unlimited) + 900000
		4: p.stock[1] += 2
		5: p.gems += 10
		6:
			p.coins += 100
			p.unlimited = maxi(now(),p.unlimited) + 1800000
	return true

func quest(i):
	var task = TASKS[i]
	if i in p.prizes or p[task[1]] < task[2]:
		return false
	p.prizes[i] = true
	p.coins += 25
	return true

func weekly():
	if p.weekClaim or p.season < 10:
		return false
	p.weekClaim = true
	p.gems += 15
	return true
