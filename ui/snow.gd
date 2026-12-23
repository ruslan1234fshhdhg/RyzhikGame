extends Control

var t = 0.0

func _process(delta):
	t += delta
	queue_redraw()

func _draw():
	for i in 42:
		var y = fposmod(t*(60+i*2)+i*174,size.y)
		var x = fposmod(i*187.7+40*sin(t+i),size.x)
		var p = Vector2(x,y)
		draw_circle(p,3+i%5,Color(1,1,1,0.2+i%4*0.1),true,-1,true)
		if i%6 == 1:
			draw_line(p-Vector2(12,0),p+Vector2(12,0),Color("ffffff99"),2,true)
			draw_line(p-Vector2(0,12),p+Vector2(0,12),Color("ffffff99"),2,true)
