extends Control

# Left is the player's island. The boat sails back only after completion.
var harbor: bool
var loads: int
var age = 0.0
var visitors = false
var rescue = false

func setup(id: String, count: int, motion: bool):
	harbor = id == "harbor"
	loads = count
	custom_minimum_size = Vector2(180,82)
	mouse_filter = MOUSE_FILTER_IGNORE
	if not motion: age = 2.0
	set_process(motion and (count > 0 or rescue))

func _process(delta):
	age = minf(2.0,age+delta)
	queue_redraw()
	if age >= 2.0: set_process(false)

func picture(key: String, pos: Vector2, width: float):
	var texture = GameArt.get_icon(key)
	var extent = texture.get_size() * width / maxf(texture.get_width(),texture.get_height())
	draw_texture_rect(texture,Rect2(pos-extent/2,extent),false)

func land(at: Vector2):
	for i in 3:
		draw_set_transform(at+Vector2(0,6-i*3),0,Vector2(1,.3))
		draw_circle(Vector2.ZERO,39-i*2,[Color("50b3b0"),Color("f7c478"),Color("a7cd61")][i],true,-1,true)
	draw_set_transform(Vector2.ZERO)

static func seeder(canvas: CanvasItem, at: Vector2, zoom: float):
	canvas.draw_set_transform(at,0,Vector2.ONE*zoom)
	var ink = Color("234948")
	canvas.draw_rect(Rect2(-8,-15,14,15),ink)
	canvas.draw_rect(Rect2(-6,-13,10,9),Color("b1edf0"))
	canvas.draw_rect(Rect2(-11,-17,19,4),Color("e05634"))
	canvas.draw_rect(Rect2(-12,-4,30,10),Color("45934b"))
	canvas.draw_rect(Rect2(-23,-6,11,8),Color("ef9e30"))
	for i in 3:
		canvas.draw_line(Vector2(-22+i*4,2),Vector2(-24+i*4,9),ink,2,true)
	for x in [-5,14]:
		canvas.draw_circle(Vector2(x,6),8 if x<0 else 5,ink,true,-1,true)
		canvas.draw_circle(Vector2(x,6),3,Color("ffd260"),true,-1,true)
	canvas.draw_set_transform(Vector2.ZERO)

func _draw():
	var home = Vector2(43,48)
	var away = Vector2(size.x-43,48)
	var sea = StyleBoxFlat.new()
	sea.set_corner_radius_all(14)
	sea.bg_color = Color("a3e4e6")
	draw_style_box(sea,Rect2(Vector2.ZERO,size))
	for i in 12:
		var x = 10+fmod(i*43.0,size.x-30)
		draw_line(Vector2(x,10+i%6*13),Vector2(x+10,10+i%6*13),Color("dafbfa"),2,true)
	land(home)
	land(away)
	if harbor:
		picture("market",home+Vector2(-7,-17),50)
		for i in loads*4:
			var plank = away+Vector2(-9-i*5,1+i)
			draw_rect(Rect2(plank,Vector2(5,11)),Color("834421"))
			draw_rect(Rect2(plank,Vector2(4,8)),Color("ffbb68"))
			if i%3 == 1: draw_rect(Rect2(plank+Vector2(0,-5),Vector2(3,9)),Color("653e2b"))
		if loads == 2:
			draw_line(away-Vector2(16,-2),away-Vector2(16,32),Color("58381f"),3,true)
			draw_colored_polygon(PackedVector2Array([away+Vector2(-16,-32),away+Vector2(-32,-26),away+Vector2(-16,-21)]),Color("d03824"))
			picture("family" if visitors else "market",home+Vector2(15,-9),34)
	else:
		for i in 5:
			var start = home+Vector2(i*9-25,-5)
			draw_line(start,start+Vector2(10,9),Color("f4b433"),5,true)
		if loads == 2:
			for i in 6:
				var pos = home+Vector2(i*9-24,0)
				draw_line(pos,pos+Vector2(0,-8),Color("4e8834"),2,true)
				draw_circle(pos+Vector2(0,-9),3,Color("ffe16d"))
			seeder(self,home+Vector2(0,-12),1.0)
		if loads == 1: picture("repair",away-Vector2(7,15),36)
	if loads < 2: picture("work",away+Vector2(-9,-12),38)
	elif not harbor: picture("repair",away+Vector2(-6,-18),52)
	picture("family",away+Vector2(13,-13),37)
	var a = Vector2(64,65)
	var b = Vector2(size.x-64,65)
	if loads == 2 or rescue:
		var swap = a
		a = b
		b = swap
	var direction = signf(b.x-a.x)
	var mid = Vector2(size.x/2,22)
	for k in [-1,1]:
		draw_line(mid+Vector2(-12*direction,0),mid+Vector2(12*direction,0),Color("185960"),3,true)
		draw_line(mid+Vector2(5*direction,7*k),mid+Vector2(12*direction,0),Color("185960"),3,true)
	var boat = a.lerp(b,smoothstep(0,2,age))
	picture("port",boat,39)
	if rescue:
		gift(self,boat-Vector2(0,15),harbor)
	elif loads == 2 and harbor and visitors: picture("family",boat-Vector2(0,14),20)

static func gift(canvas: CanvasItem, at: Vector2, food: bool):
	canvas.draw_circle(at,13,Color("20605b"),true,-1,true)
	canvas.draw_circle(at,11,Color("fff2cc"),true,-1,true)
	if food:
		canvas.draw_texture_rect(preload("res://art/map/harvest.svg"),Rect2(at-Vector2(9,8),Vector2(18,16)),false)
	else:
		canvas.draw_circle(at,8,Color("cd7d26"),true,-1,true)
		canvas.draw_circle(at-Vector2(0,1),7,Color("ffcd42"),true,-1,true)
		canvas.draw_line(at-Vector2(0,5),at+Vector2(0,3),Color("ab5f26"),2,true)
