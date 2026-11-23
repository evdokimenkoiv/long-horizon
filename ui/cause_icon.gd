extends "res://ui/resource_symbol.gd"

func _draw() -> void:
	if GameArt.SOURCES.has(kind):
		var tex = GameArt.get_icon(kind)
		var extent = tex.get_size() * (minf(size.x,size.y)/maxf(tex.get_width(),tex.get_height()))
		draw_texture_rect(tex,Rect2((size-extent)/2,extent),false)
		return
	if kind not in ["water","health","shield","flag","clock"]:
		super._draw()
		return
	var c = size/2
	draw_circle(c,15,tint.lightened(.8),true,-1,true)
	match kind:
		"water":
			draw_colored_polygon(PackedVector2Array([c+Vector2(0,-12),c+Vector2(9,2),c+Vector2(7,9),c+Vector2(0,12),c+Vector2(-7,9),c+Vector2(-9,2)]),tint)
		"health":
			draw_circle(c,11,tint,true,-1,true)
			draw_line(c-Vector2(0,7),c+Vector2(0,7),Color("fff4d8"),4,true)
			draw_line(c-Vector2(7,0),c+Vector2(7,0),Color("fff4d8"),4,true)
		"shield":
			draw_colored_polygon(PackedVector2Array([c+Vector2(-10,-10),c+Vector2(10,-10),c+Vector2(8,4),c+Vector2(0,12),c+Vector2(-8,4)]),tint)
			draw_line(c-Vector2(0,7),c+Vector2(0,5),Color("fff4d8"),2,true)
		"flag":
			draw_line(c+Vector2(-8,12),c+Vector2(-8,-12),tint,3,true)
			draw_colored_polygon(PackedVector2Array([c+Vector2(-6,-11),c+Vector2(11,-8),c+Vector2(7,-1),c+Vector2(-6,-3)]),tint)
		"clock":
			draw_circle(c,11,tint,false,2,true)
			draw_polyline(PackedVector2Array([c+Vector2(0,-7),c,c+Vector2(5,3)]),tint,2,true)
