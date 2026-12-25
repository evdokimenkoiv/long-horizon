extends Button

# The marker reflects the quarter that actually paid, including a campaign's last turn.
const V = Simulation.Ideas.Ventures
const INK = Color("18494c")
const PAPER = Color("fff7df")
const GOLD = Color("ffbf39")
const RED = Color("ad4238")
const LEAF = Color("318159")
const SITES = [Vector2(.37,.72),Vector2(.22,.31),Vector2(.76,.30)]
var index = 0
var info = {}
var age = 0.0
var animate = false
var site = Vector2.ZERO

func _init():
	flat = true
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for mode in ["normal","hover","pressed","hover_pressed","disabled"]:
		add_theme_stylebox_override(mode,StyleBoxEmpty.new())
	hide()

func setup(s,motion):
	var state = V.scene(s,index)
	if info!=state: age = 0.0
	info = state
	animate = motion and not info.is_empty() and not info.paused
	set_process(animate and age<8.0)
	if info:
		accessibility_name = GameText.message(V.TITLES[index])+" · "+GameText.message(info.caption)
		tooltip_text = accessibility_name
	queue_redraw()

func place(map,area,blocked,allowed):
	hide()
	if not allowed or not info: return
	site = map.position+map.size*SITES[index]
	if area.x<44 or area.y<44: return
	for width in [clampf(map.size.x*.145,52,80),44.0]:
		var extent = Vector2.ONE*width
		if area.x<width or area.y<width: continue
		var start = (site-extent/2).clamp(Vector2.ZERO,area-extent)
		for ring in range(0,6 if width>44 else 32):
			for n in maxi(1,ring*8):
				var d = Vector2.from_angle(n*TAU/maxi(1,ring*8))*ring*8
				var r = Rect2(start+d,extent)
				if not Rect2(Vector2.ZERO,area).encloses(r): continue
				if blocked.any(func(b):return b.grow(1).intersects(r)): continue
				position = r.position
				size = extent
				blocked.append(r)
				show()
				return

func _process(delta):
	if not is_visible_in_tree(): return
	age += delta
	if age>=8.0:
		age = 8.0
		set_process(false)
	queue_redraw()

func dot(x,y,r,c):
	draw_circle(Vector2(x,y),r,c,true,-1,true)

func line(x,y,u,v,c,w=2):
	draw_line(Vector2(x,y),Vector2(u,v),c,w,true)

func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)

func _draw():
	if not info: return
	var t = age if animate else 0.0
	var live = not info.paused
	if index==0 and live and animate and t<(8.0 if info.grown and not info.damage else 4.0): shipment(t)
	var big = info.grown and not info.damage
	var k = size.x/64.0
	var center = size/2
	if site.distance_to(position+center)>size.x*.62:
		draw_line(center,site-position,INK,3,true)
		draw_line(center,site-position,PAPER,1.5,true)
		draw_circle(site-position,3,GOLD,true,-1,true)
	draw_set_transform(center,0,Vector2.ONE*k)
	var border = (GOLD if big else LEAF) if live else RED
	dot(0,2,29,Color("19334266"))
	dot(0,0,29,INK)
	dot(0,0,27,border)
	dot(0,0,24,Color("fff5d5") if live else Color("c2d0cb"))
	if animate and info.reopened and t<2.4:
		draw_arc(Vector2.ZERO,29+fmod(t,0.8)*4,0,TAU,40,GOLD,2,true)
	match index:
		0: pier(t,big,live)
		1: garden(t,big,live)
		2: school(t,big,live)
	if not live:
		for y in [-5,0,5]: line(-16,y,16,y,Color("665753"),4)
		dot(16,-17,11,PAPER)
		dot(16,-17,9,RED)
		for x in [13,19]: line(x,-22,x,-12,PAPER,3)
	elif info.damage:
		dot(16,-17,11,PAPER)
		dot(16,-17,9,RED)
		line(16,-23,16,-16,PAPER,3)
		dot(16,-12,1.6,PAPER)
	elif big or info.reopened:
		dot(16,-17,11,PAPER)
		dot(16,-17,9,LEAF)
		if info.reopened:
			line(11,-17,15,-13,PAPER,2.5)
			line(15,-13,21,-21,PAPER,2.5)
		else:
			for y in [-16,-11]:
				line(11,y,16,y-5,PAPER,2.4)
				line(16,y-5,21,y,PAPER,2.4)
	if info.damage:
		for n in 3:
			dot(n*12-12,19,5,INK)
			dot(n*12-12,19,3.5,RED if n<info.damage else GOLD)
	draw_set_transform(Vector2.ZERO)

func pier(t,big,live):
	var lift = sin(t*PI)*1.5
	box(-15,-10,23,16,Color("cb884a"))
	for x in [-12,-6,0,6]: line(x,-9,x,5,PAPER,1)
	draw_colored_polygon([Vector2(-20,-8),Vector2(-5,-19),Vector2(12,-8)],Color("bf4e36"))
	box(-11,-6,12,11,INK)
	if live:
		for x in [-8,-3]: dot(x,-2,2.6,Color("fa7043"))
		for y in [12,16]: line(-14,y,14,y,Color("3298af"),2)
	var dx = sin(t*PI*.5)*4
	var y = 8+lift
	draw_colored_polygon([Vector2(dx-16,y),Vector2(dx+16,y),Vector2(dx+10,y+6),Vector2(dx-10,y+6)],INK)
	line(dx-15,y,dx+15,y,Color("e78534"),2)
	if live:
		for x in ([-10,-2,6] if big else [-2]):
			box(dx+x,y-7,7,6,GOLD)
			dot(dx+x+3,y-7,2,RED)
		line(dx+10,y-8,dx+10,y-15,INK)
		box(dx+10,y-15,6,4,RED)

func garden(t,big,live):
	line(-16,11,16,11,Color("82aa48"),5)
	for x in ([-12,0,12] if big else [-6,7]):
		line(x,10,x,-5,Color("95613d"),3)
		dot(x,-5,9,LEAF if live else Color("788a73"))
		dot(x-2,-9,6,Color("95bb43") if live else Color("93a18b"))
		if live:
			for d in [-4,3]: dot(x+d,-5+d*.45,2.8,Color("ef5440"))
	if live:
		for n in 8:
			var u = fmod(t+n*.17,1.0)
			dot(-16+32*u,10-sin(u*PI)*11,1.8,Color("4fc5ed"))

func school(t,big,live):
	for x in [-15,15]: line(x,-6,x,10,Color("965237"),3)
	for i in 6:
		var x = -18+i*6
		var color = Color("de6947") if i%2 else GOLD
		box(x,-12,6,7,color)
		dot(x+3,-5,3,color)
	box(-18,8,36,5,Color("9d5a39"))
	if live:
		for x in ([-11,0,11] if big else [-7,7]):
			dot(x,5,4,Color("32829b"))
			dot(x,0,4,INK)
			dot(x,1,3,Color("f4b670"))
		for n in 6:
			var dir = Vector2.from_angle(t*2+n*TAU/6)
			draw_line(Vector2(0,-14)+dir*4,Vector2(0,-14)+dir*8,INK,3,true)
		dot(0,-14,6,INK)
		dot(0,-14,3,GOLD)

# Follow the west coast to Lina rather than drawing a straight line through town.
func shipment(t):
	var chart = get_parent()
	if not chart.show_partners: return
	var map = chart.plate()
	var start = map.position+map.size*Vector2(.42,.963)
	var target = chart.partner_center(map,0)
	var bend = Vector2(maxf(15,map.position.x+map.size.x*.045),start.y)
	var end = Vector2(bend.x,target.y+36)
	var u = fmod(t,4.0)/4.0
	if u>.94: return
	var pos = start.lerp(bend,smoothstep(.04,.44,u)) if u<.44 else bend.lerp(end,smoothstep(.44,.9,u))
	var p = pos-position
	if u>.85:
		draw_circle(p,8,INK,true,-1,true)
		draw_circle(p,6,GOLD,true,-1,true)
		draw_circle(p,3,PAPER,true,-1,true)
		return
	draw_set_transform(p,0,Vector2.ONE*clampf(map.size.x/420.0,.8,1.3))
	for n in [-1,1]: line(6,n*4,17+sin(t*12)*2,n*5,PAPER,1.5)
	draw_colored_polygon([Vector2(-16,-3),Vector2(12,-3),Vector2(9,5),Vector2(-10,5)],INK)
	line(-12,0,10,0,Color("ec8852"),3)
	box(4,-11,6,8,PAPER)
	for x in ([-11,-4] if info.grown and not info.damage else [-5]):
		box(x,-9,6,6,GOLD)
		dot(x+3,-9,2.4,RED)
	line(-11,7,10,7,PAPER,1.5)
	draw_set_transform(Vector2.ZERO)
