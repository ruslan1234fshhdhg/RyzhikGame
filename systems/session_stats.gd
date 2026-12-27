extends RefCounted

# Только события этого профиля. Ни идентификаторов устройства, ни сетевого ввода.
const HISTORY = 60
var seconds := 0.0
var finished := 0

static func empty():
	return {"wins":0,"losses":0,"quit":0,"ads":0,"orders":0,"revives":0,
		"saved":0,"near":0,"history":[]}

func close_round(p,game,g,won,score = -1):
	finished += 1
	if not p.settings.get("stats",true):
		return
	var stats = p.stats
	var outcome = "wins" if won else ("losses" if g.moves==0 and g.turn else "quit")
	stats[outcome] += 1
	var rest = game.left(g)
	var total = maxi(1,g.goal_size if g.has("goal_size") else game.left(game.start(g.id,g.origin)))
	var percent = clampi(ceili(100.0*rest/total),0,100)
	var extra = g.get("continued",0)
	if won and extra:
		stats.saved += 1
	if outcome=="losses" and g.get("near",false):
		stats.near += 1
	stats.history.append({"level":g.id,"turn":g.turn,"type":outcome,"sec":int(seconds),
		"left":rest,"percent":percent,"extra":extra,"before":g.get("before_extra",0),
		"near":g.get("near",false),"score":score if won else g.score,"depth":g.get("peak",0)})
	if stats.history.size()>HISTORY:
		stats.history.pop_front()

func preference(p):
	if p.stars.size()<3:
		return "intro"
	if p.settings.get("stats",true):
		if p.stats.orders>0 and p.stats.orders>=p.stats.ads:
			return "shop"
		if p.stats.ads>=2:
			return "video"
	return "regular"

func promote_video(p):
	return preference(p)=="video" and (finished>=2 or seconds>=180)
