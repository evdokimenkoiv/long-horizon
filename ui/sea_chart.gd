extends Control

# A compact, touchable map. The same routes are visible with motion disabled.
const Route = preload("res://ui/project_route.gd")
const Sea = preload("res://core/archipelago.gd")
const INK = Color("214951")
const CREAM = Color("fff3cf")
const GOLD = Color("ffd069")
const GREEN = Color("217159")
const RED = Color("a13d34")
var model: Dictionary
var selected = 2
var elapsed = 0.0
var targets = []
var portrait_only = -1
var worried = false
var wages = [0,0,0]

func setup(game,x,index):
	model = x
	selected = index
	custom_minimum_size.y = 182
	clip_contents = true
	for i in 3:
		var j = i
		var b = Button.new()
		b.name = "Leader_"+str(i)
		b.accessibility_name = GameText.message(Sea.NAMES[i])+" · "+GameText.message(Sea.LEADERS[i])
		b.flat = true
		for mode in ["normal","hover","pressed","hover_pressed"]:
			b.add_theme_stylebox_override(mode,StyleBoxEmpty.new())
		b.pressed.connect(func():
			game.sea_leader = j
			game.open_utility("islands",false))
		targets.append(b)
		add_child(b)
	var s = game.session.state
	for n in 3: wages[n] = s.report.get("miracle",0)
	var y = 182
	for k in 3:
		var job = Simulation.Leagues.find(x,k)
		if not job.has("funded") and not Simulation.Leagues.offered(s,job): continue
		var quay = preload("res://ui/league_quay.gd").new()
		add_child(quay)
		quay.setup(game,k,s)
		quay.set_anchors_preset(Control.PRESET_TOP_WIDE)
		quay.offset_top = y
		y += 68
		quay.offset_bottom = y
		if quay.delivered:
			for n in 3: wages[n] += Simulation.Leagues.WAGES[k][n]
	custom_minimum_size.y = y
	if s.has("joint"):
		var heading = game.label(Route.headline(s),14,Color.WHITE)
		heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		heading.add_theme_stylebox_override("normal",game.box(RED if s.security.war else GREEN,9,3))
		heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(heading)
		heading.set_anchors_preset(Control.PRESET_TOP_WIDE)
		heading.offset_top = y
		heading.offset_bottom = y+28
		var grid = GridContainer.new()
		grid.columns = mini(2,s.joint.size())
		grid.add_theme_constant_override("h_separation",4)
		grid.add_theme_constant_override("v_separation",4)
		add_child(grid)
		grid.set_anchors_preset(Control.PRESET_TOP_WIDE)
		grid.offset_top = y+36
		grid.offset_left = 4
		grid.offset_right = -4
		for id in s.joint:
			var route = Route.new()
			grid.add_child(route)
			route.setup(game,id)
		custom_minimum_size.y = y+36+88*ceili(s.joint.size()/2.0)
	resized.connect(place)
	place()
	set_process(game.map_motion and (wages[0]>0 or not x.routes.is_empty() or x.event=="mill"))
	if not is_processing(): elapsed = 1.5

func place():
	for i in targets.size():
		var w = minf(110,size.x*.46)
		targets[i].size = Vector2(w,78)
		targets[i].position = point(i)-Vector2(w*.5,36)
	queue_redraw()

func point(i):
	if i==2: return Vector2(size.x*.5,39)
	return Vector2(size.x*(.23 if i==0 else .77),136)

func _process(delta):
	elapsed = minf(3.0,elapsed+delta)
	queue_redraw()
	if elapsed>=3: set_process(false)

func pill(at,w,h,color):
	var style = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(roundi(h*.45))
	draw_style_box(style,Rect2(at-Vector2(w,h)*.5,Vector2(w,h)))

func face(c,i):
	var skin = [Color("c98157"),Color("efb882"),Color("f7c391")][i]
	var coat = [Color("296981"),Color("765799"),Color("d68037")][i]
	draw_circle(c+Vector2(0,6),24,GOLD if selected==i else CREAM,true,-1,true)
	draw_circle(c+Vector2(0,6),21,coat,true,-1,true)
	draw_circle(c+Vector2(0,1),16,Color("713e31"),true,-1,true)
	draw_circle(c+Vector2(0,4),13,skin,true,-1,true)
	for d in [-1,1]:
		var eye = c+Vector2(5*d,3)
		draw_circle(eye,1.9,INK,true,-1,true)
		if i==1: draw_arc(eye,4.7,0,TAU,20,INK,1.4,true)
		else: draw_circle(eye+Vector2(3*d,4),2.3,Color("e27b5a"),true,-1,true)
	var upset = worried if portrait_only>=0 else model.dispute>0 or (i==2 and model.fed<18) or model.get("reaction",[0,0,0])[i]<0
	draw_arc(c+Vector2(0,13 if upset else 6),5,PI*1.2 if upset else .2*PI,PI*1.8 if upset else .8*PI,14,INK,1.7,true)
	if i==0:
		pill(c-Vector2(0,11),34,14,CREAM)
		pill(c-Vector2(0,5),28,5,INK)
		draw_circle(c-Vector2(0,11),3,GOLD)
	elif i==1:
		pill(c-Vector2(0,10),30,10,Color("c45b37"))
		for d in [-1,1]: draw_circle(c+Vector2(6*d,-10),5,GOLD,true,-1,true)
	else:
		pill(c-Vector2(0,11),26,14,GOLD)
		pill(c-Vector2(0,7),28,4,Color("d86e42"))
		pill(c-Vector2(0,4),42,5,GOLD)

func _draw():
	if portrait_only>=0:
		var factor = minf(1.0,size.x/52.0)
		draw_set_transform(size*.5,0,Vector2.ONE*factor)
		face(Vector2(0,-5),portrait_only)
		return
	if not model: return
	var style = StyleBoxFlat.new()
	style.bg_color = Color("8edbd7")
	style.set_corner_radius_all(15)
	draw_style_box(style,Rect2(Vector2.ZERO,size))
	for i in 26:
		var at = Vector2(9+fmod(i*71.0,maxf(1,size.x-24)),12+(i*29)%156)
		draw_line(at,at+Vector2(9,0),Color("c3f1e5"),2,true)
	for i in 2:
		var score = Sea.Ties.score(model,i)
		var tint = GREEN if score>=Sea.Ties.FRIEND else RED if score<Sea.Ties.COLD else INK
		draw_dashed_line(point(2),point(i),tint,3,6,true,true)
		var inset = maxf(41,size.x*.21)
		var tag = Vector2(inset if i==0 else size.x-inset,37)
		draw_line(tag+Vector2(0,10),point(2).lerp(point(i),.48),tint,1.5,true)
		var tag_text = GameText.message("Союз" if Simulation.Leagues.find(model,i).get("active",false) else "Друзья" if score>=Sea.Ties.FRIEND else "Ссора" if score<Sea.Ties.COLD else "Торгуют")
		pill(tag,76,23,tint)
		draw_string(get_theme_default_font(),tag+Vector2(-38,5),tag_text,HORIZONTAL_ALIGNMENT_CENTER,76,14,Color.WHITE)
	var center = (point(0)+point(1))*.5
	var mood = RED if model.dispute or model.peace<Sea.Ties.COLD else GREEN if model.peace>=Sea.Ties.FRIEND else INK
	draw_dashed_line(point(0),point(1),mood,3,5,true,true)
	pill(center,60,22,mood)
	draw_string(get_theme_default_font(),center+Vector2(-30,5),GameText.message("!" if model.dispute else "Союз" if Simulation.Leagues.find(model,2).get("active",false) else "Друзья" if model.peace>=60 else "Ссора" if model.peace<40 else "Мир"),HORIZONTAL_ALIGNMENT_CENTER,60,14,Color.WHITE)
	for i in 3:
		var p = point(i)
		pill(p+Vector2(0,14),78,32,Color("408f99"))
		pill(p+Vector2(0,10),78,32,CREAM)
		pill(p+Vector2(0,8),70,28,Color("81b965"))
		face(p-Vector2(0,12),i)
		if wages[i]:
			var side = -1 if i==1 else 1
			var coin = p+Vector2(side*30,-19-5*sin(elapsed*PI))
			pill(coin,40,21,CREAM)
			draw_circle(coin-Vector2(12,0),6,Color("be741d"))
			draw_circle(coin-Vector2(12,1),5,GOLD)
			draw_line(coin-Vector2(12,4),coin-Vector2(12,-2),Color("ad6816"),1.5)
			draw_string(get_theme_default_font(),coin+Vector2(-9,5),"+"+str(wages[i]),HORIZONTAL_ALIGNMENT_CENTER,28,14,INK)
		var title = GameText.message(["Берег","Мастера","Хлебный"][i])
		var w = minf(100,size.x*.44)
		pill(p+Vector2(0,27),w,25,GOLD if selected==i else INK)
		draw_string(get_theme_default_font(),p+Vector2(-w*.5,32),title,HORIZONTAL_ALIGNMENT_CENTER,w,14,INK if selected==i else Color.WHITE)
	if model.dispute:
		pill(Vector2(size.x*.5,95),72,26,RED)
		draw_string(get_theme_default_font(),Vector2(size.x*.5-36,100),GameText.message("Спор"),HORIZONTAL_ALIGNMENT_CENTER,72,15,Color.WHITE)
	var shared = model.event=="split" and model.routes.size()==2
	if shared:
		var ship = Vector2(size.x*.5,96)
		for side in [-1,1]:
			draw_dashed_line(ship,ship+Vector2(side*size.x*.21,0),CREAM,3,5,true,true)
		draw_texture_rect(GameArt.get_icon("port"),Rect2(ship-Vector2(20,14),Vector2(40,28)),false)
	for r in model.routes:
		var dest = point(Sea.PORTS.find(r.to))
		var pos = point(2).lerp(dest,.49+.14*elapsed/3.0)
		pos.x += (-1 if r.to=="harbor" else 1)*26
		if shared: pos.y = 105
		else: draw_texture_rect(GameArt.get_icon("port"),Rect2(pos-Vector2(17,12),Vector2(34,24)),false)
		draw_circle(pos+Vector2(-14 if r.to=="harbor" else 14,-9),10,GREEN if r.cost==0 else INK)
		draw_string(get_theme_default_font(),pos+Vector2(-24 if r.to=="harbor" else 4,-4),str(r.units),HORIZONTAL_ALIGNMENT_CENTER,20,14,Color.WHITE)
	if model.event=="mill":
		var pos = point(1).lerp(point(2),.42+.12*elapsed/3)+Vector2(24,0)
		draw_texture_rect(GameArt.get_icon("repair"),Rect2(pos-Vector2(18,16),Vector2(36,32)),false)
