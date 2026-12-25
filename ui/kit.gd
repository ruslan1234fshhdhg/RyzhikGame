extends Control

const BODY = preload("res://assets/fonts/Nunito_700Bold.ttf")
const HEAD = preload("res://assets/fonts/PlayfairDisplay_700Bold.ttf")
const HAND = preload("res://assets/fonts/Caveat_700Bold.ttf")
const INK = Color("193f50")
const CREAM = Color("fff8df")
const GOLD = Color("ffde83")
const PALETTE = {
	"gold":["ffbd39","fff09b","a74a19","602e18"],
	"mint":["108978","85edd2","065258","faffed"],
	"paper":["fff0d3","edc78d","d7a268","784323"],
	"navy":["113b50","709094","082535","fff4d5"],
	"grey":["57788d","99b9c9","34566a","deedf4"],
	"plum":["844096","ffd080","4b2265","fff7ce"],
	"berry":["aa2851","ffe090","741737","fff8db"],
	"active":["c4efd9","92dbba","71c7a2","106454"]
}
static var textures = {}

const OBJECTS = ["vase","cracked","ribbon","ivy","frost","shards","can","sunlight","wool"]
const SHEETS = {
	"wonders":["parcel","journal","bank","rosebud","nova","bee","specs","santa","beehat"],
	"parts":["awake","blink","hungry","body","tail","pad","meal","scarf","crown"],
	"toys":["cap","roses","bowtie","crates","leaves","snow","broken","medal","mouse"],
	"seasons":["winter_map","spring_map","summer_map","fall_map"],
	"windows":["spring_room","summer_room","fall_room","night"]
}
const CATS = ["watch","happy","sad","wink"]

static func atlas(sheet,rect):
	var region = AtlasTexture.new()
	region.atlas = art(sheet)
	region.region = rect
	region.filter_clip = true
	return region

static func flower(c,stage):
	var key = c+str(stage)
	if not textures.has(key):
		var row = "tybpwr".find(c)
		var x = [14,235,449,662,891,1133]
		var y = [2,225,442,656,882,1106,1350]
		var i = clampi(stage,1,5)-1
		var left = x[i]
		var right = x[i+1]
		if row == 0 and i == 2:
			right = 674
		if row == 0 and i == 3:
			left = 674
		textures[key] = atlas("garden",Rect2(left,y[row],right-left-2,y[row+1]-y[row]-2))
	return textures[key]

static func art(key):
	if not key in textures:
		for sheet in SHEETS:
			var idx = SHEETS[sheet].find(key)
			if idx>=0:
				var count = 3 if SHEETS[sheet].size()==9 else 2
				var side = 1254.0/count
				var crop = Rect2(idx%count*side+2,floorf(float(idx)/count)*side+2,side-4,side-4)
				# Края ленты медали начинаются выше третьей строки.
				if key=="leaves":
					crop = Rect2(422,393,410,399)
				elif key=="medal":
					crop = Rect2(423,794,410,446)
				textures[key] = atlas(sheet,crop)
				return textures[key]
		if key in CATS:
			var idx = CATS.find(key)
			textures[key] = atlas("kitten",Rect2(idx%2*627,315*floori(idx/2.0)*2,623,620))
			return textures[key]
		if key in OBJECTS:
			var idx = OBJECTS.find(key)
			var col = idx%3
			var row = floori(idx/3.0)
			var x = [0,424,814,1254]
			var y = [10,392,795,1218]
			textures[key] = atlas("objects",Rect2(x[col],y[row],x[col+1]-x[col],y[row+1]-y[row]))
			return textures[key]
		var ext = ".png" if key in SHEETS or key in ["portrait","room","glasshouse","shop","winter","gift","garden","kitten","objects","meadow","trail"] else ".svg"
		textures[key] = load("res://assets/textures/"+key+ext)
	return textures[key]

func put(parent, node, x,y,w,h):
	node.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(node)
	node.position = Vector2(x,y)
	node.size = Vector2(w,h)
	return node

func layer(parent,x,y,w,h):
	return put(parent,Control.new(),x,y,w,h)

func paint(parent,x,y,w,h,tint):
	var node = ColorRect.new()
	node.color = Color(tint)
	return put(parent,node,x,y,w,h)

func gradient(parent,x,y,w,h,colors,stops):
	var texture = GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray(colors)
	texture.gradient.offsets = PackedFloat32Array(stops)
	texture.fill_to = Vector2.DOWN
	var node = TextureRect.new()
	node.texture = texture
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	return put(parent,node,x,y,w,h)

func style(bg, edge, radius, border = 3, shadow = "", depth = 0):
	var s = StyleBoxFlat.new()
	s.bg_color = Color(bg)
	s.border_color = Color(edge)
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	if depth:
		s.shadow_color = Color(shadow)
		s.shadow_size = 1
		s.shadow_offset = Vector2(0,depth)
	return s

func panel(parent,x,y,w,h,bg = "fff6df",edge = "ffd292",radius = 54,depth = 0,shadow = "8c4927"):
	var node = Panel.new()
	node.add_theme_stylebox_override("panel",style(bg,edge,radius,4,shadow,depth))
	return put(parent,node,x,y,w,h)

func picture(parent,key,x,y,w,h,tint = Color.WHITE):
	var node = TextureRect.new()
	node.texture = art(key)
	if key in OBJECTS or key in CATS or key in SHEETS.parts or key in SHEETS.toys or key in SHEETS.wonders:
		node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	node.modulate = tint
	return put(parent,node,x,y,w,h)

func fit(font, s, px, width):
	return mini(px,floori(px*width/maxf(1,font.get_string_size(str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)))

func label(parent,s,x,y,w,h,px = 44,tint = INK,font = BODY,outline = 0,wrap = false):
	var node = Label.new()
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	node.add_theme_font_override("font",font)
	node.add_theme_color_override("font_color",tint)
	node.add_theme_constant_override("line_spacing",-3)
	if outline:
		node.add_theme_constant_override("outline_size",outline)
		node.add_theme_color_override("font_outline_color",Color("24172599"))
	if wrap:
		node.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		for line in str(s).split("\n"):
			px = fit(font,line,px,w-3)
	node.add_theme_font_size_override("font_size",maxi(1,px))
	put(parent,node,x,y,w,h)
	node.text = str(s)
	return node

func button(parent,s,x,y,w,h,fn,kind = "gold",px = 46,icon = "",off = false):
	var node = Button.new()
	var palette = PALETTE[kind]
	var radius = int(minf(h*0.46,64))
	var normal = style(palette[0],palette[1],radius,4,palette[2],8)
	var pressed = normal.duplicate()
	pressed.bg_color = pressed.bg_color.darkened(0.10)
	pressed.shadow_offset.y = 2
	for state in ["normal","hover","disabled"]:
		node.add_theme_stylebox_override(state,normal)
	node.add_theme_stylebox_override("pressed",pressed)
	node.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	node.focus_mode = FOCUS_NONE
	put(parent,node,x,y,w,h)
	node.mouse_filter = MOUSE_FILTER_STOP
	node.disabled = off
	if off:
		node.modulate = Color(0.73,0.75,0.76,0.84)
	else:
		node.pressed.connect(fn)
	var ink = Color(palette[3])
	var pad = 0
	if icon:
		var side = minf(h*0.63,px*1.52)
		var tint = ink if icon in ["paw","back","gear","close","bowl","sound","mute","mail","hint","save","share","restart","check"] else Color.WHITE
		var ix = (w-side)*0.5
		if str(s) != "":
			pad = side + 10
			ix = maxf(17,(w - pad - BODY.get_string_size(str(s),HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)*0.5)
		picture(node,icon,ix,(h-side)*0.5,side,side,tint)
	if str(s) != "":
		label(node,s,pad+12,0,w-pad-24,h,px,ink)
	node.pivot_offset = node.size*0.5
	node.button_down.connect(func(): node.scale = Vector2.ONE*0.96)
	node.button_up.connect(func(): node.scale = Vector2.ONE)
	return node

func field(parent,initial,placeholder,limit,x,y,w):
	var node = LineEdit.new()
	node.add_theme_font_override("font",BODY)
	node.add_theme_font_size_override("font_size",47)
	node.add_theme_color_override("font_color",INK)
	node.add_theme_color_override("font_placeholder_color",Color("778586"))
	node.add_theme_color_override("caret_color",INK)
	for state in ["normal","focus"]:
		node.add_theme_stylebox_override(state,style("fffdf5","cf9967",30))
	node.text = initial
	node.placeholder_text = placeholder
	node.max_length = limit
	node.alignment = HORIZONTAL_ALIGNMENT_CENTER
	node.select_all_on_focus = true
	put(parent,node,x,y,w,106)
	node.mouse_filter = MOUSE_FILTER_STOP
	node.text_submitted.connect(func(_value): node.release_focus())
	return node

func stars_row(parent,n,x,y,side,animate = false):
	for i in 3:
		var star = picture(parent,"star",x+i*side,y,side,side)
		if i >= n:
			star.modulate = Color("916f5870")
		elif animate:
			star.pivot_offset = star.size*0.5
			star.scale = Vector2.ZERO
			star.create_tween().tween_property(star,"scale",Vector2.ONE,0.38).set_delay(0.12*i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
