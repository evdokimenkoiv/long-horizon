extends Control
var kind = "food"
var tint = Color("e6a93a")

func _ready() -> void:
	custom_minimum_size = Vector2(32, 32)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var c = size / 2
	draw_circle(c, 15, tint.lightened(0.8))
	match kind:
		"coin":
			draw_circle(c,13,tint.darkened(.22),true,-1,true)
			draw_circle(c,11,tint,true,-1,true)
			draw_arc(c,8,PI,1.5*PI,12,Color("fff6cb"),2,true)
			draw_line(c+Vector2(0,-5),c+Vector2(0,5),Color("fff6cb"),3,true)
		"food":
			draw_line(c+Vector2(0,10),c-Vector2(0,10),tint,2,true)
			for y in [-6,0,6]:
				draw_line(c+Vector2(0,y),c+Vector2(-7,y-5),tint,3,true)
				draw_line(c+Vector2(0,y),c+Vector2(7,y-5),tint,3,true)
		"energy":
			draw_colored_polygon(PackedVector2Array([c+Vector2(2,-12),c+Vector2(-9,2),c+Vector2(-1,2),c+Vector2(-3,12),c+Vector2(10,-3),c+Vector2(2,-3)]),tint)
		"fuel":
			draw_rect(Rect2(c-Vector2(8,11),Vector2(16,22)),tint)
			for y in [-6,6]: draw_line(c+Vector2(-9,y),c+Vector2(9,y),tint.darkened(0.3),2)
		"materials":
			for i in range(4): draw_rect(Rect2(c+Vector2(-11+(i%2)*12,-8+(i/2)*9),Vector2(10,7)),tint)
		"equipment":
			draw_arc(c,8,0,TAU,24,tint,5,true)
			for i in range(8):
				var p = Vector2.from_angle(i*TAU/8)
				draw_line(c+p*7,c+p*13,tint,4,true)
		"services":
			draw_circle(c+Vector2(0,-6),5,tint)
			draw_rect(Rect2(c+Vector2(-9,2),Vector2(18,9)),tint)
		_:
			for i in range(3):
				draw_circle(c+Vector2((i-1)*5,3-i*3),7,tint.darkened(i*0.08))
				draw_arc(c+Vector2((i-1)*5,3-i*3),5,PI,TAU,16,tint.lightened(0.5),1,true)
