extends RefCounted

static func needs(r: Dictionary, good: String) -> String:
	var key = "food" if good == "food" else "service"
	var sold = int(r.get("food_sold" if good == "food" else "services_sold", 0))
	var need = int(r.get(key + "_need", 0))
	if sold >= need:
		return "Потребность обеспечена"
	if not r.has(key + "_available"):
		return TranslationServer.translate("Не хватает %d. Причина уточнится после следующего хода.") % (need - sold)
	var supply_low = int(r[key + "_available"]) < need
	var money_low = int(r[key + "_affordable"]) < need
	if supply_low and money_low:
		return "Не хватает и предложения, и денег у жителей"
	if money_low:
		return "Товары есть, но жителям не хватает денег"
	return "Еды доступно меньше, чем нужно" if good == "food" else "Услуг доступно меньше, чем нужно"

static func priority(s: Dictionary, r: Dictionary) -> Dictionary:
	if int(s.turn) >= Catalog.MAX_TURNS:
		return {"title":"Пять лет вашей страны позади", "body":"Посмотрите итоги партии и сравните два варианта дальнейшего обслуживания. Будущее ещё зависит от решений.", "action":"Итоги и два сценария", "target":"future"}
	if not s.event.is_empty():
		return {"title":"Событие требует вашего решения", "body":TranslationServer.translate(s.event.title) + TranslationServer.translate(". Сначала выберите ответ — после этого обновится прогноз квартала."), "action":"Выбрать ответ", "target":"event"}
	if r.is_empty():
		return {"title":"Начните с потребностей жителей", "body":"Откройте регион, подготовьте один проект и сравните результат перед ходом.", "action":"Выбрать проект", "target":"region"}
	if r.food_sold < r.food_need:
		return {"title":"Не всем хватает еды", "body":GameText.format("Покупки %d из %d. %s.", [r.food_sold,r.food_need,needs(r,"food")]), "action":"Разобрать питание", "target":"food"}
	if r.energy_available < r.energy_need:
		return {"title":"Производству не хватает энергии", "body":TranslationServer.translate("Доступно %d из %d. Проверьте мощность и состояние станций: топлива на складе может быть достаточно.") % [r.energy_available,r.energy_need], "action":"Разобрать энергию", "target":"energy"}
	if r.services_sold < r.service_need:
		return {"title":"Следующая задача — доступность услуг", "body":GameText.format("Жители получили %d из %d. %s.", [r.services_sold,r.service_need,needs(r,"services")]), "action":"Разобрать услуги", "target":"services"}
	if r.balance < 0:
		return {"title":"Проверьте расходы и запас казны", "body":TranslationServer.translate("За квартал казна изменится на %d. Разовые стройки отделены от текущих расходов в бюджете.") % r.balance, "action":"Открыть бюджет", "target":"budget"}
	return {"title":"Базовые потребности обеспечены", "body":"Можно укрепить резерв или вложиться в развитие. У новых объектов будет постоянное содержание.", "action":"Выбрать проект", "target":"region"}
