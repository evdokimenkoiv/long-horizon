extends Control

# One travelling shot, in landscape coordinates. The same clock drives the
# camera and all the actors, so unfolding the phone cannot restart the shot.
const DURATION = 7.0
const TRUCK = preload("res://art/map/produce-truck.svg")
const MARKET = preload("res://art/map/market.svg")
const HARVEST = preload("res://art/map/harvest.svg")
const INK = Color("#34464c")
const LAMP = Color("#ffd678")
var time = 0.0

func seek(seconds: float) -> void:
	time = clampf(seconds,0.0,DURATION)
	modulate.a = 1.0-smoothstep(6.4,DURATION,time)
	queue_redraw()

func shape(points: PackedVector2Array, fill: Color) -> void:
	draw_colored_polygon(points,fill)

func stroke(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	draw_line(a,b,color,width,true)

func disc(point: Vector2, radius: float, color: Color) -> void:
	draw_circle(point,radius,color,true,-1,true)

func ridge(left: float, right: float, bottom: float, level: float, height: float, phase: float, fill: Color) -> void:
	var edge = PackedVector2Array([Vector2(left,bottom)])
	var x = left
	while x < right+15:
		edge.append(Vector2(x,level+height*(sin(x*0.009+phase)+0.43*sin(x*0.021+phase))))
		x += 14
	edge.append(Vector2(x-14,bottom))
	shape(edge,fill)

func clouds(left: float, right: float, top: float, sky_height: float, camera: float, dusk: float) -> void:
	var fill = Color("#ffefd3").lerp(Color("#c6a7ad"),dusk)
	for i in range(-2,12):
		var x = i*149.0-camera*0.16+time*2
		if x < left-48 or x > right+48: continue
		var y = top+sky_height*(0.26+0.14*sin(i*2.6))
		for puff in [Vector3(-14,0,8),Vector3(-4,-4,12),Vector3(8,-2,10),Vector3(19,1,6)]:
			disc(Vector2(x+puff.x,y+puff.y),puff.z,fill)

func mill() -> void:
	shape([Vector2(83,14),Vector2(93,-37),Vector2(110,-37),Vector2(120,14)],Color("#f6ddaf"))
	shape([Vector2(88,-36),Vector2(102,-52),Vector2(116,-36)],Color("#a85847"))
	var hub = Vector2(102,-35)
	for i in range(4):
		var arm = Vector2.from_angle(time*0.85+i*PI/2)
		var side = arm.orthogonal()
		stroke(hub,hub+arm*33,INK,2)
		shape([hub+arm*10,hub+arm*31,hub+arm*31+side*7,hub+arm*14+side*5],Color("#fff1c2"))
	disc(hub,3,INK)

func fields() -> void:
	shape([Vector2(-180,8),Vector2(163,-1),Vector2(213,22),Vector2(-190,47)],Color("#e7b64e"))
	for i in range(32):
		var x = -130+i*10.0
		var root = Vector2(x,17+5*sin(i*1.8))
		var tip = root+Vector2(2+sin(time*3+i)*1.7,-12)
		stroke(root,tip,Color("#a67435"),1.5)
		for j in range(3):
			var p = tip+Vector2(0,j*2.4)
			stroke(p,p+Vector2(-3,-3),Color("#ffe29b"),2)
			stroke(p,p+Vector2(3,-4),Color("#ffda77"),2)

func house(x: float, base: float, width: float, height: float, wall: Color, roof: Color, light: float) -> void:
	var top = base-height
	draw_rect(Rect2(x,top,width,height),wall)
	draw_rect(Rect2(x+width*0.72,top-11,5,13),roof)
	shape([Vector2(x-4,top+1),Vector2(x+width*0.43,top-16),Vector2(x+width+4,top+1)],roof)
	for row in range(2):
		for col in range(2):
			var p = Vector2(x+width*(0.16+0.47*col),top+height*(0.17+row*0.45))
			var w = Vector2(width*0.22,height*0.24)
			draw_rect(Rect2(p-Vector2.ONE,w+Vector2.ONE*2),INK)
			draw_rect(Rect2(p,w),Color("#63868c").lerp(LAMP,light))
			if light > 0:
				disc(p+w/2,w.length()*0.82,Color(1,0.81,0.35,0.13*light))
			stroke(p+Vector2(w.x/2,0),p+Vector2(w.x/2,w.y),INK,1)

func person(feet: Vector2, coat: Color, reach: float) -> void:
	var hip = feet+Vector2(0,-10)
	var head = feet+Vector2(0,-25)
	stroke(hip,feet+Vector2(-3,0),INK,2.8)
	stroke(hip,feet+Vector2(4,0),INK,2.8)
	stroke(hip,head+Vector2(0,6),coat,8)
	disc(head,5,Color("#db956b"))
	draw_arc(head,5,PI,TAU,10,INK,2.4,true)
	stroke(head+Vector2(-1,8),head+Vector2(-5-reach*6,14-reach*7),coat,3)

func tree(x: float, y: float, scale_factor: float, dusk: float) -> void:
	var trunk = Vector2(x,y)
	var crown = trunk+Vector2(sin(time*1.8+x)*1.4,-28)*scale_factor
	stroke(trunk,crown,Color("#785847"),4*scale_factor)
	for lobe in [Vector3(-7,2,9),Vector3(4,3,11),Vector3(0,-6,11)]:
		disc(crown+Vector2(lobe.x,lobe.y)*scale_factor,lobe.z*scale_factor,Color("#478a70").lerp(Color("#33495a"),dusk))
	disc(crown+Vector2(-3,-9)*scale_factor,6*scale_factor,Color("#83aa72").lerp(Color("#536277"),dusk))

func _draw() -> void:
	if size.x <= 0 or size.y <= 0: return
	var zoom = minf(size.x/213.0,size.y/225.0)
	var camera = lerpf(87,412,smoothstep(0.65,3.65,time))+85*smoothstep(4.65,6.15,time)
	var anchor = Vector2(size.x*0.48,size.y*0.57)
	var left = -anchor.x/zoom
	var right = (size.x-anchor.x)/zoom
	var top = -anchor.y/zoom
	var bottom = (size.y-anchor.y)/zoom
	var dusk = smoothstep(4.3,6.1,time)
	draw_set_transform(anchor,0,Vector2.ONE*zoom)
	var sky = Color("#84d7d3").lerp(Color("#475b86"),dusk)
	var horizon = Color("#ffdfad").lerp(Color("#eeaf91"),dusk)
	draw_polygon([Vector2(left,top),Vector2(right,top),Vector2(right,0),Vector2(left,0)],[sky,sky,horizon,horizon])
	var sun = Vector2(lerpf(left+(right-left)*0.27,right-36,time/DURATION),lerpf(top*0.62,-36,dusk))
	disc(sun,23,Color(1,0.91,0.62,0.18))
	disc(sun,17,Color("#ffe6a3"))
	clouds(left,right,top,-top,camera,dusk)
	for i in range(20):
		var star = Vector2(lerpf(left,right,fposmod(i*0.618,1)),lerpf(top+12,-64,fposmod(sin(i*1.78)*481,1)))
		disc(star,1.2,Color(1,0.94,0.78,dusk*0.85))
	ridge(left,right,bottom,-43,13,0.8+camera*0.002,Color("#85bfb4").lerp(Color("#76869d"),dusk))
	ridge(left,right,bottom,-17,9,1.7+camera*0.005,Color("#6eaa89").lerp(Color("#506f78"),dusk))
	draw_set_transform(anchor-Vector2(camera*zoom,0),0,Vector2.ONE*zoom)
	left += camera
	right += camera
	ridge(left,right,bottom,3,4,0,Color("#96bd72").lerp(Color("#596e67"),dusk))
	mill()
	fields()
	tree(185,7,0.9,dusk)
	tree(296,8,0.72,dusk)
	person(Vector2(24,26),Color("#497e87"),1-smoothstep(0.05,0.7,time))
	for i in range(6):
		var x = 426+i*27.0
		var b = 5+sin(i*1.9)*5
		var lit = smoothstep(4.95+i*0.15,5.24+i*0.15,time)
		var walls = [Color("#ffe2af"),Color("#efc29d"),Color("#cee0c8")]
		house(x,b,24+i%3*4,30+i%3*8,walls[i%3].lerp(Color("#ad9d99"),dusk*0.7),Color("#ab604b").lerp(Color("#634f67"),dusk),lit)
	draw_rect(Rect2(left,25,right-left,15),Color("#d6bb8f").lerp(Color("#8c8985"),dusk))
	draw_rect(Rect2(left,39,right-left,2),Color("#af986e"))
	draw_rect(Rect2(199,39,75,19),Color("#b28569"))
	for x in [215,238,261]:
		disc(Vector2(x,57),9,Color("#7dafae").lerp(Color("#657e88"),dusk))
	for x in range(199,275,12):
		stroke(Vector2(x,25),Vector2(x,15),Color("#8c6957"),2)
	stroke(Vector2(198,16),Vector2(274,16),Color("#b1805b"),2.5)
	var drive = smoothstep(0.72,3.6,time)
	var truck_x = lerpf(57,359,drive)
	var bounce = sin(time*35)*sin(drive*PI)
	var unload = smoothstep(3.60,4.08,time)
	draw_texture_rect(TRUCK,Rect2(truck_x-31,2+bounce,62,38),false)
	draw_texture_rect(MARKET,Rect2(381,-28,64,60),false)
	var crate = Vector2(truck_x-18,12+bounce).lerp(Vector2(414,10),unload)
	crate.y -= sin(unload*PI)*25
	var load_crate = smoothstep(0.06,0.66,time)
	crate = Vector2(18,10).lerp(crate,load_crate)-Vector2(0,sin(load_crate*PI)*13)
	draw_texture_rect(HARVEST,Rect2(crate-Vector2(15,9),Vector2(30,17)),false)
	var purchase = smoothstep(4.12,4.72,time)
	var walk = smoothstep(4.78,5.88,time)
	var buyer = Vector2(450+walk*33,31-absf(sin(walk*PI*4))*2)
	person(buyer,Color("#bc5448"),purchase)
	if purchase > 0:
		var apple = Vector2(422,9).lerp(buyer+Vector2(-11,-18),purchase)
		disc(apple,3.3,Color("#fb7657"))
		stroke(apple+Vector2(0,-2),apple+Vector2(2,-5),Color("#398451"),1.3)
	# The near bank frames the shot even on tall cover screens.
	ridge(left,right,bottom,54,6,0.6,Color("#599176").lerp(Color("#374f5b"),dusk))
	# The river winds away from the bridge towards the viewer.
	var river = PackedVector2Array()
	var far_bank = PackedVector2Array()
	for step in range(19):
		var depth = step/18.0
		var y = lerpf(56,bottom,depth)
		var x = 237+depth*87+sin(depth*6)*depth*45
		var half_width = 7+depth*30
		river.append(Vector2(x-half_width,y))
		far_bank.append(Vector2(x+half_width,y))
	far_bank.reverse()
	river.append_array(far_bank)
	shape(river,Color("#8acac3").lerp(Color("#657e88"),dusk))
	tree(4,73,1.27,dusk)
	tree(316,83,1.03,dusk)
	tree(614,76,1.38,dusk)
	for i in range(floori(left/29),ceili(right/29)):
		var x = i*29.0
		var p = Vector2(x,68+9*sin(i*2.0))
		stroke(p,p+Vector2(-4,-5),Color("#85aa78").lerp(Color("#556e6b"),dusk),2.2)
		stroke(p,p+Vector2(3,-7),Color("#85aa78").lerp(Color("#556e6b"),dusk),2.2)
