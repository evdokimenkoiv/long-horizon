extends RefCounted

const Rules = preload("res://core/community.gd")
const WISH = ["Хочу, чтобы врач приезжал на поля.","Хочу учить взрослых после работы."]
const SHORT = ["Услуги на полях +6","Навыки везде +8 (до 100)"]
const THANKS = ["Врач теперь приезжает к нам на поля!","Вечером за парты садятся родители!"]

static func entry(game, parent):
	var s = game.session.state
	var n = Rules.count_done(s)
	var title = ["Две мечты","Ещё одна мечта","Обе мечты сбылись!"][n]
	if Rules.planned(game.session.preview()): title = "Мечта в плане"
	elif Rules.sponsor(s): title = "Сосед поможет!"
	var b = game.button(title,func(): game.open_utility("community"))
	b.name = "DreamPair"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)

static func render(game, v):
	var s = game.session.state
	var view = game.session.preview()
	var n = Rules.count_done(s)
	var pending = Rules.planned(view)
	var cost = Rules.price(view)
	var helper = Rules.sponsor(view)
	var ended = s.turn >= Simulation.turn_limit(view)
	if n == 2:
		v.add_child(game.label("Обе мечты сбылись!",20,game.GREEN,true))
	else:
		v.add_child(game.label(GameText.format("Свободно в казне · %d",[view.treasury]),18,game.INK,true))
		if pending:
			var plan = game.button("Изменить план",func(): game.open_utility("plan"))
			plan.name = "ChangeDream"
			v.add_child(plan)
		elif ended: v.add_child(game.label("Партия завершена",16,game.INK,true))
		elif view.security.war: v.add_child(game.label("Сначала нужен мир.",16,game.INK,true))
		elif helper:
			v.add_child(game.label(GameText.format("%s платит 30. Тебе осталось 15.",[GameText.message(NeighbourDeals.NAMES[helper])]),16,game.GREEN,true))
		else:
			v.add_child(game.label("Выбери первую. Вторую можно открыть позже." if n == 0 else "Заплати 45 сам или заручись поддержкой соседа.",16,game.INK,true))
		if not pending and not ended and not view.security.war and view.treasury >= cost:
			var left = view.treasury-cost
			v.add_child(game.label(GameText.format("После оплаты останется %d. Малый запас!" if left < 30 else "После оплаты останется %d.",[left]),15,game.WARNING_INK if left < 30 else game.GREEN,true))
	for i in 2:
		var key = Rules.IDS[i]
		var opened = s.get("community",{}).has(key)
		var staged = view.get("community",{}).has(key)
		var card = game.panel(v,Color("dff2e7") if opened else Color("fff0cb"))
		var row = HBoxContainer.new()
		card.add_child(row)
		row.add_child(PeopleArt.picture(i,Vector2(44,46),true))
		var copy = VBoxContainer.new()
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(copy)
		copy.add_child(game.label(Rules.NAMES[key],17,game.INK,true))
		copy.add_child(game.label(THANKS[i] if opened else WISH[i],15,game.INK,true))
		row.add_child(ChapterPanel.icon("health" if i == 0 else "school",32))
		if opened:
			var stamp = s.community[key]
			var label = GameText.format("✓ Ход %d",[stamp.turn])
			if stamp.partner: label += " · "+GameText.format("%s помог на 30 монет",[GameText.message(NeighbourDeals.NAMES[stamp.partner])])
			card.add_child(game.label(label,15,game.GREEN,true))
		else:
			card.add_child(game.label(SHORT[i],15,game.GREEN,true))
			if staged: card.add_child(game.label("В плане · ещё не выполнено",15,game.GREEN,true))
			elif not pending and not ended and not view.security.war:
				var order = {"type":"community","value":key,"cost":cost}
				var price_label = GameText.format("В план · %d монет",[cost]) if view.treasury >= cost else GameText.format("Не хватает монет · %d",[cost-view.treasury])
				var b = game.button(price_label,func():
					game.close_future()
					game.queue(order))
				b.name = "Fund_"+key
				b.disabled = not game.session.plan_error(game.session.proposed_plan(order)).is_empty()
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				card.add_child(b)
	if n == 2:
		if view.treasury < 30: v.add_child(game.label("В казне меньше 30 монет. Пополни запас.",15,game.WARNING_INK,true))
		v.add_child(game.label("Содержание двух проектов · 4 монеты за ход",15,game.MUTED,true))
		return
	v.add_child(game.label("Содержание с нового хода · по 2 монеты",14,game.MUTED,true))
	if not ended and view.treasury < cost+30 and not pending:
		var budget = game.button("Проверить бюджет",func():
			game.close_future()
			game.open_budget(0))
		budget.name = "DreamBudget"
		v.add_child(budget)
	if ended or helper or (pending and n == 1): return
	var help = game.panel(v,Color("def0f2"))
	help.add_child(game.label("Как получить 30 монет от соседа",17,game.INK,true))
	help.add_child(game.label("Один сосед · две полные поставки · доверие от 65. Считаем с хода первой стройки.",15,game.INK,true))
	if n or pending:
		for id in NeighbourDeals.PARTNERS:
			var p = NeighbourDeals.view(view,id)
			var progress = mini(2,Rules.deliveries(view,id))
			var marks = ["–  –","✓  –","✓  ✓"][progress]
			var line = GameText.message(NeighbourDeals.NAMES[id])+"   "+marks+"   "+GameText.format("Доверие %d",[p.reputation])
			help.add_child(game.label(line,15,game.INK,true))
			if Simulation.Security.relation(view,id)<45: help.add_child(game.label("Улучши отношения до 45 на переговорах.",15,game.WARNING_INK,true))
	if s.turn+2 >= Simulation.turn_limit(view): help.add_child(game.label("До конца мало времени для нового договора и стройки.",15,game.WARNING_INK,true))
	var deals = game.button("Заказы соседей",func(): game.open_utility("deals"))
	deals.name = "DreamDeals"
	help.add_child(deals)
