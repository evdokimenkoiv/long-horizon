extends RefCounted

const J = preload("res://core/research.gd")
const D = preload("res://core/discoveries.gd")
const R = preload("res://core/reciprocity.gd")
const WHY = ["Только с капельным поливом заряда хватит до утра.","На весь путь заряда мало. Парус сбережёт его для штиля."]
const ROLE = ["Капельный полив бережёт воду","Аккумулятор питает насос ночью","Парус экономит заряд","Аккумулятор крутит винт в штиль"]

class Diagram extends Control:
	var k
	var ready_parts
	func _init(index,parts):
		k = index
		ready_parts = parts
		custom_minimum_size.y = 62
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw():
		var ink = Color("164956")
		for n in 3:
			var x = (n+0.5)*size.x/3
			if n: draw_string(ThemeDB.fallback_font,Vector2(n*size.x/3-7,37),"+",HORIZONTAL_ALIGNMENT_LEFT,-1,20,ink)
			draw_set_transform(Vector2(x,30))
			draw_circle(Vector2.ZERO,27,Color("d4f4dc") if ready_parts[n] else Color("e4eaee"))
			if n==2:
				draw_rect(Rect2(-16,-11,31,22),ink,false,3)
				draw_rect(Rect2(15,-5,4,10),ink)
				for z in 3: draw_rect(Rect2(-12+9*z,-7,7,14),Color("32a36c") if ready_parts[n] else Color("94a6aa"))
			elif n==1 and k==0:
				draw_colored_polygon(PackedVector2Array([Vector2(0,-18),Vector2(-11,1),Vector2(11,1)]),Color("299ad1"))
				draw_circle(Vector2(0,4),11,Color("299ad1"))
				draw_circle(Vector2(-4,6),3,Color.WHITE)
			elif n==1:
				draw_colored_polygon(PackedVector2Array([Vector2(-12,10),Vector2(6,-18),Vector2(6,10)]),Color("ee9044"))
				draw_line(Vector2(7,-18),Vector2(7,15),ink,3)
			elif k==0:
				draw_polyline(PackedVector2Array([Vector2(-16,14),Vector2(-16,-4),Vector2(0,-17),Vector2(16,-4),Vector2(16,14),Vector2(-16,14)]),ink,3,true)
				for dx in [-8,0,8]:
					draw_line(Vector2(dx,13),Vector2(dx,3),ink,2)
					draw_circle(Vector2(dx,2),4,Color("5bb552"))
			else:
				draw_rect(Rect2(-12,-12,24,12),ink)
				for dx in [-9,-2,5]: draw_rect(Rect2(dx,-9,4,6),Color("fff1a4"))
				draw_colored_polygon(PackedVector2Array([Vector2(-20,2),Vector2(20,2),Vector2(10,13),Vector2(-10,13)]),Color("ed8846"))
			if not ready_parts[n]:
				draw_circle(Vector2(18,18),10,ink)
				draw_string(ThemeDB.fallback_font,Vector2(14,24),"?",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
			draw_set_transform(Vector2.ZERO)

static func entry(game,v):
	var s = game.session.preview()
	var k = 0
	var text = "Общие опыты"
	for a in 2:
		if J.blocked(s,a)=="":
			k = a
			text = "Начать общий опыт"
			break
		if R.received(s,a*2): k = a
	for a in 2:
		if text=="Общие опыты" and J.projects(s).get(J.KEYS[a],0)>=s.turn: k = a
	var b = game.button(GameText.message(text)+" ›",func():
		game.research_index = k
		game.open_utility("research"),text=="Начать общий опыт")
	b.name = "Research"
	v.add_child(b)

static func render(game,v,frame):
	var s = game.session.preview()
	var k = game.research_index
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for a in 2:
		var tab = game.button(["Ферма","Паром"][a],func():
			game.research_index = a
			game.open_utility("research",false),a==k)
		tab.name = "Experiment_"+str(a)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(tab)
	var t = J.projects(s).get(J.KEYS[k],0)
	var box = game.panel(v,Color("e1f4eb") if t else Color("fff3d4"))
	box.add_child(game.label(J.TITLES[k],19,game.INK,true))
	var parts = [not D.record(s,2*k).is_empty(),not R.received(s,2*k).is_empty(),not R.received(s,1).is_empty()]
	box.add_child(Diagram.new(k,parts))
	box.add_child(game.label(WHY[k],15,game.INK,true))
	box.add_child(game.label(GameText.message("Наш остров")+" · "+GameText.message(D.TITLES[2*k]),16,game.INK,true))
	for n in 2:
		var i = 2*k if n==0 else 1
		var who = D.H.HOST[i]
		var line = HBoxContainer.new()
		box.add_child(line)
		line.add_child(preload("res://ui/voices.gd").portrait(who,1,42))
		var words = VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(words)
		words.add_child(game.label(Simulation.Sea.NAMES[who],15,game.INK,true))
		words.add_child(game.label(ROLE[2*k+n],15,game.INK,true))
		var trust = D.H.trust(s,i)
		if not t and trust<R.MIN_TRUST:
			words.add_child(game.label(GameText.format("Доверие · %d",[trust])+" / 40",14,game.WARNING_INK,true))
		if parts[n+1]:
			if R.received(s,i).turn>s.turn: words.add_child(game.label("В плане",14,game.GREEN,true))
		elif D.record(s,i).get("mode")=="keep":
			words.add_child(game.label("Образец остался дома. Опыт недоступен.",14,game.WARNING_INK,true))
		elif s.turn<Simulation.turn_limit(s):
			var go = game.button(GameText.message(R.NAMES[i])+" ›",func():
				game.tech_index = i
				game.open_utility("discover"))
			go.name = "Part_"+str(i)
			box.add_child(go)
	frame.add_child(game.label(J.EFFECTS[k],16,game.GREEN if t else game.INK,true))
	if t:
		if t>s.turn: box.add_child(game.label("В плане",16,game.INK,true))
		else: frame.add_child(game.label(GameText.format("Ход %d",[t-s.heirs.from-D.H.YEARS])+" · "+GameText.format("Всего +%d",[(s.turn-t+1)*J.YIELD[k]]),16,game.GREEN,true))
		return
	var reason = J.blocked(s,k)
	if reason:
		if reason=="Сначала собери обе детали." and [k*2,1].any(func(i): return D.record(s,i).get("mode")=="keep"): return
		box.add_child(game.label(reason,15,game.WARNING_INK,true))
		return
	var launch = game.button("Испытать бесплатно",func():
		game.close_future()
		game.queue({"type":"research","choice":J.KEYS[k]}),true)
	launch.name = "LaunchResearch"
	frame.add_child(launch)
