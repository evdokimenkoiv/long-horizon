class_name Catalog
extends RefCounted

const RULES_VERSION = 8
const MAX_TURNS = 20
const MARKET_ACTIONS = {"market_payout":"Выплата","market_order":"Закупка","tax":"Налог","trade":"Импорт","market_package":"Меры рынка"}
const TRADE_MODES = ["balanced","food","exports","both"]
const MATERIAL_RESERVE = 25
const MARKET_PAYOUT = 30
const MARKET_ORDER_UNITS = 10
const GRAIN_OFFER = {"id":"grain_ship","title":"Сосед просит зерно","body":"У соседей неурожай. За 8 еды предприятия получат 16 монет. Через два квартала после продажи сосед привезёт 3 станка. Если начнётся война, корабль дождётся мира.","kind":"opportunity","cost":0,"help":"Продать зерно","wait":"Оставить дома"}
const GRAIN_UNITS = 8
const RETURN_EQUIPMENT = 3
const FERRY_SEATS = 6
const VISITOR_FARE = 3
const FAIR_SEATING = {"residents":"Сначала жители","visitors":"Бронь гостям"}
const EXTRA_ROAD_CREW_COST = 20
const EQUIPMENT_ENERGY = 2
const DISTRICTS = ["Поля","Город","Порт"]
const SCHOOL_NAMES = ["Агрошкола","Городской колледж","Морской колледж"]
const LOCAL_PROJECTS = [["roads","school","repair","power"],["power","school","repair","roads"],["repair","roads","school","power"]]
const GOODS = ["food", "fuel", "energy", "materials", "equipment", "services"]
const GOOD_NAMES = {"food": "Продовольствие", "fuel": "Топливо", "energy": "Энергия", "materials": "Материалы", "equipment": "Оборудование", "services": "Услуги"}
const PROJECTS = {
	"power": {"name": "Новая электростанция", "cost": 90, "turns": 3, "materials": 12, "equipment": 4, "upkeep": 5, "description": "Мощность вырастет на 24. Выпуск зависит от топлива и состояния объектов. Окна загорятся, когда станция впервые даст дополнительную энергию."},
	"roads": {"name": "Обновление дорог", "cost": 60, "turns": 2, "materials": 10, "equipment": 2, "upkeep": 3, "description": "+15 п.п. доступности мощностей региона, до 100%. Улучшает доставку и выпуск."},
	"school": {"name": "Технический колледж", "cost": 75, "turns": 4, "materials": 6, "equipment": 3, "upkeep": 4, "description": "+12 квалификации; +6 мощности услуг. Результат созревает спустя год."},
	"repair": {"name": "Ремонт инфраструктуры", "cost": 35, "turns": 1, "materials": 5, "equipment": 1, "upkeep": 0, "description": "+20 состояния активов, до 100. Восстанавливает существующие объекты без новых постоянных расходов."}
}

# Only copy changed for these events. Keep older saves with a pending card valid,
# without accepting arbitrary modified event costs, rewards or wording.
const LEGACY_EVENT_COPY = {
	"export":{"body":"Северный союз готов принять дополнительную партию материалов. Торговая миссия откроет разовый заказ; для продажи нужны свободные материалы."},
	"flood":{"title":"Размытые дороги","body":"Паводок затруднил перевозки. Выпуск материалов снизится на два квартала, если не организовать временные переправы."},
	"port":{"body":"Топливные поставки временно сокращены. Дополнительные расходы позволят использовать обходной маршрут.","wait":"Использовать запас топлива"},
	"fuel":{"title":"Проверка топливных терминалов","body":"Плановая проверка ограничит импорт топлива на один квартал. Можно временно перенаправить поставки.","wait":"Обойтись запасами"}}

static func refresh_legacy_event(card: Dictionary) -> Dictionary:
	if not LEGACY_EVENT_COPY.has(card.get("id")): return card
	var old: Dictionary = LEGACY_EVENT_COPY[card.id]
	for key in old:
		if card.get(key) != old[key]: return card
	var result = card.duplicate(true)
	var current: Dictionary = events().filter(func(e): return e.id == card.id)[0]
	for key in old: result[key] = current[key]
	return result

static func market_road_order(extra_crew: bool) -> Dictionary:
	return {"type":"project","project":"roads","region":0,"extra_crew":extra_crew}

static func trade_enabled(mode: String, channel: String) -> bool:
	return mode == channel or mode == "both"

static func trade_with(mode: String, channel: String, enabled: bool) -> String:
	var food = enabled if channel == "food" else trade_enabled(mode,"food")
	var exports = enabled if channel == "exports" else trade_enabled(mode,"exports")
	return "both" if food and exports else ("food" if food else ("exports" if exports else "balanced"))

static func project_terms(order: Dictionary) -> Dictionary:
	var base: Dictionary = PROJECTS[order.project]
	if not order.get("extra_crew",false): return base
	var terms = base.duplicate()
	terms.cost += EXTRA_ROAD_CREW_COST
	terms.turns -= 1
	return terms

static func events() -> Array:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/events.json"))
	if not data is Array: return []
	# Godot parses JSON numbers as floats. Live cards and resumed cards must
	# carry the same integer costs, multipliers and durations.
	for card in data:
		for field in ["cost","factor","duration"]:
			if card.has(field): card[field] = int(card[field])
	return data
