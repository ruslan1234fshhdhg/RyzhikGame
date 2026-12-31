extends SceneTree

const Balance = preload("res://systems/gameplay_balance.gd")
const Levels = preload("res://levels/campaign.gd").LEVELS
var options = {}
var rows = {}

func add(key,model,length_value,power_value,slope):
	var cfg = Balance.DEFAULTS.duplicate()
	cfg.score_model = model
	cfg.length_value = length_value
	cfg.power_value = power_value
	cfg.soft_increment = slope
	cfg.linear_increment = slope
	cfg.excess_value = power_value
	options[key] = cfg
	rows[key] = {"games":0,"points":0,"link":0,"moves":0,"long_points":0,"long_moves":0,
		"pairs":0,"half":0,"severe":0,"score_games":0,"target":0,"one":0,"totals":[]}

func price(item,cfg):
	return Balance.line_score(item[0].size(),int(item[1]),cfg)+Balance.bloom_score(int(item[2]),cfg)+int(item[3])

func tally(record):
	var level = Levels[int(record[0])-1]
	for key in rows:
		var row = rows[key]
		var cfg = options[key]
		row.games += 1
		var total = 0
		for step in record[4]:
			var item = step[2]
			var points = price(item,cfg)
			if key=="A":
				assert(points==int(item[4]))
			row.link += Balance.line_score(item[0].size(),int(item[1]),cfg)
			row.moves += 1
			if item[0].size()>=8:
				row.long_moves += 1
				row.long_points += points
			if step[3]!=null:
				var prior = price(step[3],cfg)
				row.pairs += 1
				row.half += int(2*points<prior)
				row.severe += int(4*points<prior)
			if total==0 and level.mode=="score" and points>=level.target:
				row.one += 1
			total += points
		if key=="A":
			assert(total==int(record[3]))
		row.points += total
		if level.mode=="score":
			row.score_games += 1
			row.target += int(total>=level.target)
			row.totals.append([total,level.target])

func _initialize():
	add("A","A",0,0,10)
	for v in [10,18,30]:
		add("B%d"%v,"B",v,0,6)
	for v in [2,4,8]:
		add("C%d"%v,"C",0,v,10)
	for v in [[10,2,6],[18,4,6],[24,4,4],[30,6,4],[18,4,8]]:
		add("D%d-%d-%d"%v,"D",v[0],v[1],v[2])
	var args = OS.get_cmdline_user_args()
	for k in range(1,int(args[0])+1):
		var file = FileAccess.open("res://builds/record-v4-%d.jsonl"%k,FileAccess.READ)
		while not file.eof_reached():
			var line = file.get_line()
			if line:
				tally(JSON.parse_string(line))
	var out = FileAccess.open("res://builds/pricing-v4.json",FileAccess.WRITE)
	for key in rows:
		var row = rows[key]
		assert(row.games==400*int(args[1]))
		row.ratio = float(row.points)/rows.A.points
		row.normalized = 0
		for pair in row.totals:
			row.normalized += int(pair[0]>=pair[1]*row.ratio)
		row.erase("totals")
		print(key," ",snapped(row.ratio,0.001)," ",row.half," ",row.severe," ",row.target," ",row.normalized," ",row.one," ",int(row.long_points/float(row.long_moves)))
	out.store_string(JSON.stringify(rows))
	print("PASS pricing ",rows.A.moves)
	quit()
