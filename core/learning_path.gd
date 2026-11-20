class_name LearningPath
extends RefCounted

const TITLES = ["Первый урожай", "Свет и соседи", "Доходы и рост", "Своя стратегия"]
const NEXT = ["Доставьте урожай на рынок.", "Дайте городу свет.", "Соедините рынок, город и порт.", "Готовьте ярмарку и выбирайте свой путь."]
const UNLOCKS = ["Дорога и первая поставка", "Станции и договоры", "Бюджет, кредиты и колледжи", "Дипломатия и безопасность"]

static func level(s: Dictionary) -> int:
	return s.get("learning_stage",3)

# Progress follows observed outcomes. Time limits keep a struggling or curious
# player from being trapped in an early chapter. Never take an unlock away.
static func advance(s: Dictionary) -> void:
	if not s.has("learning_stage"): return
	var previous = level(s)
	var target = previous
	var results: Dictionary = s.get("island_results",{})
	if results.has("roads") or results.has("port") or s.turn >= 2: target = maxi(target,1)
	if results.has("power") or s.turn >= 5: target = maxi(target,2)
	if (results.size() == 3 and s.turn >= 6) or s.turn >= 8: target = 3
	s.learning_stage = mini(previous+1,target)
	if s.learning_stage > previous: s.report.learning_unlocked = s.learning_stage

static func available(s: Dictionary, feature: String, expanded: bool = false) -> bool:
	if expanded or not s.has("learning_stage"): return true
	match feature:
		"power": return level(s) >= 1
		"school": return level(s) >= 2
		"budget": return level(s) >= 2 or s.treasury < 90 or s.report.get("unmet",0) > 0 or s.report.get("borrowed",0) > 0
		"security": return level(s) >= 3 or s.security.war or s.security.army > 0 or s.security.relations < 35
	return true

static func event_deck(s: Dictionary, deck: Array) -> Array:
	if not s.has("learning_stage") or level(s) == 3: return deck
	return deck.filter(func(e): return e.id in ["harvest","grid","food_relief","workshop","training","exchange","equipment"])
