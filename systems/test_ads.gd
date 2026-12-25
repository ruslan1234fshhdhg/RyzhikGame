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
		"parcel": return profile.parcel("ad")
		"moves": return profile.more(0)
		"double":
			if p.result and not p.result.doubled:
				p.coins += p.result.coins
				p.result.doubled = true
				return true
	return false
