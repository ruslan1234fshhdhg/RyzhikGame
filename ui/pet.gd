extends Control

const Kit = preload("res://ui/kit.gd")
var profile
var time = 0.0
var delight = 0.0
var eating = false
var playing = false
var zoom = 1.0

func respond(food = false):
	delight = 2.4
	eating = food
	playing = not food and profile.p.worn.has("toy")

func _process(delta):
	time += delta
	delight = maxf(0,delight-delta)
	queue_redraw()

func sprite(key,center,extent,angle=0.0,tint=Color.WHITE):
	var box = Vector2(extent,extent) if not extent is Vector2 else extent
	draw_set_transform(Vector2(size.x/2,size.y-52)+center*zoom,angle,Vector2.ONE*zoom)
	draw_texture_rect(Kit.art(key),Rect2(-box/2,box),false,tint)

func _draw():
	if not profile:
		return
	var worn = profile.p.worn
	var age = profile.age()
	var calm = profile.p.settings.get("calm",false)
	var t = 0.0 if calm else time
	var action = sin(delight*PI/2.4)
	var play = playing and delight>0
	var chew = eating and delight>0
	var sleepy = not delight and fmod(t,32)>26 and not profile.hungry()
	var groom = not delight and fmod(t,18)>15 and not sleepy
	var lift = 0.0 if calm else (action*(45+34*sin(t*9)) if play else action*17)
	var fur = {"moon":Color("bcbaff"),"honey":Color("ffdb83")}.get(worn.get("coat",""),Color.WHITE)
	zoom = minf(0.74+age*0.067,(size.y-153)/873)
	var breath = sin(t*2.9)*6
	var head = Vector2(sin(t*1.35)*10+(sin(t*5)*64*action if play else 0.0),-474+breath-lift)
	var tilt = sin(t*1.5)*0.043+action*0.11
	if sleepy or groom or chew:
		head.y += 46+sin(t*10)*12
		tilt += 0.14
	draw_set_transform(Vector2(size.x/2,size.y-46),0,Vector2(zoom,0.17*zoom))
	draw_circle(Vector2.ZERO,299,Color("42181966"))
	var swing = 0.84+sin(t*2.6)*0.19
	sprite("tail",Vector2(115,-65)+Vector2(37,-177).rotated(swing),388,swing,fur)
	sprite("body",Vector2(0,-201+breath*0.45-lift),Vector2(413+age*12,428-breath),0,fur)
	var face = "hungry" if profile.hungry() else "awake"
	if fmod(t+1,4.35)<0.14 or sleepy or groom or (delight and not play):
		face = "blink"
	sprite(face,head,588-age*11,tilt,fur)
	if worn.get("face")=="specs":
		sprite("specs",head+Vector2(0,39).rotated(tilt),Vector2(381,364),tilt)
	if worn.has("neck"):
		var scarf = worn.neck=="scarf"
		sprite(worn.neck,head+Vector2(0,278 if scarf else 223).rotated(tilt),Vector2(361,244) if scarf else 224,tilt)
	if worn.has("hat"):
		var hat = worn.hat
		var dims = {"santa":Vector2(386,322),"beehat":Vector2(390,274),"roses":Vector2(453,251),"cap":Vector2(366,313),"crown":Vector2(302,268)}[hat]
		sprite(hat,head+Vector2(0,-180 if hat=="beehat" else -223).rotated(tilt),dims,tilt)
	if groom or play or (delight and not chew):
		sprite("pad",head+Vector2(-127 if groom else -208,183+sin(t*9)*30),189,-0.46,fur)
	if worn.has("toy"):
		sprite(worn.toy,Vector2(-316+sin(t*5)*107*action,-69-absf(sin(t*5))*action*115),196)
	if not profile.hungry() or chew:
		sprite("meal",Vector2(244-action*200,-47),232)
	if sleepy:
		sprite("spark",head+Vector2(271,-116+breath),66)
	if worn.get("coat")=="moon" or delight:
		for i in 9:
			var angle = i*TAU/9+t*0.62
			sprite("spark",head+Vector2.from_angle(angle)*318,35+19*sin(t*6+i),angle,Color("abeaff") if not delight else Color.WHITE)
