extends RefCounted

const L = preload("res://core/science_legacy.gd")
const D = preload("res://core/discoveries.gd")
const TABS = ["Засуха","Авария","Шторм"]
const NEED = ["Посёлки с едой","Посёлки со светом","Посёлки с доставкой"]
const WHY = ["В теплицах вырастили рассаду на случай засухи.","До аварии мастера зарядили запасные батареи.","Пока порт закрыт, паромы везут груз через бухты."]
const NEAR = ["Соседи прислали семена.","Соседи привезли батарею.","Соседи прислали паром."]

class Villages extends Control:
	var normal
	var reached
	var actual = true
	func _init(base,total):
		normal = base
		reached = total
		custom_minimum_size.y = 31
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw():
		var step = minf(30,size.x/10)
		for j in 10:
			var live = j<(reached if actual else normal)
			var helped = live and j>=normal
			var ink = Color("14734f") if helped else Color("235364") if live else Color("8c999d")
			draw_set_transform(Vector2(size.x/2+(j-4.5)*step,16),0,Vector2.ONE*step/28)
			draw_rect(Rect2(-9,-3,18,14),Color("72e2aa") if helped else Color("f5e1ad") if live else Color("d8e0de"))
			draw_rect(Rect2(-9,-3,18,14),ink,false,1.4)
			draw_colored_polygon(PackedVector2Array([Vector2(-12,-3),Vector2(0,-13),Vector2(12,-3)]),ink)
			if live:
				draw_rect(Rect2(-6,1,5,6),Color("ffb420"))
				draw_rect(Rect2(1,1,5,10),ink)
				if helped:
					draw_line(Vector2(-3,-7),Vector2(3,-7),Color.WHITE,1.6)
					draw_line(Vector2(0,-10),Vector2(0,-4),Color.WHITE,1.6)
			else:
				for x in [-1,1]: draw_line(Vector2(-4*x,0),Vector2(4*x,8),ink,2,true)
			draw_set_transform(Vector2.ZERO)

static func entry(game,v):
	var s = game.session.state
	if not L.available(s): return
	var b = game.button("Через 3 года · кризис",func():
		game.legacy_before = L.project(game.session.state)
		game.legacy_index = 0
		for i in 3:
			if D.shared(s,i): game.legacy_index = i
			if L.G.receipt(s,i): break
		for k in 3:
			if game.session.crisis_orders.get(L.TYPES[k],[]).size() in [1,2]:
				game.legacy_index = k
				break
		game.open_utility("science_legacy"),true)
	b.name = "LegacyCrisis"
	v.add_child(b)

static func render(game,v,frame):
	var s = game.session.state
	var i = game.legacy_index
	var a = L.crisis(game.legacy_before,i)
	if not a:
		v.add_child(game.label("Не удалось рассчитать наследство.",16,game.WARNING_INK,true))
		return
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for k in 3:
		var b = game.button(TABS[k],func():
			game.legacy_index = k
			game.open_utility("science_legacy",false),i==k)
		b.name = "Crisis_"+str(k)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",14)
		tabs.add_child(b)
	var d = D.record(s,i)
	var who = D.H.HOST[i]
	var card = game.panel(v,Color("fff1d2"))
	var line = HBoxContainer.new()
	card.add_child(line)
	line.add_child(preload("res://ui/voices.gd").portrait(who,1,44))
	var words = VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(words)
	var action = "Образец не передан"
	if d:
		action = GameText.format("Ход %d",[d.turn-s.heirs.from-D.H.YEARS])+" · "+GameText.message(["Оставили себе","Продали лицензию","Подарили"][D.MODES.find(d.mode)])
	words.add_child(game.label(action,15,game.INK,true))
	words.add_child(game.label(D.TITLES[i],17,game.INK,true))
	var story = VBoxContainer.new()
	card.add_child(story)
	if a.shared:
		story.add_child(game.label(WHY[i],15,game.INK,true))
		if a.linked: story.add_child(game.label(NEAR[i],15,game.GREEN,true))
		else: story.add_child(game.label("Война остановила помощь." if a.war else "Мало доверия. Помощь не пришла.",15,game.WARNING_INK,true))
		if a.returned or a.extra:
			var parts = []
			if a.returned: parts.append(GameText.message(L.R.NAMES[i]))
			if a.extra: parts.append(GameText.message(L.G.TITLES[i][a.extra-1]))
			story.add_child(game.label(" + ".join(parts)+" → +"+str(int(a.returned)+a.extra),15,game.GREEN,true))
	else: story.add_child(game.label("Без образца сосед не смог подготовить резерв.",15,game.INK,true))
	var title = game.label(NEED[i],17,game.INK,true)
	v.add_child(title)
	var rows = []
	var captions = []
	for n in 2:
		var label = game.label("",16,game.INK,true)
		var houses = Villages.new(a.ordinary[n],a.served[n])
		houses.name = "Villages_"+str(n)
		v.add_child(label)
		v.add_child(houses)
		captions.append(label)
		rows.append(houses)
	var status = game.label("",15,game.INK,true)
	frame.add_child(status)
	var toggle = game.button("А без резерва?",func(): pass)
	toggle.name = "CompareCrisis"
	toggle.toggle_mode = true
	frame.add_child(toggle)
	var switch_view = func(disabled_reserve):
		var actual = not disabled_reserve
		# Preserve the positions of both villages and the comparison button.
		story.modulate.a = 1.0 if actual else 0.45
		for n in 2:
			var value = a.served[n] if actual else a.ordinary[n]
			var name = "Наш остров" if n==0 else Simulation.Sea.NAMES[who]
			captions[n].text = GameText.message(name)+"   "+str(value)+"/10"+("  (+"+str(a.gain[n])+")" if actual and a.gain[n] else "")
			rows[n].actual = actual
			rows[n].queue_redraw()
		status.text = GameText.message("Прогноз · зелёные дома спасены" if actual and a.shared else "Прогноз · без резерва")
		toggle.text = GameText.message("А без резерва?" if actual else "Вернуть резерв")
	toggle.toggled.connect(switch_view)
	switch_view.call(false)
	toggle.visible = a.shared
	if game.session.alternative.is_empty():
		var count = game.session.crisis_orders.get(L.TYPES[i],[]).size()
		var launch = game.button("Судьбы жителей" if count==3 else "Продолжить помощь" if count else "Распределить запасы",func(): game.open_utility("crisis"),true)
		launch.name = "PlayCrisis"
		frame.add_child(launch)
	var more = VBoxContainer.new()
	v.add_child(game.button("Как считали?",func(): more.visible = not more.visible))
	v.add_child(more)
	more.hide()
	more.add_child(game.label("Это возможное будущее. В обоих случаях запасы и погода одинаковы. Меняется только аварийный резерв.",15,game.INK,true))
	more.add_child(game.label("Без резерва работают только обычные службы.",15,game.INK,true))
	more.add_child(game.label("От конца главы прошло 12 кварталов. Новых решений не принимали.",15,game.INK,true))
	more.add_child(game.label("Четыре дальних посёлка отрезаны. Остальным помогают обычные запасы и службы.",15,game.INK,true))
	more.add_child(game.label("Образец помогает двум посёлкам соседа. При мире и доверии от 40 сосед помогает ещё одному у нас.",15,game.INK,true))
	more.add_child(game.label("Улучшение защищает ещё один посёлок на каждом острове. Исследование — ещё один или два.",15,game.INK,true))
