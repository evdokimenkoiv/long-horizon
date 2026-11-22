class_name LifePanel
extends RefCounted

static func measure(game, v: Node, title: String, cmd: Dictionary, name: String) -> void:
	if cmd.type == "project":
		var terms = Catalog.project_terms(cmd)
		title = GameText.message(title)+"\n"+GameText.format("%d монет · %d х.",[terms.cost,terms.turns])
	elif cmd.type == "market_payout":
		title = GameText.message(title)+"\n"+GameText.format("%d монет · %d х.",[Catalog.MARKET_PAYOUT,1])
	ChapterPanel.choose(game,v,title,cmd,name)

static func request(game, v: Node) -> void:
	var s: Dictionary = game.session.preview()
	var a = ResidentRequests.active(s)
	if a.is_empty():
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
	copy.add_child(game.label(IslandPeople.NAMES[who],18,game.INK,true))
	copy.add_child(game.label(ResidentRequests.WISHES[who],18,game.INK,true))
	var target = ["Два хода без войны: все семьи купили еду", "Поднять навыки: построить колледж или позвать преподавателей", "Два рейса с гостями и местами для жителей"][who]
	ChapterPanel.fact(game,v,ResidentRequests.ICONS[who],target)
	if not a.accepted:
		var yes = game.button("Поможем",func():
			game.close_future(); game.queue({"type":"resident_request","choice":"accept"}); game.open_utility("request"),true)
		yes.name = "RequestAccept"
		v.add_child(yes)
		ChapterPanel.choose(game,v,"Сейчас другие планы",{"type":"resident_request","choice":"skip"},"RequestSkip")
		v.add_child(game.label("Без срока и штрафа. Решение за тобой.",14,game.MUTED,true))
		return
	var progress = HBoxContainer.new()
	v.add_child(progress)
	for i in 2:
		var picture = ChapterPanel.icon(ResidentRequests.ICONS[who],40)
		picture.modulate = Color.WHITE if i < a.progress else Color(1,1,1,.3)
		progress.add_child(picture)
	progress.add_child(game.label("Продолжаем" if a.progress > 0 else "Выбери свой способ",16,game.INK,true))
	match who:
		0:
			var forecast = game.session.forecast()
			if forecast.ok and forecast.planned.report.food_sold == forecast.planned.report.food_need:
				v.add_child(game.label("Еды и денег хватает. Дай рынку поработать.",16,game.GREEN,true))
				var wait = game.button("Проверить на следующем ходу",func(): game.close_future(); game.turn_action(),true)
				wait.name = "RequestWait"; wait.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(wait)
				return
			var road = s.regions[0].built.roads == 0
			if road or s.regions[0].condition < 100:
				measure(game,v,"Дорога к рынку" if road else "Отремонтировать объекты на полях",Catalog.market_road_order(false) if road else {"type":"project","project":"repair","region":0},"RequestBuild")
			ChapterPanel.choose(game,v,"Закупать еду",{"type":"trade","channel":"food","enabled":true},"RequestFood")
			measure(game,v,"Дать семьям деньги на еду",{"type":"market_payout"},"RequestCash")
			v.add_child(game.label("Еда на прилавке + деньги у семей → полные корзины",14,game.MUTED,true))
		1:
			measure(game,v,"Открыть колледж",{"type":"project","project":"school","region":1},"RequestSchool")
			var b = game.button("Позвать преподавателей",func(): game.selected_partner = "academy"; game.open_utility("deals"))
			b.name = "RequestTeachers"; v.add_child(b)
			v.add_child(game.label("Колледж: +12 навыков. Полная поставка станков соседу: +2. Нужно +4, до предела 100.",14,game.MUTED,true))
		2:
			ChapterPanel.choose(game,v,"Сначала места жителям",{"type":"fair_seating","value":"residents"},"RequestSeats")
			measure(game,v,"Открыть морской колледж",{"type":"project","project":"school","region":2},"RequestServices")
			v.add_child(game.label("Жители получают услуги, гости покупают оставшиеся места.",14,game.MUTED,true))
	# Every suggested measure remains an ordinary order with visible real costs.
	v.add_child(game.button("Посмотреть план и стоимость",func(): game.open_utility("plan")))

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
	var banner = game.panel(v,Color("e3f0ed") if id == "harbor" else Color("ece8f5"))
	var route = HBoxContainer.new()
	banner.add_child(route)
	route.add_child(ChapterPanel.icon("food" if id == "harbor" else "equipment",44))
	route.add_child(game.label("⇄",28,game.INK))
	route.add_child(ChapterPanel.icon("fuel" if id == "harbor" else "school",44))
	banner.add_child(game.label(NeighbourDeals.INTERESTS[id],18,game.INK,true))
	ChapterPanel.fact(game,banner,"flag","Проверенный партнёр" if p.reputation >= 65 else ("Доверие пошатнулось" if p.reputation < 45 else "Знакомимся с соседом"),p.reputation >= 65)
	if id == "harbor":
		banner.add_child(game.label("Топливо по 1 вместо 2: доверие от 65 и полная поставка за последние 3 хода." if NeighbourDeals.fuel_price(s) == 1 else "Две полные поставки укрепят доверие. Затем поддерживай торговлю: скидка действует 3 хода.",14,game.MUTED,true))
	else:
		banner.add_child(game.label("Полный груз → преподаватели → +2 навыка в городе. Первый эффект в выпуске — на следующий ход.",14,game.MUTED,true))
	if p.has("active"):
		var d: Dictionary = p.active
		ChapterPanel.fact(game,v,d.good,GameText.format("%s · ещё %d поставки",[d.name,d.left]))
		v.add_child(game.label(GameText.format("%d за ход · по %d монеты",[d.units,d.price]),16,game.INK,true))
	else:
		for key in NeighbourDeals.offers(id):
			var d = NeighbourDeals.terms(s,key,id)
			ChapterPanel.fact(game,v,d.good,d.name)
			ChapterPanel.choose(game,v,GameText.format("%d за ход · по %d монеты",[d.units,d.price]),{"type":"contract","value":key,"partner":id},"Contract_"+key)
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
