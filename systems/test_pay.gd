extends RefCounted

const SPECIAL = {6:["120 монет",79],7:["Открыть копилку",99],8:["Зимний колпак",99],9:["Шапочка пчёлки",129]}
const PACKS = [[10,59],[55,279],[120,549],[250,999],[600,1990],[25,99]]
var pending = -1
var serial = 0

func request(p, idx):
	pending = idx
	serial = p.receipt + 1

func finish(p, accepted):
	var i = pending
	pending = -1
	if not accepted or i < 0 or serial <= p.receipt or (i == 5 and p.items.has("starter")):
		return false
	if not grant(p,i):
		return false
	p.receipt = serial
	if p.settings.get("stats",true):
		p.stats.orders += 1
	return true

func grant(p,i):
	if i in SPECIAL:
		match i:
			6: p.coins += 120
			7:
				if not p.jar:
					return false
				p.coins += p.jar
				p.jar = 0
			8,9:
				var key = "santa" if i==8 else "beehat"
				if key in p.items:
					return false
				p.items[key] = true
				p.worn.hat = key
		return true
	if i>=PACKS.size():
		return false
	p.gems += PACKS[i][0]
	if i == 5:
		p.items.starter = true
		p.items.scarf = true
		p.worn.neck = "scarf"
		p.coins += 90
		p.unlimited = maxi(int(Time.get_unix_time_from_system()*1000),p.unlimited) + 1800000
	return true
