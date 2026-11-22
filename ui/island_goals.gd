class_name IslandGoals
extends RefCounted

# This view reads completed outcomes, never the currently selected tab or plan.
const NAMES = {"roads":"Дорога к рынку","power":"Свет в городе","port":"Еда от соседа"}

static func progress(s: Dictionary) -> Dictionary:
	if s.has("chapter"):
		return {"title":IslandChapter.GOALS[s.chapter.goal],"caption":"Цель достигнута" if s.chapter.won else "Новая глава","count":int(s.chapter.won),"phase":"chapter"}
	if s.has("prosperity_turn"):
		return {"title":"Ярмарка открыта!","caption":"Выбери новую цель","count":3,"phase":"won"}
	var count = Simulation.island_results(s).size()
	if count == 3:
		return {"title":"Открой ярмарку","caption":GameText.format("Ходов подряд: %d из 3",int(s.get("stable_quarters",0))),"count":int(s.get("stable_quarters",0)),"phase":"stability"}
	return {"title":"Открой ярмарку","caption":GameText.format("Готово: %d из 3",count),"count":count,"phase":"building"}

static func status(game: GameSession, key: String) -> String:
	var s = game.state
	if Simulation.island_results(s).has(key): return "Готово"
	var region = 0 if key == "roads" else 1
	for order in game.queued:
		if (key == "port" and order.get("action") == "food_pact") or (key != "port" and order.get("project") == key and order.get("region") == region):
			return "В плане · ещё не выполнено"
	for project in s.projects:
		if key != "port" and project.key == key and project.region == region:
			return GameText.format("Строится · осталось ходов: %d",project.remaining)
	if key == "power" and s.regions[1].built.power > 0: return "Построена · ждём электричество"
	if key == "port" and s.security.has("pact_turns"): return "Договор есть · ждём еду"
	return "Ещё не готово"

static func render(host, parent: VBoxContainer) -> void:
	var s: Dictionary = host.session.state
	var p = progress(s)
	if p.phase == "chapter":
		ChapterPanel.render(host,parent)
		return
	if p.phase == "won":
		parent.add_child(host.label("Ярмарка открыта!",22,host.GREEN,true))
		parent.add_child(host.button("Выбрать новую цель",func(): host.open_utility("chapter"),true))
		return
	parent.add_child(host.label("Сначала — дорога, свет и поставки еды.",16,host.INK,true))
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
		action.disabled = achieved.has(key)
		action.accessibility_name = TranslationServer.translate("Посмотреть")+": "+caption
		parent.add_child(action)
	parent.add_child(HSeparator.new())
	parent.add_child(host.label("Затем — три благополучных хода подряд.",16,host.INK,true))
	parent.add_child(host.label("Все купили еду. Налогов хватило на счета и помощь семьям. Страна живёт без войны.",15,host.MUTED,true))
	if p.phase == "stability":
		parent.add_child(host.label(p.caption,17,host.GREEN,true))
		parent.add_child(host.label("Если условие нарушено, отсчёт ходов начнётся заново.",14,host.MUTED,true))
		var issue = "Еда" if s.report.food_sold < s.report.food_need else ("Бюджет" if not Simulation.budget_ready(s.report) else ("Мир" if not s.report.get("peaceful_quarter",not s.security.war) else ""))
		var b = host.button("Что улучшить сейчас?" if issue else "Вернуться на карту",func():
			host.close_future()
			if issue: host.open_prosperity_action(issue),true)
		b.name = "GoalNextAction"
		parent.add_child(b)
