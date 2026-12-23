extends "res://ui/kit.gd"

const MESSAGES = [
	["Просто так!","Чтобы тебе стало теплее."],
	["С добрым утром!","Я уже мурчу. А ты улыбайся!"],
	["С 8 Марта!","Я принёс тебе весну."],
	["С днём рождения!","Пусть каждый день будет тёплым."],
	["Спасибо тебе!","С тобой у меня появился дом."],
	["Для мамы","Обнимаю тебя обеими лапками!"]
]
var lines

func setup(profile):
	size = Vector2(900,1200)
	gradient(self,0,0,900,1200,[Color("fffae8"),Color("ffedd4")],[0,1])
	panel(self,22,22,856,1156,"ffffff00","e7b77d",6)
	var avatar = panel(self,132,289,636,636,"fffdfa","fffdfa",318)
	avatar.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	picture(avatar,"gift",0,0,636,636)
	for i in 5:
		var d = i-2
		picture(self,profile.bouquet[i],400+d*96,850-d*d*11,100,100)
	label(self,"Обнимаю лапками,",50,950,800,78,54,INK,HAND)
	label(self,profile.name,50,1017,800,100,82,Color("187261"),HAND)
	label(self,"Котёнок за окном  •  Три в ряд",50,1121,800,40,24,Color("927352"))
	update_card(0,"")

func update_card(kind,recipient):
	if is_instance_valid(lines):
		lines.free()
	lines = layer(self,0,0,900,280)
	if recipient:
		label(lines,recipient,45,33,810,81,58,Color("166456"),HAND)
	label(lines,MESSAGES[kind][0],45,97 if recipient else 60,810,103,91,Color("b94435"),HAND)
	label(lines,MESSAGES[kind][1],45,190 if recipient else 161,810,81,57,INK,HAND)
