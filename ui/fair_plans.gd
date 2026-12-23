extends RefCounted

const Routes = preload("res://core/fair_routes.gd")

static func outcome(s: Dictionary) -> String:
	var r = s.report
	var food = "Еды хватит" if r.food_sold == r.food_need else "Еды не хватит"
	if r.food_sold < r.food_need and r.food_available >= r.food_need: food = "Мало денег у семей"
	return GameText.message(food)+" · "+GameText.format("Казна %d",[s.treasury])

static func lamp(s: Dictionary) -> String:
	if s.has("prosperity_turn"): return "Ярмарка откроется"
	if not s.report.peaceful_quarter: return "Для фонаря нужен мир"
	if not Simulation.budget_ready(s.report): return "Не сходится бюджет"
	return "Зажжётся фонарь" if s.report.food_sold == s.report.food_need else "Не все купят еду"

static func comparison(s: Dictionary) -> String:
	return outcome(s)+"\n"+GameText.format("Выплаты %d",[s.report.support])+" · "+GameText.message(lamp(s))

static func render(host, parent: Node) -> void:
	var baseline = host.forecast_result
	if not baseline.ok:
		parent.add_child(host.button(host.turn_caption(),func(): host.close_future(); host.turn_action(),true))
		return
	parent.add_child(host.label("Прогноз на один ход",16,host.MUTED,true))
	parent.add_child(host.label(GameText.message("Сейчас в плане")+" · "+comparison(baseline.planned),15,host.INK,true))
	if host.route_choice.is_empty():
		for i in Routes.IDS.size():
			var route = Routes.IDS[i]
			var result = Routes.candidate(host.session,route)
			var title = GameText.message(Routes.NAMES[i])
			if result.error: title += "\n"+GameText.message(result.error)
			else:
				title += "\n"+comparison(result.after)
			var b = host.button(title,func():
				host.route_choice = route
				host.open_utility("route_detail"))
			b.name = "Route_"+route
			b.disabled = not result.error.is_empty()
			b.icon = GameArt.get_icon(Routes.ICONS[i])
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width",32)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size.y = 68
			parent.add_child(b)
		parent.add_child(host.label("Нажми на путь, чтобы увидеть решения и цену.",14,host.MUTED,true))
		return
	var route = host.route_choice
	var result = Routes.candidate(host.session,route)
	if result.error:
		parent.add_child(host.label(result.error,16,host.INK,true))
		return
	var after = result.after
	var r = after.report
	var card = host.panel(parent,Color("e2edde"))
	card.add_child(host.label(Routes.NAMES[Routes.IDS.find(route)],19,host.INK,true))
	card.add_child(host.label(outcome(after),16,host.INK,true))
	var light = after.get("stable_quarters",0) > 0
	card.add_child(host.label(lamp(after),15,host.GREEN if light else host.WARNING_INK,true))
	if result.orders.is_empty():
		parent.add_child(host.label("Уже в плане",16,host.INK,true))
		return
	parent.add_child(host.label("Что изменится",16,host.INK,true))
	for order in result.orders:
		var text = host.plan_line(order)
		if order.get("flexible",false): text = GameText.format("Семьям остаток налога с зарплат после счетов · %d из 35",[r.support])
		if order.get("action") == "food_pact": text = "Сосед привозит еду три хода. Платят предприятия."
		elif order.type == "project": text = GameText.format("Ремонт на полях · %d монет",[Catalog.PROJECTS.repair.cost])
		parent.add_child(host.label(text,15,host.INK,true))
	parent.add_child(host.label("Налоги, выплаты и торговля действуют до смены решения.",14,host.MUTED,true))
	var confirm = host.button("Добавить в план",func():
		var problem = Routes.apply(host.session,route)
		host.close_future()
		host.show_status(problem if problem else "План готов. Проверь его перед ходом.",not problem.is_empty()),true)
	confirm.name = "RouteConfirm"
	parent.add_child(confirm)
