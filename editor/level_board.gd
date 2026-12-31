extends "res://ui/board.gd"

var all_cells = {}
var editing = true
var sources = []
var fixed_ids = {}
var hybrid = false

func _draw():
	super._draw()
	if not g:
		return
	for i in all_cells:
		var pos = all_cells[i]*3.0
		if i not in geo.pos:
			if editing:
				draw_circle(pos,70,Color("17373988"))
				draw_arc(pos,69,0,TAU,32,Color("77ac99"),3,true)
				draw_string(Kit.BODY,pos+Vector2(-56,15),"+",HORIZONTAL_ALIGNMENT_CENTER,112,54,Color("aedbba"))
			else:
				continue
		if i in sources:
			draw_arc(pos,85,0,TAU,36,Color("ffde62"),12,true)
		var badge = pos+Vector2(-46,-55)
		draw_circle(badge,29,Color("116b56") if hybrid and i in fixed_ids else Color("102b38"))
		draw_string(Kit.BODY,badge+Vector2(-30,13),str(i),HORIZONTAL_ALIGNMENT_CENTER,60,36,Color("ffedbc"))
		var hp = g.block.get(i,{}).get("hp",g.ice.get(i,g.weed.get(i,0)))
		if hp:
			draw_circle(pos+Vector2(-48,47),28,Color("ab4226"))
			draw_string(Kit.BODY,pos+Vector2(-80,59),str(hp),HORIZONTAL_ALIGNMENT_CENTER,64,34,Color.WHITE)
