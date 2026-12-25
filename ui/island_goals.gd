class_name IslandGoals
extends RefCounted

# This view reads completed outcomes, never the currently selected tab or plan.
const NAMES = {"roads":"Дорога к рынку","power":"Свет в городе","port":"Еда по договору"}

static func progress(s: Dictionary) -> Dictionary:
	if s.has("heirs"):
		var h = s.heirs
		var n = 3-h.work.count(0)
		var status = "Цель достигнута" if h.won else "Глава завершена" if s.turn>=Simulation.turn_limit(s) else ""
		return {"title":"Новое поколение","caption":GameText.message(status) if status else GameText.format("Проекты %d/3 · благополучие %d/%d",[n,s.wellbeing,Simulation.Heirs.target(h)]),"count":n,"phase":"heirs"}
	if s.has("chapter"):
		return {"title":IslandChapter.GOALS[s.chapter.goal],"caption":"Цель достигнута" if s.chapter.won else ("Глава завершена" if s.turn >= Simulation.turn_limit(s) else "Новая глава"),"count":int(s.chapter.won),"phase":"chapter"}
	if s.has("prosperity_turn"):
		return {"title":"Ярмарка открыта!","caption":"Выбери новую цель","count":3,"phase":"won"}
	var count = Simulation.island_results(s).size()
	if s.turn >= Simulation.turn_limit(s):
		return {"title":"Партия завершена","caption":GameText.format("Готово: %d из 3",count),"count":count,"phase":"ended"}
	if count == 3:
		return {"title":"Зажги три фонаря","caption":GameText.format("Ходов подряд: %d из 3",int(s.get("stable_quarters",0))),"count":int(s.get("stable_quarters",0)),"phase":"stability"}
	return {"title":"Открой ярмарку","caption":GameText.format("Готово: %d из 3",count),"count":count,"phase":"building"}

static func stage(game: GameSession, key: String) -> String:
	var s = game.state
	if Simulation.island_results(s).has(key): return "done"
	var region = 0 if key == "roads" else 1
	for order in game.queued:
		if (key == "port" and order.get("action") == "food_pact") or (key != "port" and order.get("project") == key and order.get("region") == region):
			return "planned"
	for project in s.projects:
		if key != "port" and project.key == key and project.region == region:
			return "building"
	if key == "power" and s.regions[1].built.power > 0: return "power_ready"
	if key == "port" and s.security.get("pact_turns",0) > 0: return "food_wait"
	return "available"

static func status(game: GameSession, key: String) -> String:
	match stage(game,key):
		"done": return "Готово"
		"planned": return "В плане · ещё не выполнено"
		"building":
			for project in game.state.projects:
				if project.key == key and project.region == (0 if key == "roads" else 1):
					return GameText.format("Строится · осталось ходов: %d",project.remaining)
		"power_ready": return "Построена · ждём электричество"
		"food_wait": return "Договор есть · ждём еду"
	return "Ещё не готово"

static func power_detail(host, parent: VBoxContainer) -> void:
	parent.add_child(ChapterPanel.icon("power",64))
	parent.add_child(host.label("Станция уже построена",20,host.GREEN,true))
	var forecast: Dictionary = host.forecast_result
	var lit = forecast.get("ok",false) and (forecast.planned.regions[1].extra_energy > 0 or forecast.planned.regions[1].get("grid_gain",0) > 0)
	parent.add_child(host.label("По прогнозу, на следующем ходу в городе будет свет." if lit else "Для работы станции нужны топливо и исправная сеть.",16,host.INK,true))
	parent.add_child(host.label("Для запуска этой станции не нужно строить новую.",15,host.MUTED,true))
	if not forecast.get("ok",false) and not host.session.state.event.is_empty():
		var event = host.button("Сначала ответить на событие",func(): host.close_future(); host.current_tab = 2; host.narrow_page = 3; host.render())
		event.name = "GoalPowerEvent"
		parent.add_child(event)
	var why = host.button("Проверить электричество",func(): host.show_resource("energy",true))
	why.name = "GoalPowerWhy"
	parent.add_child(why)
	var map = host.button("Вернуться на карту",func(): host.close_future(); host.narrow_page = 0; host.render(),true)
	map.name = "GoalPowerMap"
	parent.add_child(map)

static func render(host, parent: VBoxContainer) -> void:
	var s: Dictionary = host.session.state
	var p = progress(s)
	if p.phase == "chapter":
		ChapterPanel.render(host,parent)
		return
	if p.phase == "won":
		parent.add_child(host.label("Ярмарка открыта!",22,host.GREEN,true))
		parent.add_child(host.button("Итоги и будущее",host.show_epilogue))
		parent.add_child(host.button("Выбрать новую главу",func(): host.open_utility("chapter"),true))
		return
	parent.add_child(host.label("Что удалось сделать" if p.phase == "ended" else "Сначала — дорога, свет и поставки еды.",16,host.INK,true))
	var achieved = Simulation.island_results(s)
	for key in NAMES:
		var goal: String = key
		var caption = ("✓ " if achieved.has(key) else "")+TranslationServer.translate(NAMES[key])+"\n"+GameText.message(status(host.session,key))
		var action = host.button(caption,func(): host.open_goal(goal))
		action.name = "GoalOpen_"+key
		action.icon = GameArt.get_icon(key)
		action.expand_icon = true
		action.add_theme_constant_override("icon_max_width",42)
		action.custom_minimum_size.y = 64
		action.add_theme_font_size_override("font_size",15)
		action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		action.disabled = achieved.has(key) or p.phase == "ended"
		action.accessibility_name = TranslationServer.translate("Посмотреть")+": "+caption
		parent.add_child(action)
	if p.phase == "ended":
		parent.add_child(host.label("Три дела готовы, но для ярмарки не хватило трёх благополучных ходов подряд." if achieved.size() == 3 else "Не все дела завершены. Посмотри, что ждёт остров.",16,host.MUTED,true))
		var results = host.button("Итоги и будущее",host.show_epilogue,true)
		results.name = "GoalResults"
		parent.add_child(results)
		return
	parent.add_child(HSeparator.new())
	parent.add_child(host.label("Затем зажги три фонаря за три удачных хода подряд.",16,host.INK,true))
	parent.add_child(host.label("Все купили еду. Налогов хватило на счета и помощь семьям. Страна живёт без войны.",15,host.MUTED,true))
	if p.phase == "stability":
		parent.add_child(host.button("Сравнить пути",func(): host.open_utility("routes")))
		parent.add_child(host.label(p.caption,17,host.GREEN,true))
		parent.add_child(host.label(streak_hint(s),15,host.MUTED,true))
		var issue = "Еда" if s.report.food_sold < s.report.food_need else ("Бюджет" if not Simulation.budget_ready(s.report) else ("Мир" if not s.report.get("peaceful_quarter",not s.security.war) else ""))
		var b = host.button("Что улучшить сейчас?" if issue else "Вернуться на карту",func():
			host.close_future()
			if issue: host.open_prosperity_action(issue),true)
		b.name = "GoalNextAction"
		parent.add_child(b)

static func streak_hint(s: Dictionary) -> String:
	var count = int(s.get("stable_quarters",0))
	if Simulation.turn_limit(s)-s.turn < 3-count:
		return "До конца не хватит ходов для ярмарки. Можно улучшить жизнь семей."
	if not s.has("stable_quarters"): return "Все дела готовы! Первый фонарь можно зажечь со следующего хода."
	if count == 0:
		var r = s.report
		if not r.get("peaceful_quarter",not s.security.war): return "Для фонаря нужен мир. Постройки остались."
		if not Simulation.budget_ready(r) and r.food_sold < r.food_need: return "Не хватило еды и денег на счета. Проверь рынок и бюджет."
		return r.get("fair_delay","Проверь еду, бюджет и мир.")
	return "Ещё один удачный ход — ещё один фонарь. При неудаче серия начнётся заново."

static func coach(host, parent: Node) -> void:
	var game: GameSession = host.session
	var s = game.state
	var port = host.lesson.get("action") == "food_pact" or game.queued.any(func(c): return c.get("action") == "food_pact")
	var text = ""
	if host.choosing_road:
		text = "Сравни бригады. Стоит ли платить за скорость?"
	elif not game.queued.is_empty():
		text = "Пока это план. Можно отменить заказ или выполнить его."
		if game.queued.any(func(c): return c.get("project") == "roads") and host.forecast_result.ok:
			var r = host.forecast_result.planned.report
			if host.forecast_result.baseline_available and r.food_sold > host.forecast_result.baseline.report.food_sold and r.food_sold < r.food_need:
				text = "Купят больше, но хватит не всем. Выполним план?"
	elif s.turn == 0:
		text = "Быстрая дорога не добавит покупок. Закажем еду в порту?" if port else "Урожай созрел! Как довезём еду на рынок?"
	elif s.report.get("pact_food",0) > 0:
		port = true
		text = "Еда приплыла! Теперь сравни прилавок и покупки."
	elif s.report.has("road_effect"):
		text = "По дороге привезли еду. Проверь, всем ли хватило." if s.regions[0].last_output.food > 0 else "Дорога готова. Проверь, почему нет урожая."
	elif s.projects.any(func(project): return project.key == "roads"):
		text = "Дорогу строят. Проведи ещё ход, чтобы увидеть рейс."
	else: return
	var row = HBoxContainer.new()
	row.name = "FirstCoach"
	parent.add_child(row)
	row.add_child(PeopleArt.picture(2 if port else 0,Vector2(36,44),true))
	row.add_child(host.label(text,14,host.INK,true))
	var skip = host.button("×",func(): host.first_coach = false; host.render())
	skip.name = "CoachSkip"
	skip.accessibility_name = TranslationServer.translate("Скрыть подсказку")
	skip.tooltip_text = skip.accessibility_name
	skip.custom_minimum_size.x = 48
	skip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	skip.add_theme_font_size_override("font_size",22)
	row.add_child(skip)

static func celebrate(host, parent: VBoxContainer) -> void:
	var photo = TextureRect.new()
	photo.name = "FairPicture"
	photo.texture = preload("res://art/intro/v0.35/city.png")
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo.custom_minimum_size.y = clampf(host.size.y-260,52,170)
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(photo)
	if host.map_motion:
		photo.modulate = Color(0.55,0.55,0.65)
		photo.create_tween().tween_property(photo,"modulate",Color.WHITE,0.75)
	parent.add_child(host.label("Три хода в мире. Всем хватило еды, а налоги покрыли счета.",16,host.INK,true))
	var results = host.button("Итоги и будущее",host.show_epilogue)
	results.name = "FairResults"
	parent.add_child(results)
	var chapter = host.button("Выбрать новую главу",func(): host.open_utility("chapter"),true)
	chapter.name = "FairChapter"
	parent.add_child(chapter)
