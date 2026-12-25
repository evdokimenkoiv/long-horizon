class_name FutureStory
extends RefCounted

# Explain observations from the selected future, never invent a single cause for
# a ten-year change. This view and its navigation do not execute player orders.
static func card(game, parent: Node, icon: String, title: String, body: String) -> void:
	var surface = game.panel(parent,Color("e8f0e5"))
	var row = HBoxContainer.new()
	surface.add_child(row)
	row.add_child(ChapterPanel.icon(icon,30))
	row.add_child(game.label(title,18,game.INK,true))
	surface.add_child(game.label(body,16,game.INK,true))

static func result_cards(before: Dictionary, after: Dictionary) -> Array:
	var r: Dictionary = after.report
	var cards = []
	var food_low = r.food_available < r.food_need
	var money_low = r.food_affordable < r.food_need
	if r.food_sold >= r.food_need:
		cards.append(["food","Семьи смогли купить всю еду","На рынке хватило еды, а у семей — денег на неё."])
	elif food_low and money_low:
		cards.append(["food","Не хватает еды и денег","Нужно и привезти больше еды, и помочь семьям с покупкой. Одной поставки мало."])
	elif money_low:
		cards.append(["family","Еда есть, но денег мало","Часть еды осталась на рынке. Выплаты семьям или меньший налог помогут её купить."])
	else:
		cards.append(["food","Еды на рынке мало","Семьи не смогли купить всё нужное. Проверь урожай и поставки от соседей."])
	if r.services_sold < r.service_need:
		cards.append(["services","Не всем хватило услуг", "После покупки еды у семей мало денег на услуги." if r.service_affordable < mini(r.service_available,r.service_need) else "Местных услуг не хватило всем семьям. Помогут обучение и исправные здания."])
	else:
		cards.append(["services","Услуг хватает всем","Семьи смогли оплатить и еду, и услуги. От этих покупок зависит благополучие."])
	if r.get("unpaid_upkeep",0) > 0:
		cards.append(["repair","На уход за постройками не хватило денег","Дороги и здания изнашиваются быстрее. Сначала проверь расходы казны."])
	elif Simulation.average(after,"condition") < Simulation.average(before,"condition"):
		cards.append(["repair","Дороги и здания износились","Со временем они работают хуже. Сравни будущее с ремонтом и без него."])
	if Simulation.total_debt(after) > Simulation.total_debt(before):
		cards.append(["money","Долг вырос","В долг входят займы и неоплаченные проценты. Проверь, хватает ли налогов на расходы."])
	elif after.treasury < before.treasury:
		cards.append(["money","Денег в казне стало меньше","За это время казна потратила больше, чем получила. Экспорт оплачивают предприятиям, а казне достаются налоги."])
	return cards

static func render_result(game, parent: Node) -> void:
	var before: Dictionary = game.session.state
	var after: Dictionary = game.album_cache[game.album_maintain].scenes[game.album_year]
	parent.add_child(game.label("Это один возможный вариант будущего. Ты ещё можешь его изменить.",16,game.INK,true))
	for item in result_cards(before,after): card(game,parent,item[0],item[1],item[2])
	parent.add_child(game.label("Благополучие меняется постепенно. Карточки описывают конец прогноза, а не все прошедшие годы.",14,game.MUTED,true))

static func render_rules(game, parent: Node) -> void:
	parent.add_child(game.label("Посмотрим на 5 или 10 лет вперёд. Твоя партия не изменится.",16,game.INK,true))
	card(game,parent,"money","Твои правила действуют","Налоги, торговля и выплаты останутся прежними.")
	card(game,parent,"work","Начатые стройки закончатся","План следующего хода не учитываем.")
	card(game,parent,"repair","Ремонт включён" if game.album_maintain else "Нового ремонта не будет",
		"Чиним постройки, если хватает денег и ресурсов." if game.album_maintain else "Дороги и здания продолжают стареть.")
	card(game,parent,"clock","Новых решений не будет","Новых строек и платной помощи при событиях нет.")
	var details = game.button("Остальные правила прогноза",func(): game.show_text("Остальные правила прогноза",details_text(game.album_maintain)))
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.name = "FutureRuleDetails"
	parent.add_child(details)

static func details_text(maintain: bool) -> String:
	var lines = [
		"События продолжаются. Игра выбирает ответ без оплаты из казны.",
		"Новые займы вручную и возврат долга не выбираются. Если автозаём включён, он может оплатить уход за постройками, армию и проценты — в пределах лимита долга.",
		"Уже начатая война продолжается до её исхода. Новых военных решений и переговоров не будет.",
		"В новой главе игра выберет бесплатный праздник, если ещё есть время. Новые заказы соседа и проекты для выпускников она пропустит."]
	if maintain: lines.append("Ремонт: не больше одного района за ход. Игра выбирает самый изношенный район без стройки, если его состояние ниже 70 и хватает денег, материалов и оборудования.")
	var translated = PackedStringArray()
	for line in lines: translated.append(GameText.message(line))
	return "\n\n".join(translated)
