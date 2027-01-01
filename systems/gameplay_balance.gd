extends RefCounted

# Профиль партии не входит в профиль владельца. Уровень может уточнить DEFAULTS.
const DEFAULTS = {
	"min_chain":3, "bloom":10, "mega":37, "cascade_mega":false,
	"growth":3, "ring1":6, "ring2":3,
	"spawn_min":1, "spawn_max":3, "initial_weights":[1,1,1], "refill_weights":[1,1,1],
	"initial_colors":{}, "refill_colors":{}, "palette":["t","y","b","p"],
	"score_model":"D", "rating_model":"efficiency", "efficiency_percent":[20,40], "saved_bonus":500,
	"length_after":4, "length_value":30, "length_cap":12, "power_value":6, "power_cap":27,
	"soft_increment":4, "linear_increment":6, "excess_value":4, "bend":5, "burst_cap":20,
	"refill_model":"A", "bag_copies":2, "absence_after":6, "absence_step":35,
	"rank_openings":true, "rank_count":3, "search_budget":1024, "search_per_root":24,
	"search_length":16, "long_length":5, "early_levels":15, "early_weight":1.5,
	"independent_target":[4,3,2],
	"quality":{"independent":10,"colors":6,"goal":40,"access":5,"variety":12,
		"spread":12,"bloom":36,"growth":20},
	"opening_tries":8, "min_target":7, "max_target":16,
	"chain":10, "base":100, "increment":10, "ice_score":500, "weed_score":500,
	"bud_score":1000, "block_score":200, "delivery":800, "goal":0, "clear":0, "final":0,
	"contact":{"snow":1,"pots":1,"crates":1,"leaves":1,"weed":1},
	"snow_layers":2, "snow_hit":1, "snow_mega":1, "pots_layers":3, "crates_layers":4,
	"leaves_layers":1, "crate_hit":2, "ice_layers":2, "ice_selectable":true,
	"ice_mobile":false, "ice_link":2, "ice_hit":1,
	"purr":6, "long_chain":[7,10,14], "rain_period":3, "rain_start":2,
	"water":4, "paw":6, "sun":2, "bias_percent":18, "record_weight":18, "pity_weight":14
}
const PROFILES = {
	"tutorial":{"initial_weights":[1,2,2]},
	"easy":{"initial_weights":[2,3,3]},
	"normal":{},
	"hard":{"initial_weights":[3,3,2]},
	"expert":{"initial_weights":[4,3,2]}
}
const PURE_GAMEPLAY = "PURE_GAMEPLAY"
const FULL = "FULL"
const FEATURES = ["cat","boost","moves","streak","outfit","record","retry","long_chain",
	"rainbow","rain","rose","tools","bees","adaptive","pity"]

static func settings(level):
	var cfg = DEFAULTS.duplicate(true)
	if level.id<4:
		cfg.palette = ["t","y","b"]
	if level.id<9:
		cfg.ice_layers = 1
	cfg.merge(PROFILES[level.get("profile","normal")],true)
	cfg.merge(level.get("balance",{}),true)
	return cfg

static func line_score(length,strength,cfg):
	if length<cfg.min_chain:
		return 0
	var points = cfg.chain*strength
	var model = cfg.get("score_model","A")
	if model in ["B","D"]:
		var extra = maxi(0,length-cfg.length_after)
		points += cfg.length_value*(mini(extra,cfg.length_cap) if model=="D" else extra)
	if model in ["C","D"]:
		var power = maxi(0,strength-cfg.bloom)
		points += cfg.power_value*mini(power,cfg.power_cap) if model=="D" else cfg.excess_value*power
	return points

static func triangle(n):
	return int(n*(n-1)/2.0)

# Разность накопленных сумм в BloomMove сохраняет цену раскрытия
# независимо от распределения источников по волнам.
# Все три кривые пользуются прежней ценой линии D.
static func cascade_curve(cfg,variant):
	match variant:
		"A": # V5
			cfg.merge({"bend":5,"soft_increment":4,"burst_cap":20},true)
		"B":
			cfg.merge({"bend":5,"soft_increment":10,"burst_cap":0},true)
		"C":
			cfg.merge({"bend":10,"soft_increment":6,"burst_cap":30},true)

static func bloom_score(n,cfg):
	var model = cfg.get("score_model","A")
	if model=="B":
		return cfg.base*n + cfg.linear_increment*triangle(n)
	if model!="D" or not cfg.burst_cap:
		return cfg.base*n + cfg.increment*triangle(n)
	var front = mini(n,cfg.bend)
	var tail = n-front
	var rising = mini(tail,cfg.burst_cap-cfg.bend)
	var steps = triangle(rising+1)+(tail-rising)*rising
	return cfg.base*n + cfg.increment*(triangle(front)+tail*(cfg.bend-1)) + cfg.soft_increment*steps

static func weighted(game,g,items,weights):
	var total = 0
	for k in items.size():
		total += maxi(0,weights[k])
	if total<=0:
		push_error("Нулевая сумма весов уровня %d" % g.id)
		return items[0]
	var pick = game.roll(g,total)
	for k in items.size():
		pick -= maxi(0,weights[k])
		if pick<0:
			return items[k]
	return items[-1]

# Выбор без возвращения эквивалентен перемешиванию. Один вызов RNG
# на элемент сохраняет парность с независимой осью (цвет / энергия).
static func draw_bag(game,g,key,items,weights,copies):
	if not g.get(key,[]):
		var bag = []
		for k in items.size():
			if weights[k]>0:
				for n in copies:
					bag.append(items[k])
		g[key] = bag
	return g[key].pop_at(game.roll(g,g[key].size()))

static func spawn(game,g,initial,help_color=""):
	var cfg = game.balance(g)
	var colors = cfg.initial_colors if initial else cfg.refill_colors
	var weights = []
	for c in cfg.palette:
		var w = colors.get(c,100)
		if not initial and w>0 and not g.has("generation"):
			if game.enabled("pity") and c==help_color:
				w += cfg.pity_weight
			elif game.enabled("record") and c==g.get("favored",""):
				w += cfg.record_weight
		weights.append(w)
	var model = "A" if initial or g.has("generation") else cfg.get("refill_model","A")
	if model=="C":
		if not g.has("absence"):
			g.absence = {}
		for k in cfg.palette.size():
			var age = g.absence.get(cfg.palette[k],0)
			if weights[k]>0:
				weights[k] += mini(4,maxi(0,age-cfg.absence_after+1))*cfg.absence_step
	var color_id = draw_bag(game,g,"color_bag",cfg.palette,weights,cfg.bag_copies) if model=="B" else weighted(game,g,cfg.palette,weights)
	if model=="C":
		for c in cfg.palette:
			g.absence[c] = 0 if c==color_id else g.absence.get(c,0)+1
	if not initial and not g.has("generation") and game.enabled("adaptive") and g.get("bias","") in cfg.palette:
		var index = cfg.palette.find(g.bias)
		if weights[index]>0 and game.roll(g,100)<cfg.bias_percent:
			color_id = g.bias
	var energies = range(cfg.spawn_min,cfg.spawn_max+1)
	var chances = cfg.initial_weights if initial else cfg.refill_weights
	if chances.size()!=energies.size():
		chances = []
		chances.resize(energies.size())
		chances.fill(1)
	var power = draw_bag(game,g,"energy_bag",energies,chances,cfg.bag_copies) if model=="D" else weighted(game,g,energies,chances)
	return {"c":color_id,"s":power}
