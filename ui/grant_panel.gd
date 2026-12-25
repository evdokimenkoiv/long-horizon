extends RefCounted

const G = preload("res://core/grants.gd")
const D = preload("res://core/discoveries.gd")
const TABS = ["Хлеб","Мастера","Маяк"]

class Coins extends Control:
	var amount
	func _init(n):
		amount = n
		custom_minimum_size.y = 25
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw():
		var step = minf(26,size.x/10)
		for j in 10:
			var p = Vector2(size.x/2+(j-4.5)*step,12)
			draw_circle(p,step*0.43,Color("176952") if j<amount else Color("965600"))
			draw_circle(p,step*0.36,Color("7ee3b3") if j<amount else Color("ffce56"))
			draw_line(p-Vector2(0,4),p+Vector2(0,4),Color("174749"),2)

static func first(s):
	for i in 3:
		if G.blocked(s,i)=="": return i
	for i in 3:
		if G.blocked(s,i)=="Не хватает денег в казне.": return i
	return -1

static func entry(game,v):
	var s = game.session.preview()
	var i = first(s)
	var title = "Научная репутация"
	if i>=0:
		title = "Предложение соседей"
	else:
		for a in 3:
			if G.receipt(s,a).get("turn",0)>=s.turn: i = a
		if i<0:
			for a in 3:
				if D.record(s,a): i = a; break
	var b = game.button(GameText.message(title)+" ›",func():
		game.grant_index = i
		game.open_utility("grants"),first(s)>=0)
	b.name = "Grants"
	v.add_child(b)

static func render(game,v,frame):
	var s = game.session.preview()
	var i = game.grant_index
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for a in 3:
		var b = game.button(GameText.message(TABS[a])+(" •" if G.blocked(s,a) in ["","Не хватает денег в казне."] else ""),func():
			game.grant_index = a
			game.open_utility("grants",false),a==i)
		b.name = "Sponsor_"+str(a)
		b.add_theme_font_size_override("font_size",14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tabs.add_child(b)
	var d = D.record(s,i)
	var r = G.receipt(s,i)
	var q = G.quote(s,i)
	var box = game.panel(v,Color("e2f5ee") if q else Color("fff1d2"))
	var row = HBoxContainer.new()
	box.add_child(row)
	var who = D.H.HOST[i]
	row.add_child(preload("res://ui/voices.gd").portrait(who,1,44))
	var words = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	words.add_child(game.label(Simulation.Sea.NAMES[who],15,game.INK,true))
	var start = s.heirs.from+D.H.YEARS
	if not q:
		words.add_child(game.label(G.TITLES[i][0],18,game.INK,true))
		box.add_child(game.label(D.TITLES[i],16,game.INK,true))
		if d and d.mode=="keep":
			box.add_child(game.label(GameText.format("Ход %d",[d.turn-start])+" · "+GameText.message("Всё осталось дома"),15,game.INK,true))
			box.add_child(game.label("Без образца мы не смогли начать опыт.",16,game.WARNING_INK,true))
		elif d: box.add_child(game.label("Ответим после передачи образца.",16,game.INK,true))
		elif s.turn<Simulation.turn_limit(s):
			box.add_child(game.label("Сначала передай образец.",16,game.INK,true))
			box.add_child(game.button("Открытия",func():
				game.tech_index = i
				game.open_utility("discover")))
		else: box.add_child(game.label("Глава завершена",15,game.INK,true))
		return
	words.add_child(game.label(G.TITLES[i][q.tier],19,game.INK,true))
	box.add_child(game.label(GameText.format("Ход %d",[d.turn-start])+" · "+GameText.message(D.TITLES[i]),15,game.INK,true))
	box.add_child(game.label("Подарок → вклад 8 монет" if d.mode=="gift" else "Лицензия → вклад 4 монеты",16,game.INK,true))
	if q.tier:
		var other = D.record(s,q.other)
		var name = GameText.message(Simulation.Sea.NAMES[D.H.HOST[q.other]])
		box.add_child(game.label(GameText.format("Ход %d",[other.turn-start])+" · "+name,15,game.INK,true))
		var action = GameText.message("Подарок соседу" if other.mode=="gift" else "Лицензия за 8 монет")
		box.add_child(game.label(action+" · "+GameText.message(D.TITLES[q.other]),15,game.INK,true))
		box.add_child(game.label("Второй партнёр → +2 монеты",16,game.GREEN,true))
		box.add_child(game.label(GameText.message(G.TITLES[i][0])+" → "+GameText.message(G.TITLES[i][1]),15,game.INK,true))
	elif not r and s.turn+1<Simulation.turn_limit(s) and [0,1,2].any(func(a): return not D.record(s,a) or (D.shared(s,a) and D.record(s,a).turn>s.turn)):
		box.add_child(game.label(GameText.format("Второй партнёр откроет «%s» и добавит 2 монеты к заявке.",[GameText.message(G.TITLES[i][1])]),15,game.INK,true))
	if q.amount<q.base+2*q.tier:
		box.add_child(game.label("Оставляем 24 монеты на случай беды.",15,game.WARNING_INK,true))
	var reason = G.blocked(s,i)
	if not r and (s.security.war or D.H.trust(s,i)<40 or s.turn>=Simulation.turn_limit(s)):
		box.add_child(game.label(reason,16,game.WARNING_INK,true))
		return
	box.add_child(Coins.new(q.amount))
	var cost = GameText.format("Сосед · %d",[q.amount])+"     "+GameText.format("Мы · %d",[q.cost])
	box.add_child(game.label(cost,17,game.INK,true))
	var gain = GameText.format(G.EFFECT[i],[(1+q.tier)*[2,2,1][i]])
	box.add_child(game.label(GameText.message("Каждый ход")+" · "+gain,16,game.GREEN,true))
	box.add_child(game.label(GameText.format("Экономия соседа за ход · %d",[1+q.tier]),15,game.INK,true))
	if r:
		var status = GameText.message("В плане") if r.turn>s.turn else GameText.format("Ход %d",[r.turn-start])+" · "+GameText.format("Всего +%d",[(s.turn-r.turn+1)*G.output(s,i)])
		frame.add_child(game.label(status,16,game.GREEN,true))
	elif reason:
		frame.add_child(game.label(reason,15,game.WARNING_INK,true))
		if reason=="Не хватает денег в казне.":
			frame.add_child(game.button("Открыть бюджет",func():
				game.close_future()
				game.open_budget(2)))
	else:
		var accept = game.button(GameText.format("Вложить · %d",[q.cost]) if q.cost else "Принять бесплатно",func():
			game.close_future()
			game.queue({"type":"grant","choice":D.KEYS[i],"tier":q.tier,"price":q.cost}),true)
		accept.name = "AcceptGrant"
		frame.add_child(accept)
