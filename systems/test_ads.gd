extends RefCounted
# Выдача только после явного подтверждения текущей заявки.
var pending = ""

func request(kind):
	pending = kind

func finish(profile, accepted):
	var kind = pending
	pending = ""
	if not accepted:
		return false
	var p = profile.p
	match kind:
		"moves": return profile.more(0)
		"life":
			if p.lives < 5:
				p.lives += 1
				profile.tick()
				return true
		"double":
			if p.result and not p.result.doubled:
				p.coins += p.result.coins
				p.result.doubled = true
				return true
		"tool0","tool1","tool2","tool3":
			var i = int(kind.right(1))
			if profile.available(i) and (profile.sandbox or p.ad_tools < 3):
				p.ad_tools += 1
				p.stock[i] += 1
				return true
	return false
