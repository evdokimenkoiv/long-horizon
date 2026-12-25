extends RefCounted

const C = preload("res://core/crisis_chapter.gd")
const L = preload("res://core/science_legacy.gd")
const V = preload("res://ui/voices.gd")
const Art = preload("res://ui/generation_art.gd")
const GOODS = ["Мука","Батареи","Груз"]
const DAYS = ["День 1","День 2","День 3"]
const NAMES = ["Ася","Рада","Тим","Тео","Ян","Лина"]
const ACTION = [
	["Печь остынет","Хлеб для детей","Хлеб для всей улицы"],
	["Столовая закроется","Обед для детей","Обед для всей школы"],
	["Мост без света","Свет на тропе","Открыт весь мост"],
	["Мастерская встанет","Работает один станок","Идёт ремонт генераторов"],
	["Паром у причала","Рейс до маяка","Рейс с лекарствами"],
	["Порт закрыт","Открыт один причал","Порт принимает грузы"]]
const ENDING = [
	["Ася закрыла пекарню.","Ася печёт хлеб через день.","Ася снова кормит всю улицу."],
	["Рада закрыла столовую.","Рада готовит только завтраки.","Рада вернула обеды всей школе."],
	["Тим закрыл мост на ночь.","Тим осветил только тропу.","Тим открыл ночной переход."],
	["Тео остановил мастерскую.","Тео чинит лампы вручную.","Тео запустил генераторы."],
	["Ян отменил рейсы.","Ян ходит только до маяка.","Ян снова возит лекарства."],
	["Лина закрыла порт.","Лина открыла один причал.","Лина приняла первые корабли."]]

class Stock extends Control:
	var total
	var spare
	func _init(count):
		total = count
		spare = count
		custom_minimum_size.y = 25
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw():
		var step = minf(26,size.x/maxi(1,total))
		for j in total:
			var x = (size.x-total*step)/2+j*step+2
			var w = step-5
			var ink = Color("80521f") if j<spare else Color("afbfbe")
			draw_rect(Rect2(x,3,w,18),Color("ffcc6c") if j<spare else Color("e4edeb"))
			draw_rect(Rect2(x,3,w,18),ink,false,1.5)
			if j<spare:
				draw_line(Vector2(x,9),Vector2(x+w,9),ink,1.5)
				draw_line(Vector2(x+w/2,3),Vector2(x+w/2,9),ink,3)

static func face(box,i,n,mood):
	box.add_child(Art.picture(i,true,46) if n==0 else V.portrait(L.D.H.HOST[i],mood,46))

static func who(i,n):
	var island = "Наш остров" if n==0 else Simulation.Sea.NAMES[L.D.H.HOST[i]]
	return GameText.message(NAMES[i*2+n])+" · "+GameText.message(island)

static func render(game,v,frame):
	var g = game.session
	var i = game.legacy_index
	var a = L.crisis(game.legacy_before,i)
	var orders = g.crisis_orders.get(L.TYPES[i],[])
	var r = C.replay(a,orders)
	if not r:
		v.add_child(game.label("Глава недоступна.",16,game.WARNING_INK,true))
		return
	var day = orders.size()
	if day==C.DAYS:
		results(game,v,frame,i,r,C.alternative(a,orders))
		return
	var stock = game.label("",17,game.INK,true)
	v.add_child(stock)
	var crates = Stock.new(r.stock)
	v.add_child(crates)
	var pair = [0,0]
	var widgets = []
	var confirm = game.button("Отправить помощь",func():
		if pair==[0,0] and r.stock and not frame.has_meta("skip"):
			frame.set_meta("skip",true)
			frame.get_node("SendAid").text = GameText.message("Точно пропустить день?")
			return
		var error = C.send(g,i,day,pair)
		if error:
			stock.text = GameText.message(error)
			return
		game.open_utility("crisis",false),true)
	confirm.name = "SendAid"
	frame.add_child(confirm)
	var refresh = func():
		if frame.has_meta("skip"): frame.remove_meta("skip")
		var spare = r.stock-pair[0]-pair[1]
		crates.spare = spare
		crates.queue_redraw()
		stock.text = GameText.message(DAYS[day])+" · "+GameText.message(GOODS[i])+" · "+GameText.format("Остаток %d",[spare])
		confirm.text = GameText.message("Завершить день" if not r.stock else "Пропустить день" if pair==[0,0] else "Отправить помощь")
		for n in 2:
			var w = widgets[n]
			var ready = pair[n]==r.need[n]
			w.minus.disabled = pair[n]==0
			w.plus.disabled = ready or spare==0 or (not a.linked and pair[n]>=r.left[n])
			w.units.text = str(pair[n])+" / "+str(r.need[n])
			w.status.text = GameText.message(ACTION[i*2+n][2 if ready else pair[n]])
			w.status.add_theme_color_override("font_color",game.GREEN if ready else game.WARNING_INK)
			w.status.text = ("+ " if ready else "")+w.status.text
			if day==2:
				var fate = C.replay(a,orders+[pair]).outcome[n]
				w.status.text = GameText.message(ENDING[2*i+n][fate])
				w.status.add_theme_color_override("font_color",game.GREEN if fate==2 else game.WARNING_INK)
	for n in 2:
		var box = game.panel(v,Color("def2ec" if n==0 else "fff0ce"))
		box.add_child(game.label(who(i,n),16,game.INK,true))
		var row = HBoxContainer.new()
		box.add_child(row)
		face(row,i,n,0)
		var minus = game.button("−",func():
			pair[n] -= 1
			refresh.call())
		var plus = game.button("+",func():
			pair[n] += 1
			refresh.call())
		var units = game.label("",18,game.INK)
		units.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		units.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		units.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		minus.name = "Less_"+str(n)
		plus.name = "More_"+str(n)
		minus.custom_minimum_size.x = 48
		plus.custom_minimum_size.x = 48
		row.add_child(minus)
		row.add_child(units)
		row.add_child(plus)
		var status = game.label("",16,game.INK,true)
		status.custom_minimum_size.y = 44 if day==2 else 0
		box.add_child(status)
		widgets.append({"minus":minus,"plus":plus,"units":units,"status":status})
		if not a.linked: box.add_child(game.label(GameText.format("На своём складе · %d",[r.left[n]]),14,game.INK,true))
		if day:
			var prev = r.days.back()
			var text = GameText.message(ACTION[i*2+n][2 if prev.ok[n] else prev.sent[n]])
			box.add_child(game.label(GameText.message("Вчера")+" · "+str(prev.sent[n])+"/"+str(prev.need[n])+" · "+text,14,game.MUTED,true))
	refresh.call()
	if not a.linked: v.add_child(game.label("Путь закрыт. Склады раздельные.",15,game.WARNING_INK,true))
	v.add_child(game.label(["Полная помощь сегодня сэкономит ящик завтра.","Оставь по два ящика на последний день.","Это прогноз. Можно изменить доли до отправки."][day],15,game.INK,true))
	var more = VBoxContainer.new()
	v.add_child(game.button("Как спасти обоих?",func(): more.visible = not more.visible))
	v.add_child(more)
	more.hide()
	more.add_child(game.label("Помоги каждому в последний день и хотя бы в один из первых двух. Неполная помощь даёт передышку.",15,game.INK,true))
	more.add_child(game.label("На каждом складе 4 ящика. Если обеспечены 8 посёлков из 10, добавляется ещё один.",15,game.INK,true))
	for n in 2:
		more.add_child(game.label(who(i,n)+" · "+str(a.served[n])+"/10 → "+str(C.depots(a)[n]),15,game.INK,true))

static func report(game,v,i,r,heading):
	var won = r.outcome==[2,2]
	if not heading and r.wins==[3,3]: heading = "Оба без перебоев!"
	v.add_child(game.label(heading if heading else "Оба справились!" if won else "После кризиса",19,game.GREEN if won else game.INK,true))
	for n in 2:
		var box = game.panel(v,Color("def2ec" if r.outcome[n]==2 else "fff0ce"))
		var row = HBoxContainer.new()
		box.add_child(row)
		face(row,i,n,1 if r.outcome[n]==2 else -1)
		var words = VBoxContainer.new()
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		words.add_child(game.label(who(i,n),15,game.INK,true))
		words.add_child(game.label(ENDING[2*i+n][r.outcome[n]],16,game.INK,true))
		var bar = HBoxContainer.new()
		box.add_child(bar)
		for d in 3:
			var p = r.days[d]
			var label = game.label(GameText.message(DAYS[d])+"\n"+str(p.sent[n])+"/"+str(p.need[n]),14,game.GREEN if p.ok[n] else game.WARNING_INK)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bar.add_child(label)
		var why = "Помощи хватило в финале и раньше." if r.outcome[n]==2 else "В последний день помощь была неполной." if not r.days.back().ok[n] else "В первые два дня не хватило помощи."
		box.add_child(game.label(why,14,game.INK,true))

static func results(game,v,frame,i,r,other):
	var actual = VBoxContainer.new()
	v.add_child(actual)
	report(game,actual,i,r,"")
	if other and other.outcome!=r.outcome:
		var plan = VBoxContainer.new()
		v.add_child(plan)
		plan.hide()
		var target = 0 if other.days.back().sent[0]>r.days.back().sent[0] else 1
		var heading = GameText.message("Если бы")+" · "+GameText.message(NAMES[i*2+1-target])+" → "+GameText.message(NAMES[i*2+target])
		report(game,plan,i,other,heading)
		var b = game.button("А если отдать ящик иначе?",func():
			actual.visible = not actual.visible
			plan.visible = not actual.visible
			frame.get_node("OtherFate").text = GameText.message("А если отдать ящик иначе?" if actual.visible else "Мой результат")
			v.get_parent().scroll_vertical = 0)
		b.name = "OtherFate"
		frame.add_child(b)
	frame.add_child(game.button("К другим кризисам",func(): game.back_utility(),true))
