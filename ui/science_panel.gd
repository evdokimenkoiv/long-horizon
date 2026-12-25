extends RefCounted

const S = preload("res://core/science.gd")
const H = preload("res://core/heirs.gd")
const Art = preload("res://ui/generation_art.gd")
const JOBS = ["Ника · агроном","Олег · материаловед","Майя · навигатор"]
const WHY = ["У Аси есть пекарня! Хочу вырастить для неё больше зерна.","Тим работает с мостами. Вместе научим город делать прочные балки.","Ян открыл рейсы. Вместе научим порт быстрее принимать суда."]
const EFFECT = ["Поля · еда +%d","Город · материалы +%d","Порт · услуги +%d"]
const SKILL = ["Учимся собирать больше зерна","Учимся экономнее резать балки","Учимся быстрее разгружать суда"]

# Miniature campus. Each occupied school has a roof in its team's colour.
class Campus extends Control:
	var occupied
	var center
	func _init(dates,active):
		occupied = dates
		center = active
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(76,38)
	func _draw():
		var ink = Color("205355")
		draw_line(Vector2(3,34),Vector2(73,34),ink,2)
		for i in 3:
			var x = 14+i*24
			var y = 16 if i!=1 else 12
			var on = occupied[i]>0
			var edge = ink if on else Color("8ba7a3")
			var walls = Rect2(x-9,y,18,17 if i!=1 else 21)
			draw_rect(walls,Color("fff3d2") if on else Color("e6eeed"))
			draw_rect(walls,edge,false,1.5)
			var roof = PackedVector2Array([Vector2(x-11,y+1),Vector2(x,y-7),Vector2(x+11,y+1),Vector2(x-11,y+1)])
			draw_colored_polygon(roof,Color(["ed9941","2bb5af","5198e2"][i]) if on else Color("c2d6d1"))
			draw_polyline(roof,edge,1.5,true)
			if on:
				draw_rect(Rect2(x-3,26,6,8),ink)
				for k in [-6,3]: draw_rect(Rect2(x+k,y+4,3,4),Color("e58721") if center else ink)
			else: draw_line(Vector2(x-3,24),Vector2(x+3,24),edge,2)
		if center:
			draw_line(Vector2(38,6),Vector2(38,0),ink,2)
			draw_rect(Rect2(39,0,9,4),Color("ef633d"))

class Visitor extends Control:
	var who
	func _init(i):
		who = i
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(58,58)
	func _draw():
		var skin = Color(["e7ac71","ffd2a0","b77859"][who])
		var hair = Color(["593125","a85124","33263a"][who])
		var coat = Color(["e58b2a","208d88","4579b8"][who])
		var ink = Color("302736")
		draw_circle(Vector2(29,29),28,Color("fff1d0"))
		draw_circle(Vector2(29,24),19,hair)
		if who!=1:
			for x in [13,45]: draw_circle(Vector2(x,34),9,hair)
		draw_circle(Vector2(29,25),16,skin)
		draw_circle(Vector2(23,11),8,hair)
		draw_circle(Vector2(35,12),6,hair)
		if who==1: draw_line(Vector2(13,15),Vector2(46,15),coat,5)
		for x in [22,36]:
			draw_circle(Vector2(x,25),2,ink)
			if who!=2: draw_circle(Vector2(x,25),6,ink,false,1.5,true)
		if who!=2: draw_line(Vector2(28,25),Vector2(30,25),ink,2)
		draw_arc(Vector2(29,30),5,0.35,2.8,12,ink,1.7,true)
		draw_colored_polygon(PackedVector2Array([Vector2(10,51),Vector2(19,41),Vector2(39,41),Vector2(48,51),Vector2(29,57)]),coat)
		draw_colored_polygon(PackedVector2Array([Vector2(22,41),Vector2(36,41),Vector2(29,50)]),Color.WHITE)

static func queued(g,i):
	return g.queued.any(func(c): return c.type=="invite" and c.choice==H.KEYS[i])

static func entry(game,v):
	var s = game.session.state
	var active = s.report.get("study",{}).get("center",false)
	var i = 0
	var text = GameText.format("Учёные · %d/3",[S.count(s)])
	for k in 3:
		if queued(game.session,k):
			i = k
			text = GameText.message(S.MOVES[k])+" · "+GameText.message("В плане")
			break
		if S.error(s,k)=="":
			i = k
			text = GameText.format("%s хочет к нам",[GameText.message(S.NAMES[k])])
			break
	if S.count(s)==3: text = GameText.message("Научный центр" if active else "Учёные · 3/3")
	if preload("res://ui/discoveries_panel.gd").available(s) and S.count(s)==3:
		text = GameText.message("Наука и открытия")
	if preload("res://ui/reciprocity_panel.gd").first(s)>=0: text = GameText.message("Ответ соседей")
	if s.heirs.has("inventions") and preload("res://ui/grant_panel.gd").first(s)>=0: text = GameText.message("Соседи предлагают опыт")
	var b = game.button(text+" ›",func():
		game.lab_index = i
		game.open_utility("science"))
	b.name = "Campus"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_constant_override("h_separation",0)
	b.add_theme_stylebox_override("normal",game.ticket(Color("caf1e3") if active else Color("fff1cf")))
	var style = b.get_theme_stylebox("normal")
	style.content_margin_left = 84
	for key in ["hover","pressed","focus"]:
		b.add_theme_stylebox_override(key,style)
	var campus = Campus.new(S.dates(s),active)
	campus.position = Vector2(4,5)
	b.add_child(campus)
	v.add_child(b)

static func render(game,v,frame):
	var g = game.session
	var s = g.state
	var i = game.lab_index
	var h = s.heirs
	var dates = S.dates(s)
	var study = s.report.get("study",{})
	var active = study.get("center",false)
	var tech = preload("res://ui/discoveries_panel.gd")
	preload("res://ui/science_legacy_panel.gd").entry(game,v)
	if s.heirs.has("inventions"): preload("res://ui/grant_panel.gd").entry(game,v)
	if tech.available(s): tech.entry(game,v)
	if s.heirs.has("inventions"): preload("res://ui/research_panel.gd").entry(game,v)
	var top = HBoxContainer.new()
	v.add_child(top)
	top.add_child(Campus.new(dates,active))
	var title = GameText.format("Учёные · %d/3",[S.count(s)])
	top.add_child(game.label(title,18,game.INK,true))
	var hint = "Собери три школы, чтобы учить жителей вдвое быстрее."
	if active: hint = "Школы вместе! Навыки растут вдвое быстрее."
	elif S.count(s)==3: hint = "После мира школы снова объединятся." if s.security.war else "На следующем ходу школы объединятся!"
	v.add_child(game.label(hint,15,game.GREEN if active else game.INK,true))
	if active:
		v.add_child(game.label(GameText.format("За ход · еда +%d, материалы +%d, услуги +%d",study.extra),15,game.INK,true))
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for k in 3:
		var b = game.button(GameText.message(S.NAMES[k])+(" ✓" if dates[k] else " ›" if not S.error(s,k) else ""),func():
			game.lab_index = k
			game.open_utility("science",false),k==i)
		b.name = "Lab_"+str(k)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	var box = game.panel(v,Color("def2ec") if dates[i] else Color("fff1cf"))
	box.add_child(game.label(JOBS[i],17,game.INK,true))
	box.add_child(game.label(GameText.message(Simulation.Sea.NAMES[H.HOST[i]])+" → "+GameText.message("Мой остров"),15,game.INK,true))
	var row = HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(row)
	row.add_child(Visitor.new(i))
	row.add_child(game.label("+",22,game.INK))
	row.add_child(Art.picture(i,true,58))
	if dates[i]:
		box.add_child(game.label(GameText.message(H.TITLES[i])+" → "+GameText.message(SKILL[i]),15,game.INK,true))
	elif h.work[i]: box.add_child(game.label(WHY[i],15,game.INK,true))
	if dates[i] or h.work[i]:
		if S.qualified(h,i): box.add_child(game.label("У напарника есть подготовка. Хватит 40 доверия.",15,game.INK,true))
		var trust = h.welcome[i] if dates[i] else H.trust(s,i)
		box.add_child(game.label(GameText.format("При переезде доверие %d · нужно %d" if dates[i] else "Доверие %d · нужно %d",[trust,S.threshold(h,i)]),15,game.GREEN if trust>=S.threshold(h,i) else game.WARNING_INK,true))
	if not dates[i]: box.add_child(game.label(SKILL[i],16,game.INK,true))
	if dates[i]:
		if dates[i]==s.turn: box.add_child(game.label("Занятия начнутся на следующем ходу.",15,game.INK,true))
		else:
			var gain = study.extra[i]
			box.add_child(game.label(GameText.format(EFFECT[i],[gain]),18,game.GREEN,true))
			box.add_child(game.label(GameText.format("Навыки за ход +%d · теперь %d/100",[study.lessons[i],s.regions[i].education]),15,game.INK,true))
			if not gain: box.add_child(game.label("Нет выпуска. Проверь энергию и износ.",15,game.WARNING_INK,true))
		return
	box.add_child(game.label(GameText.format(EFFECT[i],[3])+" · "+GameText.message("максимум за ход"),15,game.GREEN,true))
	if queued(g,i):
		box.add_child(game.label("В плане",16,game.GREEN,true))
		return
	var error = g.plan_error(g.proposed_plan({"type":"invite","choice":H.KEYS[i]}))
	if error: box.add_child(game.label(error,15,game.WARNING_INK,true))
	if s.turn>=Simulation.turn_limit(s)-1: return
	if not h.work[i]:
		var go = game.button(H.TITLES[i],func():
			game.heir_index = i
			game.open_utility("heirs"),true)
		frame.add_child(go)
	elif not error:
		var invite = game.button("Пригласить бесплатно",func():
			game.close_future()
			game.queue({"type":"invite","choice":H.KEYS[i]}),true)
		invite.name = "Invite"
		frame.add_child(invite)
