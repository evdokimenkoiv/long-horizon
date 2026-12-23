class_name LifePanel
extends RefCounted

static func measure(game, v: Node, title: String, cmd: Dictionary, name: String) -> void:
	if cmd.type == "project":
		var terms = Catalog.project_terms(cmd)
		title = GameText.message(title)+"\n"+GameText.format("%d монет · %d х.",[terms.cost,terms.turns])
	elif cmd.type == "market_order":
		var factor = Simulation.imports_for_plan(game.session.state,game.session.proposed_plan(cmd))
		var price = 3 * (Catalog.MARKET_ORDER_UNITS * factor / 100)
		title = GameText.message(title)+"\n"+GameText.format("%d монет",[price])
	elif cmd.type == "market_payout":
		title = GameText.message(title)+"\n"+GameText.format("%d монет · %d х.",[Catalog.MARKET_PAYOUT,1])
	ChapterPanel.choose(game,v,title,cmd,name)

static func request(game, v: Node) -> void:
	var s: Dictionary = game.session.preview()
	var a = ResidentRequests.active(s)
	if a.is_empty():
		if game.session.queued.any(func(c): return c.type == "resident_request" and c.choice == "skip"):
			v.add_child(game.label("В плане отказ. Ещё можно передумать.",18,game.INK,true))
			var accept = game.button("Поможем",func():
				game.close_future(); game.queue({"type":"resident_request","choice":"accept"}); game.open_utility("request"),true)
			accept.name = "RequestAccept"
			v.add_child(accept)
			return
		v.add_child(game.label("Пока новых просьб нет",20,game.INK,true))
		for done in ResidentRequests.view(s).done:
			ChapterPanel.fact(game,v,ResidentRequests.ICONS[ResidentRequests.IDS.find(done.id)],ResidentRequests.TITLES[ResidentRequests.IDS.find(done.id)],true)
		return
	var who = ResidentRequests.IDS.find(a.id)
	var header = HBoxContainer.new()
	v.add_child(header)
	header.add_child(PeopleArt.picture(who,Vector2(72,90),true))
	var copy = VBoxContainer.new()
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(copy)
	copy.add_child(game.label(IslandPeople.role(game.session.state,who),18,game.INK,true))
	var spoken = ResidentRequests.WISHES[who]
	if ResidentRequests.active(game.session.state).get("accepted",false) and not game.session.state.report.is_empty():
		spoken = ResidentRequests.reply(game.session.state,a)
	var line = game.label(spoken,16,game.INK,true)
	line.name = "ResidentReply"
	copy.add_child(line)
	var target = ["Два мирных хода подряд всем хватает еды", "Поднять навыки: построить колледж или позвать преподавателей", "Два мирных хода подряд есть места для своих и гостей"][who]
	ChapterPanel.fact(game,v,ResidentRequests.ICONS[who],target)
	if not a.accepted:
		var yes = game.button("Поможем",func():
			game.close_future(); game.queue({"type":"resident_request","choice":"accept"}); game.open_utility("request"),true)
		yes.name = "RequestAccept"
		v.add_child(yes)
		ChapterPanel.choose(game,v,"Отказаться от просьбы",{"type":"resident_request","choice":"skip"},"RequestSkip")
		v.add_child(game.label("Без штрафа. После отказа просьба не повторится.",14,game.MUTED,true))
		return
	var progress = HBoxContainer.new()
	v.add_child(progress)
	for i in 2:
		var picture = ChapterPanel.icon(ResidentRequests.ICONS[who],40)
		picture.modulate = Color.WHITE if i < a.progress else Color(1,1,1,.3)
		progress.add_child(picture)
	var forecast: Dictionary = game.forecast_result
	var ready = forecast.ok and ResidentRequests.memory(forecast.planned,who) == forecast.planned.turn
	var gains = forecast.ok and ResidentRequests.active(forecast.planned).get("progress",0) > a.progress
	var hint = "Ещё один шаг" if a.progress > 0 else "Выбери свой способ"
	if ready: hint = "По плану закончим за ход"
	elif gains: hint = "По плану сделаем первый шаг"
	elif forecast.ok and a.progress > 0 and who != 1: hint = "Серия прервётся"
	progress.add_child(game.label(hint,16,game.GREEN if ready or gains else game.INK,true))
	if not forecast.ok:
		var action = game.button(game.turn_caption(),func(): game.close_future(); game.turn_action(),true)
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(action)
		return
	if who != 1 and not forecast.planned.report.peaceful_quarter:
		v.add_child(game.label("Пока идёт война, придётся подождать мира.",16,game.INK,true))
		v.add_child(game.button("Соседи и безопасность",func(): game.close_future(); game.current_tab = 3; game.narrow_page = 4; game.render()))
		return
	if ready or gains:
		var wait = game.button("Выполнить план" if not game.session.queued.is_empty() else "Следующий ход",func(): game.close_future(); game.turn_action(),true)
		wait.name = "RequestWait"
		wait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(wait)
		return
	match who:
		0:
			var r = forecast.planned.report
			if r.food_affordable < r.food_need:
				measure(game,v,"Дать семьям деньги на еду",{"type":"market_payout"},"RequestCash")
				v.add_child(game.button("Бюджет и торговля",func(): game.close_future(); game.open_budget(0)))
			if r.food_available < r.food_need:
				var road = s.regions[0].built.roads == 0
				if road or s.regions[0].condition < 100:
					measure(game,v,"Дорога к рынку" if road else "Отремонтировать объекты на полях",Catalog.market_road_order(false) if road else {"type":"project","project":"repair","region":0},"RequestBuild")
				if not Catalog.trade_enabled(s.trade,"food"):
					ChapterPanel.choose(game,v,"Закупать еду",{"type":"trade","channel":"food","enabled":true},"RequestFood")
				else:
					measure(game,v,"Закупить еду",{"type":"market_order"},"RequestOrder")
		1:
			measure(game,v,"Открыть колледж",{"type":"project","project":"school","region":1},"RequestSchool")
			var b = game.button("Позвать преподавателей",func(): game.selected_partner = "academy"; game.open_utility("deals"))
			b.name = "RequestTeachers"; v.add_child(b)
			v.add_child(game.label("Колледж: +12 навыков. Полная поставка станков соседу: +2. Нужно +4, до предела 100.",14,game.MUTED,true))
		2:
			if forecast.planned.report.service_affordable < forecast.planned.report.service_need:
				v.add_child(game.button("Бюджет и торговля",func(): game.close_future(); game.open_budget(0)))
			if s.get("fair_seating","residents") != "residents":
				ChapterPanel.choose(game,v,"Сначала места жителям",{"type":"fair_seating","value":"residents"},"RequestSeats")
			measure(game,v,"Открыть морской колледж",{"type":"project","project":"school","region":2},"RequestServices")
			v.add_child(game.label("Жители получают услуги, гости покупают оставшиеся места.",14,game.MUTED,true))
	# Every suggested measure remains an ordinary order with visible real costs.
	v.add_child(game.button("Посмотреть план и стоимость",func(): game.open_utility("plan")))

static func relief_button(game, parent, id: String):
	var b = game.button(GameText.message(Simulation.Solidarity.title(NeighbourDeals.view(game.session.state,id),id))+"  ›",func():
		game.selected_partner = id
		game.open_utility("deals"))
	b.name = "Relief_"+id
	b.icon = GameArt.get_icon("port" if id == "harbor" else "repair")
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width",36)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_stylebox_override("normal",game.ticket(Color("d4f4db")))
	parent.add_child(b)

static func memory(game,banner,s,id,p):
	var rules = Simulation.Solidarity
	if not p.has("relief"):
		var reason = rules.reason(s,id)
		if reason:
			banner.add_child(game.label(reason,15,game.WARNING_INK,true))
		else:
			var promise = "Если останется запас, один раз поделимся едой." if id=="harbor" else "Если хватит денег, один раз оплатим еду вашим семьям."
			banner.add_child(game.label(promise,15,game.INK,true))
		return
	var r = p.relief
	var past = HBoxContainer.new()
	past.alignment = BoxContainer.ALIGNMENT_CENTER
	banner.add_child(past)
	past.add_child(ChapterPanel.icon("food" if r.has("gift_turn") else ("port" if id=="harbor" else "repair"),34))
	past.add_child(game.label(GameText.format("Ход %d",[r.get("gift_turn",p.get("dream_turn",0))]),14,game.INK))
	past.add_child(game.label(" → ",18,game.GREEN))
	past.add_child(ChapterPanel.icon("food" if id=="harbor" else "money",34))
	past.add_child(game.label(GameText.format("Ход %d",[r.turn]),14,game.INK))
	var note = game.label(rules.thanks(p,id),16,game.INK,true)
	note.name = "ReliefThanks"
	banner.add_child(note)
	var effect = GameText.format("Бесплатных порций · %d",[r.units]) if id=="harbor" else GameText.format("Порций за счёт мастерской · %d",[r.units])
	banner.add_child(game.label(effect,15,game.GREEN,true))
	if r.after-r.before > r.units:
		banner.add_child(game.label("Помогли оба соседа",14,game.INK,true))
	var caption = GameText.format("Без помощи %d → с помощью %d из %d",[r.before,r.after,r.need])
	banner.add_child(game.label(caption,14,game.INK,true))
	var bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation",1)
	banner.add_child(bar)
	var counts = [r.before,r.after-r.before,r.need-r.after]
	for i in 3:
		if counts[i] == 0: continue
		var segment = ColorRect.new()
		segment.color = [Color("478b88"),Color("e9ab29"),Color("cbced0")][i]
		segment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		segment.size_flags_stretch_ratio = counts[i]
		segment.custom_minimum_size.y = 8
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.add_child(segment)
	banner.add_child(game.label(GameText.format("Доверие в тот ход · %d из 100",[r.trust]),14,game.MUTED,true))

static func neighbours(game, v: Node) -> void:
	var s: Dictionary = game.session.preview()
	var tabs = HBoxContainer.new()
	v.add_child(tabs)
	for id in NeighbourDeals.PARTNERS:
		var partner = id
		var b = game.button(NeighbourDeals.NAMES[id],func(): game.selected_partner = partner; game.open_utility("deals"),game.selected_partner == id)
		b.name = "Partner_"+id
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tabs.add_child(b)
	var id: String = game.selected_partner
	var p = NeighbourDeals.view(s,id)
	preload("res://ui/neighbour_outlook.gd").render(game,v,s,id)
	if Simulation.Outreach.request(game.session.state)==id or p.has("outreach"):
		preload("res://ui/outreach_panel.gd").entry(game,v,id)
	var banner = game.panel(v,Color("e3f0ed") if id == "harbor" else Color("ece8f5"))
	var loads = NeighbourDeals.progress(s,id)
	var done = loads == 2
	var title = GameText.message(NeighbourDeals.DREAM[id])
	banner.add_child(game.label(("✓ " if done else "")+title,18,game.GREEN if done else game.INK,true))
	var scene = preload("res://ui/neighbour_scene.gd").new()
	scene.name = "NeighbourScene"
	scene.visitors = s.report.get("exports",{}).get("services",0) > 0
	scene.rescue = p.has("relief")
	scene.setup(id,loads,game.map_motion)
	banner.add_child(scene)
	var names = HBoxContainer.new()
	banner.add_child(names)
	var home = game.label("У нас",14,game.INK)
	home.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(home)
	names.add_child(game.label("У соседей",14,game.INK))
	if done:
		if not p.has("relief"):
			banner.add_child(game.label(NeighbourDeals.RESULT[id],16,game.GREEN,true))
			banner.add_child(game.label(GameText.format("✓ Ход %d",[p.dream_turn]),14,game.GREEN))
		memory(game,banner,s,id,p)
		if p.has("relief"):
			banner.add_child(game.label(NeighbourDeals.RESULT[id],14,game.MUTED,true))
	else:
		if p.has("relief") or Simulation.Outreach.helped(p): memory(game,banner,s,id,p)
		var wish = "Помоги построить пристань! Семьи смогут приплыть к вам в порт." if id == "harbor" else "Пришли станки! Ученики соберут сеялку для ваших полей."
		banner.add_child(game.label(wish,16,game.INK,true))
		ChapterPanel.fact(game,banner,NeighbourDeals.CARGO[id],("✓  ○  " if loads else "○  ○  ")+GameText.message("Две полные поставки материалов" if id == "harbor" else "Две полные поставки станков"))
		if not p.history.is_empty() and not p.history.back().ok and p.history.back().id == NeighbourDeals.CARGO[id]:
			banner.add_child(game.label("Война остановила рейс" if p.history.back().war else "Груза не хватило",15,game.WARNING_INK,true))
	if p.has("active"):
		var d: Dictionary = p.active
		ChapterPanel.fact(game,v,d.good,GameText.message(d.name)+" · "+GameText.format("Осталось рейсов: %d",[d.left]))
		v.add_child(game.label(GameText.format("%d за ход · по %d монеты",[d.units,d.price]),16,game.INK,true))
	else:
		var choices = NeighbourDeals.offers(id)
		if not done and id == "harbor": choices.reverse()
		for key in choices:
			var d = NeighbourDeals.terms(s,key,id)
			ChapterPanel.fact(game,v,d.good,d.name)
			ChapterPanel.choose(game,v,GameText.format("%d за ход · по %d монеты",[d.units,d.price]),{"type":"contract","value":key,"partner":id},"Contract_"+key)
	ChapterPanel.fact(game,v,"flag",GameText.format("Доверие %d",[p.reputation]),p.reputation >= 65)
	if id == "harbor":
		v.add_child(game.label("Топливо по 1 вместо 2: доверие от 65 и полная поставка за последние 3 хода." if NeighbourDeals.fuel_price(s) == 1 else "Две полные поставки укрепят доверие. Затем поддерживай торговлю: скидка действует 3 хода.",14,game.MUTED,true))
	else:
		v.add_child(game.label("Полный груз → преподаватели → +2 навыка в городе. Первый эффект в выпуске — на следующий ход.",14,game.MUTED,true))
	if not p.history.is_empty():
		var row = HBoxContainer.new()
		v.add_child(row)
		for r in p.history.slice(maxi(0,p.history.size()-3)):
			var receipt = r
			var b = game.button("✓" if r.ok else "!",func(): game.show_text(NeighbourDeals.NAMES[id],"Обещание выполнено" if receipt.ok else ("Война остановила рейс" if receipt.war else "Груза не хватило")))
			b.custom_minimum_size.x = 44
			b.accessibility_name = GameText.message("Обещание выполнено" if r.ok else "Груза не хватило")
			row.add_child(b)
	v.add_child(game.label("Сначала покупки жителей и резерв. Две поставки; оплачивается только доставленное. Выручка — предприятиям.",14,game.MUTED,true))
