extends RefCounted

const INK = Color("21484d")
const CREAM = Color("fff3cd")
const SUN = Color("ffce46")
const RED = Color("ef5941")
const BLUE = Color("247b9e")

static func view(s: Dictionary) -> Dictionary:
	var r = s.report
	var power = clampi(r.get("energy_ratio",100),0,100)
	var quiet = s.security.war or r.get("food_sold",1)*4 < r.get("food_need",1)*3 or power < 65
	var lively = not quiet and s.wellbeing >= 70 and r.get("food_sold",0) >= r.get("food_need",1)
	var built = 0
	for region in s.regions:
		for key in ["roads","school","power"]: built += region.built[key]
	var district = mini(3,built + int(s.has("prosperity_turn")) + int(s.get("chapter",{}).get("stage",0) == 3 and s.chapter.outcomes[2].choice != "pass"))
	return {"level":district,"quiet":quiet,"lively":lively,"power":power,"sailing":lively and s.has("prosperity_turn"),"music":lively and r.get("services_sold",0)*4 >= r.get("service_need",1)*3}

static func house(c: CanvasItem, at: Vector2, floors: int, roof: Color, lit: bool, closed: bool):
	var top = at-Vector2(0,10*floors+4)
	c.draw_rect(Rect2(at+Vector2(-12,-2),Vector2(24,4)),Color("25454688"))
	c.draw_rect(Rect2(top-Vector2(10,0),Vector2(20,at.y-top.y)),INK)
	c.draw_rect(Rect2(top-Vector2(8.5,0),Vector2(17,at.y-top.y-1)),CREAM)
	c.draw_rect(Rect2(top+Vector2(5,0),Vector2(4,at.y-top.y-1)),Color("e1ac68"))
	c.draw_colored_polygon([top+Vector2(-13,2),top-Vector2(0,9),top+Vector2(13,2)],INK)
	c.draw_colored_polygon([top+Vector2(-10,1),top-Vector2(0,7),top+Vector2(10,1)],roof)
	for i in floors-1:
		for x in [-6,1]:
			var pane = Rect2(top+Vector2(x,4+i*10),Vector2(4,6))
			c.draw_rect(pane,INK)
			if lit: c.draw_rect(pane.grow(-.7),SUN)
	c.draw_rect(Rect2(at-Vector2(6,9),Vector2(12,9)),INK)
	if closed:
		for y in [2,5,8]: c.draw_line(at-Vector2(5,y),at+Vector2(5,-y),Color("8ca1a1"),2)
	else:
		for j in 5: c.draw_rect(Rect2(at+Vector2(-10+j*4,-11),Vector2(4,4)),roof if j%2==0 else CREAM)
		if lit: c.draw_rect(Rect2(at-Vector2(5,6),Vector2(7,5)),SUN)

static func person(c: CanvasItem, p: Vector2, shirt: Color, stride: float, tall: float = 1.0):
	var hip = p-Vector2(0,6*tall)
	var face = p-Vector2(0,(16+absf(stride))*tall)
	for dx in [-1,1]:
		c.draw_line(hip,p+Vector2(dx*(2+stride),0),INK,2.4*tall,true)
	c.draw_line(hip,face+Vector2(0,3*tall),shirt,7*tall,true)
	c.draw_circle(face,4.6*tall,INK,true,-1,true)
	c.draw_circle(face+Vector2(.6,1)*tall,3.7*tall,Color("ffc18c"),true,-1,true)
	c.draw_arc(face,4*tall,PI,TAU,10,Color("733e26"),2.8*tall,true)

static func kite(c: CanvasItem, foot: Vector2, t: float):
	var kid = foot+Vector2(7*sin(t*1.6),0)
	var tip = foot+Vector2(30+9*sin(t*1.3),-48+6*cos(t*2))
	c.draw_polyline([kid-Vector2(0,9),kid.lerp(tip,.55),tip],INK,1.3,true)
	c.draw_colored_polygon([tip+Vector2(-9,0),tip-Vector2(0,10),tip+Vector2(9,0),tip+Vector2(0,13)],RED)
	c.draw_colored_polygon([tip+Vector2(-9,0),tip-Vector2(0,10),tip+Vector2(0,13)],SUN)
	c.draw_polyline([tip+Vector2(-9,0),tip-Vector2(0,10),tip+Vector2(9,0),tip+Vector2(0,13),tip+Vector2(-9,0)],INK,1.4,true)
	c.draw_polyline([tip+Vector2(0,13),tip+Vector2(5*sin(t*3),18),tip+Vector2(7*cos(t*3),25)],RED,2,true)
	person(c,kid,RED,sin(t*6),.84)

static func musician(c: CanvasItem, p: Vector2, t: float):
	person(c,p,BLUE,.4*sin(t*5),1.2)
	c.draw_line(p-Vector2(3,10),p+Vector2(12,-16),INK,3,true)
	c.draw_circle(p-Vector2(2,9),6,Color("b75b21"),true,-1,true)
	c.draw_circle(p-Vector2(2,9),4.6,SUN,true,-1,true)
	c.draw_circle(p-Vector2(2,9),2,INK,true,-1,true)
	for j in 2:
		var u = fmod(t*.62+j*.5,1.0)
		var n = p+Vector2(12+4*sin(u*TAU),-19-u*17)
		var color = Color(INK,1-smoothstep(.72,1,u))
		c.draw_circle(n,2.8,color,true,-1,true)
		c.draw_polyline([n+Vector2(2,0),n+Vector2(2,-8),n+Vector2(6,-6)],color,2,true)

static func boat(c: CanvasItem, p: Vector2, t: float):
	p.y += 1.8*sin(t*3)
	c.draw_line(p+Vector2(-18,6),p+Vector2(13,6),CREAM,2,true)
	c.draw_colored_polygon([p+Vector2(-15,0),p+Vector2(15,0),p+Vector2(9,6),p+Vector2(-10,6)],INK)
	c.draw_line(p,p-Vector2(0,24),INK,2,true)
	c.draw_colored_polygon([p-Vector2(1,23),p-Vector2(1,2),p-Vector2(14,2)],CREAM)
	c.draw_colored_polygon([p+Vector2(2,-18),p+Vector2(2,-2),p+Vector2(12,-2)],RED)

static func map_scene(c: CanvasItem, map: Rect2, life: Dictionary, t: float):
	var zoom = clampf(map.size.x/520,.68,1.7)
	c.draw_set_transform(map.position+map.size*Vector2(.36,.245),0,Vector2.ONE*zoom)
	for j in life.level+1:
		var at = Vector2((j-1.5)*18,absf(j-1.5)*3)
		house(c,at,1+int(life.level>=2 and j==1)+int(life.level==3 and j==1),[RED,BLUE,RED,BLUE][j],life.power>j*25,life.quiet)
	c.draw_set_transform(map.position+map.size*Vector2(.16,.42),0,Vector2.ONE*zoom)
	if life.lively: kite(c,Vector2.ZERO,t)
	if not life.quiet: person(c,Vector2(21+10*sin(t),1),BLUE,sin(t*6))
	if life.music:
		c.draw_set_transform(map.position+map.size*Vector2(.55,.525),0,Vector2.ONE*zoom)
		musician(c,Vector2.ZERO,t)
	if life.sailing:
		c.draw_set_transform(map.position+map.size*Vector2(.27+.065*sin(t*.7),.96),0,Vector2.ONE*zoom)
		boat(c,Vector2.ZERO,t)
	c.draw_set_transform(Vector2.ZERO)

static func household(c: CanvasItem, phase: int, who: int, at: Vector2, t: float):
	c.draw_circle(at-Vector2(0,12),28,CREAM,true,-1,true)
	person(c,at-Vector2(10,0),[RED,BLUE,Color("388160")][who],0,1.35)
	person(c,at+Vector2(10,0),BLUE if who!=1 else RED,0,1.25)
	if phase == 2: person(c,at+Vector2(0,4),SUN,sin(t*4),.84)
	elif phase == 1 and who != 1: person(c,at-Vector2(2,7),SUN,0,.5)
	if phase == 2 and who==2:
		c.draw_line(at+Vector2(4,0),at+Vector2(4,-17),INK,1.4,true)
		c.draw_colored_polygon([at+Vector2(4,-17),at+Vector2(13,-14),at+Vector2(4,-11)],RED)
