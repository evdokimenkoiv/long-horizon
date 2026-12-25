extends RefCounted

const Reply = preload("res://ui/reciprocity_panel.gd")
const D = preload("res://core/discoveries.gd")
const S = preload("res://core/science.gd")
const SHORT = ["Теплицы","Солнце","Паромы"]
const HOME = ["Еда +%d","Энергия +%d","Услуги +%d"]
const THERE = ["Урожай +3","Экономия +2","Экономия +2"]
const COLORS = ["dcf4e3","fff0c4","dceffa"]

class Emblem extends Control:
	var tech
	func _init(i):
		tech = i
		custom_minimum_size = Vector2(62,52)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw():
		var ink = Color("205355")
		draw_circle(Vector2(31,26),25,Color(COLORS[tech]))
		draw_circle(Vector2(43,12),8,Color("ffb632"))
		if tech==0:
			var roof = PackedVector2Array([Vector2(9,42),Vector2(9,22),Vector2(30,8),Vector2(52,22),Vector2(52,42),Vector2(9,42)])
			draw_colored_polygon(roof,Color("b1e6e3"))
			draw_polyline(roof,ink,2,true)
			draw_line(Vector2(10,22),Vector2(51,22),ink,2)
			for x in [18,31,44]:
				draw_line(Vector2(x,41),Vector2(x,29),ink,2)
				draw_circle(Vector2(x-3,29),4,Color("53ac59"))
				draw_circle(Vector2(x+2,33),4,Color("258358"))
		elif tech==1:
			draw_line(Vector2(29,35),Vector2(29,45),ink,4)
			draw_line(Vector2(18,45),Vector2(40,45),ink,3)
			for x in 4:
				for y in 2:
					var p = Vector2(16+10*x-4*y,17+10*y)
					draw_colored_polygon(PackedVector2Array([p,p+Vector2(9,0),p+Vector2(5,9),p+Vector2(-4,9)]),Color("357baa"))
		else:
			draw_rect(Rect2(15,18,32,14),ink)
			for x in 4: draw_rect(Rect2(18+7*x,21,5,6),Color("fff0c4"))
			draw_colored_polygon(PackedVector2Array([Vector2(5,30),Vector2(57,30),Vector2(47,41),Vector2(13,41)]),Color("e77841"))
			draw_line(Vector2(7,42),Vector2(54,42),Color("268fc0"),3)

static func available(s):
	for i in 3:
		if D.ready(s,i): return true
	return false

static func focus_index(s):
	var offer = Reply.first(s)
	if offer>=0: return offer
	for i in 3:
		if D.record(s,i).get("turn",0)==s.turn: return i
	for i in [1,0,2]:
		if D.ready(s,i) and not D.record(s,i): return i
	return 0

static func entry(game,v):
	var s = game.session.state
	var i = focus_index(s)
	var title = "Открытия"
	if not D.record(s,i) and D.ready(s,i) and s.turn<Simulation.turn_limit(s): title = "Новое открытие!"
	if D.record(s,i).get("turn",0)==s.turn: title = "Итог открытия"
	if Reply.offer(s,i): title = "Ответ соседей"
	var b = game.button(GameText.message(title)+" ›",func():
		game.tech_index = i
		game.open_utility("discover"),true)
	b.name = "Discoveries"
	v.add_child(b)

static func render(game,v):
	var g = game.session
	var s = g.state
	var i = game.tech_index
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for k in 3:
		var b = game.button(GameText.message(SHORT[k])+(" •" if Reply.offer(s,k) else ""),func():
			game.tech_index = k
			game.open_utility("discover",false),i==k)
		b.name = "Tech_"+str(k)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",14)
		tabs.add_child(b)
	var header = HBoxContainer.new()
	v.add_child(header)
	header.add_child(Emblem.new(i))
	var words = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(words)
	words.add_child(game.label(D.TITLES[i],18,game.INK,true))
	var pair = D.PAIRS[i]
	words.add_child(game.label(GameText.message(S.NAMES[pair[0]])+" + "+GameText.message(S.NAMES[pair[1]]),15,game.MUTED,true))
	if not D.ready(s,i):
		v.add_child(game.label("Пусть обе школы проведут хотя бы по одному занятию.",16,game.INK,true))
		return
	var partner = GameText.message(Simulation.Sea.NAMES[D.H.HOST[i]])
	var d = D.record(s,i)
	if d:
		Reply.render(game,v,i)
		var details = VBoxContainer.new()
		var history = game.button("Итоги первого решения",func(): details.visible = not details.visible)
		history.name = "TechHistory"
		v.add_child(history)
		v.add_child(details)
		details.hide()
		var home = game.panel(details,Color("dcf4e3"))
		home.add_child(game.label(D.CHOICES[D.MODES.find(d.mode)],18,game.INK,true))
		home.add_child(game.label(GameText.format("Ход %d",[d.turn-s.heirs.from-D.H.YEARS]),14,game.MUTED,true))
		home.add_child(game.label(GameText.message("За этот ход")+" · "+GameText.format(HOME[i],d.last),17,game.GREEN,true))
		home.add_child(game.label(GameText.message("Всего")+" · "+GameText.format(HOME[i],d.total),16,game.INK,true))
		if not d.last: home.add_child(game.label("Нужна 1 свободная энергия. Проверь станции.",15,game.WARNING_INK,true))
		if d.mode=="license": home.add_child(game.label("Казна получила 8 монет один раз.",15,game.INK,true))
		if d.mode=="gift": home.add_child(game.label(GameText.format("Доверие при передаче · %d → %d",[d.trust,mini(100,d.trust+D.TRUST)]),15,game.INK,true))
		var other = game.panel(details,Color("dceffa"))
		other.add_child(game.label(partner,17,game.INK,true))
		if d.mode=="keep":
			other.add_child(game.label("Оборудование осталось у нас.",15,game.INK,true))
		else:
			other.add_child(game.label(GameText.message(THERE[i])+" · "+GameText.message("Каждый ход"),16,game.INK,true))
			if d.mode=="license": other.add_child(game.label("За лицензию заплатили 8 монет.",15,game.INK,true))
			var turns = s.turn-d.turn+1
			if i==0:
				other.add_child(game.label(GameText.format("Дополнительный урожай за всё время · +%d",[turns*3]),15,game.GREEN,true))
			else:
				var net = turns*2-(D.FEE if d.mode=="license" else 0)
				other.add_child(game.label(GameText.format("Итог для соседа · %+d монет",[net]),15,game.WARNING_INK if net<0 else game.GREEN,true))
			home.add_child(game.label(GameText.format("Всё дома при той же загрузке · %d вместо %d",[d.total*2,d.total]),15,game.MUTED,true))
		return
	if s.turn>=Simulation.turn_limit(s):
		v.add_child(game.label("Глава завершена",16,game.INK,true))
		return
	for order in g.queued:
		if order.type=="discover":
			v.add_child(game.label(GameText.message("В плане")+" · "+game.plan_line(order),16,game.INK,true))
			v.add_child(game.label("За ход можно внедрить одно открытие.",15,game.MUTED,true))
			return
	v.add_child(game.label(GameText.format("Партнёр · %s",[partner]),15,game.INK,true))
	if s.turn+2<Simulation.turn_limit(s):
		v.add_child(game.label(GameText.message("В ответ")+" · "+GameText.message(Simulation.Exchange.NAMES[i]),15,game.GREEN,true))
		v.add_child(game.label("Подарок → бесплатно. Продажа → 4 или 8 монет.",14,game.MUTED,true))
	else: v.add_child(game.label("Глава закончится раньше, чем придёт ответ.",14,game.MUTED,true))
	var waiting = not s.event.is_empty() and not g.queued.any(func(c): return c.type=="event")
	var no_power = false
	var sale = false
	for j in 3:
		var mode = D.MODES[j]
		var cmd = {"type":"discover","choice":D.KEYS[i],"mode":mode}
		var plan = g.proposed_plan(cmd)
		if waiting: plan.append_array(IslandChronicle.quiet_orders(s))
		var result = Simulation.step(s,plan,false)
		var title = GameText.message(D.CHOICES[j])
		var card = game.button("",func():
			game.close_future()
			game.queue(cmd))
		card.name = "Policy_"+str(j)
		card.add_theme_font_size_override("font_size",14 if game.size.x<360 else 15)
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		card.custom_minimum_size.y = 68
		var paper = game.ticket(Color(COLORS[j]))
		paper.content_margin_top = 4
		paper.content_margin_bottom = 4
		card.add_theme_stylebox_override("normal",paper)
		card.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if not result.ok:
			card.text = title+"\n"+GameText.message(result.error)
			card.disabled = true
		else:
			var row = D.record(result.state,i)
			no_power = no_power or row.last==0
			var home = GameText.format(HOME[i],row.last)
			if row.last==0: home += GameText.format(" из %d",[D.capacity(i,mode)])
			var away = GameText.message(THERE[i]) if j else GameText.message("Без изменений")
			if j==1:
				sale = true
				home += " · "+GameText.message("Казна +8")
				away += " · "+GameText.message("Платёж −8")
			elif j==2:
				home += " · "+GameText.format("Доверие +%d",[mini(100-row.trust,D.TRUST)])
			card.text = title+"  ›\n"+GameText.message("Нам")+"   "+home+"\n"+GameText.message("Соседу")+"   "+away
		v.add_child(card)
	if no_power:
		v.add_child(game.label("Нужна 1 свободная энергия. Проверь станции.",15,game.WARNING_INK,true))
		if i==2 and D.record(s,0): v.add_child(game.label("Теплицы получают энергию раньше парома.",14,game.INK,true))
	elif i!=1: v.add_child(game.label("Расход · 1 энергия за ход",14,game.MUTED,true))
	if i!=0 and sale:
		var net = (Simulation.turn_limit(s)-s.turn)*2-D.FEE
		v.add_child(game.label(GameText.format("Сосед сэкономит 2 монеты за ход. С учётом цены лицензии к финалу · %+d",[net]),14,game.INK,true))
	v.add_child(game.label("При продаже или подарке половина оборудования уедет соседу.",15,game.INK,true))
	if waiting: v.add_child(game.label("Прогноз, если переждать событие.",14,game.MUTED,true))
	v.add_child(game.label("Передашь образец — сосед подготовит резерв на случай кризиса.",14,game.INK,true))
	v.add_child(game.label("Выпуск за ближайший ход. Платёж и доверие меняются один раз.",14,game.MUTED,true))
	v.add_child(game.label("Нажми на вариант, чтобы добавить в план. После хода выбор окончательный.",14,game.MUTED,true))
