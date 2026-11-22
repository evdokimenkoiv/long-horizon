class_name EventSigns
extends RefCounted

const IDS = ["harvest", "grid"]
const COST = {"harvest":14, "grid":12}
const TITLES = {"harvest":"Река мелеет", "grid":"Мигают окна"}
const PROTECT = {"harvest":"Полить поля", "grid":"Проверить электросеть"}
const KEEP = {"harvest":"Оставить зерно", "grid":"Обойтись без ремонта"}

static func choice_name(id: String, choice: String) -> String:
	match choice:
		"protect": return PROTECT[id]
		"sell": return "Продать зерно соседу"
		"late": return "Полить поля" if id == "harvest" else "Починить сеть"
	return KEEP[id]

static func protected(choice: String) -> bool:
	return choice in ["protect", "late"]

static func valid_record(sign, settled: bool) -> bool:
	if not sign is Dictionary or sign.get("id") not in IDS: return false
	if sign.get("choice") not in ["", "protect", "sell", "stock", "late"]: return false
	if sign.choice == "sell" and sign.id != "harvest": return false
	if settled: return sign.get("hit") is bool and (sign.hit or sign.choice != "late")
	return not sign.has("hit") and sign.choice != "late"

# The map uses the published observation or, for one turn, the settled quarter.
static func on_map(state: Dictionary, pending: Array) -> Dictionary:
	if state.has("sign"):
		var info: Dictionary = state.sign.duplicate()
		info.stage = "arrived" if info.has("hit") else "lead"
		for order in pending:
			if order.type == "prepare_sign": info.choice = order.choice
			if order.type == "event" and order.id == info.id:
				info.choice = "late" if order.choice == "help" else "stock"
		return info
	if state.report.has("sign_result"):
		var result: Dictionary = state.report.sign_result.duplicate()
		result.stage = "result"
		return result
	return {}

static func caption(info: Dictionary) -> String:
	var river = info.id == "harvest"
	if info.stage == "lead": return TITLES[info.id]
	if not info.hit: return "Вода вернулась" if river else "Сеть в норме"
	if info.stage == "arrived": return "Пришла засуха" if river else "Пик нагрузки"
	if protected(info.choice): return "Полив сработал" if river else "Сеть выдержала"
	return "Урожай в засуху" if river else "Сеть под нагрузкой"
