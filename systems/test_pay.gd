extends RefCounted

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
	p.receipt = serial
	p.gems += PACKS[i][0]
	if i == 5:
		p.items.starter = true
		p.items.scarf = true
		p.worn.neck = "scarf"
		p.coins += 90
		p.unlimited = maxi(int(Time.get_unix_time_from_system()*1000),p.unlimited) + 1800000
	return true
