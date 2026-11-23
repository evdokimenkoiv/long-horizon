class_name Catalog
extends RefCounted

const RULES_VERSION = 9
const MAX_TURNS = 20
const MARKET_ACTIONS = {"market_payout":"Выплата","market_order":"Закупка","tax":"Налог","trade":"Импорт","market_package":"Помощь рынку"}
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
const GOOD_NAMES = {"food": "Еда", "fuel": "Топливо", "energy": "Энергия", "materials": "Материалы", "equipment": "Оборудование", "services": "Услуги"}
const PROJECTS = {
	"power": {"name": "Новая электростанция", "cost": 90, "turns": 3, "materials": 12, "equipment": 4, "upkeep": 5, "description": "Станция сможет давать на 24 энергии больше за ход. Ей нужны топливо и уход. Окна загорятся после первой выработки, на ходу после постройки."},
	"roads": {"name": "Обновление дорог", "cost": 60, "turns": 2, "materials": 10, "equipment": 2, "upkeep": 3, "description": "Хорошие дороги помогают району производить и доставлять больше товаров. Качество дорог вырастет на 15 из 100."},
	"school": {"name": "Технический колледж", "cost": 75, "turns": 4, "materials": 6, "equipment": 3, "upkeep": 4, "description": "Учёба повышает навыки жителей на 12 и добавляет 6 мест для услуг. Строительство займёт 4 хода."},
	"repair": {"name": "Ремонт инфраструктуры", "cost": 35, "turns": 1, "materials": 5, "equipment": 1, "upkeep": 0, "description": "Ремонт восстанавливает дороги и здания: +20 к состоянию, не выше 100. Новых расходов на уход не добавляет."}
}

# Only copy changed for these events. Keep older saves with a pending card valid,
# without accepting arbitrary modified event costs, rewards or wording.
const LEGACY_EVENT_COPY = {
	"export":{"body":"Северный союз готов принять дополнительную партию материалов. Торговая миссия откроет разовый заказ; для продажи нужны свободные материалы."},
	"flood":{"title":"Размытые дороги","body":"Паводок затруднил перевозки. Выпуск материалов снизится на два квартала, если не организовать временные переправы."},
	"port":{"body":"Топливные поставки временно сокращены. Дополнительные расходы позволят использовать обходной маршрут.","wait":"Использовать запас топлива"},
	"fuel":{"title":"Проверка топливных терминалов","body":"Плановая проверка ограничит импорт топлива на один квартал. Можно временно перенаправить поставки.","wait":"Обойтись запасами"}}

const PREVIOUS_EVENT_COPY = {
	"harvest": {
		"body": "Осадков меньше обычного. В ближайшие два квартала сельское хозяйство выпустит меньше продовольствия. Можно профинансировать защиту посевов.",
		"help": "Поддержать орошение",
		"wait": "Использовать резервы"
	},
	"grid": {
		"body": "Электросеть перегружена. В этом квартале часть мощности будет недоступна; аварийная бригада может восстановить снабжение.",
		"help": "Оплатить аварийный ремонт",
		"wait": "Пережить ограничение"
	},
	"port": {
		"body": "Поставки еды и топлива из-за границы временно сокращены вдвое. Дополнительные расходы позволят использовать обходной маршрут.",
		"help": "Оплатить обходной маршрут",
		"wait": "Использовать запасы"
	},
	"exchange": {
		"body": "Университеты соседней страны предлагают обучение преподавателей. Программа добавит три пункта квалификации каждому региону.",
		"help": "Присоединиться к программе",
		"wait": "Сохранить средства"
	},
	"export": {
		"body": "Миссия за 12 монет откроет продажу до 15 материалов по 4. Резерв 25 остаётся для строек; выручка поступает предприятиям.",
		"help": "Отправить торговую миссию",
		"wait": "Оставить текущие контракты"
	},
	"health": {
		"body": "На два квартала снижается доступность работников сферы услуг. Поддержка местных служб поможет сохранить обычный выпуск.",
		"help": "Поддержать медицинские службы",
		"wait": "Принять временное снижение"
	},
	"workshop": {
		"body": "Местные предприятия предлагают программу профилактики. Она восстановит восемь пунктов состояния инфраструктуры во всех регионах.",
		"help": "Софинансировать программу",
		"wait": "Отложить программу"
	},
	"flood": {
		"body": "Паводок мешает подвозу сырья. Выпуск материалов снизится на два квартала, если не организовать временные переправы.",
		"help": "Организовать переправы",
		"wait": "Дождаться спада воды"
	},
	"equipment": {
		"body": "Прибрежная лига предлагает пять единиц оборудования за 24 бюджетные единицы. Передача предприятиям позволит использовать его в будущих проектах.",
		"help": "Закупить оборудование",
		"wait": "Отказаться от закупки"
	},
	"food_relief": {
		"body": "Сосед предлагает продать двадцать единиц продовольствия за 30 бюджетных единиц. Запас может пригодиться при неурожае.",
		"help": "Пополнить резерв",
		"wait": "Сохранить средства"
	},
	"fuel": {
		"body": "Плановая проверка на один квартал сократит вдвое поставки еды и топлива из-за границы. Можно временно перенаправить поставки.",
		"help": "Перенаправить поставки",
		"wait": "Обойтись запасами"
	},
	"training": {
		"body": "Производители предлагают совместные стажировки. Три пункта квалификации в каждом регионе помогут расширить доступность услуг.",
		"help": "Оплатить стажировки",
		"wait": "Вернуться к этому позже"
	}
}

static func refresh_legacy_event(card: Dictionary) -> Dictionary:
	if not PREVIOUS_EVENT_COPY.has(card.get("id")): return card
	var current: Dictionary = events().filter(func(e): return e.id == card.id)[0]
	var previous: Dictionary = PREVIOUS_EVENT_COPY[card.id]
	var older: Dictionary = LEGACY_EVENT_COPY.get(card.id,{})
	# Accept only known text revisions. Costs, rewards and all other fields still
	# have to match the canonical event in GameSession.valid_state.
	for key in ["title","body","help","wait"]:
		if card.get(key) not in [current[key],previous.get(key,current[key]),older.get(key,current[key])]: return card
	var result = card.duplicate(true)
	for key in ["title","body","help","wait"]: result[key] = current[key]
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
